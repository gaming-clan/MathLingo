import 'dart:math';

import '../../../models/advanced_question.dart';
import 'option_assembler.dart';
import 'tex_utils.dart';

/// Gjeneron pyetje për logaritmet: vlerësim, veti dhe ekuacione.
class LogarithmGenerator {
  const LogarithmGenerator();

  AdvancedQuestion generate(Random random) {
    switch (random.nextInt(4)) {
      case 0:
        return _evaluate(random);
      case 1:
        return _properties(random);
      case 2:
        return _solve(random);
      default:
        return _natural(random);
    }
  }

  static bool _close(num a, num b) => (a - b).abs() < 1e-9 * (1 + b.abs());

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
      topic: AdvancedTopic.logarithms,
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

  static OptionCandidate<List<double>> _int(int v) =>
      OptionCandidate('$v', [v.toDouble()]);

  static OptionCandidate<List<double>> _frac(int n, int d) =>
      OptionCandidate(texFraction(n, d), [n / d]);

  // log_b(b^n) ose log_b(1/b^n)
  AdvancedQuestion _evaluate(Random random) {
    final base = [2, 3, 4, 5, 10][random.nextInt(5)];
    final maxPower = switch (base) { 2 => 6, 3 => 4, 10 => 4, _ => 3 };
    final reciprocal = random.nextInt(3) == 0;
    final n = randomInRange(random, reciprocal ? 1 : 2, maxPower);
    final value = pow(base, n).toInt();
    final argTex = reciprocal ? '\\frac{1}{$value}' : '$value';
    final argument = reciprocal ? 1 / value : value.toDouble();
    final answer = reciprocal ? -n : n;
    return _build(
      task: AdvancedTask.evaluateLog,
      expressionTex: '\\log_{$base} $argTex',
      correct: _int(answer),
      distractors: [
        _int(-answer),
        _int(answer + 1),
        _int(answer - 1),
        _frac(1, n), // ngatërron me rrënjën
        _int(value ~/ base), // pjesëton argumentin me bazën
      ],
      isSolution: (v) => _close(pow(base, v[0]), argument),
      random: random,
    );
  }

  // log_b m + log_b k  ose  log_b m − log_b k
  AdvancedQuestion _properties(Random random) {
    if (random.nextBool()) {
      // b = p·q, log_b p^n + log_b q^n = n
      final pairs = [
        [6, 2, 3],
        [10, 2, 5],
        [15, 3, 5],
        [12, 3, 4],
      ];
      final pick = pairs[random.nextInt(pairs.length)];
      final base = pick[0];
      final n = randomInRange(random, 1, base == 6 || base == 10 ? 3 : 2);
      final m = pow(pick[1], n).toInt();
      final k = pow(pick[2], n).toInt();
      return _build(
        task: AdvancedTask.evaluateLog,
        expressionTex: '\\log_{$base} $m + \\log_{$base} $k',
        correct: _int(n),
        distractors: [
          _int(n + 1),
          _int(2 * n),
          _int(n - 1),
          _int(m + k),
          _frac(1, n + 1),
        ],
        isSolution: (v) => _close(pow(base, v[0]), m * k),
        random: random,
      );
    }
    // log_b(b^n·k) − log_b k = n
    final base = [2, 3][random.nextInt(2)];
    final n = randomInRange(random, 1, base == 2 ? 5 : 3);
    final k = base == 2 ? [3, 5, 6, 7][random.nextInt(4)] : [2, 4, 5][random.nextInt(3)];
    final m = pow(base, n).toInt() * k;
    return _build(
      task: AdvancedTask.evaluateLog,
      expressionTex: '\\log_{$base} $m - \\log_{$base} $k',
      correct: _int(n),
      distractors: [
        _int(n + 1),
        _int(n - 1),
        _int(m - k), // zbret argumentet
        _int(m ~/ k), // harron logaritmin
        _int(-n),
      ],
      isSolution: (v) => _close(pow(base, v[0]), m / k),
      random: random,
    );
  }

  // log_b x = n  →  x = b^n
  AdvancedQuestion _solve(Random random) {
    final base = [2, 3, 4, 5][random.nextInt(4)];
    final n = randomInRange(random, 2, base == 2 ? 6 : 3);
    final answer = pow(base, n).toInt();
    OptionCandidate<List<double>> x(int v) =>
        OptionCandidate('x = $v', [v.toDouble()]);
    return _build(
      task: AdvancedTask.solveLogEquation,
      expressionTex: '\\log_{$base} x = $n',
      correct: x(answer),
      distractors: [
        x(base * n), // shumëzon
        x(pow(n, base).toInt()), // ndërron bazën me eksponentin
        x(pow(base, n + 1).toInt()),
        x(pow(base, n - 1).toInt()),
        x(answer + base),
      ],
      isSolution: (v) => v[0] > 0 && _close(log(v[0]) / log(base), n),
      random: random,
    );
  }

  // ln(e^n) = n  ose  e^(ln a) = a
  AdvancedQuestion _natural(Random random) {
    if (random.nextBool()) {
      final n = randomNonZero(random, 6);
      return _build(
        task: AdvancedTask.evaluateLog,
        expressionTex: '\\ln\\left(e^{$n}\\right)',
        correct: _int(n),
        distractors: [
          _int(-n),
          OptionCandidate('e^{$n}', [exp(n.toDouble())]),
          _int(n + 1),
          _int(0),
          _frac(1, n),
        ],
        isSolution: (v) => _close(exp(v[0]), exp(n.toDouble())),
        random: random,
      );
    }
    final a = randomInRange(random, 2, 12);
    return _build(
      task: AdvancedTask.evaluateLog,
      expressionTex: 'e^{\\ln $a}',
      correct: _int(a),
      distractors: [
        OptionCandidate('\\ln $a', [log(a)]),
        OptionCandidate('e^{$a}', [exp(a.toDouble())]),
        _int(1),
        _int(a + 1),
      ],
      isSolution: (v) => v[0] > 0 && _close(log(v[0]), log(a)),
      random: random,
    );
  }
}
