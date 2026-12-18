import 'dart:math';

/// Ndihmës për formatimin e shprehjeve në LaTeX dhe për polinome me
/// koeficientë të plotë.

/// Formaton një numër: i plotë pa presje dhjetore, përndryshe me 3 shifra.
String texNumber(num value) {
  if (value.isInfinite) return value > 0 ? r'\infty' : r'-\infty';
  if (value == value.roundToDouble()) return value.round().toString();
  return value.toStringAsFixed(3);
}

int _gcd(int a, int b) {
  a = a.abs();
  b = b.abs();
  while (b != 0) {
    final t = a % b;
    a = b;
    b = t;
  }
  return a;
}

/// Thyesë e thjeshtuar në LaTeX, p.sh. `-\frac{3}{4}` ose `2`.
String texFraction(int numerator, int denominator) {
  assert(denominator != 0);
  final g = _gcd(numerator, denominator);
  var n = numerator ~/ g;
  var d = denominator ~/ g;
  if (d < 0) {
    n = -n;
    d = -d;
  }
  if (d == 1) return '$n';
  final sign = n < 0 ? '-' : '';
  return '$sign\\frac{${n.abs()}}{$d}';
}

/// Bashkon terma (koeficient, trup) me shenjat e duhura.
///
/// Trupi bosh do të thotë term konstant. Koeficienti 1/-1 nuk shkruhet
/// para një trupi jo-bosh. Termat me koeficient 0 anashkalohen.
String joinTerms(List<(int, String)> terms) {
  final buffer = StringBuffer();
  for (final (coef, body) in terms) {
    if (coef == 0) continue;
    final isFirst = buffer.isEmpty;
    final negative = coef < 0;
    final absCoef = coef.abs();
    final coefText = body.isEmpty ? '$absCoef' : (absCoef == 1 ? '' : '$absCoef');
    if (isFirst) {
      buffer.write(negative ? '-' : '');
    } else {
      buffer.write(negative ? ' - ' : ' + ');
    }
    buffer.write('$coefText$body');
  }
  return buffer.isEmpty ? '0' : buffer.toString();
}

/// `x^{n}` me rastet e veçanta n = 0 (bosh) dhe n = 1 (`x`).
String powerTex(int n, {String variable = 'x'}) {
  if (n == 0) return '';
  if (n == 1) return variable;
  return '$variable^{$n}';
}

/// `ax + b` p.sh. `2x - 3`, `x + 4`, `-x`.
String linearTex(int a, int b, {String variable = 'x'}) =>
    joinTerms([(a, variable), (b, '')]);

/// Polinom me koeficientë të plotë: `coefficients[k]` është koeficienti i x^k.
class IntPoly {
  IntPoly(List<int> coefficients) : coefficients = _trim(coefficients);

  final List<int> coefficients;

  static List<int> _trim(List<int> c) {
    final list = List<int>.of(c);
    while (list.length > 1 && list.last == 0) {
      list.removeLast();
    }
    return list.isEmpty ? [0] : list;
  }

  int get degree => coefficients.length - 1;

  bool get isZero => coefficients.length == 1 && coefficients.first == 0;

  int coefficient(int k) => k < coefficients.length ? coefficients[k] : 0;

  double evaluate(double x) {
    var result = 0.0;
    for (var k = coefficients.length - 1; k >= 0; k--) {
      result = result * x + coefficients[k];
    }
    return result;
  }

  int evaluateInt(int x) {
    var result = 0;
    for (var k = coefficients.length - 1; k >= 0; k--) {
      result = result * x + coefficients[k];
    }
    return result;
  }

  IntPoly derivative() {
    if (coefficients.length == 1) return IntPoly([0]);
    return IntPoly([
      for (var k = 1; k < coefficients.length; k++) coefficients[k] * k,
    ]);
  }

  IntPoly operator +(IntPoly other) {
    final n = max(coefficients.length, other.coefficients.length);
    return IntPoly([
      for (var k = 0; k < n; k++) coefficient(k) + other.coefficient(k),
    ]);
  }

  IntPoly scale(int factor) =>
      IntPoly([for (final c in coefficients) c * factor]);

  /// Mënyra e zbritshme, nga fuqia më e lartë drejt konstantes.
  String toTex({String variable = 'x'}) => joinTerms([
    for (var k = coefficients.length - 1; k >= 0; k--)
      (coefficients[k], powerTex(k, variable: variable)),
  ]);

  @override
  bool operator ==(Object other) =>
      other is IntPoly &&
      other.coefficients.length == coefficients.length &&
      Iterable<int>.generate(coefficients.length)
          .every((k) => other.coefficients[k] == coefficients[k]);

  @override
  int get hashCode => Object.hashAll(coefficients);
}

/// Numër i plotë i rastësishëm në [min, max] (përfshirë).
int randomInRange(Random random, int min, int max) =>
    min + random.nextInt(max - min + 1);

/// Numër i plotë jo-zero në [-maxAbs, maxAbs].
int randomNonZero(Random random, int maxAbs) {
  final v = random.nextInt(maxAbs) + 1;
  return random.nextBool() ? v : -v;
}
