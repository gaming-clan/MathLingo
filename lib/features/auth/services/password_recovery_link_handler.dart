import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Trajton lidhjen e rivendosjes së fjalëkalimit që Supabase dërgon me email.
///
/// Rrjedha:
/// 1. Prindi shtyp "Harruat fjalëkalimin?" → `resetPasswordForEmail` me
///    `redirectTo: mathlingo://reset-password`.
/// 2. Lidhja në email hap aplikacionin (edhe nga gjendja e mbyllur).
/// 3. Ky handler siguron që Supabase është inicializuar (vetëm nëse consent-i
///    prindëror është i vlefshëm), shkëmben kodin me sesion dhe pret ngjarjen
///    [AuthChangeEvent.passwordRecovery].
/// 4. [onRecovery] hap ekranin "Vendos fjalëkalim të ri".
///
/// Varësitë injektohen që logjika të testohet pa platformë dhe pa rrjet.
class PasswordRecoveryLinkHandler {
  PasswordRecoveryLinkHandler({
    required Stream<Uri> links,
    required Future<bool> Function() ensureCloudReady,
    required Stream<AuthChangeEvent> Function() authEvents,
    required Future<void> Function(Uri uri) exchangeLink,
    required void Function() onRecovery,
    required void Function() onLinkFailed,
  }) : _links = links,
       _ensureCloudReady = ensureCloudReady,
       _authEvents = authEvents,
       _exchangeLink = exchangeLink,
       _onRecovery = onRecovery,
       _onLinkFailed = onLinkFailed;

  /// URL-ja që duhet shtuar te Supabase → Authentication → URL Configuration
  /// → Redirect URLs.
  static const String redirectUrl = 'mathlingo://reset-password';
  static const String _scheme = 'mathlingo';
  static const String _host = 'reset-password';

  final Stream<Uri> _links;
  final Future<bool> Function() _ensureCloudReady;
  final Stream<AuthChangeEvent> Function() _authEvents;
  final Future<void> Function(Uri uri) _exchangeLink;
  final void Function() _onRecovery;
  final void Function() _onLinkFailed;

  StreamSubscription<Uri>? _linkSub;
  StreamSubscription<AuthChangeEvent>? _authSub;

  /// A është kjo lidhja e rivendosjes së fjalëkalimit?
  static bool isRecoveryLink(Uri uri) =>
      uri.scheme.toLowerCase() == _scheme && uri.host.toLowerCase() == _host;

  /// Fillon dëgjimin e lidhjeve. Në Android/iOS stream-i përfshin edhe
  /// lidhjen me të cilën u hap aplikacioni.
  void start() {
    _linkSub ??= _links.listen(
      (uri) => unawaited(handle(uri)),
      onError: (Object e) => debugPrint('[Recovery] Gabim lidhjeje: $e'),
    );
  }

  Future<void> dispose() async {
    await _linkSub?.cancel();
    await _authSub?.cancel();
    _linkSub = null;
    _authSub = null;
  }

  /// Përpunon një lidhje. Lidhjet e tjera injorohen.
  @visibleForTesting
  Future<void> handle(Uri uri) async {
    if (!isRecoveryLink(uri)) return;

    final ready = await _ensureCloudReady();
    if (!ready) {
      debugPrint('[Recovery] Cloud nuk është gati (consent ose konfigurim).');
      _onLinkFailed();
      return;
    }

    // Dëgjo para shkëmbimit që ngjarja të mos humbasë.
    _authSub ??= _authEvents().listen((event) {
      if (event == AuthChangeEvent.passwordRecovery) _onRecovery();
    });

    try {
      await _exchangeLink(uri);
    } catch (e) {
      // Lidhje e skaduar, e përdorur ose e hapur në pajisje tjetër (PKCE).
      debugPrint('[Recovery] Shkëmbimi i lidhjes dështoi: $e');
      _onLinkFailed();
    }
  }
}
