import 'dart:math';

import '../../../models/advanced_question.dart';
import 'option_assembler.dart';
import 'tex_utils.dart';

/// Funksion me paraqitje LaTeX dhe vlerësues numerik.
class TexFunction {
  const TexFunction(this.tex, this.f);

  final String tex;
  final RealFunction f;
}

/// Gjeneron pyetje për derivatet: rregulli i fuqisë, funksione elementare,
/// rregulli i prodhimit dhe rregulli i zinxhirit.
class DerivativeGenerator {
  const DerivativeGenerator();

  AdvancedQuestion generate(Random random) {
    switch (random.nextInt(4)) {
      case 0:
        return _powerRule(random);
      case 1:
        return _elementary(random);
      case 2:
        return _productRule(random);
      default:
        return _chainRule(random);
    }
  }

  AdvancedQuestion _build({
    required TexFunction source,
    required TexFunction correct,
    required List<TexFunction> distractors,
    required Random random,
    required double domainMin,
    required double domainMax,
  }) {
    final assembled = assembleOptions<RealFunction>(
      correct: OptionCandidate(correct.tex, correct.f),
      distractors: [for (final d in distractors) OptionCandidate(d.tex, d.f)],
      random: random,
      equivalent: (a, b) => functionsEquivalent(a, b, domainMin, domainMax),
    );
    return AdvancedQuestion(
      topic: AdvancedTopic.derivatives,
      task: AdvancedTask.findDerivative,
      expressionTex: '\\frac{d}{dx}\\left(${source.tex}\\right)',
      optionsTex: assembled.texts,
      correctIndex: assembled.correctIndex,
      check: DerivativeCheck(
        source: source.f,
        optionFunctions: assembled.payloads,
        domainMin: domainMin,
        domainMax: domainMax,
      ),
    );
  }

  // f(x) = polinom; f'(x) me rregullin e fuqisë.
  AdvancedQuestion _powerRule(Random random) {
    final degree = randomInRange(random, 2, 4);
    final coefficients = [
      for (var k = 0; k <= degree; k++) randomInRange(random, -6, 6),
    ];
    coefficients[degree] = randomNonZero(random, 5);
    if (coefficients[1] == 0) coefficients[1] = randomNonZero(random, 6);
    final f = IntPoly(coefficients);
    final df = f.derivative();

    // Gabim: shumëzon me fuqinë por nuk e ul atë.
    final noLower = IntPoly([
      for (var k = 0; k <= degree; k++) k == 0 ? 0 : coefficients[k] * k,
    ]);
    // Gabim: ul fuqinë pa shumëzuar me eksponentin.
    final noMultiply = IntPoly([
      for (var k = 1; k <= degree; k++) coefficients[k],
    ]);
    // Gabim: e mban konstanten.
    final keptConstant = df + IntPoly([coefficients[0] == 0 ? 1 : coefficients[0]]);
    // Gabim shenje në termin e parë.
    final signSlip = IntPoly([
      for (var k = 0; k <= df.degree; k++)
        k == df.degree ? -df.coefficient(k) : df.coefficient(k),
    ]);

    TexFunction fromPoly(IntPoly p) => TexFunction(p.toTex(), p.evaluate);

    return _build(
      source: fromPoly(f),
      correct: fromPoly(df),
      distractors: [
        fromPoly(noLower),
        fromPoly(noMultiply),
        fromPoly(keptConstant),
        fromPoly(signSlip),
      ],
      random: random,
      domainMin: -2,
      domainMax: 2,
    );
  }

  // Kombinime lineare të sin, cos, e^x, ln x.
  AdvancedQuestion _elementary(Random random) {
    final a = randomNonZero(random, 5);
    final b = randomNonZero(random, 5);
    if (random.nextBool()) {
      // f = a sin x + b cos x  →  f' = a cos x − b sin x
      return _build(
        source: TexFunction(
          joinTerms([(a, r'\sin x'), (b, r'\cos x')]),
          (x) => a * sin(x) + b * cos(x),
        ),
        correct: TexFunction(
          joinTerms([(a, r'\cos x'), (-b, r'\sin x')]),
          (x) => a * cos(x) - b * sin(x),
        ),
        distractors: [
          TexFunction(
            joinTerms([(a, r'\cos x'), (b, r'\sin x')]),
            (x) => a * cos(x) + b * sin(x),
          ),
          TexFunction(
            joinTerms([(-a, r'\cos x'), (b, r'\sin x')]),
            (x) => -a * cos(x) + b * sin(x),
          ),
          TexFunction(
            joinTerms([(-a, r'\cos x'), (-b, r'\sin x')]),
            (x) => -a * cos(x) - b * sin(x),
          ),
        ],
        random: random,
        domainMin: -3,
        domainMax: 3,
      );
    }
    // f = a e^x + b ln x  →  f' = a e^x + b/x   (x > 0)
    String overX(int c) => c < 0 ? '-\\frac{${-c}}{x}' : '\\frac{$c}{x}';
    String withSign(String first, String second) =>
        second.startsWith('-') ? '$first - ${second.substring(1)}' : '$first + $second';
    final aEx = joinTerms([(a, 'e^{x}')]);
    return _build(
      source: TexFunction(
        joinTerms([(a, 'e^{x}'), (b, r'\ln x')]),
        (x) => a * exp(x) + b * log(x),
      ),
      correct: TexFunction(withSign(aEx, overX(b)), (x) => a * exp(x) + b / x),
      distractors: [
        TexFunction(withSign(aEx, overX(-b)), (x) => a * exp(x) - b / x),
        TexFunction(
          withSign(joinTerms([(a, 'xe^{x-1}')]), overX(b)),
          (x) => a * x * exp(x - 1) + b / x,
        ),
        TexFunction(
          joinTerms([(a, 'e^{x}'), (b, r'\ln x')]),
          (x) => a * exp(x) + b * log(x),
        ),
        TexFunction(
          withSign(aEx, b < 0 ? '-\\frac{${-b}}{x^{2}}' : '\\frac{$b}{x^{2}}'),
          (x) => a * exp(x) + b / (x * x),
        ),
      ],
      random: random,
      domainMin: 0.5,
      domainMax: 3,
    );
  }

  // f = x^n · g(x), g ∈ {sin, cos, e^x}.
  AdvancedQuestion _productRule(Random random) {
    final n = randomInRange(random, 2, 4);
    final choice = random.nextInt(3);
    final gTex = [r'\sin x', r'\cos x', 'e^{x}'][choice];
    final RealFunction g = [sin, cos, exp][choice];
    // g' = cos, -sin, e^x
    final gPrimeTex = [r'\cos x', r'\sin x', 'e^{x}'][choice];
    final gPrimeSign = choice == 1 ? -1 : 1;
    final RealFunction gPrime = [cos, (double x) => -sin(x), exp][choice];

    final xn = powerTex(n);
    final xn1 = powerTex(n - 1);
    RealFunction pow1(int k) => (x) => pow(x, k).toDouble();
    final pn = pow1(n);
    final pn1 = pow1(n - 1);

    final correct = TexFunction(
      joinTerms([(n, '$xn1$gTex'), (gPrimeSign, '$xn$gPrimeTex')]),
      (x) => n * pn1(x) * g(x) + pn(x) * gPrime(x),
    );
    return _build(
      source: TexFunction('$xn$gTex', (x) => pn(x) * g(x)),
      correct: correct,
      distractors: [
        // Prodhimi i derivateve.
        TexFunction(
          joinTerms([(n * gPrimeSign, '$xn1$gPrimeTex')]),
          (x) => n * pn1(x) * gPrime(x),
        ),
        // Shenjë e gabuar mes termave.
        TexFunction(
          joinTerms([(n, '$xn1$gTex'), (-gPrimeSign, '$xn$gPrimeTex')]),
          (x) => n * pn1(x) * g(x) - pn(x) * gPrime(x),
        ),
        // Vetëm termi i dytë.
        TexFunction(
          joinTerms([(gPrimeSign, '$xn$gPrimeTex')]),
          (x) => pn(x) * gPrime(x),
        ),
        // Vetëm termi i parë.
        TexFunction(joinTerms([(n, '$xn1$gTex')]), (x) => n * pn1(x) * g(x)),
      ],
      random: random,
      domainMin: 0.3,
      domainMax: 2.5,
    );
  }

  AdvancedQuestion _chainRule(Random random) {
    switch (random.nextInt(4)) {
      case 0:
        // (ax + b)^n  →  n·a(ax + b)^(n−1)
        final n = randomInRange(random, 2, 5);
        final aChoices = [2, 3, 4, 5]..remove(n);
        final a = aChoices[random.nextInt(aChoices.length)];
        final b = randomNonZero(random, 5);
        final inner = linearTex(a, b);
        String powered(int k) => k == 1 ? '($inner)' : '($inner)^{$k}';
        double innerAt(double x) => a * x + b;
        RealFunction term(int coef, int k) =>
            (x) => coef * pow(innerAt(x), k).toDouble();
        return _build(
          source: TexFunction(powered(n), term(1, n)),
          correct: TexFunction('${n * a}${powered(n - 1)}', term(n * a, n - 1)),
          distractors: [
            TexFunction('$n${powered(n - 1)}', term(n, n - 1)),
            TexFunction('${n * a}${powered(n)}', term(n * a, n)),
            TexFunction('$a${powered(n - 1)}', term(a, n - 1)),
          ],
          random: random,
          domainMin: -1,
          domainMax: 1,
        );
      case 1:
        // sin(kx)  →  k cos(kx)
        final k = randomInRange(random, 2, 6);
        return _build(
          source: TexFunction('\\sin(${k}x)', (x) => sin(k * x)),
          correct: TexFunction('$k\\cos(${k}x)', (x) => k * cos(k * x)),
          distractors: [
            TexFunction('\\cos(${k}x)', (x) => cos(k * x)),
            TexFunction('-$k\\cos(${k}x)', (x) => -k * cos(k * x)),
            TexFunction('$k\\cos x', (x) => k * cos(x)),
            TexFunction('-\\cos(${k}x)', (x) => -cos(k * x)),
          ],
          random: random,
          domainMin: -2,
          domainMax: 2,
        );
      case 2:
        // e^(kx)  →  k e^(kx)
        final k = randomInRange(random, 2, 5);
        return _build(
          source: TexFunction('e^{${k}x}', (x) => exp(k * x)),
          correct: TexFunction('${k}e^{${k}x}', (x) => k * exp(k * x)),
          distractors: [
            TexFunction('e^{${k}x}', (x) => exp(k * x)),
            TexFunction('${k}xe^{${k}x-1}', (x) => k * x * exp(k * x - 1)),
            TexFunction('\\frac{1}{$k}e^{${k}x}', (x) => exp(k * x) / k),
          ],
          random: random,
          domainMin: -1,
          domainMax: 1,
        );
      default:
        // ln(ax + b), a, b > 0  →  a / (ax + b)
        final a = randomInRange(random, 2, 6);
        final b = randomInRange(random, 1, 6);
        final inner = linearTex(a, b);
        return _build(
          source: TexFunction('\\ln($inner)', (x) => log(a * x + b)),
          correct: TexFunction('\\frac{$a}{$inner}', (x) => a / (a * x + b)),
          distractors: [
            TexFunction('\\frac{1}{$inner}', (x) => 1 / (a * x + b)),
            TexFunction('\\frac{$a}{x}', (x) => a / x),
            TexFunction('\\frac{1}{${a}x}', (x) => 1 / (a * x)),
          ],
          random: random,
          domainMin: 0.5,
          domainMax: 4,
        );
    }
  }
}
