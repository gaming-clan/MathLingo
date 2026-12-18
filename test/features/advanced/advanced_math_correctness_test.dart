import 'dart:math';

import 'package:flutter_math_fork/tex.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:math_lingo/features/advanced/domain/advanced_question_generator.dart';
import 'package:math_lingo/features/advanced/domain/integral_generator.dart';
import 'package:math_lingo/models/advanced_question.dart';

/// Verifikon në mënyrë të pavarur (numerike) se për çdo pyetje të gjeneruar
/// opsioni i shënuar si i saktë është i saktë dhe të tjerët janë të gabuar.
const _seedsPerTopic = 400;
const _generator = AdvancedQuestionGenerator();

List<double> _samplePoints(double lo, double hi, {int count = 9}) => [
  for (var i = 0; i < count; i++) lo + (hi - lo) * (i + 0.5) / count,
];

double _numericDerivative(RealFunction f, double x) {
  final h = 1e-5 * max(1.0, x.abs());
  return (f(x + h) - f(x - h)) / (2 * h);
}

bool _close(double a, double b, {double rel = 1e-4}) =>
    (a - b).abs() <= rel * (1 + max(a.abs(), b.abs()));

/// Kthen true nëse opsioni [i] kalon kontrollin matematikor.
bool _optionIsCorrect(AnswerCheck check, int i) {
  switch (check) {
    case DerivativeCheck():
      final g = check.optionFunctions[i];
      return _samplePoints(check.domainMin, check.domainMax).every(
        (x) => _close(g(x), _numericDerivative(check.source, x)),
      );
    case AntiderivativeCheck():
      final g = check.optionFunctions[i];
      final x0 = check.domainMin;
      return _samplePoints(check.domainMin, check.domainMax).every((x) {
        final exact = simpsonIntegral(check.integrand, x0, x);
        return _close(g(x) - g(x0), exact, rel: 1e-5);
      });
    case SolutionSetCheck():
      final set = check.optionSets[i];
      final points = <double>[
        for (var k = -60; k <= 60; k++) k / 2,
        for (final c in check.criticalPoints) ...[c, c - 1e-3, c + 1e-3],
        -1e6,
        1e6,
      ];
      return points.every((x) => set.contains(x) == check.predicate(x));
    case ValueCheck():
      return check.isSolution(check.optionValues[i]);
  }
}

void _parseTex(String tex) {
  TexParser(tex, const TexParserSettings()).parse();
}

void main() {
  for (final topic in AdvancedTopic.values) {
    group('${topic.name} (${topic.moduleKey})', () {
      test('opsioni i saktë është i vetmi i saktë matematikisht', () {
        for (var seed = 0; seed < _seedsPerTopic; seed++) {
          final q = _generator.generate(topic, Random(seed));
          final context = 'seed=$seed ${q.expressionTex} → ${q.optionsTex}';

          expect(q.topic, topic, reason: context);
          expect(q.optionsTex, hasLength(4), reason: context);
          expect(q.optionsTex.toSet(), hasLength(4), reason: context);
          expect(q.correctIndex, inInclusiveRange(0, 3), reason: context);

          for (var i = 0; i < 4; i++) {
            final ok = _optionIsCorrect(q.check, i);
            if (i == q.correctIndex) {
              expect(ok, isTrue, reason: 'i saktë dështoi: $context');
            } else {
              expect(
                ok,
                isFalse,
                reason: 'shpërqendruesi "${q.optionsTex[i]}" është i saktë: '
                    '$context',
              );
            }
          }
        }
      });

      test('i gjithë LaTeX-i analizohet pa gabime', () {
        for (var seed = 0; seed < _seedsPerTopic; seed++) {
          final q = _generator.generate(topic, Random(seed));
          expect(() => _parseTex(q.expressionTex), returnsNormally,
              reason: q.expressionTex);
          for (final option in q.optionsTex) {
            expect(() => _parseTex(option), returnsNormally, reason: option);
          }
        }
      });

      test('mbulon disa nënlloje pyetjesh', () {
        final expressions = <String>{};
        final tasks = <AdvancedTask>{};
        for (var seed = 0; seed < 200; seed++) {
          final q = _generator.generate(topic, Random(seed));
          expressions.add(q.expressionTex);
          tasks.add(q.task);
        }
        expect(expressions.length, greaterThan(50));
        if (topic == AdvancedTopic.integrals ||
            topic == AdvancedTopic.equations ||
            topic == AdvancedTopic.logarithms) {
          expect(tasks.length, greaterThan(1));
        }
      });
    });
  }

  test('avoidExpression shmang përsëritjen radhazi', () {
    final random = Random(7);
    var previous = _generator.generate(AdvancedTopic.limits, random);
    for (var i = 0; i < 50; i++) {
      final next = _generator.generate(
        AdvancedTopic.limits,
        random,
        avoidExpression: previous.expressionTex,
      );
      expect(next.expressionTex, isNot(previous.expressionTex));
      previous = next;
    }
  });
}
