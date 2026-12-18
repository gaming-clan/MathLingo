import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_math_fork/flutter_math.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:math_lingo/core/providers/advanced_challenge_provider.dart';
import 'package:math_lingo/features/advanced/domain/inequality_generator.dart';
import 'package:math_lingo/features/advanced/domain/solution_set.dart';
import 'package:math_lingo/features/advanced/domain/tex_utils.dart';
import 'package:math_lingo/features/advanced/presentation/advanced_challenge_screen.dart';
import 'package:math_lingo/l10n/app_localizations.dart';
import 'package:math_lingo/models/advanced_question.dart';

Widget _app(Widget home) => ProviderScope(
  child: MaterialApp(
    locale: const Locale('sq'),
    localizationsDelegates: const [
      AppLocalizations.delegate,
      GlobalMaterialLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
      GlobalCupertinoLocalizations.delegate,
    ],
    supportedLocales: AppLocalizations.supportedLocales,
    home: home,
  ),
);

void main() {
  group('Ndihmësit e formatimit', () {
    test('IntPoly derivon dhe formaton saktë', () {
      final p = IntPoly([5, -1, 0, 3]); // 3x³ − x + 5
      expect(p.toTex(), '3x^{3} - x + 5');
      expect(p.derivative().toTex(), '9x^{2} - 1');
      expect(p.evaluateInt(2), 27);
      expect(IntPoly([0]).toTex(), '0');
    });

    test('texFraction thjeshton dhe vendos shenjën', () {
      expect(texFraction(6, 8), r'\frac{3}{4}');
      expect(texFraction(3, -9), r'-\frac{1}{3}');
      expect(texFraction(10, 5), '2');
    });

    test('intervalet dhe bashkimet', () {
      final set = InequalityGenerator.quadraticSet(Relation.greaterEq, -1, 3);
      expect(set.contains(-1), isTrue);
      expect(set.contains(0), isFalse);
      expect(set.contains(3), isTrue);
      expect(set.toTex(), contains(r'\cup'));
      expect(SolutionSet.empty.toTex(), r'\varnothing');
      expect(SolutionSet.allReals.toTex(), r'\mathbb{R}');
    });

    test('shumëzimi me negativ ndryshon drejtimin', () {
      expect(Relation.less.flipped, Relation.greater);
      expect(Relation.greaterEq.flipped, Relation.lessEq);
    });
  });

  group('AdvancedChallengeNotifier', () {
    test('përgjigja e saktë jep pikë dhe saktësi first-attempt', () {
      final notifier = AdvancedChallengeNotifier(
        AdvancedChallengeConfig(
          topic: AdvancedTopic.derivatives,
          sessionLength: 2,
          random: Random(3),
        ),
      );
      final wrong = (notifier.state.question.correctIndex + 1) % 4;
      notifier.checkAnswer(wrong);
      expect(notifier.state.isAnswerCorrect, isFalse);
      expect(notifier.state.answered, 0);

      notifier.checkAnswer(notifier.state.question.correctIndex);
      expect(notifier.state.isAnswerCorrect, isTrue);
      expect(notifier.state.score, 15);
      expect(notifier.state.correct, 0, reason: 'kishte gabim më parë');
      expect(notifier.state.isAdvancing, isTrue);

      notifier.advance();
      expect(notifier.state.selectedIndex, isNull);
      notifier.checkAnswer(notifier.state.question.correctIndex);
      expect(notifier.state.correct, 1);
      expect(notifier.state.isComplete, isTrue);
      expect(notifier.state.accuracy, 50);
    });
  });

  group('AdvancedChallengeScreen', () {
    for (final topic in AdvancedTopic.values) {
      testWidgets('shfaq pyetjen dhe pranon përgjigjen — ${topic.name}', (
        tester,
      ) async {
        tester.view.physicalSize = const Size(900, 1600);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);

        await tester.pumpWidget(
          _app(
            AdvancedChallengeScreen(
              topic: topic,
              sessionLength: 3,
              random: Random(11),
            ),
          ),
        );
        await tester.pump();

        expect(find.byKey(const ValueKey('advanced-instruction')), findsOne);
        // 1 shprehje + 4 opsione.
        expect(find.byType(Math), findsNWidgets(5));
        expect(tester.takeException(), isNull);

        await tester.tap(find.byKey(const ValueKey('correct-answer')));
        await tester.pump();
        expect(find.text('Saktë! 🎯'), findsOne);

        await tester.pump(const Duration(milliseconds: 500));
        expect(find.byKey(const ValueKey('advanced-instruction')), findsOne);
      });
    }
  });
}
