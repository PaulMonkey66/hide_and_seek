import 'dart:math' as math;

import '../utils/geo_polygon_utils.dart' as geo;
import 'question_def.dart' as catalog_models;

/// Maps lobby/round [geo.GameScale] cleanly to catalog [catalog_models.GameScale].
catalog_models.GameScale toCatalogScale(geo.GameScale scale) {
  return switch (scale) {
    geo.GameScale.small => catalog_models.GameScale.small,
    geo.GameScale.medium => catalog_models.GameScale.medium,
    geo.GameScale.large => catalog_models.GameScale.large,
  };
}

/// Maps wire `unitSystem` cleanly to catalog [catalog_models.UnitSystem].
catalog_models.UnitSystem toCatalogUnits(String unitSystem) {
  return unitSystem == 'imperial'
      ? catalog_models.UnitSystem.imperial
      : catalog_models.UnitSystem.metric;
}

/// Lifecycle status of an asked question inside `rounds/{roundId}/questions`.
enum RoundQuestionStatus {
  pending('pending', 'PENDING'),
  answered('answered', 'ANSWERED'),
  cannotAnswer('cannot_answer', 'CANNOT ANSWER'),
  timedOut('timed_out', 'TIMED OUT'),
  vetoed('vetoed', 'VETOED');

  const RoundQuestionStatus(this.wireValue, this.badgeLabel);

  final String wireValue;
  final String badgeLabel;

  static RoundQuestionStatus fromWire(String? raw) {
    for (final s in RoundQuestionStatus.values) {
      if (s.wireValue == raw) return s;
    }
    return RoundQuestionStatus.pending;
  }
}

/// Coordinates & attachments submitted by the Seekers when asking a question.
class QuestionSeekerInput {
  const QuestionSeekerInput({
    this.seekerLat,
    this.seekerLng,
    this.thermometerStartLat,
    this.thermometerStartLng,
    this.thermometerStartAtEpochMs,
    this.thermometerEndLat,
    this.thermometerEndLng,
    this.thermometerTraveledMeters,
    this.customDistanceValue,
    this.customDistanceUnit,
    this.transitLinePhotoUrl,
    this.clarificationNote,
  });

  final double? seekerLat;
  final double? seekerLng;
  final double? thermometerStartLat;
  final double? thermometerStartLng;
  final int? thermometerStartAtEpochMs;
  final double? thermometerEndLat;
  final double? thermometerEndLng;
  final int? thermometerTraveledMeters;
  final double? customDistanceValue;
  final String? customDistanceUnit;
  final String? transitLinePhotoUrl;
  final String? clarificationNote;

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'seekerLat': ?seekerLat,
      'seekerLng': ?seekerLng,
      'thermometerStartLat': ?thermometerStartLat,
      'thermometerStartLng': ?thermometerStartLng,
      'thermometerStartAtEpochMs': ?thermometerStartAtEpochMs,
      'thermometerEndLat': ?thermometerEndLat,
      'thermometerEndLng': ?thermometerEndLng,
      'thermometerTraveledMeters': ?thermometerTraveledMeters,
      'customDistanceValue': ?customDistanceValue,
      'customDistanceUnit': ?customDistanceUnit,
      'transitLinePhotoUrl': ?transitLinePhotoUrl,
      'clarificationNote': ?clarificationNote,
    };
  }

  factory QuestionSeekerInput.fromJson(Map<String, dynamic>? json) {
    if (json == null) return const QuestionSeekerInput();
    return QuestionSeekerInput(
      seekerLat: (json['seekerLat'] as num?)?.toDouble(),
      seekerLng: (json['seekerLng'] as num?)?.toDouble(),
      thermometerStartLat: (json['thermometerStartLat'] as num?)?.toDouble(),
      thermometerStartLng: (json['thermometerStartLng'] as num?)?.toDouble(),
      thermometerStartAtEpochMs:
          (json['thermometerStartAtEpochMs'] as num?)?.toInt(),
      thermometerEndLat: (json['thermometerEndLat'] as num?)?.toDouble(),
      thermometerEndLng: (json['thermometerEndLng'] as num?)?.toDouble(),
      thermometerTraveledMeters:
          (json['thermometerTraveledMeters'] as num?)?.toInt(),
      customDistanceValue: (json['customDistanceValue'] as num?)?.toDouble(),
      customDistanceUnit: json['customDistanceUnit']?.toString(),
      transitLinePhotoUrl: json['transitLinePhotoUrl']?.toString(),
      clarificationNote: json['clarificationNote']?.toString(),
    );
  }
}

/// Live or completed question record in `games/{gameId}/rounds/{roundId}/questions/{qId}`.
class RoundQuestion {
  const RoundQuestion({
    required this.questionId,
    required this.roundId,
    required this.questionDefId,
    required this.category,
    required this.title,
    required this.promptText,
    this.askCountForDef = 1,
    this.status = RoundQuestionStatus.pending,
    this.answerModeRequested = 'manual',
    required this.askedByUid,
    required this.askedByName,
    required this.askedAtEpochMs,
    required this.timeLimitSec,
    required this.dueAtEpochMs,
    required this.rewardDraw,
    required this.rewardKeep,
    this.seekerInput = const QuestionSeekerInput(),
    this.answeredAtEpochMs,
    this.answerValue,
    this.answerNote,
    this.photoUrl,
    this.fromVaultId,
    this.isLate = false,
    this.latePauseStartedAtEpochMs,
    this.cardRewardDraw = 0,
    this.cardRewardKeep = 0,
    this.updatedAtEpochMs = 0,
  });

  final String questionId;
  final String roundId;
  final String questionDefId;
  final catalog_models.QuestionCategory category;
  final String title;
  final String promptText;
  final int askCountForDef;
  final RoundQuestionStatus status;
  final String answerModeRequested;
  final String askedByUid;
  final String askedByName;
  final int askedAtEpochMs;
  final int timeLimitSec;
  final int dueAtEpochMs;
  final int rewardDraw;
  final int rewardKeep;
  final QuestionSeekerInput seekerInput;
  final int? answeredAtEpochMs;
  final String? answerValue;
  final String? answerNote;
  final String? photoUrl;
  final String? fromVaultId;
  final bool isLate;
  final int? latePauseStartedAtEpochMs;
  final int cardRewardDraw;
  final int cardRewardKeep;
  final int updatedAtEpochMs;

  bool get isPending => status == RoundQuestionStatus.pending;

  int remainingMs(int nowEpochMs) => math.max(0, dueAtEpochMs - nowEpochMs);

  bool isOverdue(int nowEpochMs) => isPending && (isLate || nowEpochMs >= dueAtEpochMs);

  String formattedRemaining(int nowEpochMs) {
    final remSec = (remainingMs(nowEpochMs) / 1000).ceil();
    final mins = (remSec ~/ 60).toString().padLeft(2, '0');
    final secs = (remSec % 60).toString().padLeft(2, '0');
    return '$mins:$secs';
  }

  factory RoundQuestion.fromJson(String docId, Map<String, dynamic> json) {
    return RoundQuestion(
      questionId: (json['questionId'] ?? docId).toString(),
      roundId: (json['roundId'] ?? '').toString(),
      questionDefId: (json['questionDefId'] ?? '').toString(),
      category: catalog_models.QuestionCategory.fromJson(
        (json['category'] ?? 'matching').toString(),
      ),
      title: (json['title'] ?? '').toString(),
      promptText: (json['promptText'] ?? '').toString(),
      askCountForDef: (json['askCountForDef'] as num?)?.toInt() ?? 1,
      status: RoundQuestionStatus.fromWire(json['status']?.toString()),
      answerModeRequested: (json['answerModeRequested'] ?? 'manual').toString(),
      askedByUid: (json['askedByUid'] ?? '').toString(),
      askedByName: (json['askedByName'] ?? 'Seeker').toString(),
      askedAtEpochMs: (json['askedAtEpochMs'] as num?)?.toInt() ?? 0,
      timeLimitSec: (json['timeLimitSec'] as num?)?.toInt() ?? 300,
      dueAtEpochMs: (json['dueAtEpochMs'] as num?)?.toInt() ?? 0,
      rewardDraw: (json['rewardDraw'] as num?)?.toInt() ?? 1,
      rewardKeep: (json['rewardKeep'] as num?)?.toInt() ?? 1,
      seekerInput: QuestionSeekerInput.fromJson(
        json['seekerInput'] is Map
            ? Map<String, dynamic>.from(json['seekerInput'] as Map)
            : null,
      ),
      answeredAtEpochMs: (json['answeredAtEpochMs'] as num?)?.toInt(),
      answerValue: json['answerValue']?.toString(),
      answerNote: json['answerNote']?.toString(),
      photoUrl: json['photoUrl']?.toString(),
      fromVaultId: json['fromVaultId']?.toString(),
      isLate: json['isLate'] == true,
      latePauseStartedAtEpochMs:
          (json['latePauseStartedAtEpochMs'] as num?)?.toInt(),
      cardRewardDraw: (json['cardRewardDraw'] as num?)?.toInt() ?? 0,
      cardRewardKeep: (json['cardRewardKeep'] as num?)?.toInt() ?? 0,
      updatedAtEpochMs: (json['updatedAtEpochMs'] as num?)?.toInt() ?? 0,
    );
  }
}

/// Pre-taken compressed photo saved by the Hider inside `hiderPrivate/vault`.
class VaultPhotoItem {
  const VaultPhotoItem({
    required this.vaultId,
    required this.label,
    this.questionDefId,
    required this.photoUrl,
    required this.storagePath,
    required this.capturedAtEpochMs,
  });

  final String vaultId;
  final String label;
  final String? questionDefId;
  final String photoUrl;
  final String storagePath;
  final int capturedAtEpochMs;

  factory VaultPhotoItem.fromJson(Map<String, dynamic> json) {
    return VaultPhotoItem(
      vaultId: (json['vaultId'] ?? '').toString(),
      label: (json['label'] ?? 'Vault Photo').toString(),
      questionDefId: json['questionDefId']?.toString(),
      photoUrl: (json['photoUrl'] ?? '').toString(),
      storagePath: (json['storagePath'] ?? '').toString(),
      capturedAtEpochMs: (json['capturedAtEpochMs'] as num?)?.toInt() ?? 0,
    );
  }
}
