import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_math_fork/flutter_math.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../colors.dart';
import '../../../core/providers/advanced_challenge_provider.dart';
import '../../../l10n/app_localizations.dart';
import '../../../models/advanced_question.dart';
import '../../../responsive.dart';
import '../../../shared/utils/default_random.dart';
import '../../../shared/widgets/cosmic_progress.dart';
import '../../../shared/widgets/cosmic_top_bar.dart';
import '../../../shared/widgets/glass_panel.dart';
import '../../../shared/widgets/section_header.dart';
import '../../challenges/presentation/results_screen.dart';

/// Etiketat e përkthyera për modulet e avancuara.
extension AdvancedTopicL10n on AdvancedTopic {
  String title(AppLocalizations l10n) {
    switch (this) {
      case AdvancedTopic.inequalities:
        return l10n.advancedTopicInequalities;
      case AdvancedTopic.equations:
        return l10n.advancedTopicEquations;
      case AdvancedTopic.logarithms:
        return l10n.advancedTopicLogarithms;
      case AdvancedTopic.limits:
        return l10n.advancedTopicLimits;
      case AdvancedTopic.derivatives:
        return l10n.advancedTopicDerivatives;
      case AdvancedTopic.integrals:
        return l10n.advancedTopicIntegrals;
    }
  }
}

extension AdvancedTaskL10n on AdvancedTask {
  String instruction(AppLocalizations l10n) {
    switch (this) {
      case AdvancedTask.solveInequality:
        return l10n.advancedTaskSolveInequality;
      case AdvancedTask.solveSystem:
        return l10n.advancedTaskSolveSystem;
      case AdvancedTask.solveEquation:
        return l10n.advancedTaskSolveEquation;
      case AdvancedTask.evaluateLog:
        return l10n.advancedTaskEvaluateLog;
      case AdvancedTask.solveLogEquation:
        return l10n.advancedTaskSolveLogEquation;
      case AdvancedTask.evaluateLimit:
        return l10n.advancedTaskEvaluateLimit;
      case AdvancedTask.findDerivative:
        return l10n.advancedTaskFindDerivative;
      case AdvancedTask.findAntiderivative:
        return l10n.advancedTaskFindAntiderivative;
      case AdvancedTask.evaluateDefiniteIntegral:
        return l10n.advancedTaskEvaluateDefiniteIntegral;
    }
  }
}

class AdvancedChallengeScreen extends ConsumerStatefulWidget {
  const AdvancedChallengeScreen({
    super.key,
    required this.topic,
    this.sessionLength = 5,
    Random? random,
  }) : random = random ?? const DefaultRandom();

  final AdvancedTopic topic;
  final int sessionLength;
  final Random random;

  @override
  ConsumerState<AdvancedChallengeScreen> createState() =>
      _AdvancedChallengeScreenState();
}

class _AdvancedChallengeScreenState
    extends ConsumerState<AdvancedChallengeScreen> {
  late final AdvancedChallengeConfig _config;

  @override
  void initState() {
    super.initState();
    _config = AdvancedChallengeConfig(
      topic: widget.topic,
      sessionLength: widget.sessionLength,
      random: widget.random,
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final state = ref.watch(advancedChallengeProvider(_config));

    ref.listen(advancedChallengeProvider(_config), (prev, next) {
      if (next.isAdvancing && !(prev?.isAdvancing ?? false)) {
        final navigator = Navigator.of(context);
        Future<void>.delayed(const Duration(milliseconds: 450), () {
          if (!mounted) return;
          if (next.isComplete) {
            navigator.pushReplacement(
              MaterialPageRoute<void>(
                builder: (_) => ResultsScreen(
                  points: next.score,
                  accuracy: next.accuracy,
                  moduleKey: widget.topic.moduleKey,
                ),
              ),
            );
          } else {
            ref.read(advancedChallengeProvider(_config).notifier).advance();
          }
        });
      }
    });

    final feedback = state.isAnswerCorrect == null
        ? ''
        : (state.isAnswerCorrect!
              ? l10n.advancedFeedbackCorrect
              : l10n.advancedFeedbackRetry);
    final question = state.question;

    return Scaffold(
      backgroundColor: CosmicColors.background,
      appBar: const CosmicTopBar(showBackButton: true),
      body: ResponsivePage(
        maxWidth: 960,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SectionHeader(
              kicker: l10n.advancedChallengeKicker,
              title: widget.topic.title(l10n),
            ),
            const SizedBox(height: 18),
            CosmicProgress(
              label: l10n.advancedScoreLabel(state.score),
              value: state.progress,
              color: widget.topic.color,
            ),
            const SizedBox(height: 24),
            GlassPanel(
              padding: const EdgeInsets.all(22),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    question.task.instruction(l10n),
                    key: const ValueKey('advanced-instruction'),
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      color: CosmicColors.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 18),
                  SizedBox(
                    height: 110,
                    child: Center(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Math.tex(
                          question.expressionTex,
                          key: const ValueKey('advanced-expression'),
                          textStyle: const TextStyle(
                            fontSize: 34,
                            color: CosmicColors.onSurface,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),
            LayoutBuilder(
              builder: (context, constraints) {
                final columns = constraints.maxWidth >= 560 ? 2 : 1;
                final buttons = [
                  for (var i = 0; i < question.optionsTex.length; i++)
                    _TexAnswerButton(
                      key: i == question.correctIndex
                          ? const ValueKey('correct-answer')
                          : ValueKey('answer-$i'),
                      tex: question.optionsTex[i],
                      color: _colorFor(state, i),
                      onPressed: () => ref
                          .read(advancedChallengeProvider(_config).notifier)
                          .checkAnswer(i),
                    ),
                ];
                return Column(
                  children: [
                    for (var row = 0; row < buttons.length; row += columns) ...[
                      if (row > 0) const SizedBox(height: 14),
                      Row(
                        children: [
                          for (var c = 0; c < columns; c++) ...[
                            if (c > 0) const SizedBox(width: 14),
                            Expanded(
                              child: row + c < buttons.length
                                  ? buttons[row + c]
                                  : const SizedBox.shrink(),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ],
                );
              },
            ),
            const SizedBox(height: 18),
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 180),
              child: feedback.isEmpty
                  ? const SizedBox(height: 28)
                  : Text(
                      feedback,
                      key: ValueKey(feedback),
                      style: TextStyle(
                        color: state.isAnswerCorrect == true
                            ? CosmicColors.secondaryContainer
                            : CosmicColors.error,
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Color _colorFor(AdvancedChallengeState state, int index) {
    if (state.selectedIndex != index) return CosmicColors.primaryContainer;
    return index == state.question.correctIndex
        ? CosmicColors.secondaryContainer
        : CosmicColors.error;
  }
}

class _TexAnswerButton extends StatelessWidget {
  const _TexAnswerButton({
    super.key,
    required this.tex,
    required this.color,
    required this.onPressed,
  });

  final String tex;
  final Color color;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 76,
      child: OutlinedButton(
        style: OutlinedButton.styleFrom(
          foregroundColor: CosmicColors.onSurface,
          side: BorderSide(color: color.withValues(alpha: 0.7), width: 1.4),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(22),
          ),
          backgroundColor: color.withValues(alpha: 0.14),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        ),
        onPressed: onPressed,
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Math.tex(
            tex,
            // Pesha normale: përndryshe stili bold i butonit e kthen
            // x-in në shkronjë të drejtë (\mathbf) në vend të italikut.
            textStyle: TextStyle(
              fontSize: 22,
              color: color,
              fontWeight: FontWeight.normal,
            ),
          ),
        ),
      ),
    );
  }
}
