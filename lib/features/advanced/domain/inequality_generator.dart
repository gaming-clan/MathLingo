import 'dart:math';

import '../../../models/advanced_question.dart';
import 'option_assembler.dart';
import 'solution_set.dart';
import 'tex_utils.dart';

/// Relacionet e inekuacioneve.
enum Relation {
  less(r'<'),
  lessEq(r'\leq'),
  greater(r'>'),
  greaterEq(r'\geq');

  const Relation(this.tex);
  final String tex;

  bool holds(double left, double right) {
    switch (this) {
      case Relation.less:
        return left < right;
      case Relation.lessEq:
        return left <= right;
      case Relation.greater:
        return left > right;
      case Relation.greaterEq:
        return left >= right;
    }
  }

  bool get isStrict => this == Relation.less || this == Relation.greater;
  bool get isLess => this == Relation.less || this == Relation.lessEq;

  /// Relacioni pas shumëzimit me numër negativ.
  Relation get flipped {
    switch (this) {
      case Relation.less:
        return Relation.greater;
      case Relation.lessEq:
        return Relation.greaterEq;
      case Relation.greater:
        return Relation.less;
      case Relation.greaterEq:
        return Relation.lessEq;
    }
  }
}

/// Gjeneron inekuacione lineare, kuadratike dhe me vlerë absolute.
/// Përgjigjet jepen si intervale.
class InequalityGenerator {
  const InequalityGenerator();

  AdvancedQuestion generate(Random random) {
    switch (random.nextInt(4)) {
      case 0:
        return _linear(random);
      case 1:
      case 2:
        return _quadratic(random);
      default:
        return _absolute(random);
    }
  }

  AdvancedQuestion _build({
    required String expressionTex,
    required SolutionSet correct,
    required List<SolutionSet> distractors,
    required bool Function(double x) predicate,
    required List<double> criticalPoints,
    required Random random,
  }) {
    OptionCandidate<SolutionSet> option(SolutionSet s) =>
        OptionCandidate(s.toTex(), s);
    final assembled = assembleOptions<SolutionSet>(
      correct: option(correct),
      distractors: [for (final d in distractors) option(d)],
      random: random,
    );
    return AdvancedQuestion(
      topic: AdvancedTopic.inequalities,
      task: AdvancedTask.solveInequality,
      expressionTex: expressionTex,
      optionsTex: assembled.texts,
      correctIndex: assembled.correctIndex,
      check: SolutionSetCheck(
        predicate: predicate,
        optionSets: assembled.payloads,
        criticalPoints: criticalPoints,
      ),
    );
  }

  /// Bashkësia {x : x rel k} si interval.
  static SolutionSet ray(Relation rel, double k) {
    if (rel.isLess) {
      return SolutionSet([
        RealInterval(double.negativeInfinity, k, hiClosed: !rel.isStrict),
      ]);
    }
    return SolutionSet([
      RealInterval(k, double.infinity, loClosed: !rel.isStrict),
    ]);
  }

  /// Zgjidhjet e (x − r1)(x − r2) rel 0 për r1 < r2 (koeficient pozitiv).
  static SolutionSet quadraticSet(Relation rel, double r1, double r2) {
    final closed = !rel.isStrict;
    if (rel.isLess) {
      return SolutionSet([
        RealInterval(r1, r2, loClosed: closed, hiClosed: closed),
      ]);
    }
    return SolutionSet([
      RealInterval(double.negativeInfinity, r1, hiClosed: closed),
      RealInterval(r2, double.infinity, loClosed: closed),
    ]);
  }

  // ax + b rel c
  AdvancedQuestion _linear(Random random) {
    final a = randomNonZero(random, 6);
    final k = randomInRange(random, -8, 8);
    final b = randomInRange(random, -9, 9);
    final c = a * k + b;
    final rel = Relation.values[random.nextInt(4)];
    // Kur a < 0 drejtimi ndryshon.
    final solvedRel = a < 0 ? rel.flipped : rel;
    final kd = k.toDouble();
    return _build(
      expressionTex: '${linearTex(a, b)} ${rel.tex} $c',
      correct: ray(solvedRel, kd),
      distractors: [
        for (final r in Relation.values)
          if (r != solvedRel) ray(r, kd),
      ],
      predicate: (x) => rel.holds(a * x + b, c.toDouble()),
      criticalPoints: [kd],
      random: random,
    );
  }

  // m(x − r1)(x − r2) rel 0, e shpalosur.
  AdvancedQuestion _quadratic(Random random) {
    if (random.nextInt(5) == 0) return _quadraticNoRoots(random);
    final r1 = randomInRange(random, -6, 5);
    final r2 = randomInRange(random, r1 + 1, 6);
    final m = [1, 1, 2, -1][random.nextInt(4)];
    final poly = IntPoly([r1 * r2, -(r1 + r2), 1]).scale(m);
    final rel = Relation.values[random.nextInt(4)];
    // Pjesëtimi me m < 0 e ndryshon drejtimin.
    final solvedRel = m < 0 ? rel.flipped : rel;
    final d1 = r1.toDouble();
    final d2 = r2.toDouble();
    return _build(
      expressionTex: '${poly.toTex()} ${rel.tex} 0',
      correct: quadraticSet(solvedRel, d1, d2),
      distractors: [
        for (final r in Relation.values)
          if (r != solvedRel) quadraticSet(r, d1, d2),
      ],
      predicate: (x) => rel.holds(poly.evaluate(x), 0),
      criticalPoints: [d1, d2],
      random: random,
    );
  }

  // x² + s² rel 0: ose ℝ ose ∅.
  AdvancedQuestion _quadraticNoRoots(Random random) {
    final s = randomInRange(random, 1, 5);
    final poly = IntPoly([s * s, 0, 1]);
    final rel = Relation.values[random.nextInt(4)];
    final correct = rel.isLess ? SolutionSet.empty : SolutionSet.allReals;
    final sd = s.toDouble();
    return _build(
      expressionTex: '${poly.toTex()} ${rel.tex} 0',
      correct: correct,
      distractors: [
        rel.isLess ? SolutionSet.allReals : SolutionSet.empty,
        // Ngatërrim me x² − s².
        quadraticSet(rel, -sd, sd),
        quadraticSet(rel.flipped, -sd, sd),
      ],
      predicate: (x) => rel.holds(poly.evaluate(x), 0),
      criticalPoints: [-sd, sd, 0],
      random: random,
    );
  }

  // |x − h| rel r, r > 0
  AdvancedQuestion _absolute(Random random) {
    final h = randomInRange(random, -5, 5);
    final r = randomInRange(random, 1, 6);
    final rel = Relation.values[random.nextInt(4)];
    final lo = (h - r).toDouble();
    final hi = (h + r).toDouble();
    final inner = linearTex(1, -h);
    return _build(
      expressionTex: '\\left|$inner\\right| ${rel.tex} $r',
      correct: quadraticSet(rel, lo, hi),
      distractors: [
        for (final other in Relation.values)
          if (other != rel) quadraticSet(other, lo, hi),
        // Harron degën negative.
        ray(rel, hi),
      ],
      predicate: (x) => rel.holds((x - h).abs(), r.toDouble()),
      criticalPoints: [lo, hi, h.toDouble()],
      random: random,
    );
  }
}
