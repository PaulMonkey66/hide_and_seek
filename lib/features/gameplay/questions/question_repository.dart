import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/models/question_def.dart';
import '../../../core/models/round_question.dart';
import 'photo_picker_service.dart';

/// Repository for Step 14 Q&A streams, photo uploads, timers & Pre-Taken Vault.
abstract class QuestionRepository {
  Stream<List<RoundQuestion>> watchRoundQuestions(String gameId, String roundId);

  Stream<List<VaultPhotoItem>> watchHiderVault(String gameId, String roundId);

  Stream<HiderQuestionEval?> watchHiderQuestionEval(
    String gameId,
    String roundId,
    String questionId,
  );

  Future<({String downloadUrl, String storagePath})> uploadQuestionPhoto({
    required String gameId,
    required String roundId,
    required Uint8List bytes,
    required String folder,
  });

  Future<String> askQuestion({
    required String gameId,
    required QuestionDef def,
    required String promptText,
    required String answerModeRequested,
    required QuestionSeekerInput seekerInput,
    int? devTimeLimitSec,
  });

  Future<void> answerQuestion({
    required String gameId,
    required String questionId,
    required String answerValue,
    String? answerNote,
    String? photoUrl,
    String? fromVaultId,
    bool cannotAnswer = false,
  });

  Future<bool> checkTimeout({
    required String gameId,
    String? questionId,
  });

  Future<String> saveVaultPhoto({
    required String gameId,
    required String label,
    String? questionDefId,
    required String photoUrl,
    required String storagePath,
  });

  Future<void> deleteVaultPhoto({
    required String gameId,
    required String vaultId,
  });

  Future<void> evaluateQuestionNow({
    required String gameId,
    required String questionId,
  });

  Future<void> holdAutoSend({
    required String gameId,
    required String questionId,
  });

  Future<bool> commitAutoSend({
    required String gameId,
    required String questionId,
  });

  Future<void> lieTricksterAnswer({
    required String gameId,
    required String questionId,
    required String answerValue,
    String? answerNote,
  });

  Future<void> devSetTricksterCharges({
    required String gameId,
    required int charges,
  });

  Future<void> recomputeCutdown({required String gameId});
}

/// Production Firestore + Cloud Storage + `questionAction` callable repository.
class FirebaseQuestionRepository implements QuestionRepository {
  FirebaseQuestionRepository({
    FirebaseFirestore? firestore,
    FirebaseFunctions? functions,
    FirebaseStorage? storage,
  }) : _firestore = firestore,
       _functions = functions,
       _storage = storage;

  final FirebaseFirestore? _firestore;
  final FirebaseFunctions? _functions;
  final FirebaseStorage? _storage;

  FirebaseFirestore get _db => _firestore ?? FirebaseFirestore.instance;

  FirebaseFunctions get _fn =>
      _functions ?? FirebaseFunctions.instanceFor(region: 'us-central1');

  FirebaseStorage get _store => _storage ?? FirebaseStorage.instance;

  Future<Map<String, dynamic>> _callAction(Map<String, dynamic> payload) async {
    final result = await _fn
        .httpsCallable('questionAction')
        .call<Map<String, dynamic>>(payload);
    return Map<String, dynamic>.from(result.data);
  }

  @override
  Stream<List<RoundQuestion>> watchRoundQuestions(
    String gameId,
    String roundId,
  ) {
    if (gameId.isEmpty || roundId.isEmpty) {
      return Stream<List<RoundQuestion>>.value(const <RoundQuestion>[]);
    }
    return _db
        .collection('games')
        .doc(gameId)
        .collection('rounds')
        .doc(roundId)
        .collection('questions')
        .orderBy('askedAtEpochMs', descending: true)
        .snapshots()
        .map(
          (snap) => snap.docs
              .map((d) => RoundQuestion.fromJson(d.id, d.data()))
              .toList(),
        );
  }

  @override
  Stream<List<VaultPhotoItem>> watchHiderVault(String gameId, String roundId) {
    if (gameId.isEmpty || roundId.isEmpty) {
      return Stream<List<VaultPhotoItem>>.value(const <VaultPhotoItem>[]);
    }
    return _db
        .collection('games')
        .doc(gameId)
        .collection('rounds')
        .doc(roundId)
        .collection('hiderPrivate')
        .doc('vault')
        .snapshots()
        .map((doc) {
          final raw = doc.data()?['items'];
          if (!doc.exists || raw is! List) return const <VaultPhotoItem>[];
          return raw
              .whereType<Map>()
              .map(
                (m) => VaultPhotoItem.fromJson(Map<String, dynamic>.from(m)),
              )
              .toList();
        });
  }

  @override
  Stream<HiderQuestionEval?> watchHiderQuestionEval(
    String gameId,
    String roundId,
    String questionId,
  ) {
    if (gameId.isEmpty || roundId.isEmpty || questionId.isEmpty) {
      return Stream<HiderQuestionEval?>.value(null);
    }
    return _db
        .collection('games')
        .doc(gameId)
        .collection('rounds')
        .doc(roundId)
        .collection('hiderPrivate')
        .doc('eval_$questionId')
        .snapshots()
        .map((doc) {
          final data = doc.data();
          if (!doc.exists || data == null) return null;
          return HiderQuestionEval.fromJson(data);
        });
  }

  @override
  Future<({String downloadUrl, String storagePath})> uploadQuestionPhoto({
    required String gameId,
    required String roundId,
    required Uint8List bytes,
    required String folder,
  }) async {
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    final storagePath = 'games/$gameId/$folder/${roundId}_$nowMs.jpg';
    final ref = _store.ref(storagePath);
    await ref.putData(
      bytes,
      SettableMetadata(contentType: 'image/jpeg'),
    );
    final url = await ref.getDownloadURL();
    return (downloadUrl: url, storagePath: storagePath);
  }

  @override
  Future<String> askQuestion({
    required String gameId,
    required QuestionDef def,
    required String promptText,
    required String answerModeRequested,
    required QuestionSeekerInput seekerInput,
    int? devTimeLimitSec,
  }) async {
    final data = await _callAction({
      'gameId': gameId,
      'action': 'ask_question',
      'questionDefId': def.id,
      'category': def.category.jsonValue,
      'title': def.title,
      'promptText': promptText,
      'rewardDraw': def.rewardDraw,
      'rewardKeep': def.rewardKeep,
      'answerModeRequested': answerModeRequested,
      'seekerInput': seekerInput.toJson(),
      'devTimeLimitSec': ?devTimeLimitSec,
    });
    return (data['questionId'] ?? '').toString();
  }

  @override
  Future<void> answerQuestion({
    required String gameId,
    required String questionId,
    required String answerValue,
    String? answerNote,
    String? photoUrl,
    String? fromVaultId,
    bool cannotAnswer = false,
  }) async {
    await _callAction({
      'gameId': gameId,
      'action': 'answer_question',
      'questionId': questionId,
      'answerValue': answerValue,
      'answerNote': ?answerNote,
      'photoUrl': ?photoUrl,
      'fromVaultId': ?fromVaultId,
      'cannotAnswer': cannotAnswer,
    });
  }

  @override
  Future<bool> checkTimeout({required String gameId, String? questionId}) async {
    final data = await _callAction({
      'gameId': gameId,
      'action': 'check_timeout',
      'questionId': ?questionId,
    });
    return data['timedOut'] == true;
  }

  @override
  Future<String> saveVaultPhoto({
    required String gameId,
    required String label,
    String? questionDefId,
    required String photoUrl,
    required String storagePath,
  }) async {
    final data = await _callAction({
      'gameId': gameId,
      'action': 'save_vault_photo',
      'label': label,
      'questionDefId': ?questionDefId,
      'photoUrl': photoUrl,
      'storagePath': storagePath,
    });
    return (data['vaultId'] ?? '').toString();
  }

  @override
  Future<void> deleteVaultPhoto({
    required String gameId,
    required String vaultId,
  }) async {
    await _callAction({
      'gameId': gameId,
      'action': 'delete_vault_photo',
      'vaultId': vaultId,
    });
  }

  @override
  Future<void> evaluateQuestionNow({
    required String gameId,
    required String questionId,
  }) async {
    await _callAction({
      'gameId': gameId,
      'action': 'evaluate_question_now',
      'questionId': questionId,
    });
  }

  @override
  Future<void> holdAutoSend({
    required String gameId,
    required String questionId,
  }) async {
    await _callAction({
      'gameId': gameId,
      'action': 'hold_auto_send',
      'questionId': questionId,
    });
  }

  @override
  Future<bool> commitAutoSend({
    required String gameId,
    required String questionId,
  }) async {
    final data = await _callAction({
      'gameId': gameId,
      'action': 'commit_auto_send',
      'questionId': questionId,
    });
    return data['committed'] == true || data['alreadyCommitted'] == true;
  }

  @override
  Future<void> lieTricksterAnswer({
    required String gameId,
    required String questionId,
    required String answerValue,
    String? answerNote,
  }) async {
    await _callAction({
      'gameId': gameId,
      'action': 'lie_trickster_answer',
      'questionId': questionId,
      'answerValue': answerValue,
      'answerNote': ?answerNote,
    });
  }

  @override
  Future<void> devSetTricksterCharges({
    required String gameId,
    required int charges,
  }) async {
    await _callAction({
      'gameId': gameId,
      'action': 'dev_set_trickster',
      'charges': charges,
    });
  }

  @override
  Future<void> recomputeCutdown({required String gameId}) async {
    await _callAction({
      'gameId': gameId,
      'action': 'recompute_cutdown',
    });
  }
}

final photoPickerServiceProvider = Provider<PhotoPickerService>(
  (ref) => DevicePhotoPickerService(),
);

final questionRepositoryProvider = Provider<QuestionRepository>(
  (ref) => FirebaseQuestionRepository(),
);

typedef RoundQuestionsKey = ({String gameId, String roundId});

final roundQuestionsProvider =
    StreamProvider.family<List<RoundQuestion>, RoundQuestionsKey>((ref, key) {
      return ref
          .watch(questionRepositoryProvider)
          .watchRoundQuestions(key.gameId, key.roundId);
    });

typedef HiderVaultKey = ({String gameId, String roundId, bool isHider});

final hiderVaultProvider =
    StreamProvider.family<List<VaultPhotoItem>, HiderVaultKey>((ref, key) {
      if (!key.isHider) {
        return Stream<List<VaultPhotoItem>>.value(const <VaultPhotoItem>[]);
      }
      return ref
          .watch(questionRepositoryProvider)
          .watchHiderVault(key.gameId, key.roundId);
    });

typedef HiderEvalKey = ({
  String gameId,
  String roundId,
  String questionId,
  bool isHider,
});

final hiderQuestionEvalProvider =
    StreamProvider.family<HiderQuestionEval?, HiderEvalKey>((ref, key) {
      if (!key.isHider || key.questionId.isEmpty) {
        return Stream<HiderQuestionEval?>.value(null);
      }
      return ref
          .watch(questionRepositoryProvider)
          .watchHiderQuestionEval(key.gameId, key.roundId, key.questionId);
    });
