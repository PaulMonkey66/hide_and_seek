import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../app/design_tokens.dart';
import '../../../core/models/question_def.dart';
import '../../../core/models/round_question.dart';
import '../../reference/reference_repository.dart';
import '../state/round_state_provider.dart';
import 'photo_picker_service.dart';
import 'photo_vault_sheet.dart';
import 'question_repository.dart';

/// Opens the Hider Answer Sheet for a live `pending` question.
Future<void> showHiderAnswerSheet(
  BuildContext context, {
  required String gameId,
  required RoundQuestion question,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: JetLagColors.trayOffWhite,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
    ),
    builder: (ctx) => SafeArea(
      top: false,
      left: false,
      right: false,
      bottom: true,
      child: HiderAnswerSheetBody(
        gameId: gameId,
        question: question,
      ),
    ),
  );
}

class HiderAnswerSheetBody extends ConsumerStatefulWidget {
  const HiderAnswerSheetBody({
    super.key,
    required this.gameId,
    required this.question,
  });

  final String gameId;
  final RoundQuestion question;

  @override
  ConsumerState<HiderAnswerSheetBody> createState() =>
      _HiderAnswerSheetBodyState();
}

class _HiderAnswerSheetBodyState extends ConsumerState<HiderAnswerSheetBody> {
  final TextEditingController _tentaclesPoiCtrl = TextEditingController();
  final TextEditingController _noteCtrl = TextEditingController();

  bool _busy = false;
  bool _timeoutTriggered = false;
  bool _autoCommitTriggered = false;
  bool _preferManualMode = false;
  String? _error;

  PickedPhotoBytes? _pickedPhoto;
  VaultPhotoItem? _selectedVaultItem;

  @override
  void dispose() {
    _tentaclesPoiCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  Future<void> _submitAnswer({
    required String answerValue,
    bool cannotAnswer = false,
  }) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final repo = ref.read(questionRepositoryProvider);
      String? photoUrl = _selectedVaultItem?.photoUrl;
      String? fromVaultId = _selectedVaultItem?.vaultId;

      if (!cannotAnswer && _pickedPhoto != null) {
        final uploaded = await repo.uploadQuestionPhoto(
          gameId: widget.gameId,
          roundId: widget.question.roundId,
          bytes: _pickedPhoto!.bytes,
          folder: 'media',
        );
        photoUrl = uploaded.downloadUrl;
        fromVaultId = null;
      }

      await repo.answerQuestion(
        gameId: widget.gameId,
        questionId: widget.question.questionId,
        answerValue: answerValue,
        answerNote: _noteCtrl.text.trim().isNotEmpty
            ? _noteCtrl.text.trim()
            : null,
        photoUrl: photoUrl,
        fromVaultId: fromVaultId,
        cannotAnswer: cannotAnswer,
      );
      if (mounted) Navigator.of(context).pop();
    } catch (e) {
      if (mounted) {
        setState(() => _error = e.toString().replaceFirst('Exception: ', ''));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _commitAutoSend(RoundQuestion q) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.read(questionRepositoryProvider).commitAutoSend(
            gameId: widget.gameId,
            questionId: q.questionId,
          );
      if (mounted) Navigator.of(context).pop();
    } catch (e) {
      if (mounted) {
        setState(() => _error = e.toString().replaceFirst('Exception: ', ''));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _holdAutoSend(RoundQuestion q) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.read(questionRepositoryProvider).holdAutoSend(
            gameId: widget.gameId,
            questionId: q.questionId,
          );
    } catch (e) {
      if (mounted) {
        setState(() => _error = e.toString().replaceFirst('Exception: ', ''));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _evaluateNow(RoundQuestion q) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
      _preferManualMode = false;
    });
    try {
      await ref.read(questionRepositoryProvider).evaluateQuestionNow(
            gameId: widget.gameId,
            questionId: q.questionId,
          );
    } catch (e) {
      if (mounted) {
        setState(() => _error = e.toString().replaceFirst('Exception: ', ''));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _lieTrickster(RoundQuestion q, String liedAnswer) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.read(questionRepositoryProvider).lieTricksterAnswer(
            gameId: widget.gameId,
            questionId: q.questionId,
            answerValue: liedAnswer,
            answerNote: _noteCtrl.text.trim().isNotEmpty
                ? _noteCtrl.text.trim()
                : null,
          );
      if (mounted) Navigator.of(context).pop();
    } catch (e) {
      if (mounted) {
        setState(() => _error = e.toString().replaceFirst('Exception: ', ''));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _showCardStubMessage(String cardName) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          '$cardName power-up activates in Steps 17–18 (Digital Deck & Card Effects).',
        ),
      ),
    );
  }

  Future<void> _pickPhoto(PhotoPickSource source) async {
    setState(() => _error = null);
    try {
      final picked = await ref
          .read(photoPickerServiceProvider)
          .pickCompressedPhoto(source);
      if (picked != null && mounted) {
        setState(() {
          _pickedPhoto = picked;
          _selectedVaultItem = null;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
    }
  }

  Future<void> _pickFromVault() async {
    final chosen = await showPhotoVaultSheet(
      context,
      gameId: widget.gameId,
      roundId: widget.question.roundId,
      pickMode: true,
      suggestedQuestionDefId: widget.question.questionDefId,
    );
    if (chosen != null && mounted) {
      setState(() {
        _selectedVaultItem = chosen;
        _pickedPhoto = null;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final serverOffsetMs =
        ref.watch(serverClockOffsetProvider).valueOrNull ?? 0;
    final localNowMs =
        ref.watch(clockTickEpochMsProvider).valueOrNull ??
        DateTime.now().millisecondsSinceEpoch;
    final serverNowMs = localNowMs + serverOffsetMs;

    final liveQuestions = ref
        .watch(
          roundQuestionsProvider((
            gameId: widget.gameId,
            roundId: widget.question.roundId,
          )),
        )
        .valueOrNull;
    final q = liveQuestions?.firstWhere(
          (item) => item.questionId == widget.question.questionId,
          orElse: () => widget.question,
        ) ??
        widget.question;

    final isOverdue = q.isOverdue(serverNowMs);
    if (q.isPending && isOverdue && !q.isLate && !_timeoutTriggered) {
      _timeoutTriggered = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        unawaited(
          ref
              .read(questionRepositoryProvider)
              .checkTimeout(
                gameId: widget.gameId,
                questionId: q.questionId,
              )
              .catchError((_) => false),
        );
      });
    }

    final catalog = ref.watch(gameCatalogProvider).valueOrNull;
    final evalAsync = ref.watch(
      hiderQuestionEvalProvider((
        gameId: widget.gameId,
        roundId: q.roundId,
        questionId: q.questionId,
        isHider: true,
      )),
    );
    final eval = evalAsync.valueOrNull;

    if (eval != null &&
        q.isPending &&
        eval.isAutoSendDue(serverNowMs) &&
        !_autoCommitTriggered &&
        !_busy) {
      _autoCommitTriggered = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        unawaited(_commitAutoSend(q));
      });
    }

    QuestionDef? def;
    if (catalog != null) {
      for (final d in catalog.questions) {
        if (d.id == q.questionDefId) {
          def = d;
          break;
        }
      }
    }

    final validAnswers = def?.validAnswers ??
        switch (q.category) {
          QuestionCategory.thermometer => const ['Hotter', 'Colder'],
          QuestionCategory.measuring => const ['Closer', 'Further', 'Null'],
          QuestionCategory.radar => const ['Yes', 'No'],
          QuestionCategory.tentacles => const [
              'Closest Place Name',
              'Not within reach',
            ],
          QuestionCategory.photos => const [
              'Photo',
              'I cannot answer the question',
            ],
          QuestionCategory.matching => const ['Yes', 'No', 'Null'],
        };

    final totalMs = q.timeLimitSec * 1000;
    final remMs = q.remainingMs(serverNowMs);
    final progress = totalMs > 0 ? (remMs / totalMs).clamp(0.0, 1.0) : 0.0;
    final hasPhotoReady = _pickedPhoto != null || _selectedVaultItem != null;

    return Padding(
      padding: EdgeInsets.fromLTRB(
        16,
        14,
        16,
        16 +
            math.max(
              MediaQuery.of(context).viewInsets.bottom,
              MediaQuery.of(context).padding.bottom,
            ),
      ),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: q.category.accentColor,
                    borderRadius: BorderRadius.circular(JetLagRadii.tileRadius),
                  ),
                  child: Text(
                    '${q.category.displayName} • ${q.askCountForDef}×',
                    style: GoogleFonts.montserrat(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.6,
                      color: q.category == QuestionCategory.thermometer
                          ? JetLagColors.midnightNavy
                          : JetLagColors.cardPureWhite,
                    ),
                  ),
                ),
                const Spacer(),
                IconButton(
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.close),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              q.title,
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
            ),
            const SizedBox(height: 4),
            Text(
              q.promptText,
              style: const TextStyle(fontSize: 13.5, height: 1.35),
            ),
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: isOverdue
                    ? JetLagColors.signalRed.withValues(alpha: 0.14)
                    : JetLagColors.cardPureWhite,
                borderRadius: BorderRadius.circular(JetLagRadii.tileRadius),
                border: Border.all(
                  color: isOverdue
                      ? JetLagColors.signalRed
                      : JetLagColors.midnightNavy.withValues(alpha: 0.16),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        isOverdue
                            ? Icons.pause_circle_filled
                            : Icons.timer_outlined,
                        size: 16,
                        color: isOverdue
                            ? JetLagColors.signalRed
                            : JetLagColors.midnightNavy,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          isOverdue
                              ? 'OVERDUE — HIDING CLOCK PAUSED (0 CARDS)'
                              : 'TIME LEFT: ${q.formattedRemaining(serverNowMs)}',
                          style: GoogleFonts.montserrat(
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            color: isOverdue
                                ? JetLagColors.signalRed
                                : JetLagColors.midnightNavy,
                          ),
                        ),
                      ),
                      if (!isOverdue)
                        Text(
                          'DRAW ${q.rewardDraw * q.askCountForDef}, KEEP ${q.rewardKeep * q.askCountForDef}',
                          style: GoogleFonts.montserrat(
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            color: JetLagColors.measuringGreen,
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: LinearProgressIndicator(
                      value: isOverdue ? 1.0 : progress,
                      minHeight: 6,
                      color: isOverdue
                          ? JetLagColors.signalRed
                          : q.category.accentColor,
                      backgroundColor: JetLagColors.midnightNavy.withValues(
                        alpha: 0.10,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            if (q.seekerInput.thermometerTraveledMeters != null) ...[
              const SizedBox(height: 8),
              _InfoChipBox(
                icon: Icons.thermostat,
                text:
                    'Seekers traveled ~${(q.seekerInput.thermometerTraveledMeters! / 1000).toStringAsFixed(2)} km between Start & End pins.',
              ),
            ],
            if (q.seekerInput.customDistanceValue != null) ...[
              const SizedBox(height: 8),
              _InfoChipBox(
                icon: Icons.radar,
                text:
                    'Custom Radar Distance: ${q.seekerInput.customDistanceValue} ${q.seekerInput.customDistanceUnit ?? "km"}',
              ),
            ],
            if (q.seekerInput.clarificationNote != null &&
                q.seekerInput.clarificationNote!.isNotEmpty) ...[
              const SizedBox(height: 8),
              _InfoChipBox(
                icon: Icons.notes,
                text: 'Seeker Note: ${q.seekerInput.clarificationNote!}',
              ),
            ],
            if (q.seekerInput.transitLinePhotoUrl != null) ...[
              const SizedBox(height: 8),
              ClipRRect(
                borderRadius: BorderRadius.circular(JetLagRadii.tileRadius),
                child: SizedBox(
                  height: 110,
                  width: double.infinity,
                  child: Image.network(
                    q.seekerInput.transitLinePhotoUrl!,
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) => Container(
                      color: JetLagColors.cardPureWhite,
                      alignment: Alignment.center,
                      child: const Text('Transit line screenshot attached'),
                    ),
                  ),
                ),
              ),
            ],
            const SizedBox(height: 12),
            if (!q.isPending) ...[
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: JetLagColors.cardPureWhite,
                  borderRadius: BorderRadius.circular(JetLagRadii.tileRadius),
                  border: Border.all(
                    color: JetLagColors.midnightNavy.withValues(alpha: 0.2),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'QUESTION ${q.status.badgeLabel}',
                      style: GoogleFonts.montserrat(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.6,
                        color: JetLagColors.midnightNavy,
                      ),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'This question is closed because the round ended or it was already answered.',
                      style: TextStyle(fontSize: 12.5),
                    ),
                    const SizedBox(height: 10),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton(
                        onPressed: () => Navigator.of(context).pop(),
                        style: FilledButton.styleFrom(
                          backgroundColor: JetLagColors.midnightNavy,
                          foregroundColor: JetLagColors.cardPureWhite,
                        ),
                        child: const Text('Close'),
                      ),
                    ),
                  ],
                ),
              ),
            ] else ...[
              if (eval != null && !_preferManualMode) ...[
                _AutoEvalReactionCard(
                  question: q,
                  eval: eval,
                  serverNowMs: serverNowMs,
                  validAnswers: validAnswers,
                  tentaclesController: _tentaclesPoiCtrl,
                  busy: _busy,
                  onSendNow: () => _commitAutoSend(q),
                  onHold: () => _holdAutoSend(q),
                  onEvaluateNow: () => _evaluateNow(q),
                  onPreferManual: () =>
                      setState(() => _preferManualMode = true),
                  onLieTrickster: (ans) => _lieTrickster(q, ans),
                  onCardStub: _showCardStubMessage,
                ),
                const SizedBox(height: 12),
              ],
              if (q.category == QuestionCategory.photos) ...[
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    FilledButton.icon(
                      onPressed: _busy
                          ? null
                          : () => _pickPhoto(PhotoPickSource.camera),
                      style: FilledButton.styleFrom(
                        backgroundColor: JetLagColors.midnightNavy,
                        foregroundColor: JetLagColors.cardPureWhite,
                      ),
                      icon: const Icon(Icons.camera_alt_outlined, size: 17),
                      label: const Text('Take Photo'),
                    ),
                    OutlinedButton.icon(
                      onPressed: _busy
                          ? null
                          : () => _pickPhoto(PhotoPickSource.gallery),
                      icon: const Icon(Icons.photo_library_outlined, size: 17),
                      label: const Text('Gallery'),
                    ),
                    OutlinedButton.icon(
                      onPressed: _busy ? null : _pickFromVault,
                      icon: const Icon(
                        Icons.collections_bookmark_outlined,
                        size: 17,
                      ),
                      label: const Text('Pre-Taken Vault'),
                    ),
                  ],
                ),
                if (hasPhotoReady) ...[
                  const SizedBox(height: 10),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(JetLagRadii.tileRadius),
                    child: SizedBox(
                      height: 160,
                      width: double.infinity,
                      child: _pickedPhoto != null
                          ? Image.memory(
                              Uint8List.fromList(_pickedPhoto!.bytes),
                              fit: BoxFit.cover,
                            )
                          : Image.network(
                              _selectedVaultItem!.photoUrl,
                              fit: BoxFit.cover,
                              errorBuilder: (_, _, _) => Container(
                                color: JetLagColors.cardPureWhite,
                                alignment: Alignment.center,
                                child: Text(
                                  'Vault Photo: ${_selectedVaultItem!.label}',
                                ),
                              ),
                            ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: _busy
                          ? null
                          : () => _submitAnswer(
                              answerValue: _selectedVaultItem != null
                                  ? 'Photo (${_selectedVaultItem!.label})'
                                  : 'Photo Sent',
                            ),
                      style: FilledButton.styleFrom(
                        backgroundColor: JetLagColors.photosSkyBlue,
                        foregroundColor: JetLagColors.cardPureWhite,
                      ),
                      icon: const Icon(Icons.send, size: 17),
                      label: const Text('Send Photo Answer'),
                    ),
                  ),
                ],
              ] else if (q.category == QuestionCategory.tentacles) ...[
                TextField(
                  controller: _tentaclesPoiCtrl,
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(
                    labelText: 'Closest POI Name',
                    hintText: 'e.g., Polygon Gallery / Burnaby Hospital',
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(
                        JetLagRadii.tileRadius,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    FilledButton(
                      onPressed:
                          _busy || _tentaclesPoiCtrl.text.trim().isEmpty
                          ? null
                          : () => _submitAnswer(
                              answerValue: _tentaclesPoiCtrl.text.trim(),
                            ),
                      child: const Text('Submit Closest POI'),
                    ),
                    OutlinedButton(
                      onPressed: _busy
                          ? null
                          : () => _submitAnswer(
                              answerValue: 'Not within reach',
                            ),
                      child: const Text('Not within reach'),
                    ),
                  ],
                ),
              ] else ...[
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final ans in validAnswers)
                      FilledButton(
                        onPressed: _busy
                            ? null
                            : () => _submitAnswer(answerValue: ans),
                        style: FilledButton.styleFrom(
                          backgroundColor:
                              ans.toLowerCase() == 'yes' ||
                                  ans.toLowerCase() == 'closer' ||
                                  ans.toLowerCase() == 'hotter'
                              ? JetLagColors.measuringGreen
                              : ans.toLowerCase() == 'null'
                              ? JetLagColors.midnightNavy
                              : JetLagColors.signalRed,
                          foregroundColor: JetLagColors.cardPureWhite,
                        ),
                        child: Text(ans),
                      ),
                  ],
                ),
              ],
              const SizedBox(height: 10),
              TextField(
                controller: _noteCtrl,
                decoration: InputDecoration(
                  isDense: true,
                  labelText: 'Optional Clarification Note',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(JetLagRadii.tileRadius),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                child: TextButton.icon(
                  onPressed: _busy
                      ? null
                      : () => _submitAnswer(
                          answerValue: 'I cannot answer the question',
                          cannotAnswer: true,
                        ),
                  style: TextButton.styleFrom(
                    foregroundColor: JetLagColors.signalRed,
                  ),
                  icon: const Icon(Icons.block, size: 17),
                  label: const Text('I Cannot Answer (Endgame / Out of Bounds)'),
                ),
              ),
            ],
            if (_busy) const LinearProgressIndicator(minHeight: 3),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  _error!,
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: JetLagColors.signalRed,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _InfoChipBox extends StatelessWidget {
  const _InfoChipBox({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: JetLagColors.cardPureWhite,
        borderRadius: BorderRadius.circular(JetLagRadii.tileRadius),
        border: Border.all(
          color: JetLagColors.midnightNavy.withValues(alpha: 0.14),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 15, color: JetLagColors.midnightNavy),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }
}

class _AutoEvalReactionCard extends StatelessWidget {
  const _AutoEvalReactionCard({
    required this.question,
    required this.eval,
    required this.serverNowMs,
    required this.validAnswers,
    required this.tentaclesController,
    required this.busy,
    required this.onSendNow,
    required this.onHold,
    required this.onEvaluateNow,
    required this.onPreferManual,
    required this.onLieTrickster,
    required this.onCardStub,
  });

  final RoundQuestion question;
  final HiderQuestionEval eval;
  final int serverNowMs;
  final List<String> validAnswers;
  final TextEditingController tentaclesController;
  final bool busy;
  final VoidCallback onSendNow;
  final VoidCallback onHold;
  final VoidCallback onEvaluateNow;
  final VoidCallback onPreferManual;
  final ValueChanged<String> onLieTrickster;
  final ValueChanged<String> onCardStub;

  @override
  Widget build(BuildContext context) {
    if (eval.status == HiderEvalStatus.awaitingModeChoice) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: JetLagColors.cardPureWhite,
          borderRadius: BorderRadius.circular(JetLagRadii.tileRadius),
          border: Border.all(color: JetLagColors.midnightNavy, width: 1.5),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'ASK EACH QUESTION — CHOOSE REPLY MODE',
              style: GoogleFonts.montserrat(
                fontSize: 10.5,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.6,
                color: JetLagColors.midnightNavy,
              ),
            ),
            const SizedBox(height: 6),
            const Text(
              'Calculate the answer automatically using server GPS/boundaries, or answer manually below.',
              style: TextStyle(fontSize: 12.5, height: 1.3),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                FilledButton.icon(
                  onPressed: busy ? null : onEvaluateNow,
                  style: FilledButton.styleFrom(
                    backgroundColor: JetLagColors.midnightNavy,
                    foregroundColor: JetLagColors.cardPureWhite,
                  ),
                  icon: const Icon(Icons.auto_awesome, size: 16),
                  label: const Text('Auto-Compute Clue'),
                ),
                OutlinedButton(
                  onPressed: busy ? null : onPreferManual,
                  child: const Text('Answer Manually'),
                ),
              ],
            ),
          ],
        ),
      );
    }

    if (eval.status == HiderEvalStatus.fallbackManual) {
      return _InfoChipBox(
        icon: Icons.edit_location_alt_outlined,
        text:
            eval.summary ??
            'Auto-evaluation inconclusive — please submit your answer manually below.',
      );
    }

    final isTrickster = eval.status == HiderEvalStatus.tricksterPaused;
    final isReaction = eval.status == HiderEvalStatus.pendingReaction;
    final borderColor = isTrickster
        ? JetLagColors.expansionPurple
        : isReaction
        ? JetLagColors.measuringGreen
        : JetLagColors.midnightNavy;

    final lieOptions = validAnswers
        .where(
          (a) =>
              a.toLowerCase() != 'i cannot answer the question' &&
              a.toLowerCase() != (eval.calculatedAnswer ?? '').toLowerCase(),
        )
        .toList();

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: borderColor.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(JetLagRadii.tileRadius),
        border: Border.all(color: borderColor, width: 1.6),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                isTrickster
                    ? Icons.theater_comedy_outlined
                    : isReaction
                    ? Icons.bolt
                    : Icons.auto_awesome,
                size: 16,
                color: borderColor,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  isTrickster
                      ? 'TRICKSTER GUARD — AUTO-SEND PAUSED'
                      : isReaction
                      ? (eval.isHeldByHider
                            ? 'HELD — AUTO-SENDING IN ${eval.formattedAutoSendRemaining(serverNowMs)}'
                            : 'AUTO-SENDING IN ${eval.formattedAutoSendRemaining(serverNowMs)}')
                      : 'AUTO-SUGGESTED ANSWER',
                  style: GoogleFonts.montserrat(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.6,
                    fontFeatures: const [FontFeature.tabularFigures()],
                    color: borderColor,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'Calculated: ${eval.calculatedAnswer ?? "..."}',
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                  color: JetLagColors.midnightNavy,
                ),
          ),
          if (eval.summary != null && eval.summary!.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              eval.summary!,
              style: const TextStyle(fontSize: 12, height: 1.35),
            ),
          ],
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              FilledButton.icon(
                onPressed: busy ? null : onSendNow,
                style: FilledButton.styleFrom(
                  backgroundColor: isTrickster
                      ? JetLagColors.measuringGreen
                      : JetLagColors.midnightNavy,
                  foregroundColor: JetLagColors.cardPureWhite,
                ),
                icon: const Icon(Icons.send, size: 15),
                label: Text(
                  isTrickster
                      ? 'Confirm Truth (${eval.calculatedAnswer ?? ""})'
                      : isReaction
                      ? 'Send Now'
                      : 'Confirm & Send',
                ),
              ),
              if (isReaction && !eval.isHeldByHider)
                OutlinedButton.icon(
                  onPressed: busy ? null : onHold,
                  icon: const Icon(Icons.pause_circle_outline, size: 16),
                  label: const Text('Hold (4:55)'),
                ),
              OutlinedButton(
                onPressed: busy ? null : onPreferManual,
                child: const Text('Override Manual'),
              ),
            ],
          ),
          if (isTrickster) ...[
            const SizedBox(height: 10),
            Text(
              'CURSE OF THE TRICKSTER — SEND FALSE CLUE INSTEAD:',
              style: GoogleFonts.montserrat(
                fontSize: 9.5,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.6,
                color: JetLagColors.expansionPurple,
              ),
            ),
            const SizedBox(height: 6),
            if (question.category == QuestionCategory.tentacles)
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  FilledButton.icon(
                    onPressed: busy || tentaclesController.text.trim().isEmpty
                        ? null
                        : () => onLieTrickster(tentaclesController.text.trim()),
                    style: FilledButton.styleFrom(
                      backgroundColor: JetLagColors.expansionPurple,
                      foregroundColor: JetLagColors.cardPureWhite,
                    ),
                    icon: const Icon(Icons.masks, size: 15),
                    label: const Text('Lie (Use Text Below)'),
                  ),
                  if ((eval.calculatedAnswer ?? '') != 'Not within reach')
                    OutlinedButton(
                      onPressed: busy
                          ? null
                          : () => onLieTrickster('Not within reach'),
                      child: const Text('Lie: Not within reach'),
                    ),
                ],
              )
            else
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final alt in lieOptions)
                    FilledButton.icon(
                      onPressed: busy ? null : () => onLieTrickster(alt),
                      style: FilledButton.styleFrom(
                        backgroundColor: JetLagColors.expansionPurple,
                        foregroundColor: JetLagColors.cardPureWhite,
                      ),
                      icon: const Icon(Icons.masks, size: 15),
                      label: Text('Lie: $alt'),
                    ),
                ],
              ),
          ],
          if (isReaction) ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                ActionChip(
                  avatar: const Icon(Icons.block_outlined, size: 14),
                  label: const Text('Veto'),
                  onPressed: () => onCardStub('Veto'),
                ),
                ActionChip(
                  avatar: const Icon(Icons.shuffle, size: 14),
                  label: const Text('Randomize'),
                  onPressed: () => onCardStub('Randomize'),
                ),
                ActionChip(
                  avatar: const Icon(Icons.psychology_alt_outlined, size: 14),
                  label: const Text('Drained Brain'),
                  onPressed: () => onCardStub('Drained Brain'),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
