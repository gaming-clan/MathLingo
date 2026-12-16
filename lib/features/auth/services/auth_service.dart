import 'dart:io' show SocketException;

import 'package:flutter/foundation.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/services/cloud_init_service.dart';
import '../models/parent_account.dart';
import 'password_recovery_link_handler.dart';

// ---------------------------------------------------------------------------
// Rezultati i operacioneve Auth
// ---------------------------------------------------------------------------

/// Rezultati i thirrjeve async të AuthService.
sealed class AuthResult {
  const AuthResult();
}

class AuthSuccess extends AuthResult {
  const AuthSuccess(this.account);
  final ParentAccount account;
}

class AuthFailure extends AuthResult {
  const AuthFailure(this.messageKey);
  final String messageKey; // çelës ARB — mesazhi shqip tregohet në UI
}

// ---------------------------------------------------------------------------
// AuthService
// ---------------------------------------------------------------------------

/// Shërbimi kryesor i autentifikimit prindëror.
///
/// Rregull themelore: Fëmija nuk krijon llogari.
/// Vetëm prindi krijon llogari; fëmija luan nën profilin familjar lokal.
///
/// Hive box `parent_account` ruhet me serialiazim manual (pa codegen).
abstract final class AuthService {
  static const String _boxName = 'parent_account';
  static const String _accountKey = 'current';

  static GoTrueClient get _auth => CloudInitService.client.auth;

  // ─── Regjistrim ──────────────────────────────────────────────────────────

  /// Regjistrim i prindit me email dhe fjalëkalim.
  static Future<AuthResult> signUp({
    required String email,
    required String password,
  }) async {
    if (!CloudInitService.isInitialized) {
      return const AuthFailure('authErrorCloudNotReady');
    }
    if (!_isValidEmail(email)) {
      return const AuthFailure('authErrorInvalidEmail');
    }
    if (!isValidPassword(password)) {
      return const AuthFailure('authErrorWeakPassword');
    }

    try {
      final response = await _auth.signUp(
        email: email.trim(),
        password: password,
      );
      final user = response.user;
      if (user == null || response.session == null) {
        // Konfirmimi i email-it është aktiv në projekt — duhet çaktivizuar
        // (Authentication → Sign In / Providers → Confirm email).
        debugPrint('[Auth] signUp pa sesion: konfirmimi i email-it është aktiv.');
        return const AuthFailure('authErrorUnknown');
      }
      final account = ParentAccount(
        uid: user.id,
        email: user.email ?? email.trim(),
        createdAt: DateTime.now(),
        cloudSyncEnabled: true,
      );
      await _saveAccountLocally(account);
      debugPrint('[Auth] Prindi u regjistrua: ${user.id}');
      return AuthSuccess(account);
    } on AuthException catch (e) {
      debugPrint('[Auth] AuthException signUp: ${e.code ?? e.statusCode}');
      return AuthFailure(_mapAuthError(e));
    } on SocketException {
      return const AuthFailure('authErrorNetwork');
    } catch (e) {
      debugPrint('[Auth] Gabim i papritur signUp: $e');
      return const AuthFailure('authErrorUnknown');
    }
  }

  // ─── Hyrje ───────────────────────────────────────────────────────────────

  /// Hyrje e prindit me email dhe fjalëkalim.
  static Future<AuthResult> signIn({
    required String email,
    required String password,
  }) async {
    if (!CloudInitService.isInitialized) {
      return const AuthFailure('authErrorCloudNotReady');
    }

    try {
      final response = await _signInWithLegacyFallback(
        email: email.trim(),
        password: password,
      );
      final user = response.user!;
      // Ruaj metadatat lokale vetëm nëse i përkasin të njëjtit përdorues.
      // (Pas migrimit nga Firebase, llogaria lokale mund të ketë UID-në e vjetër.)
      final local = await _loadAccountLocally();
      final account = local != null && local.uid == user.id
          ? local
          : ParentAccount(
              uid: user.id,
              email: user.email ?? email.trim(),
              createdAt: local?.createdAt ?? DateTime.now(),
              cloudSyncEnabled: true,
            );
      await _saveAccountLocally(account);
      debugPrint('[Auth] Prindi hyri: ${user.id}');
      return AuthSuccess(account);
    } on AuthException catch (e) {
      debugPrint('[Auth] AuthException signIn: ${e.code ?? e.statusCode}');
      return AuthFailure(_mapAuthError(e));
    } on SocketException {
      return const AuthFailure('authErrorNetwork');
    } catch (e) {
      debugPrint('[Auth] Gabim i papritur signIn: $e');
      return const AuthFailure('authErrorUnknown');
    }
  }

  /// Hyrje me fallback për prindërit e migruar nga Firebase Auth.
  ///
  /// Nëse Supabase kthen `invalid_credentials`, provon një herë Edge Function
  /// `firebase-legacy-login`, e cila verifikon fjalëkalimin kundrejt hash-it
  /// të vjetër Firebase dhe e vendos në Supabase. Pastaj riprovon hyrjen.
  /// Çdo gabim i fallback-ut injorohet → kthehet gabimi origjinal.
  static Future<AuthResponse> _signInWithLegacyFallback({
    required String email,
    required String password,
  }) async {
    try {
      return await _auth.signInWithPassword(email: email, password: password);
    } on AuthException catch (e) {
      if (e.code != 'invalid_credentials') rethrow;
      var migrated = false;
      try {
        final res = await CloudInitService.client.functions.invoke(
          'firebase-legacy-login',
          body: {'email': email, 'password': password},
        );
        migrated = res.data is Map && (res.data as Map)['migrated'] == true;
      } catch (fallbackError) {
        debugPrint('[Auth] Fallback Firebase dështoi: $fallbackError');
      }
      if (!migrated) rethrow;
      debugPrint('[Auth] Fjalëkalimi u migrua nga Firebase.');
      return _auth.signInWithPassword(email: email, password: password);
    }
  }

  // ─── Rivendosje fjalëkalimi ──────────────────────────────────────────────

  /// Dërgon email-in e rivendosjes. Lidhja hap aplikacionin te
  /// [PasswordRecoveryLinkHandler.redirectUrl].
  static Future<bool> sendPasswordResetEmail(String email) async {
    if (!CloudInitService.isInitialized) return false;
    try {
      await _auth.resetPasswordForEmail(
        email.trim(),
        redirectTo: PasswordRecoveryLinkHandler.redirectUrl,
      );
      return true;
    } catch (e) {
      debugPrint('[Auth] Gabim dërgimi i email-it të rivendosjes: $e');
      return false;
    }
  }

  /// Vendos fjalëkalimin e ri pas hapjes së lidhjes së rivendosjes.
  ///
  /// Lidhja krijon një sesion rikuperimi; pas suksesit prindi mbetet i kyçur.
  static Future<AuthResult> completePasswordRecovery(String newPassword) async {
    if (!CloudInitService.isInitialized) {
      return const AuthFailure('authErrorCloudNotReady');
    }
    if (!isValidPassword(newPassword)) {
      return const AuthFailure('authErrorWeakPassword');
    }
    if (_auth.currentUser == null) {
      return const AuthFailure('authResetLinkInvalid');
    }

    try {
      final response =
          await _auth.updateUser(UserAttributes(password: newPassword));
      final user = response.user ?? _auth.currentUser!;
      final local = await _loadAccountLocally();
      final account = local != null && local.uid == user.id
          ? local
          : ParentAccount(
              uid: user.id,
              email: user.email ?? '',
              createdAt: local?.createdAt ?? DateTime.now(),
              cloudSyncEnabled: true,
            );
      await _saveAccountLocally(account);
      debugPrint('[Auth] Fjalëkalimi u rivendos: ${user.id}');
      return AuthSuccess(account);
    } on AuthException catch (e) {
      debugPrint('[Auth] AuthException updateUser: ${e.code ?? e.statusCode}');
      return AuthFailure(_mapAuthError(e));
    } on SocketException {
      return const AuthFailure('authErrorNetwork');
    } catch (e) {
      debugPrint('[Auth] Gabim i papritur updateUser: $e');
      return const AuthFailure('authErrorUnknown');
    }
  }

  // ─── Dalje ───────────────────────────────────────────────────────────────

  /// Dalje nga llogaria. Të dhënat lokale mbeten.
  static Future<void> signOut() async {
    if (!CloudInitService.isInitialized) return;
    await _auth.signOut();
    await _clearAccountLocally();
    debugPrint('[Auth] Prindi doli nga llogaria.');
  }

  // ─── Fshirje llogarie ─────────────────────────────────────────────────────

  /// Fshin llogarinë Supabase dhe të dhënat lokale.
  /// Zbaton GDPR Nenin 17 — e drejta e fshirjes.
  ///
  /// Përdor RPC `delete_my_account` (security definer) sepse klienti nuk mund
  /// të fshijë veten nga `auth.users`. Kaskada në DB pastron edhe të dhënat
  /// cloud; SyncService.deleteAllUserData thirret më parë si mbrojtje shtesë.
  static Future<bool> deleteAccount() async {
    if (!CloudInitService.isInitialized) return false;

    try {
      final user = _auth.currentUser;
      if (user == null) return false;
      await CloudInitService.client.rpc<void>('delete_my_account');
      // Sesioni nuk është më i vlefshëm në server — pastro vetëm lokalisht.
      await _auth.signOut(scope: SignOutScope.local);
      await _clearAccountLocally();
      debugPrint('[Auth] Llogaria u fshi: ${user.id}');
      return true;
    } on PostgrestException catch (e) {
      debugPrint('[Auth] Gabim fshirje llogarie: ${e.code}');
      return false;
    } catch (e) {
      debugPrint('[Auth] Gabim i papritur gjatë fshirjes: $e');
      return false;
    }
  }

  // ─── Akses ───────────────────────────────────────────────────────────────

  /// Kthe llogarinë aktuale ose null.
  static Future<ParentAccount?> getCurrentAccount() async {
    return _loadAccountLocally();
  }

  /// A është prindi i kyçur?
  static bool get isSignedIn =>
      CloudInitService.isInitialized && _auth.currentUser != null;

  /// B-02: Përditëso `lastSyncAt` në Hive pas sinkronizimit të suksesshëm.
  static Future<void> updateLastSyncAt(DateTime when) async {
    final account = await _loadAccountLocally();
    if (account == null) return;
    await _saveAccountLocally(account.copyWith(lastSyncAt: when));
  }

  // ─── Helpers private ─────────────────────────────────────────────────────

  static Future<void> _saveAccountLocally(ParentAccount account) async {
    final box = await Hive.openBox<dynamic>(_boxName);
    await box.put(_accountKey, account.toMap());
  }

  static Future<ParentAccount?> _loadAccountLocally() async {
    final box = await Hive.openBox<dynamic>(_boxName);
    final data = box.get(_accountKey);
    if (data == null) return null;
    return ParentAccount.fromMap(data as Map<dynamic, dynamic>);
  }

  static Future<void> _clearAccountLocally() async {
    final box = await Hive.openBox<dynamic>(_boxName);
    await box.clear();
  }

  static bool _isValidEmail(String email) =>
      RegExp(r'^[\w\.\-]+@[\w\.\-]+\.\w{2,}$').hasMatch(email.trim());

  /// Rregulli i fjalëkalimit: ≥8 karaktere dhe të paktën një shifër.
  static bool isValidPassword(String password) =>
      password.length >= 8 && password.contains(RegExp(r'\d'));

  /// Përkthen kodet e gabimit të Supabase Auth në çelësa ARB.
  /// Shih https://supabase.com/docs/guides/auth/debugging/error-codes
  @visibleForTesting
  static String mapAuthErrorCode(String? code) => switch (code) {
        'user_already_exists' || 'email_exists' => 'authErrorEmailInUse',
        'email_address_invalid' || 'validation_failed' => 'authErrorInvalidEmail',
        'weak_password' => 'authErrorWeakPassword',
        'same_password' => 'authErrorSamePassword',
        'user_not_found' => 'authErrorUserNotFound',
        'invalid_credentials' => 'authErrorWrongPassword',
        'over_request_rate_limit' ||
        'over_email_send_rate_limit' =>
          'authErrorTooManyRequests',
        'user_banned' => 'authErrorUserDisabled',
        _ => 'authErrorUnknown',
      };

  static String _mapAuthError(AuthException e) {
    if (e is AuthRetryableFetchException) return 'authErrorNetwork';
    return mapAuthErrorCode(e.code);
  }
}
