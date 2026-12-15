import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/models/card_def.dart';
import '../../core/models/question_def.dart';

/// Complete offline catalog of official Hide + Seek questions, cards, and appendices.
class GameCatalog {
  const GameCatalog({
    required this.questions,
    required this.optionalQuestions,
    required this.cards,
    required this.okaihauExpressLyrics,
  });

  final List<QuestionDef> questions;
  final List<QuestionDef> optionalQuestions;
  final List<CardDef> cards;
  final String okaihauExpressLyrics;

  int get totalCardCopies => cards.fold(0, (sum, c) => sum + c.qty);

  int get baseCardCopies => cards
      .where((c) => c.set == CardSet.base)
      .fold(0, (sum, c) => sum + c.qty);

  int get expansion1CardCopies => cards
      .where((c) => c.set == CardSet.expansion1)
      .fold(0, (sum, c) => sum + c.qty);

  int get timeBonusCopies => cards
      .where((c) => c.type == CardType.timeBonus)
      .fold(0, (sum, c) => sum + c.qty);

  int get powerUpCopies => cards
      .where((c) => c.type == CardType.powerUp)
      .fold(0, (sum, c) => sum + c.qty);

  int get curseCopies => cards
      .where((c) => c.type == CardType.curse)
      .fold(0, (sum, c) => sum + c.qty);

  int get timeBonusTierCount =>
      cards.where((c) => c.type == CardType.timeBonus).length;

  int get powerUpTypeCount =>
      cards.where((c) => c.type == CardType.powerUp).length;

  int get curseCount => cards.where((c) => c.type == CardType.curse).length;

  List<QuestionDef> questionsForCategory(QuestionCategory category) {
    return questions.where((q) => q.category == category).toList();
  }
}

/// Loads static Base Game & Expansion Pack Vol. 1 JSON assets from the bundle.
class ReferenceRepository {
  ReferenceRepository({AssetBundle? bundle}) : _bundle = bundle ?? rootBundle;

  final AssetBundle _bundle;

  Future<GameCatalog> loadCatalog() async {
    final questionsJsonStr = await _bundle.loadString(
      'assets/seed/base_questions.json',
    );
    final cardsJsonStr = await _bundle.loadString(
      'assets/seed/base_and_exp1_cards.json',
    );

    final questionsMap =
        jsonDecode(questionsJsonStr) as Map<String, dynamic>;
    final cardsMap = jsonDecode(cardsJsonStr) as Map<String, dynamic>;

    final questions = (questionsMap['questions'] as List)
        .cast<Map<String, dynamic>>()
        .map(QuestionDef.fromJson)
        .toList();

    final optionalQuestions =
        ((questionsMap['optionalQuestions'] as List?) ?? const <dynamic>[])
            .cast<Map<String, dynamic>>()
            .map(QuestionDef.fromJson)
            .toList();

    final cards = (cardsMap['cards'] as List)
        .cast<Map<String, dynamic>>()
        .map(CardDef.fromJson)
        .toList();

    final appendices =
        Map<String, dynamic>.from(cardsMap['appendices'] as Map? ?? const {});
    final lyrics = (appendices['okaihauExpressLyrics'] as String?) ?? '';

    return GameCatalog(
      questions: questions,
      optionalQuestions: optionalQuestions,
      cards: cards,
      okaihauExpressLyrics: lyrics,
    );
  }
}

final referenceRepositoryProvider = Provider<ReferenceRepository>(
  (ref) => ReferenceRepository(),
);

final gameCatalogProvider = FutureProvider<GameCatalog>((ref) async {
  return ref.watch(referenceRepositoryProvider).loadCatalog();
});

/// Active game size preview selector for dynamic S / M / L card & curse text.
final referenceScaleProvider = StateProvider<GameScale>(
  (ref) => GameScale.medium,
);

/// Active unit system preview selector (defaults to Official Metric Edition).
final referenceUnitsProvider = StateProvider<UnitSystem>(
  (ref) => UnitSystem.metric,
);
