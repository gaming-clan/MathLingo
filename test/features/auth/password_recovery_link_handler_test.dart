import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:math_lingo/features/auth/services/password_recovery_link_handler.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Ndërton handler-in me varësi të rreme dhe regjistron çfarë ndodh.
class _Harness {
  _Harness({this.cloudReady = true, this.exchangeError});

  bool cloudReady;
  Object? exchangeError;

  final links = StreamController<Uri>.broadcast();
  final authEvents = StreamController<AuthChangeEvent>.broadcast();
  final log = <String>[];
  int recoveries = 0;
  int failures = 0;

  late final PasswordRecoveryLinkHandler handler = PasswordRecoveryLinkHandler(
    links: links.stream,
    ensureCloudReady: () async {
      log.add('ensureCloudReady');
      return cloudReady;
    },
    authEvents: () {
      log.add('subscribe');
      return authEvents.stream;
    },
    exchangeLink: (uri) async {
      log.add('exchange:$uri');
      if (exchangeError != null) throw exchangeError!;
      // Supabase lëshon ngjarjen pas shkëmbimit të suksesshëm.
      authEvents.add(AuthChangeEvent.passwordRecovery);
    },
    onRecovery: () => recoveries++,
    onLinkFailed: () => failures++,
  );

  Future<void> dispose() async {
    await handler.dispose();
    await links.close();
    await authEvents.close();
  }
}

void main() {
  final recoveryLink = Uri.parse('mathlingo://reset-password?code=abc123');

  group('PasswordRecoveryLinkHandler.isRecoveryLink', () {
    test('njeh lidhjen e rivendosjes', () {
      expect(
        PasswordRecoveryLinkHandler.isRecoveryLink(
          Uri.parse(PasswordRecoveryLinkHandler.redirectUrl),
        ),
        isTrue,
      );
      expect(PasswordRecoveryLinkHandler.isRecoveryLink(recoveryLink), isTrue);
      expect(
        PasswordRecoveryLinkHandler.isRecoveryLink(
          Uri.parse('MathLingo://Reset-Password#access_token=x'),
        ),
        isTrue,
      );
    });

    test('injoron lidhje të tjera', () {
      expect(
        PasswordRecoveryLinkHandler.isRecoveryLink(
          Uri.parse('mathlingo://other'),
        ),
        isFalse,
      );
      expect(
        PasswordRecoveryLinkHandler.isRecoveryLink(
          Uri.parse('https://reset-password/'),
        ),
        isFalse,
      );
    });
  });

  test(
    'lidhja e ftohtë: inicializon cloud, dëgjon, shkëmben, hap ekranin',
    () async {
      final h = _Harness();
      h.handler.start();
      h.links.add(recoveryLink);
      await pumpEventQueue();

      expect(h.log, [
        'ensureCloudReady',
        'subscribe',
        'exchange:$recoveryLink',
      ]);
      expect(h.recoveries, 1);
      expect(h.failures, 0);
      await h.dispose();
    },
  );

  test('lidhjet jo-rikuperimi nuk prekin Supabase', () async {
    final h = _Harness();
    h.handler.start();
    h.links.add(Uri.parse('mathlingo://something-else?code=1'));
    await pumpEventQueue();

    expect(h.log, isEmpty);
    expect(h.recoveries, 0);
    expect(h.failures, 0);
    await h.dispose();
  });

  test('pa consent / pa konfigurim: nuk shkëmben, njofton dështimin', () async {
    final h = _Harness(cloudReady: false);
    await h.handler.handle(recoveryLink);

    expect(h.log, ['ensureCloudReady']);
    expect(h.recoveries, 0);
    expect(h.failures, 1);
    await h.dispose();
  });

  test('lidhje e skaduar: njofton dështimin, nuk hap ekranin', () async {
    final h = _Harness(
      exchangeError: AuthException(
        'Email link is invalid or has expired',
        code: 'otp_expired',
      ),
    );
    await h.handler.handle(recoveryLink);
    await pumpEventQueue();

    expect(h.recoveries, 0);
    expect(h.failures, 1);
    await h.dispose();
  });

  test(
    'ngjarje të tjera auth nuk hapin ekranin; abonimi bëhet një herë',
    () async {
      final h = _Harness();
      await h.handler.handle(recoveryLink);
      h.authEvents
        ..add(AuthChangeEvent.signedIn)
        ..add(AuthChangeEvent.tokenRefreshed);
      await h.handler.handle(recoveryLink);
      await pumpEventQueue();

      expect(h.log.where((e) => e == 'subscribe'), hasLength(1));
      expect(h.recoveries, 2);
      await h.dispose();
    },
  );
}
