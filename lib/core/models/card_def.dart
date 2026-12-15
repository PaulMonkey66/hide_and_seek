import 'package:flutter/material.dart';

import '../../app/design_tokens.dart';
import 'question_def.dart';

/// Official Hider Deck card categories.
enum CardType {
  timeBonus('time_bonus', 'TIME BONUS', JetLagColors.warmMarigold),
  powerUp('power_up', 'POWER-UP', JetLagColors.midnightNavy),
  curse('curse', 'CURSE', JetLagColors.expansionPurple);

  const CardType(this.jsonValue, this.displayName, this.accentColor);

  final String jsonValue;
  final String displayName;
  final Color accentColor;

  static CardType fromJson(String raw) {
    return CardType.values.firstWhere(
      (t) => t.jsonValue == raw,
      orElse: () => CardType.curse,
    );
  }
}

/// Official source deck sets.
enum CardSet {
  base('base', 'BASE GAME', JetLagColors.midnightNavy),
  expansion1('expansion1', 'EXPANSION 1', JetLagColors.expansionPurple);

  const CardSet(this.jsonValue, this.badgeLabel, this.badgeColor);

  final String jsonValue;
  final String badgeLabel;
  final Color badgeColor;

  static CardSet fromJson(String raw) {
    return CardSet.values.firstWhere(
      (s) => s.jsonValue == raw,
      orElse: () => CardSet.base,
    );
  }
}

/// Static definition of one Hider Deck card type from `base_and_exp1_cards.json`.
class CardDef {
  const CardDef({
    required this.id,
    required this.type,
    required this.title,
    required this.set,
    required this.qty,
    required this.isPercentage,
    required this.effect,
    required this.countsAsOfficialPowerUp,
    required this.hasLyricsAppendix,
    required this.iconAsset,
    this.number,
    this.colorTier,
    this.bonusByScale,
    this.castingCost,
    this.notes,
  });

  final String id;
  final CardType type;
  final String title;
  final int? number;
  final CardSet set;
  final int qty;
  final String? colorTier;
  final bool isPercentage;
  final Map<GameScale, int>? bonusByScale;
  final String effect;
  final String? castingCost;
  final String? notes;
  final bool countsAsOfficialPowerUp;
  final bool hasLyricsAppendix;
  final String iconAsset;

  factory CardDef.fromJson(Map<String, dynamic> json) {
    Map<GameScale, int>? bonusMap;
    if (json['bonusByScale'] is Map) {
      final raw = Map<String, dynamic>.from(json['bonusByScale'] as Map);
      bonusMap = <GameScale, int>{
        GameScale.small: (raw['small'] as num).toInt(),
        GameScale.medium: (raw['medium'] as num).toInt(),
        GameScale.large: (raw['large'] as num).toInt(),
      };
    }

    return CardDef(
      id: json['id'] as String,
      type: CardType.fromJson(json['type'] as String),
      title: json['title'] as String,
      number: (json['number'] as num?)?.toInt(),
      set: CardSet.fromJson(json['set'] as String),
      qty: (json['qty'] as num).toInt(),
      colorTier: json['colorTier'] as String?,
      isPercentage: (json['isPercentage'] as bool?) ?? false,
      bonusByScale: bonusMap,
      effect: json['effect'] as String,
      castingCost: json['castingCost'] as String?,
      notes: json['notes'] as String?,
      countsAsOfficialPowerUp:
          (json['countsAsOfficialPowerUp'] as bool?) ?? false,
      hasLyricsAppendix: (json['hasLyricsAppendix'] as bool?) ?? false,
      iconAsset: json['iconAsset'] as String,
    );
  }

  /// Active Time Bonus minutes (or percentage integer) for [scale].
  int? valueForScale(GameScale scale) => bonusByScale?[scale];

  /// Dynamic card-face title styled after `Card Selection.png` (`20 MINUTE BONUS`, etc.).
  String dynamicDisplayTitle(GameScale scale) {
    if (type == CardType.timeBonus) {
      final val = valueForScale(scale);
      if (val != null) {
        if (isPercentage) {
          return '+$val% TIME BONUS';
        }
        return '$val MINUTE BONUS';
      }
    }
    if (id == 'pu_move') {
      final mins = valueForScale(scale);
      if (mins != null) {
        return 'MOVE ($mins MIN)';
      }
    }
    return title.toUpperCase();
  }

  String resolvedEffect(GameScale scale, UnitSystem units) {
    return resolveScaledAndUnitText(effect, scale: scale, units: units);
  }

  String? resolvedCastingCost(GameScale scale, UnitSystem units) {
    final cost = castingCost;
    if (cost == null || cost.isEmpty) return null;
    return resolveScaledAndUnitText(cost, scale: scale, units: units);
  }

  String? resolvedNotes(GameScale scale, UnitSystem units) {
    final raw = notes;
    if (raw == null || raw.isEmpty) return null;
    return resolveScaledAndUnitText(raw, scale: scale, units: units);
  }

  /// Accent color matching the physical card's Time Bonus tier or card type.
  Color get cardAccentColor {
    if (type == CardType.timeBonus) {
      return switch (colorTier) {
        'red' => JetLagColors.bonusRed,
        'orange' => JetLagColors.bonusOrange,
        'yellow' => JetLagColors.bonusYellow,
        'green' => JetLagColors.bonusGreen,
        'blue' => JetLagColors.bonusBlue,
        'black' => JetLagColors.bonusBlack,
        _ => JetLagColors.warmMarigold,
      };
    }
    return type.accentColor;
  }
}
