import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/advanced/domain/advanced_question_generator.dart';
import '../../models/advanced_question.dart';

// ---------------------------------------------------------------------------
// State
// ---------------------------------------------------------------------------
class AdvancedChallengeState {
  const AdvancedChallengeState({
    required this.question,
    required this.score,
    required this.answered,
    required this.correct,
    required this.sessionLength,
    this.selectedIndex,
    this.isAnswerCorrect,
    this.isAdvancing = false,
    this.hadWrongAttemptOnCurrent = false,
  });

  final AdvancedQuestion question;
  final int score;
  final int answered;
  final int correct;
  final int sessionLength;
  final int? selectedIndex;
  final bool? isAnswerCorrect;
  final bool isAdvancing;

  /// Saktësia llogaritet vetëm nga tentativa e parë (first-attempt accuracy).
  final bool hadWrongAttemptOnCurrent;

  bool get isComplete => answered >= sessionLength;
  double get progress => sessionLength > 0 ? answered / sessionLength : 0;
  int get accuracy =>
      sessionLength > 0 ? ((correct / sessionLength) * 100).round() : 0;

  AdvancedChallengeState copyWith({
    AdvancedQuestion? question,
    int? score,
    int? answered,
    int? correct,
    int? selectedIndex,
    bool clearSelectedIndex = false,
    bool? isAnswerCorrect,
    bool clearIsAnswerCorrect = false,
    bool? isAdvancing,
    bool? hadWrongAttemptOnCurrent,
  }) {
    return AdvancedChallengeState(
      question: question ?? this.question,
      score: score ?? this.score,
      answered: answered ?? this.answered,
      correct: correct ?? this.correct,
      sessionLength: sessionLength,
      selectedIndex: clearSelectedIndex
          ? null
          : selectedIndex ?? this.selectedIndex,
      isAnswerCorrect: clearIsAnswerCorrect
          ? null
          : isAnswerCorrect ?? this.isAnswerCorrect,
      isAdvancing: isAdvancing ?? this.isAdvancing,
      hadWrongAttemptOnCurrent:
          hadWrongAttemptOnCurrent ?? this.hadWrongAttemptOnCurrent,
    );
  }
}

// ---------------------------------------------------------------------------
// Config
// ---------------------------------------------------------------------------
class AdvancedChallengeConfig {
  const AdvancedChallengeConfig({
    required this.topic,
    required this.random,
    this.sessionLength = 5,
  });

  final AdvancedTopic topic;
  final int sessionLength;
  final Random random;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AdvancedChallengeConfig &&
          topic == other.topic &&
          sessionLength == other.sessionLength &&
          identical(random, other.random);

  @override
  int get hashCode =>
      Object.hash(topic, sessionLength, identityHashCode(random));
}

// ---------------------------------------------------------------------------
// Notifier
// ---------------------------------------------------------------------------
class AdvancedChallengeNotifier extends StateNotifier<AdvancedChallengeState> {
  AdvancedChallengeNotifier(this._config)
    : super(
        AdvancedChallengeState(
          question: _generator.generate(_config.topic, _config.random),
          score: 0,
          answered: 0,
          correct: 0,
          sessionLength: _config.sessionLength,
        ),
      );

  final AdvancedChallengeConfig _config;
  static const _generator = AdvancedQuestionGenerator();

  void checkAnswer(int index) {
    if (state.isAdvancing) return;
    final isCorrect = index == state.question.correctIndex;
    if (isCorrect) {
      final countAsCorrect = !state.hadWrongAttemptOnCurrent;
      state = state.copyWith(
        selectedIndex: index,
        isAnswerCorrect: true,
        // Pikë më të larta se modulet bazë: pyetjet kërkojnë më shumë punë.
        score: state.score + 15,
        correct: countAsCorrect ? state.correct + 1 : state.correct,
        answered: state.answered + 1,
        isAdvancing: true,
      );
    } else {
      state = state.copyWith(
        selectedIndex: index,
        isAnswerCorrect: false,
        hadWrongAttemptOnCurrent: true,
      );
    }
  }

  void advance() {
    if (state.isComplete) return;
    state = state.copyWith(
      question: _generator.generate(
        _config.topic,
        _config.random,
        avoidExpression: state.question.expressionTex,
      ),
      clearSelectedIndex: true,
      clearIsAnswerCorrect: true,
      isAdvancing: false,
      hadWrongAttemptOnCurrent: false,
    );
  }
}

// ---------------------------------------------------------------------------
// Provider
// ---------------------------------------------------------------------------
final advancedChallengeProvider = StateNotifierProvider.autoDispose
    .family<
      AdvancedChallengeNotifier,
      AdvancedChallengeState,
      AdvancedChallengeConfig
    >((ref, config) => AdvancedChallengeNotifier(config));
