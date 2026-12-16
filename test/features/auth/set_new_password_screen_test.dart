import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:math_lingo/features/auth/models/parent_account.dart';
import 'package:math_lingo/features/auth/presentation/set_new_password_screen.dart';
import 'package:math_lingo/features/auth/providers/auth_provider.dart';
import 'package:math_lingo/l10n/app_localizations.dart';
import 'package:math_lingo/l10n/app_localizations_sq.dart';

/// Notifier i rremë: pa Hive dhe pa Supabase.
class _FakeAuthNotifier extends StateNotifier<AuthState>
    implements AuthNotifier {
  _FakeAuthNotifier(this.result) : super(const AuthStateUnauthenticated());

  final AuthState result;
  final submitted = <String>[];

  @override
  Future<void> completePasswordRecovery(String newPassword) async {
    submitted.add(newPassword);
    state = const AuthStateLoading();
    await Future<void>.delayed(Duration.zero);
    state = result;
  }

  @override
  void clearError() => state = const AuthStateUnauthenticated();

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

final _l10n = AppLocalizationsSq();

Future<_FakeAuthNotifier> _pump(WidgetTester tester, AuthState result) async {
  tester.view.physicalSize = const Size(1080, 2400);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);

  final fake = _FakeAuthNotifier(result);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [authProvider.overrideWith((ref) => fake)],
      child: MaterialApp(
        locale: const Locale('sq'),
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        supportedLocales: AppLocalizations.supportedLocales,
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const SetNewPasswordScreen(),
                ),
              ),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
  return fake;
}

Future<void> _fillAndSave(
  WidgetTester tester,
  String password,
  String confirm,
) async {
  await tester.enterText(find.byKey(const Key('newPasswordField')), password);
  await tester.enterText(
    find.byKey(const Key('confirmPasswordField')),
    confirm,
  );
  await tester.tap(find.text(_l10n.authNewPasswordSave));
  await tester.pump();
}

void main() {
  testWidgets('shfaq titullin shqip', (tester) async {
    await _pump(tester, const AuthStateUnauthenticated());
    expect(find.text(_l10n.authNewPasswordTitle), findsOneWidget);
  });

  testWidgets('refuzon fjalëkalimin e dobët pa thirrur Supabase', (
    tester,
  ) async {
    final fake = await _pump(tester, const AuthStateUnauthenticated());
    await _fillAndSave(tester, 'abcdefgh', 'abcdefgh');

    expect(find.text(_l10n.authErrorWeakPassword), findsOneWidget);
    expect(fake.submitted, isEmpty);
  });

  testWidgets('refuzon kur fjalëkalimet nuk përputhen', (tester) async {
    final fake = await _pump(tester, const AuthStateUnauthenticated());
    await _fillAndSave(tester, 'sekret123', 'sekret124');

    expect(find.text(_l10n.authErrorPasswordMismatch), findsOneWidget);
    expect(fake.submitted, isEmpty);
  });

  testWidgets('suksesi: ruan, tregon mesazhin dhe mbyll ekranin', (
    tester,
  ) async {
    final fake = await _pump(
      tester,
      AuthStateAuthenticated(
        ParentAccount(
          uid: 'u1',
          email: 'prindi@shembull.com',
          createdAt: DateTime(2026, 12, 16),
          cloudSyncEnabled: true,
        ),
      ),
    );
    await _fillAndSave(tester, 'sekret123', 'sekret123');
    await tester.pumpAndSettle();

    expect(fake.submitted, ['sekret123']);
    expect(find.text(_l10n.authNewPasswordSuccess), findsOneWidget);
    expect(find.byType(SetNewPasswordScreen), findsNothing);
  });

  testWidgets('gabimi: lidhje e pavlefshme mbetet në ekran me mesazh', (
    tester,
  ) async {
    await _pump(tester, const AuthStateError('authResetLinkInvalid'));
    await _fillAndSave(tester, 'sekret123', 'sekret123');
    await tester.pumpAndSettle();

    expect(find.text(_l10n.authResetLinkInvalid), findsOneWidget);
    expect(find.byType(SetNewPasswordScreen), findsOneWidget);
  });
}
