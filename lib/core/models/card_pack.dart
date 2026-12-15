import 'package:flutter/foundation.dart';

import '../../features/reference/reference_repository.dart';
import 'card_def.dart';
import 'question_def.dart';

/// How the `Nothing` Expansion 1 card behaves in live play.
enum NothingCardBehavior {
  countsTowardHandAndDiscard(
    'counts_toward_hand_and_discard',
    'Counts toward hand limit & generic discard',
  ),
  freeDiscard('free_discard', 'May be discarded freely anytime'),
  deadSlot('dead_slot', 'Dead slot (must hold or discard via another card)');

  const NothingCardBehavior(this.jsonValue, this.label);

  final String jsonValue;
  final String label;

  static NothingCardBehavior fromJson(String? raw) {
    return NothingCardBehavior.values.firstWhere(
      (b) => b.jsonValue == raw,
      orElse: () => NothingCardBehavior.countsTowardHandAndDiscard,
    );
  }
}

/// Configurable deck-level rule overrides stored per [CardPack].
class CardRulesConfig {
  const CardRulesConfig({
    this.moveMinutes = const <int>[10, 20, 60],
    this.timeTrapPerHourMin = 10,
    this.nothingBehavior = NothingCardBehavior.countsTowardHandAndDiscard,
  });

  /// Relocation window in minutes for `[Small, Medium, Large]`.
  final List<int> moveMinutes;

  /// Time Trap bonus awarded per hour untriggered when Seekers pass through.
  final int timeTrapPerHourMin;

  /// Behavior of the Expansion 1 `Nothing` card.
  final NothingCardBehavior nothingBehavior;

  int moveMinutesForScale(GameScale scale) {
    return switch (scale) {
      GameScale.small => moveMinutes.isNotEmpty ? moveMinutes[0] : 10,
      GameScale.medium => moveMinutes.length > 1 ? moveMinutes[1] : 20,
      GameScale.large => moveMinutes.length > 2 ? moveMinutes[2] : 60,
    };
  }

  CardRulesConfig copyWith({
    List<int>? moveMinutes,
    int? timeTrapPerHourMin,
    NothingCardBehavior? nothingBehavior,
  }) {
    return CardRulesConfig(
      moveMinutes: moveMinutes ?? List<int>.from(this.moveMinutes),
      timeTrapPerHourMin: timeTrapPerHourMin ?? this.timeTrapPerHourMin,
      nothingBehavior: nothingBehavior ?? this.nothingBehavior,
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'moveMinutes': moveMinutes,
      'timeTrapPerHourMin': timeTrapPerHourMin,
      'nothingBehavior': nothingBehavior.jsonValue,
    };
  }

  factory CardRulesConfig.fromJson(Map<String, dynamic>? json) {
    if (json == null) return const CardRulesConfig();
    final rawMove = json['moveMinutes'];
    final moveList = rawMove is Iterable
        ? rawMove.map((e) => (e as num).toInt()).toList()
        : const <int>[10, 20, 60];
    return CardRulesConfig(
      moveMinutes: moveList.length == 3 ? moveList : const <int>[10, 20, 60],
      timeTrapPerHourMin:
          (json['timeTrapPerHourMin'] as num?)?.toInt() ?? 10,
      nothingBehavior: NothingCardBehavior.fromJson(
        json['nothingBehavior'] as String?,
      ),
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is CardRulesConfig &&
          runtimeType == other.runtimeType &&
          listEquals(moveMinutes, other.moveMinutes) &&
          timeTrapPerHourMin == other.timeTrapPerHourMin &&
          nothingBehavior == other.nothingBehavior;

  @override
  int get hashCode => Object.hash(
    Object.hashAll(moveMinutes),
    timeTrapPerHourMin,
    nothingBehavior,
  );
}

const List<String> _moneySpendCurseKeywords = <String>[
  'anonymous benefactor',
  'bargain hunter',
  'distant cuisine',
  'egg partner',
  'impressionable consumer',
  'lemon phylactery',
  'post office',
  'water weight',
];

/// Editable entry representing a card type inside a customizable [CardPack].
class CardPackEntry {
  const CardPackEntry({
    required this.id,
    required this.type,
    required this.title,
    required this.set,
    required this.qty,
    required this.enabled,
    required this.isCustom,
    required this.effect,
    required this.iconAsset,
    this.number,
    this.colorTier,
    this.isPercentage = false,
    this.bonusByScale,
    this.castingCost,
    this.notes,
    this.countsAsOfficialPowerUp = false,
    this.hasLyricsAppendix = false,
    this.tags = const <String>[],
  });

  final String id;
  final CardType type;
  final String title;
  final int? number;
  final CardSet set;
  final int qty;
  final bool enabled;
  final bool isCustom;
  final String? colorTier;
  final bool isPercentage;
  final Map<GameScale, int>? bonusByScale;
  final String effect;
  final String? castingCost;
  final String? notes;
  final bool countsAsOfficialPowerUp;
  final bool hasLyricsAppendix;
  final String iconAsset;
  final List<String> tags;

  factory CardPackEntry.fromCardDef(CardDef def, {bool enabled = true}) {
    final lowerTitle = def.title.toLowerCase();
    final isMoney = _moneySpendCurseKeywords.any(lowerTitle.contains);
    return CardPackEntry(
      id: def.id,
      type: def.type,
      title: def.title,
      number: def.number,
      set: def.set,
      qty: def.qty,
      enabled: enabled,
      isCustom: false,
      colorTier: def.colorTier,
      isPercentage: def.isPercentage,
      bonusByScale: def.bonusByScale == null
          ? null
          : Map<GameScale, int>.from(def.bonusByScale!),
      effect: def.effect,
      castingCost: def.castingCost,
      notes: def.notes,
      countsAsOfficialPowerUp: def.countsAsOfficialPowerUp,
      hasLyricsAppendix: def.hasLyricsAppendix,
      iconAsset: def.iconAsset,
      tags: isMoney ? const <String>['money'] : const <String>[],
    );
  }

  /// Default SVG icon asset for custom cards created by players.
  static String defaultIconForType(CardType type, {bool isPercentage = false}) {
    return switch (type) {
      CardType.timeBonus =>
        isPercentage
            ? 'assets/icons/cards/time_bonus_percent.svg'
            : 'assets/icons/cards/time_bonus.svg',
      CardType.powerUp => 'assets/icons/cards/duplicate.svg',
      CardType.curse => 'assets/icons/cards/curse_skull.svg',
    };
  }

  /// Converts back to a [CardDef] for card-face preview and rule text resolution.
  CardDef toCardDef() {
    return CardDef(
      id: id,
      type: type,
      title: title,
      number: number,
      set: set,
      qty: qty,
      colorTier: colorTier,
      isPercentage: isPercentage,
      bonusByScale: bonusByScale,
      effect: effect,
      castingCost: castingCost,
      notes: notes,
      countsAsOfficialPowerUp: countsAsOfficialPowerUp,
      hasLyricsAppendix: hasLyricsAppendix,
      iconAsset: iconAsset,
    );
  }

  CardPackEntry copyWith({
    String? id,
    CardType? type,
    String? title,
    int? number,
    CardSet? set,
    int? qty,
    bool? enabled,
    bool? isCustom,
    String? colorTier,
    bool? isPercentage,
    Map<GameScale, int>? bonusByScale,
    String? effect,
    String? castingCost,
    bool clearCastingCost = false,
    String? notes,
    bool clearNotes = false,
    bool? countsAsOfficialPowerUp,
    bool? hasLyricsAppendix,
    String? iconAsset,
    List<String>? tags,
  }) {
    return CardPackEntry(
      id: id ?? this.id,
      type: type ?? this.type,
      title: title ?? this.title,
      number: number ?? this.number,
      set: set ?? this.set,
      qty: qty ?? this.qty,
      enabled: enabled ?? this.enabled,
      isCustom: isCustom ?? this.isCustom,
      colorTier: colorTier ?? this.colorTier,
      isPercentage: isPercentage ?? this.isPercentage,
      bonusByScale: bonusByScale ?? this.bonusByScale,
      effect: effect ?? this.effect,
      castingCost: clearCastingCost ? null : (castingCost ?? this.castingCost),
      notes: clearNotes ? null : (notes ?? this.notes),
      countsAsOfficialPowerUp:
          countsAsOfficialPowerUp ?? this.countsAsOfficialPowerUp,
      hasLyricsAppendix: hasLyricsAppendix ?? this.hasLyricsAppendix,
      iconAsset: iconAsset ?? this.iconAsset,
      tags: tags ?? List<String>.from(this.tags),
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'id': id,
      'type': type.jsonValue,
      'title': title,
      'number': number,
      'set': set.jsonValue,
      'qty': qty,
      'enabled': enabled,
      'isCustom': isCustom,
      'colorTier': colorTier,
      'isPercentage': isPercentage,
      'bonusByScale': bonusByScale == null
          ? null
          : <String, int>{
              'small': bonusByScale![GameScale.small] ?? 0,
              'medium': bonusByScale![GameScale.medium] ?? 0,
              'large': bonusByScale![GameScale.large] ?? 0,
            },
      'effect': effect,
      'castingCost': castingCost,
      'notes': notes,
      'countsAsOfficialPowerUp': countsAsOfficialPowerUp,
      'hasLyricsAppendix': hasLyricsAppendix,
      'iconAsset': iconAsset,
      'tags': tags,
    };
  }

  factory CardPackEntry.fromJson(Map<String, dynamic> json) {
    Map<GameScale, int>? bonusMap;
    if (json['bonusByScale'] is Map) {
      final raw = Map<String, dynamic>.from(json['bonusByScale'] as Map);
      bonusMap = <GameScale, int>{
        GameScale.small: (raw['small'] as num).toInt(),
        GameScale.medium: (raw['medium'] as num).toInt(),
        GameScale.large: (raw['large'] as num).toInt(),
      };
    }

    final type = CardType.fromJson(json['type'] as String);
    final isPct = (json['isPercentage'] as bool?) ?? false;

    return CardPackEntry(
      id: json['id'] as String,
      type: type,
      title: json['title'] as String,
      number: (json['number'] as num?)?.toInt(),
      set: CardSet.fromJson((json['set'] as String?) ?? 'base'),
      qty: (json['qty'] as num?)?.toInt() ?? 1,
      enabled: (json['enabled'] as bool?) ?? true,
      isCustom: (json['isCustom'] as bool?) ?? false,
      colorTier: json['colorTier'] as String?,
      isPercentage: isPct,
      bonusByScale: bonusMap,
      effect: (json['effect'] as String?) ?? '',
      castingCost: json['castingCost'] as String?,
      notes: json['notes'] as String?,
      countsAsOfficialPowerUp:
          (json['countsAsOfficialPowerUp'] as bool?) ?? false,
      hasLyricsAppendix: (json['hasLyricsAppendix'] as bool?) ?? false,
      iconAsset:
          (json['iconAsset'] as String?) ??
          defaultIconForType(type, isPercentage: isPct),
      tags: (json['tags'] as List?)?.cast<String>() ?? const <String>[],
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is CardPackEntry &&
          runtimeType == other.runtimeType &&
          id == other.id &&
          type == other.type &&
          title == other.title &&
          number == other.number &&
          set == other.set &&
          qty == other.qty &&
          enabled == other.enabled &&
          isCustom == other.isCustom &&
          colorTier == other.colorTier &&
          isPercentage == other.isPercentage &&
          mapEquals(bonusByScale, other.bonusByScale) &&
          effect == other.effect &&
          castingCost == other.castingCost &&
          notes == other.notes &&
          countsAsOfficialPowerUp == other.countsAsOfficialPowerUp &&
          hasLyricsAppendix == other.hasLyricsAppendix &&
          iconAsset == other.iconAsset &&
          listEquals(tags, other.tags);

  @override
  int get hashCode => Object.hash(
    id,
    type,
    title,
    number,
    set,
    qty,
    enabled,
    isCustom,
    colorTier,
    isPercentage,
    effect,
    castingCost,
    notes,
    countsAsOfficialPowerUp,
    hasLyricsAppendix,
    iconAsset,
    Object.hashAll(tags),
  );
}

/// Deck ratio summary comparing active cards against the 50/25/25 guideline.
class DeckBalanceBreakdown {
  const DeckBalanceBreakdown({
    required this.totalCards,
    required this.timeBonusCount,
    required this.powerUpCount,
    required this.curseCount,
  });

  static const double guidelineTimeBonusPct = 50.0;
  static const double guidelinePowerUpPct = 25.0;
  static const double guidelineCursePct = 25.0;

  final int totalCards;
  final int timeBonusCount;
  final int powerUpCount;
  final int curseCount;

  double get timeBonusPct =>
      totalCards == 0 ? 0.0 : (timeBonusCount / totalCards) * 100.0;

  double get powerUpPct =>
      totalCards == 0 ? 0.0 : (powerUpCount / totalCards) * 100.0;

  double get cursePct =>
      totalCards == 0 ? 0.0 : (curseCount / totalCards) * 100.0;

  factory DeckBalanceBreakdown.fromEntries(Iterable<CardPackEntry> entries) {
    var tb = 0;
    var pu = 0;
    var curse = 0;
    for (final entry in entries) {
      if (!entry.enabled || entry.qty <= 0) continue;
      switch (entry.type) {
        case CardType.timeBonus:
          tb += entry.qty;
        case CardType.powerUp:
          pu += entry.qty;
        case CardType.curse:
          curse += entry.qty;
      }
    }
    return DeckBalanceBreakdown(
      totalCards: tb + pu + curse,
      timeBonusCount: tb,
      powerUpCount: pu,
      curseCount: curse,
    );
  }
}

/// Customizable Hider Deck pack persisted in Cloud Firestore `cardPacks/{packId}`.
class CardPack {
  const CardPack({
    required this.id,
    required this.ownerUid,
    required this.name,
    required this.includeBase,
    required this.includeExpansion1,
    required this.cards,
    this.sharedWithUids = const <String>[],
    this.cardRulesConfig = const CardRulesConfig(),
    this.createdAt,
    this.updatedAt,
  });

  final String id;
  final String ownerUid;
  final List<String> sharedWithUids;
  final String name;
  final bool includeBase;
  final bool includeExpansion1;
  final List<CardPackEntry> cards;
  final CardRulesConfig cardRulesConfig;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  /// Starter preset: Official Standard Base Game (100 cards).
  factory CardPack.standardBase({
    required String ownerUid,
    required GameCatalog catalog,
    String name = 'Standard Base Game (100)',
  }) {
    return CardPack(
      id: '',
      ownerUid: ownerUid,
      name: name,
      includeBase: true,
      includeExpansion1: false,
      cards: catalog.cards
          .map((c) => CardPackEntry.fromCardDef(c, enabled: true))
          .toList(),
    );
  }

  /// Starter preset: Base Game + Expansion Pack Vol. 1 (180 cards).
  factory CardPack.baseAndExpansion1({
    required String ownerUid,
    required GameCatalog catalog,
    String name = 'Base + Expansion 1 (180)',
  }) {
    return CardPack(
      id: '',
      ownerUid: ownerUid,
      name: name,
      includeBase: true,
      includeExpansion1: true,
      cards: catalog.cards
          .map((c) => CardPackEntry.fromCardDef(c, enabled: true))
          .toList(),
    );
  }

  /// Cards currently eligible inside this pack given [includeBase] / [includeExpansion1].
  List<CardPackEntry> get setScopedCards {
    return cards.where((entry) {
      if (entry.isCustom) return true;
      return (entry.set == CardSet.base && includeBase) ||
          (entry.set == CardSet.expansion1 && includeExpansion1);
    }).toList();
  }

  /// Enabled cards with positive quantity.
  List<CardPackEntry> get activeCards {
    return setScopedCards
        .where((entry) => entry.enabled && entry.qty > 0)
        .toList();
  }

  int get totalCardCount =>
      activeCards.fold(0, (sum, entry) => sum + entry.qty);

  int get customCardCount => cards
      .where((c) => c.isCustom && c.enabled && c.qty > 0)
      .fold(0, (sum, entry) => sum + entry.qty);

  DeckBalanceBreakdown get balance =>
      DeckBalanceBreakdown.fromEntries(activeCards);

  CardPack withMoneyCursesHidden() {
    return copyWith(
      cards: cards
          .map(
            (c) => c.tags.contains('money') ? c.copyWith(enabled: false) : c,
          )
          .toList(),
    );
  }

  CardPack withAllCursesEnabled() {
    return copyWith(
      cards: cards
          .map(
            (c) => c.type == CardType.curse ? c.copyWith(enabled: true) : c,
          )
          .toList(),
    );
  }

  CardPack withUpdatedCard(CardPackEntry updated) {
    return copyWith(
      cards: cards.map((c) => c.id == updated.id ? updated : c).toList(),
    );
  }

  CardPack withCustomCard(CardPackEntry custom) {
    final existingIdx = cards.indexWhere((c) => c.id == custom.id);
    if (existingIdx >= 0) {
      return withUpdatedCard(custom);
    }
    return copyWith(cards: <CardPackEntry>[custom, ...cards]);
  }

  CardPack withoutCard(String cardId) {
    return copyWith(
      cards: cards.where((c) => c.id != cardId).toList(),
    );
  }

  CardPack copyWith({
    String? id,
    String? ownerUid,
    List<String>? sharedWithUids,
    String? name,
    bool? includeBase,
    bool? includeExpansion1,
    List<CardPackEntry>? cards,
    CardRulesConfig? cardRulesConfig,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return CardPack(
      id: id ?? this.id,
      ownerUid: ownerUid ?? this.ownerUid,
      sharedWithUids: sharedWithUids ?? List<String>.from(this.sharedWithUids),
      name: name ?? this.name,
      includeBase: includeBase ?? this.includeBase,
      includeExpansion1: includeExpansion1 ?? this.includeExpansion1,
      cards: cards ?? List<CardPackEntry>.from(this.cards),
      cardRulesConfig: cardRulesConfig ?? this.cardRulesConfig,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'ownerUid': ownerUid,
      'sharedWithUids': sharedWithUids,
      'name': name,
      'includeBase': includeBase,
      'includeExpansion1': includeExpansion1,
      'cards': cards.map((c) => c.toJson()).toList(),
      'cardRulesConfig': cardRulesConfig.toJson(),
      'createdAt': (createdAt ?? DateTime.now().toUtc())
          .toUtc()
          .toIso8601String(),
      'updatedAt': (updatedAt ?? DateTime.now().toUtc())
          .toUtc()
          .toIso8601String(),
    };
  }

  factory CardPack.fromJson(String id, Map<String, dynamic> json) {
    final rawCards = (json['cards'] as List?) ?? const <dynamic>[];
    return CardPack(
      id: id,
      ownerUid: (json['ownerUid'] as String?) ?? '',
      sharedWithUids:
          (json['sharedWithUids'] as List?)?.cast<String>() ??
          const <String>[],
      name: (json['name'] as String?) ?? 'Untitled Pack',
      includeBase: (json['includeBase'] as bool?) ?? true,
      includeExpansion1: (json['includeExpansion1'] as bool?) ?? false,
      cards: rawCards
          .map((e) => CardPackEntry.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList(),
      cardRulesConfig: CardRulesConfig.fromJson(
        json['cardRulesConfig'] is Map
            ? Map<String, dynamic>.from(json['cardRulesConfig'] as Map)
            : null,
      ),
      createdAt: _parseDateTime(json['createdAt']),
      updatedAt: _parseDateTime(json['updatedAt']),
    );
  }

  static DateTime? _parseDateTime(Object? value) {
    if (value == null) return null;
    if (value is DateTime) return value;
    if (value is String) return DateTime.tryParse(value);
    try {
      final dynamic ts = value;
      final dynamic dt = ts.toDate();
      if (dt is DateTime) return dt;
    } catch (_) {
      // Ignore unrecognized timestamp objects.
    }
    return null;
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is CardPack &&
          runtimeType == other.runtimeType &&
          id == other.id &&
          ownerUid == other.ownerUid &&
          listEquals(sharedWithUids, other.sharedWithUids) &&
          name == other.name &&
          includeBase == other.includeBase &&
          includeExpansion1 == other.includeExpansion1 &&
          listEquals(cards, other.cards) &&
          cardRulesConfig == other.cardRulesConfig;

  @override
  int get hashCode => Object.hash(
    id,
    ownerUid,
    Object.hashAll(sharedWithUids),
    name,
    includeBase,
    includeExpansion1,
    Object.hashAll(cards),
    cardRulesConfig,
  );
}
