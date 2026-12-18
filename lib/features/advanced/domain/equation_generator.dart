import 'dart:math';

import '../../../models/advanced_question.dart';
import 'option_assembler.dart';
import 'tex_utils.dart';

/// Gjeneron sisteme 2×2, ekuacione të fuqisë së dytë dhe ekuacione
/// eksponenciale me zgjidhje të plota.
class EquationGenerator {
  const EquationGenerator();

  AdvancedQuestion generate(Random random) {
    switch (random.nextInt(3)) {
      case 0:
        return _system(random);
      case 1:
        return _quadratic(random);
      default:
        return _exponential(random);
    }
  }

  AdvancedQuestion _build({
    required AdvancedTask task,
    required String expressionTex,
    required OptionCandidate<List<double>> correct,
    required List<OptionCandidate<List<double>>> distractors,
    required bool Function(List<double>) isSolution,
    required Random random,
  }) {
    final assembled = assembleOptions<List<double>>(
      correct: correct,
      distractors: distractors,
      random: random,
      equivalent: valuesEqual,
    );
    return AdvancedQuestion(
      topic: AdvancedTopic.equations,
      task: task,
      expressionTex: expressionTex,
      optionsTex: assembled.texts,
      correctIndex: assembled.correctIndex,
      check: ValueCheck(
        optionValues: assembled.payloads,
        isSolution: isSolution,
      ),
    );
  }

  AdvancedQuestion _system(Random random) {
    final x0 = randomInRange(random, -6, 6);
    final y0 = randomInRange(random, -6, 6);
    late int a1, b1, a2, b2;
    do {
      a1 = randomNonZero(random, 5);
      b1 = randomNonZero(random, 5);
      a2 = randomNonZero(random, 5);
      b2 = randomNonZero(random, 5);
    } while (a1 * b2 - a2 * b1 == 0);
    final c1 = a1 * x0 + b1 * y0;
    final c2 = a2 * x0 + b2 * y0;
    String row(int a, int b, int c) => '${joinTerms([(a, 'x'), (b, 'y')])} = $c';

    OptionCandidate<List<double>> pair(int x, int y) =>
        OptionCandidate('x = $x,\\ y = $y', [x.toDouble(), y.toDouble()]);

    return _build(
      task: AdvancedTask.solveSystem,
      expressionTex:
          '\\begin{cases} ${row(a1, b1, c1)} \\\\ ${row(a2, b2, c2)} \\end{cases}',
      correct: pair(x0, y0),
      distractors: [
        pair(y0, x0),
        pair(x0, -y0),
        pair(-x0, y0),
        pair(x0 + 1, y0),
        pair(x0, y0 - 1),
        pair(-x0, -y0),
      ],
      isSolution: (v) =>
          (a1 * v[0] + b1 * v[1] - c1).abs() < 1e-9 &&
          (a2 * v[0] + b2 * v[1] - c2).abs() < 1e-9,
      random: random,
    );
  }

  AdvancedQuestion _quadratic(Random random) {
    final r1 = randomInRange(random, -9, 8);
    final r2 = randomInRange(random, r1 + 1, 9);
    final m = random.nextInt(4) == 0 ? 2 : 1;
    final poly = IntPoly([r1 * r2, -(r1 + r2), 1]).scale(m);

    OptionCandidate<List<double>> roots(int p, int q) {
      final lo = min(p, q);
      final hi = max(p, q);
      return OptionCandidate(
        'x_1 = $lo,\\ x_2 = $hi',
        [lo.toDouble(), hi.toDouble()],
      );
    }

    // Numri i rrënjëve reale llogaritet nga dallori, pavarësisht nga r1, r2.
    final a = poly.coefficient(2).toDouble();
    final b = poly.coefficient(1).toDouble();
    final c = poly.coefficient(0).toDouble();
    final discriminant = b * b - 4 * a * c;
    final realRootCount = discriminant > 0 ? 2 : (discriminant == 0 ? 1 : 0);

    return _build(
      task: AdvancedTask.solveEquation,
      expressionTex: '${poly.toTex()} = 0',
      correct: roots(r1, r2),
      distractors: [
        roots(-r1, -r2), // gabim shenje (Vieta)
        roots(r1, -r2),
        roots(-r1, r2),
        roots(r1 + 1, r2 + 1),
        roots(r1 - 1, r2 + 1),
      ],
      isSolution: (v) =>
          v.length == realRootCount &&
          v.toSet().length == v.length &&
          v.every((x) => poly.evaluate(x).abs() < 1e-9),
      random: random,
    );
  }

  // b^(x + k) = b^n  →  x = n − k
  AdvancedQuestion _exponential(Random random) {
    final base = [2, 3, 5][random.nextInt(3)];
    final maxPower = base == 2 ? 7 : (base == 3 ? 5 : 4);
    final n = randomInRange(random, 2, maxPower);
    final k = randomNonZero(random, 3);
    final rhs = pow(base, n).toInt();
    final answer = n - k;
    OptionCandidate<List<double>> number(int v) =>
        OptionCandidate('x = $v', [v.toDouble()]);
    return _build(
      task: AdvancedTask.solveEquation,
      expressionTex: '$base^{${linearTex(1, k)}} = $rhs',
      correct: number(answer),
      distractors: [
        number(n), // harron k
        number(n + k), // shenjë e gabuar
        number(answer + 1),
        number(answer - 1),
        number(rhs - k),
      ],
      isSolution: (v) =>
          (pow(base, v[0] + k) - rhs).abs() < 1e-9 * rhs,
      random: random,
    );
  }
}
