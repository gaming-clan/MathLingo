import 'dart:math';

import '../../../models/advanced_question.dart';
import 'option_assembler.dart';
import 'tex_utils.dart';

/// Gjeneron limite: forma 0/0 të thjeshtueshme, limite në pafundësi dhe
/// limiti i njohur sin(kx)/x.
class LimitGenerator {
  const LimitGenerator();

  AdvancedQuestion generate(Random random) {
    switch (random.nextInt(3)) {
      case 0:
        return _removable(random);
      case 1:
        return _atInfinity(random);
      default:
        return _trig(random);
    }
  }

  static OptionCandidate<List<double>> _int(int v) =>
      OptionCandidate('$v', [v.toDouble()]);

  static OptionCandidate<List<double>> _frac(int n, int d) =>
      OptionCandidate(texFraction(n, d), [n / d]);

  static const _infinity = OptionCandidate<List<double>>(r'\infty', [
    double.infinity,
  ]);

  AdvancedQuestion _build({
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
      topic: AdvancedTopic.limits,
      task: AdvancedTask.evaluateLimit,
      expressionTex: expressionTex,
      optionsTex: assembled.texts,
      correctIndex: assembled.correctIndex,
      check: ValueCheck(
        optionValues: assembled.payloads,
        isSolution: isSolution,
      ),
    );
  }

  /// Kontroll numerik i limitit kur x → a nga të dyja anët.
  static bool _approachesAt(RealFunction f, double a, double v) {
    if (v.isInfinite) return false;
    for (final h in [1e-4, 1e-5]) {
      if ((f(a + h) - v).abs() > 1e-3 || (f(a - h) - v).abs() > 1e-3) {
        return false;
      }
    }
    return true;
  }

  /// Kontroll numerik i limitit kur x → +∞.
  static bool _approachesInfinity(RealFunction f, double v) {
    final y1 = f(1e6);
    final y2 = f(1e7);
    if (v.isInfinite) return y1 > 1e4 && y2 > y1;
    return (y1 - v).abs() < 1e-3 && (y2 - v).abs() < 1e-4;
  }

  // lim_{x→a} (x − a)(x − r) / (x − a) = a − r
  AdvancedQuestion _removable(Random random) {
    final a = randomNonZero(random, 5);
    var r = randomInRange(random, -6, 6);
    if (r == a) r = a + 1;
    final numerator = IntPoly([a * r, -(a + r), 1]);
    final answer = a - r;
    double f(double x) => numerator.evaluate(x) / (x - a);
    return _build(
      expressionTex:
          '\\lim_{x \\to $a} \\frac{${numerator.toTex()}}{${linearTex(1, -a)}}',
      correct: _int(answer),
      distractors: [
        _int(0), // zëvendëson drejtpërdrejt 0/0
        _int(a + r),
        _int(-answer),
        _int(answer + 1),
        _infinity,
      ],
      isSolution: (v) => _approachesAt(f, a.toDouble(), v[0]),
      random: random,
    );
  }

  // lim_{x→∞} P(x)/Q(x)
  AdvancedQuestion _atInfinity(Random random) {
    final p = randomInRange(random, 1, 9);
    final q = randomInRange(random, 1, 9);
    final kind = random.nextInt(3); // 0: shkallë e njëjtë, 1: num < em, 2: num > em
    final degNum = kind == 2 ? 3 : 2;
    final degDen = kind == 1 ? 3 : 2;
    final top = IntPoly([
      randomInRange(random, -9, 9),
      randomInRange(random, -9, 9),
      if (degNum == 3) randomInRange(random, -9, 9),
      p,
    ]);
    final bottom = IntPoly([
      randomInRange(random, 1, 9),
      randomInRange(random, -9, 9),
      if (degDen == 3) randomInRange(random, -9, 9),
      q,
    ]);
    double f(double x) => top.evaluate(x) / bottom.evaluate(x);

    final OptionCandidate<List<double>> correct = switch (kind) {
      0 => _frac(p, q),
      1 => _int(0),
      _ => _infinity,
    };
    return _build(
      expressionTex:
          '\\lim_{x \\to \\infty} \\frac{${top.toTex()}}{${bottom.toTex()}}',
      correct: correct,
      distractors: [
        _frac(p, q),
        _int(0),
        _infinity,
        _frac(q, p),
        _int(p),
        _int(1),
      ],
      isSolution: (v) => _approachesInfinity(f, v[0]),
      random: random,
    );
  }

  // lim_{x→0} sin(kx) / (mx) = k/m
  AdvancedQuestion _trig(Random random) {
    final k = randomInRange(random, 2, 7);
    final m = random.nextInt(3) == 0 ? randomInRange(random, 2, 5) : 1;
    final denTex = m == 1 ? 'x' : '${m}x';
    double f(double x) => sin(k * x) / (m * x);
    return _build(
      expressionTex: '\\lim_{x \\to 0} \\frac{\\sin(${k}x)}{$denTex}',
      correct: _frac(k, m),
      distractors: [
        _int(1),
        _int(0),
        _frac(m, k),
        _infinity,
        _int(k * m),
      ],
      isSolution: (v) => _approachesAt(f, 0, v[0]),
      random: random,
    );
  }
}
