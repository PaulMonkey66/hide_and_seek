import 'package:flutter/material.dart';

import '../../app/design_tokens.dart';

/// Official Jet Lag: Hide + Seek game scales.
enum GameScale {
  small('small', 'S', 'Small'),
  medium('medium', 'M', 'Medium'),
  large('large', 'L', 'Large');

  const GameScale(this.jsonValue, this.shortLabel, this.displayName);

  final String jsonValue;
  final String shortLabel;
  final String displayName;

  static GameScale fromJson(String raw) {
    return GameScale.values.firstWhere(
      (s) => s.jsonValue == raw,
      orElse: () => GameScale.medium,
    );
  }
}

/// Supported unit systems (Lower Mainland defaults to official Metric Edition).
enum UnitSystem {
  metric('metric', 'Metric (km / m)'),
  imperial('imperial', 'Imperial (mi / ft)');

  const UnitSystem(this.jsonValue, this.displayName);

  final String jsonValue;
  final String displayName;

  static UnitSystem fromJson(String raw) {
    return UnitSystem.values.firstWhere(
      (u) => u.jsonValue == raw,
      orElse: () => UnitSystem.metric,
    );
  }
}

/// Six official Hide + Seek question categories.
enum QuestionCategory {
  matching(
    'matching',
    'MATCHING',
    'DRAW 3, PICK 1',
    JetLagColors.matchingNavy,
  ),
  measuring(
    'measuring',
    'MEASURING',
    'DRAW 3, PICK 1',
    JetLagColors.measuringGreen,
  ),
  thermometer(
    'thermometer',
    'THERMOMETER',
    'DRAW 2, PICK 1',
    JetLagColors.thermometerYellow,
  ),
  radar('radar', 'RADAR', 'DRAW 2, PICK 1', JetLagColors.radarOrange),
  tentacles(
    'tentacles',
    'TENTACLES',
    'DRAW 4, PICK 2',
    JetLagColors.tentaclesPurple,
  ),
  photos('photos', 'PHOTOS', 'DRAW 1', JetLagColors.photosSkyBlue);

  const QuestionCategory(
    this.jsonValue,
    this.displayName,
    this.drawCostLabel,
    this.accentColor,
  );

  final String jsonValue;
  final String displayName;
  final String drawCostLabel;
  final Color accentColor;

  static QuestionCategory fromJson(String raw) {
    return QuestionCategory.values.firstWhere(
      (c) => c.jsonValue == raw,
      orElse: () => QuestionCategory.matching,
    );
  }
}

final RegExp _pairedDualScaleRegex = RegExp(
  r'`?\[S:\s*([^|\]]+)\|\s*M:\s*([^|\]]+)\|\s*L:\s*([^\]]+)\]`?\s*(mi|ft|m|km)\s*/\s*`?\[S:\s*([^|\]]+)\|\s*M:\s*([^|\]]+)\|\s*L:\s*([^\]]+)\]`?\s*(mi|ft|m|km)',
  caseSensitive: false,
);

final RegExp _singleScaleRegex = RegExp(
  r'`?\[S:\s*([^|\]]+)\|\s*M:\s*([^|\]]+)\|\s*L:\s*([^\]]+)\]`?',
  caseSensitive: false,
);

final RegExp _inlineImperialMetricParenRegex = RegExp(
  r'([\d,.½¼]+(?:\s*(?:mi|miles?|ft|feet)))\s*\(([\d,.]+\s*(?:km|m|cm))\)',
  caseSensitive: false,
);

/// Resolves `[S: ... | M: ... | L: ...]` scale tokens and dual Metric/Imperial
/// phrases into clean, active-setting prose for in-app cards and rule previews.
String resolveScaledAndUnitText(
  String raw, {
  required GameScale scale,
  required UnitSystem units,
}) {
  if (raw.isEmpty) return raw;

  String pickScale(String s, String m, String l) {
    return switch (scale) {
      GameScale.small => s.trim(),
      GameScale.medium => m.trim(),
      GameScale.large => l.trim(),
    };
  }

  var text = raw;

  // 1. Paired dual-unit scale brackets: "[S: 1 | M: 3 | L: 10] mi / [S: 2 | M: 5 | L: 15] km"
  text = text.replaceAllMapped(_pairedDualScaleRegex, (match) {
    final impVal = pickScale(match.group(1)!, match.group(2)!, match.group(3)!);
    final impUnit = match.group(4)!;
    final metVal = pickScale(match.group(5)!, match.group(6)!, match.group(7)!);
    final metUnit = match.group(8)!;
    return units == UnitSystem.metric ? '$metVal $metUnit' : '$impVal $impUnit';
  });

  // 2. Standalone scale brackets: "[S: 5 | M: 10 | L: 15]"
  text = text.replaceAllMapped(_singleScaleRegex, (match) {
    return pickScale(match.group(1)!, match.group(2)!, match.group(3)!);
  });

  // 3. Explicit multi-format phrases present in reference rules.
  const exactDualPhrases = <String, (String metric, String imperial)>{
    "5' × 5' (2 m × 2 m)": ('2 m × 2 m', "5' × 5'"),
    '1 mile (Metric: 2 km)': ('2 km', '1 mile'),
    '6 in / 15 cm': ('15 cm', '6 in'),
    '3 meters (10 feet)': ('3 m', '10 ft'),
    '100 ft / 30 m': ('30 m', '100 ft'),
    '250 km/h (155 mph)': ('250 km/h', '155 mph'),
    '200 km/h (124 mph)': ('200 km/h', '124 mph'),
    '5 feet (2 m)': ('2 m', '5 ft'),
    '½ Mile (1 km)': ('1 km', '½ mile'),
  };
  for (final entry in exactDualPhrases.entries) {
    if (text.contains(entry.key)) {
      text = text.replaceAll(
        entry.key,
        units == UnitSystem.metric ? entry.value.$1 : entry.value.$2,
      );
    }
  }

  // 4. General inline "100 ft (30 m)", "0.5 mi (1 km)", "1,000 ft (300 m)".
  text = text.replaceAllMapped(_inlineImperialMetricParenRegex, (match) {
    return units == UnitSystem.metric
        ? match.group(2)!.trim()
        : match.group(1)!.trim();
  });

  // 5. Strip light markdown emphasis/backticks for clean card rendering.
  text = text.replaceAll('**', '').replaceAll('`', '');
  text = text.replaceAllMapped(RegExp(r'\*([^*]+)\*'), (m) => m.group(1)!);
  text = text.replaceAllMapped(RegExp(r'\[([^\]]+)\]\([^\)]+\)'), (m) => m.group(1)!);
  return text.trim();
}

/// Static definition of one Investigation Book question from `base_questions.json`.
class QuestionDef {
  const QuestionDef({
    required this.id,
    required this.category,
    required this.subcategory,
    required this.indexInCategory,
    required this.title,
    required this.promptTemplate,
    required this.validAnswers,
    required this.rewardDraw,
    required this.rewardKeep,
    required this.timeLimitMinByScale,
    required this.availableScales,
    required this.clarifications,
    required this.iconAsset,
    this.distanceMetric,
    this.distanceImperial,
    this.isOptional = false,
  });

  final String id;
  final QuestionCategory category;
  final String subcategory;
  final int indexInCategory;
  final String title;
  final String promptTemplate;
  final List<String> validAnswers;
  final int rewardDraw;
  final int rewardKeep;
  final Map<GameScale, int> timeLimitMinByScale;
  final List<GameScale> availableScales;
  final String? distanceMetric;
  final String? distanceImperial;
  final String clarifications;
  final String iconAsset;
  final bool isOptional;

  factory QuestionDef.fromJson(Map<String, dynamic> json) {
    final rawLimits = Map<String, dynamic>.from(
      json['timeLimitMinByScale'] as Map,
    );
    final rawScales = (json['availableScales'] as List).cast<String>();
    return QuestionDef(
      id: json['id'] as String,
      category: QuestionCategory.fromJson(json['category'] as String),
      subcategory: json['subcategory'] as String,
      indexInCategory: (json['indexInCategory'] as num).toInt(),
      title: json['title'] as String,
      promptTemplate: json['promptTemplate'] as String,
      validAnswers: (json['validAnswers'] as List).cast<String>(),
      rewardDraw: (json['rewardDraw'] as num).toInt(),
      rewardKeep: (json['rewardKeep'] as num).toInt(),
      timeLimitMinByScale: <GameScale, int>{
        GameScale.small: (rawLimits['small'] as num).toInt(),
        GameScale.medium: (rawLimits['medium'] as num).toInt(),
        GameScale.large: (rawLimits['large'] as num).toInt(),
      },
      availableScales: rawScales.map(GameScale.fromJson).toList(),
      distanceMetric: json['distanceMetric'] as String?,
      distanceImperial: json['distanceImperial'] as String?,
      clarifications: json['clarifications'] as String,
      iconAsset: json['iconAsset'] as String,
      isOptional: (json['isOptional'] as bool?) ?? false,
    );
  }

  bool isAvailableIn(GameScale scale) => availableScales.contains(scale);

  int timeLimitMinutes(GameScale scale) =>
      timeLimitMinByScale[scale] ?? timeLimitMinByScale[GameScale.medium] ?? 5;

  String? displayDistance(UnitSystem units) {
    return units == UnitSystem.metric ? distanceMetric : distanceImperial;
  }

  String resolvedTitle(UnitSystem units) {
    final dist = displayDistance(units);
    if (dist != null &&
        (category == QuestionCategory.thermometer ||
            (category == QuestionCategory.radar &&
                !dist.toLowerCase().contains('choose')))) {
      return dist;
    }
    if (title.contains('½ Mile (1 km)')) {
      return units == UnitSystem.metric
          ? '1 km of Streets Traced'
          : '½ Mile of Streets Traced';
    }
    return title;
  }

  String resolvedPrompt(GameScale scale, UnitSystem units) {
    var result = promptTemplate;
    if (distanceMetric != null && distanceImperial != null) {
      result = result.replaceAll(
        distanceMetric!,
        displayDistance(units) ?? distanceMetric!,
      );
    }
    return resolveScaledAndUnitText(result, scale: scale, units: units);
  }

  String resolvedClarifications(GameScale scale, UnitSystem units) {
    return resolveScaledAndUnitText(
      clarifications,
      scale: scale,
      units: units,
    );
  }

  String get drawCostLabel => category.drawCostLabel;
}
