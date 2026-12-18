import 'package:flutter/material.dart';

import '../features/advanced/domain/solution_set.dart';

/// Modulet e matematikës së avancuar.
///
/// [moduleKey] është çelës i qëndrueshëm që ruhet në historikun e sesioneve
/// (Hive/Supabase), prandaj nuk duhet ndryshuar pasi të jetë publikuar.
enum AdvancedTopic {
  inequalities('Inekuacionet', Icons.compare_arrows, Color(0xFF26C6DA)),
  equations('Ekuacionet', Icons.functions, Color(0xFF66BB6A)),
  logarithms('Logaritmet', Icons.stacked_line_chart, Color(0xFFFFA726)),
  limits('Limitet', Icons.trending_flat, Color(0xFFEC407A)),
  derivatives('Derivatet', Icons.show_chart, Color(0xFF7E57C2)),
  integrals('Integralet', Icons.area_chart, Color(0xFF42A5F5));

  const AdvancedTopic(this.moduleKey, this.icon, this.color);

  final String moduleKey;
  final IconData icon;
  final Color color;
}

/// Udhëzimi që i shfaqet përdoruesit mbi shprehjen (përkthehet në UI).
enum AdvancedTask {
  solveInequality,
  solveSystem,
  solveEquation,
  evaluateLog,
  solveLogEquation,
  evaluateLimit,
  findDerivative,
  findAntiderivative,
  evaluateDefiniteIntegral,
}

typedef RealFunction = double Function(double x);

/// Të dhëna për verifikimin e pavarur të përgjigjes.
///
/// Gjeneratorët i përdorin vetëm për të ndërtuar pyetjen; testet i përdorin
/// për të kontrolluar numerikisht se opsioni i saktë është i vetmi i saktë.
sealed class AnswerCheck {
  const AnswerCheck();
}

/// Opsionet janë funksione; i sakti duhet të jetë derivati i [source].
final class DerivativeCheck extends AnswerCheck {
  const DerivativeCheck({
    required this.source,
    required this.optionFunctions,
    required this.domainMin,
    required this.domainMax,
  });

  final RealFunction source;
  final List<RealFunction> optionFunctions;
  final double domainMin;
  final double domainMax;
}

/// Opsionet janë funksione primitive (deri në një konstante C);
/// i sakti duhet të ketë derivat të barabartë me [integrand].
final class AntiderivativeCheck extends AnswerCheck {
  const AntiderivativeCheck({
    required this.integrand,
    required this.optionFunctions,
    required this.domainMin,
    required this.domainMax,
  });

  final RealFunction integrand;
  final List<RealFunction> optionFunctions;
  final double domainMin;
  final double domainMax;
}

/// Opsionet janë bashkësi zgjidhjesh; [predicate] vlerëson inekuacionin
/// origjinal drejtpërdrejt për një x të dhënë.
final class SolutionSetCheck extends AnswerCheck {
  const SolutionSetCheck({
    required this.predicate,
    required this.optionSets,
    required this.criticalPoints,
  });

  final bool Function(double x) predicate;
  final List<SolutionSet> optionSets;

  /// Pikat kufitare që testet duhet t'i provojnë patjetër.
  final List<double> criticalPoints;
}

/// Opsionet janë vektorë numrash (p.sh. [x] ose [x, y]);
/// [isSolution] kontrollon kushtin origjinal pa e ditur përgjigjen.
final class ValueCheck extends AnswerCheck {
  const ValueCheck({required this.optionValues, required this.isSolution});

  final List<List<double>> optionValues;
  final bool Function(List<double> candidate) isSolution;
}

class AdvancedQuestion {
  const AdvancedQuestion({
    required this.topic,
    required this.task,
    required this.expressionTex,
    required this.optionsTex,
    required this.correctIndex,
    required this.check,
  });

  final AdvancedTopic topic;
  final AdvancedTask task;

  /// Shprehja kryesore në LaTeX (p.sh. `\frac{d}{dx}\left(x^{3}\right)`).
  final String expressionTex;

  /// 4 opsione në LaTeX.
  final List<String> optionsTex;
  final int correctIndex;
  final AnswerCheck check;

  String get correctTex => optionsTex[correctIndex];
}
