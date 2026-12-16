import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../features/auth/providers/auth_provider.dart';
import '../../features/auth/services/auth_service.dart';
import '../../models/child_profile.dart';
import '../services/cloud_init_service.dart';
import '../services/hive_consent_repository.dart';

/// Shërbimi i sinkronizimit të të dhënave me Supabase.
///
/// Zbaton strategjinë "last-write-wins" për përthjeshtësi.
/// Operacionet janë "fire-and-forget" nga pikëpamja e UI-t — gabimet regjistrohen
/// dhe injnorohen me heshtje për të mos ndikuar në eksperiencën e fëmijës.
///
/// Çdo rresht mbrohet nga RLS (`parent_id = auth.uid()`), shih
/// `supabase/migrations/`. `parent_id` mbushet nga DB me `default auth.uid()`.
///
/// Rregull: `_canSync()` duhet të kthehet `true` para çdo shkrim/lexim.
class SyncService {
  SyncService(this._ref);

  final Ref _ref;
  SupabaseClient get _db => CloudInitService.client;

  // ─── Guard ───────────────────────────────────────────────────────────────

  bool _canSync() =>
      CloudInitService.isInitialized &&
      HiveConsentRepository.hasValidConsentSync &&
      _ref.read(authProvider) is AuthStateAuthenticated;

  String _maskedId(String id) {
    if (id.length <= 8) return '$id...';
    return '${id.substring(0, 8)}...';
  }

  // ─── Shkrim ──────────────────────────────────────────────────────────────

  /// Sinkronizon info bazë të fëmijës (pseudonim + avatar).
  Future<void> syncChildInfo(ChildProfile child) async {
    if (!_canSync()) return;
    try {
      await _db.from('children').upsert({
        'id': child.id,
        'pseudonym': child.pseudonym,
        'avatar_index': child.avatarIndex,
        'last_sync_at': DateTime.now().toUtc().toIso8601String(),
      }, onConflict: 'parent_id,id');
      // GDPR: identifikuesit janë të maskuar në loge
      debugPrint('[Sync] Info fëmijës u sinkronizua: ${_maskedId(child.id)}');
    } catch (e) {
      debugPrint('[Sync] Gabim syncChildInfo: $e');
    }
  }

  /// Sinkronizon progresin e fëmijës për ditën e sotme.
  Future<void> syncChildProgress(ChildProfile child) async {
    if (!_canSync()) return;
    final today = _todayKey();
    try {
      await _db.from('child_progress').upsert({
        'child_id': child.id,
        'date': today,
        'total_points': child.totalPoints,
        'accuracy': child.totalAccuracy,
        'completed_sessions': child.completedSessions,
        'module_scores': child.moduleHistory,
        'last_sync_at': DateTime.now().toUtc().toIso8601String(),
      }, onConflict: 'parent_id,child_id,date');
      // GDPR: identifikuesit janë të maskuar në loge
      debugPrint('[Sync] Progresi u sinkronizua: ${_maskedId(child.id)} ($today)');
    } catch (e) {
      debugPrint('[Sync] Gabim syncChildProgress: $e');
    }
  }

  /// Grumbullon statistikat ditore (Daily Aggregate Pattern).
  ///
  /// Thirrja është "fire-and-forget": dështimi i rrjetit nuk bllokon lojën.
  /// Gjithë llogaritja bëhet atomikisht në DB nga RPC `record_session`:
  /// pikët dhe sesionet inkrementohen, dhe saktësia progresive
  /// `avgNew = ((avgOld * oldSessions) + newAccuracy) / (oldSessions + 1)`
  /// llogaritet brenda të njëjtit `insert … on conflict`, pa race conditions
  /// edhe me disa pajisje njëkohësisht.
  Future<void> updateDailyStats({
    required ChildProfile child,
    required int sessionPoints,
    required double sessionAccuracy,
    String? moduleKey,
  }) async {
    if (!_canSync()) return;
    final today = _todayKey();

    try {
      await _db.rpc<void>('record_session', params: {
        'p_child_id': child.id,
        'p_date': today,
        'p_points': sessionPoints,
        'p_accuracy': sessionAccuracy,
        'p_module_key': moduleKey,
      });
      // GDPR: identifikuesit janë të maskuar në loge
      debugPrint(
          '[Sync] DailyStats u përditësua: ${_maskedId(child.id)} ($today) +$sessionPoints pts');
      // B-02: Shëno kohën e sinkronizimit të fundit.
      final now = DateTime.now();
      await AuthService.updateLastSyncAt(now);
      _ref.read(authProvider.notifier).refreshAccount();
    } catch (e) {
      debugPrint('[Sync] Gabim updateDailyStats: $e');
      // Fire-and-forget: gabimi nuk propagohet tek caller
    }
  }

  // ─── Lexim ───────────────────────────────────────────────────────────────

  /// Tërheq të dhënat nga cloud (last-write-wins).
  /// Kthehet null nëse nuk gjenden të dhëna ose nëse ndodh gabim.
  Future<Map<String, dynamic>?> pullChildInfo(String childId) async {
    if (!_canSync()) return null;
    try {
      return await _db
          .from('children')
          .select('pseudonym, avatarIndex:avatar_index, lastSyncAt:last_sync_at')
          .eq('id', childId)
          .maybeSingle();
    } catch (e) {
      debugPrint('[Sync] Gabim pullChildInfo: $e');
      return null;
    }
  }

  /// Tërheq agregatin ditor për 7 ditët e fundit.
  ///
  /// Query-i renditet sipas datës zbritëse dhe kufizon në 7 rreshta.
  /// Kolonat riemërtohen në camelCase që të përputhen me `DailyStats.fromMap`.
  /// Kthehet lista boshe nëse nuk ka të dhëna ose ndodh gabim rrjeti.
  Future<List<Map<String, dynamic>>> pullWeeklyStats(String childId) async {
    if (!_canSync()) return [];
    try {
      return await _db
          .from('daily_stats')
          .select('date, totalPoints:total_points, sessionsCount:sessions_count, '
              'avgAccuracy:avg_accuracy, modules')
          .eq('child_id', childId)
          .order('date', ascending: false)
          .limit(7);
    } catch (e) {
      debugPrint('[Sync] Gabim pullWeeklyStats: $e');
      return [];
    }
  }

  // ─── Fshirje GDPR ────────────────────────────────────────────────────────

  /// Fshin të gjitha të dhënat e përdoruesit nga Supabase.
  ///
  /// Zbaton GDPR Nenin 17 — e drejta e fshirjes.
  /// RLS kufizon fshirjen te rreshtat e prindit të kyçur, prandaj `uid`
  /// përdoret vetëm për log. Llogaria Auth fshihet veçmas nga AuthService
  /// (e cila gjithashtu pastron çdo mbetje me kaskadë).
  Future<bool> deleteAllUserData(String uid) async {
    if (!CloudInitService.isInitialized) return false;
    try {
      // `neq` me vlerë të pamundshme = "të gjitha rreshtat" — PostgREST
      // refuzon DELETE pa filtër.
      for (final table in const ['daily_stats', 'child_progress']) {
        await _db.from(table).delete().neq('child_id', '');
      }
      await _db.from('children').delete().neq('id', '');

      // GDPR: identifikuesit janë të maskuar në loge
      debugPrint('[Sync] Të gjitha të dhënat u fshinë për uid: ${_maskedId(uid)}');
      return true;
    } catch (e) {
      debugPrint('[Sync] Gabim deleteAllUserData: $e');
      return false;
    }
  }

  // ─── Helper private ───────────────────────────────────────────────────────

  String _todayKey() {
    final n = DateTime.now();
    return '${n.year}-${n.month.toString().padLeft(2, '0')}-${n.day.toString().padLeft(2, '0')}';
  }
}

// ─── Provider ────────────────────────────────────────────────────────────────

final syncServiceProvider = Provider<SyncService>((ref) => SyncService(ref));
