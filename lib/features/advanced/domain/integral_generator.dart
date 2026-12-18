import 'dart:math';

import '../../../models/advanced_question.dart';
import 'derivative_generator.dart' show TexFunction;
import 'option_assembler.dart';
import 'tex_utils.dart';

/// Integrimi numerik me rregullin e Simpson-it (përdoret për verifikim).
double simpsonIntegral(RealFunction f, double a, double b, {int steps = 2000}) {
  final n = steps.isEven ? steps : steps + 1;
  final h = (b - a) / n;
  var sum = f(a) + f(b);
  for (var i = 1; i < n; i++) {
    sum += f(a + i * h) * (i.isOdd ? 4 : 2);
  }
  return sum * h / 3;
}

/// Gjeneron pyetje për primitivat (integrale të pacaktuara) dhe
/// integrale të caktuara të polinomeve.
class IntegralGenerator {
  const IntegralGenerator();

  AdvancedQuestion generate(Random random) {
    switch (random.nextInt(3)) {
      case 0:
        return _indefinitePolynomial(random);
      case 1:
        return _indefiniteElementary(random);
      default:
        return _definitePolynomial(random);
    }
  }

  AdvancedQuestion _buildIndefinite({
    required TexFunction integrand,
    required TexFunction correct,
    required List<TexFunction> distractors,
    required Random random,
    required double domainMin,
    required double domainMax,
  }) {
    OptionCandidate<RealFunction> withC(TexFunction t) =>
        OptionCandidate('${t.tex} + C', t.f);
    final assembled = assembleOptions<RealFunction>(
      correct: withC(correct),
      distractors: [for (final d in distractors) withC(d)],
      random: random,
      equivalent: (a, b) =>
          functionsEquivalent(a, b, domainMin, domainMax, upToConstant: true),
    );
    return AdvancedQuestion(
      topic: AdvancedTopic.integrals,
      task: AdvancedTask.findAntiderivative,
      expressionTex: '\\int \\left(${integrand.tex}\\right)\\,dx',
      optionsTex: assembled.texts,
      correctIndex: assembled.correctIndex,
      check: AntiderivativeCheck(
        integrand: integrand.f,
        optionFunctions: assembled.payloads,
        domainMin: domainMin,
        domainMax: domainMax,
      ),
    );
  }

  /// F me koeficientë të plotë dhe pa konstante; f = F'.
  IntPoly _randomAntiderivative(Random random, {int maxDegree = 4}) {
    final degree = randomInRange(random, 2, maxDegree);
    final coefficients = [
      0,
      for (var k = 1; k <= degree; k++) randomInRange(random, -4, 4),
    ];
    coefficients[degree] = randomNonZero(random, 4);
    return IntPoly(coefficients);
  }

  AdvancedQuestion _indefinitePolynomial(Random random) {
    final bigF = _randomAntiderivative(random);
    final f = bigF.derivative();
    TexFunction fromPoly(IntPoly p) => TexFunction(p.toTex(), p.evaluate);

    // Gabim: shumëzon me (k+1) në vend që të pjesëtojë.
    final multiplied = IntPoly([
      0,
      for (var k = 0; k <= f.degree; k++) f.coefficient(k) * (k + 1),
    ]);
    // Gabim: rrit fuqinë por harron pjesëtimin.
    final forgotDivide = IntPoly([
      0,
      for (var k = 0; k <= f.degree; k++) f.coefficient(k),
    ]);
    // Gabim shenje në termin kryesor.
    final signSlip = IntPoly([
      for (var k = 0; k <= bigF.degree; k++)
        k == bigF.degree ? -bigF.coefficient(k) : bigF.coefficient(k),
    ]);

    return _buildIndefinite(
      integrand: fromPoly(f),
      correct: fromPoly(bigF),
      distractors: [
        fromPoly(f.derivative()), // derivon në vend që të integrojë
        fromPoly(multiplied),
        fromPoly(forgotDivide),
        fromPoly(signSlip),
      ],
      random: random,
      domainMin: -2,
      domainMax: 2,
    );
  }

  AdvancedQuestion _indefiniteElementary(Random random) {
    switch (random.nextInt(3)) {
      case 0:
        // ∫(a cos x + b sin x) dx = a sin x − b cos x + C
        final a = randomNonZero(random, 5);
        final b = randomNonZero(random, 5);
        TexFunction combo(int s, int c) => TexFunction(
          joinTerms([(s, r'\sin x'), (c, r'\cos x')]),
          (x) => s * sin(x) + c * cos(x),
        );
        return _buildIndefinite(
          integrand: TexFunction(
            joinTerms([(a, r'\cos x'), (b, r'\sin x')]),
            (x) => a * cos(x) + b * sin(x),
          ),
          correct: combo(a, -b),
          distractors: [combo(a, b), combo(-a, b), combo(-a, -b)],
          random: random,
          domainMin: -3,
          domainMax: 3,
        );
      case 1:
        // ∫ e^(kx) dx = (1/k) e^(kx) + C
        final k = randomInRange(random, 2, 5);
        return _buildIndefinite(
          integrand: TexFunction('e^{${k}x}', (x) => exp(k * x)),
          correct: TexFunction('\\frac{1}{$k}e^{${k}x}', (x) => exp(k * x) / k),
          distractors: [
            TexFunction('${k}e^{${k}x}', (x) => k * exp(k * x)),
            TexFunction('e^{${k}x}', (x) => exp(k * x)),
            TexFunction(
              '\\frac{1}{${k + 1}}e^{${k}x+1}',
              (x) => exp(k * x + 1) / (k + 1),
            ),
          ],
          random: random,
          domainMin: -1,
          domainMax: 1,
        );
      default:
        // ∫ a/x dx = a ln|x| + C   (x > 0 për verifikim)
        final a = randomInRange(random, 2, 7);
        return _buildIndefinite(
          integrand: TexFunction('\\frac{$a}{x}', (x) => a / x),
          correct: TexFunction('$a\\ln\\left|x\\right|', (x) => a * log(x.abs())),
          distractors: [
            TexFunction('-\\frac{$a}{x^{2}}', (x) => -a / (x * x)),
            TexFunction('\\frac{${a}x^{2}}{2}', (x) => a * x * x / 2),
            TexFunction('\\frac{1}{$a}\\ln\\left|x\\right|', (x) => log(x.abs()) / a),
          ],
          random: random,
          domainMin: 0.5,
          domainMax: 4,
        );
    }
  }

  AdvancedQuestion _definitePolynomial(Random random) {
    final bigF = _randomAntiderivative(random, maxDegree: 3);
    final f = bigF.derivative();
    final lo = randomInRange(random, -2, 1);
    final hi = randomInRange(random, lo + 1, 3);
    final value = bigF.evaluateInt(hi) - bigF.evaluateInt(lo);

    OptionCandidate<List<double>> number(int v) =>
        OptionCandidate('$v', [v.toDouble()]);
    final assembled = assembleOptions<List<double>>(
      correct: number(value),
      distractors: [
        number(-value), // kufijtë e ndërruar
        number(bigF.evaluateInt(hi)), // harron F(a)
        number(f.evaluateInt(hi) - f.evaluateInt(lo)), // përdor f në vend të F
        number(bigF.evaluateInt(hi) + bigF.evaluateInt(lo)), // mbledh në vend që të zbresë
        number(value + randomNonZero(random, 3)),
        number(value + randomNonZero(random, 6)),
      ],
      random: random,
      equivalent: valuesEqual,
    );
    final integrand = f.evaluate;
    return AdvancedQuestion(
      topic: AdvancedTopic.integrals,
      task: AdvancedTask.evaluateDefiniteIntegral,
      expressionTex: '\\int_{$lo}^{$hi} \\left(${f.toTex()}\\right)\\,dx',
      optionsTex: assembled.texts,
      correctIndex: assembled.correctIndex,
      check: ValueCheck(
        optionValues: assembled.payloads,
        isSolution: (c) =>
            (simpsonIntegral(integrand, lo.toDouble(), hi.toDouble()) - c[0])
                .abs() <
            1e-6,
      ),
    );
  }
}
