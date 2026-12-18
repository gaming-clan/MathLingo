import 'tex_utils.dart';

/// Interval real me skaje të hapura/mbyllura, ndoshta të pafundme.
class RealInterval {
  const RealInterval(
    this.lo,
    this.hi, {
    this.loClosed = false,
    this.hiClosed = false,
  });

  final double lo;
  final double hi;
  final bool loClosed;
  final bool hiClosed;

  bool contains(double x) {
    final aboveLo = lo.isInfinite ? true : (loClosed ? x >= lo : x > lo);
    final belowHi = hi.isInfinite ? true : (hiClosed ? x <= hi : x < hi);
    return aboveLo && belowHi;
  }

  String toTex() {
    final left = lo.isInfinite ? r'\left(-\infty' : '${loClosed ? r'\left[' : r'\left('}${texNumber(lo)}';
    final right = hi.isInfinite ? r'+\infty\right)' : '${texNumber(hi)}${hiClosed ? r'\right]' : r'\right)'}';
    return '$left,\\ $right';
  }

  @override
  bool operator ==(Object other) =>
      other is RealInterval &&
      other.lo == lo &&
      other.hi == hi &&
      other.loClosed == loClosed &&
      other.hiClosed == hiClosed;

  @override
  int get hashCode => Object.hash(lo, hi, loClosed, hiClosed);
}

/// Bashkim intervalesh të shkëputura, i renditur nga e majta në të djathtë.
class SolutionSet {
  const SolutionSet(this.intervals);

  static const empty = SolutionSet([]);
  static const allReals = SolutionSet([
    RealInterval(double.negativeInfinity, double.infinity),
  ]);

  final List<RealInterval> intervals;

  bool contains(double x) => intervals.any((i) => i.contains(x));

  String toTex() {
    if (intervals.isEmpty) return r'\varnothing';
    if (intervals.length == 1 &&
        intervals.first.lo.isInfinite &&
        intervals.first.hi.isInfinite) {
      return r'\mathbb{R}';
    }
    return intervals.map((i) => i.toTex()).join(r' \cup ');
  }
}
