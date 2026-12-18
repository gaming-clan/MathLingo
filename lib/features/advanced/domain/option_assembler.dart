import 'dart:math';

/// Një opsion përgjigjeje: teksti LaTeX dhe të dhënat për verifikim.
class OptionCandidate<T> {
  const OptionCandidate(this.tex, this.payload);

  final String tex;
  final T payload;
}

class AssembledOptions<T> {
  const AssembledOptions(this.options, this.correctIndex);

  final List<OptionCandidate<T>> options;
  final int correctIndex;

  List<String> get texts => [for (final o in options) o.tex];
  List<T> get payloads => [for (final o in options) o.payload];
}

/// Hidhet kur gjeneratori nuk arrin të gjejë 3 shpërqendrues të vlefshëm;
/// dispeçeri e kap dhe provon një pyetje tjetër.
class NotEnoughDistractors implements Exception {
  const NotEnoughDistractors();
}

/// Zgjedh 3 shpërqendrues unikë (sipas tekstit dhe sipas [equivalent])
/// dhe i përzien me përgjigjen e saktë.
AssembledOptions<T> assembleOptions<T>({
  required OptionCandidate<T> correct,
  required List<OptionCandidate<T>> distractors,
  required Random random,
  bool Function(T a, T b)? equivalent,
  int optionCount = 4,
}) {
  final pool = List<OptionCandidate<T>>.of(distractors)..shuffle(random);
  final chosen = <OptionCandidate<T>>[correct];
  for (final candidate in pool) {
    if (chosen.length == optionCount) break;
    final duplicate = chosen.any(
      (c) =>
          c.tex == candidate.tex ||
          (equivalent?.call(c.payload, candidate.payload) ?? false),
    );
    if (!duplicate) chosen.add(candidate);
  }
  if (chosen.length < optionCount) throw const NotEnoughDistractors();
  chosen.shuffle(random);
  return AssembledOptions(chosen, chosen.indexOf(correct));
}

/// Dy funksione konsiderohen ekuivalentë nëse përputhen në disa pika.
bool functionsEquivalent(
  double Function(double) f,
  double Function(double) g,
  double lo,
  double hi, {
  bool upToConstant = false,
}) {
  const samples = 9;
  final base = lo + (hi - lo) * 0.05;
  final offset = upToConstant ? f(base) - g(base) : 0.0;
  for (var i = 0; i < samples; i++) {
    final x = lo + (hi - lo) * (i + 0.5) / samples;
    final a = f(x);
    final b = g(x) + offset;
    if ((a - b).abs() > 1e-6 * (1 + a.abs())) return false;
  }
  return true;
}

/// Krahason dy vektorë numrash.
bool valuesEqual(List<double> a, List<double> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i].isInfinite || b[i].isInfinite) {
      if (a[i] != b[i]) return false;
    } else if ((a[i] - b[i]).abs() > 1e-9) {
      return false;
    }
  }
  return true;
}
