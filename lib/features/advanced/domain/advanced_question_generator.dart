import 'dart:math';

import '../../../models/advanced_question.dart';
import 'derivative_generator.dart';
import 'equation_generator.dart';
import 'inequality_generator.dart';
import 'integral_generator.dart';
import 'limit_generator.dart';
import 'logarithm_generator.dart';
import 'option_assembler.dart';

/// Pika e vetme hyrëse për gjenerimin e pyetjeve të avancuara.
class AdvancedQuestionGenerator {
  const AdvancedQuestionGenerator();

  static const _maxAttempts = 50;

  /// Gjeneron një pyetje për [topic]. Nëse jepet [avoidExpression],
  /// shmang përsëritjen e së njëjtës shprehje dy herë radhazi.
  AdvancedQuestion generate(
    AdvancedTopic topic,
    Random random, {
    String? avoidExpression,
  }) {
    for (var attempt = 0; attempt < _maxAttempts; attempt++) {
      try {
        final question = _generateOnce(topic, random);
        if (question.expressionTex != avoidExpression ||
            attempt == _maxAttempts - 1) {
          return question;
        }
      } on NotEnoughDistractors {
        continue;
      }
    }
    throw StateError('Nuk u gjenerua dot pyetje për ${topic.moduleKey}.');
  }

  AdvancedQuestion _generateOnce(AdvancedTopic topic, Random random) {
    switch (topic) {
      case AdvancedTopic.inequalities:
        return const InequalityGenerator().generate(random);
      case AdvancedTopic.equations:
        return const EquationGenerator().generate(random);
      case AdvancedTopic.logarithms:
        return const LogarithmGenerator().generate(random);
      case AdvancedTopic.limits:
        return const LimitGenerator().generate(random);
      case AdvancedTopic.derivatives:
        return const DerivativeGenerator().generate(random);
      case AdvancedTopic.integrals:
        return const IntegralGenerator().generate(random);
    }
  }
}
