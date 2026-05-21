import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:math_lingo/core/providers/geometry_provider.dart';

void main() {
  group('GeometryNotifier toleranca e double', () {
    test('pranon pergjigje brenda epsilon', () {
      final notifier = GeometryNotifier(
        GeometryConfig(sessionLength: 4, random: Random(42)),
      );

      final correct = notifier.state.question.answer;
      final near = correct + 0.005;

      notifier.checkAnswer(near);

      expect(notifier.state.isAnswerCorrect, isTrue);
      expect(notifier.state.score, 15);
      expect(notifier.state.answered, 1);
      expect(notifier.state.isAdvancing, isTrue);
    });

    test('refuzon pergjigje jashte epsilon', () {
      final notifier = GeometryNotifier(
        GeometryConfig(sessionLength: 4, random: Random(84)),
      );

      final correct = notifier.state.question.answer;
      final far = correct + 0.02;

      notifier.checkAnswer(far);

      expect(notifier.state.isAnswerCorrect, isFalse);
      expect(notifier.state.score, 0);
      expect(notifier.state.answered, 0);
      expect(notifier.state.isAdvancing, isFalse);
    });
  });
}
