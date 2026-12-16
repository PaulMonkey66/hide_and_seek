import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../app/design_tokens.dart';
import '../../../core/models/question_def.dart';
import '../../../core/models/round_question.dart';
import '../../reference/reference_repository.dart';
import 'photo_picker_service.dart';
import 'question_repository.dart';

/// Opens the Hider-only Pre-Taken Photo Vault modal.
/// When [pickMode] is true, tapping a saved photo returns that [VaultPhotoItem].
Future<VaultPhotoItem?> showPhotoVaultSheet(
  BuildContext context, {
  required String gameId,
  required String roundId,
  bool pickMode = false,
  String? suggestedQuestionDefId,
}) {
  return showModalBottomSheet<VaultPhotoItem>(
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
      child: PhotoVaultSheetBody(
        gameId: gameId,
        roundId: roundId,
        pickMode: pickMode,
        suggestedQuestionDefId: suggestedQuestionDefId,
      ),
    ),
  );
}

class PhotoVaultSheetBody extends ConsumerStatefulWidget {
  const PhotoVaultSheetBody({
    super.key,
    required this.gameId,
    required this.roundId,
    this.pickMode = false,
    this.suggestedQuestionDefId,
  });

  final String gameId;
  final String roundId;
  final bool pickMode;
  final String? suggestedQuestionDefId;

  @override
  ConsumerState<PhotoVaultSheetBody> createState() =>
      _PhotoVaultSheetBodyState();
}

class _PhotoVaultSheetBodyState extends ConsumerState<PhotoVaultSheetBody> {
  final TextEditingController _labelCtrl = TextEditingController();
  String? _selectedDefId;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _selectedDefId = widget.suggestedQuestionDefId;
  }

  @override
  void dispose() {
    _labelCtrl.dispose();
    super.dispose();
  }

  Future<void> _captureAndSave(
    PhotoPickSource source,
    List<QuestionDef> photoQuestions,
  ) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final picker = ref.read(photoPickerServiceProvider);
      final picked = await picker.pickCompressedPhoto(source);
      if (picked == null || !mounted) {
        if (mounted) setState(() => _busy = false);
        return;
      }

      String? matchedTitle;
      if (_selectedDefId != null) {
        for (final q in photoQuestions) {
          if (q.id == _selectedDefId) {
            matchedTitle = q.title;
            break;
          }
        }
      }
      final label = _labelCtrl.text.trim().isNotEmpty
          ? _labelCtrl.text.trim()
          : (matchedTitle ?? 'Pre-Taken Photo');

      final repo = ref.read(questionRepositoryProvider);
      final uploaded = await repo.uploadQuestionPhoto(
        gameId: widget.gameId,
        roundId: widget.roundId,
        bytes: picked.bytes,
        folder: 'vault',
      );
      await repo.saveVaultPhoto(
        gameId: widget.gameId,
        label: label,
        questionDefId: _selectedDefId,
        photoUrl: uploaded.downloadUrl,
        storagePath: uploaded.storagePath,
      );
      _labelCtrl.clear();
    } catch (e) {
      if (mounted) {
        setState(() => _error = e.toString().replaceFirst('Exception: ', ''));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _deleteItem(VaultPhotoItem item) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.read(questionRepositoryProvider).deleteVaultPhoto(
            gameId: widget.gameId,
            vaultId: item.vaultId,
          );
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final vaultAsync = ref.watch(
      hiderVaultProvider((
        gameId: widget.gameId,
        roundId: widget.roundId,
        isHider: true,
      )),
    );
    final catalog = ref.watch(gameCatalogProvider).valueOrNull;
    final photoQuestions = catalog?.questionsForCategory(QuestionCategory.photos) ??
        const <QuestionDef>[];

    return Padding(
      padding: EdgeInsets.fromLTRB(
        16,
        14,
        16,
        16 + MediaQuery.of(context).viewInsets.bottom,
      ),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.85,
        ),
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
                    color: JetLagColors.photosSkyBlue,
                    borderRadius: BorderRadius.circular(JetLagRadii.tileRadius),
                  ),
                  child: Text(
                    'HIDER PHOTO VAULT',
                    style: GoogleFonts.montserrat(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.7,
                      color: JetLagColors.cardPureWhite,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    widget.pickMode
                        ? 'Tap a saved photo to answer'
                        : 'Private stash for instant replies',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.close),
                ),
              ],
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _labelCtrl,
              decoration: InputDecoration(
                isDense: true,
                labelText: 'Photo Label (optional)',
                hintText: 'e.g., Tallest building from Lonsdale Quay',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(JetLagRadii.tileRadius),
                ),
              ),
            ),
            if (photoQuestions.isNotEmpty) ...[
              const SizedBox(height: 8),
              DropdownButtonFormField<String?>(
                initialValue: photoQuestions.any((q) => q.id == _selectedDefId)
                    ? _selectedDefId
                    : null,
                isExpanded: true,
                isDense: true,
                decoration: InputDecoration(
                  labelText: 'Tag to Photo Prompt (optional)',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(JetLagRadii.tileRadius),
                  ),
                ),
                items: [
                  const DropdownMenuItem<String?>(
                    value: null,
                    child: Text('General / Unassigned'),
                  ),
                  for (final q in photoQuestions)
                    DropdownMenuItem<String?>(
                      value: q.id,
                      child: Text(q.title, overflow: TextOverflow.ellipsis),
                    ),
                ],
                onChanged: (v) => setState(() => _selectedDefId = v),
              ),
            ],
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: FilledButton.icon(
                    onPressed: _busy
                        ? null
                        : () => _captureAndSave(
                              PhotoPickSource.camera,
                              photoQuestions,
                            ),
                    style: FilledButton.styleFrom(
                      backgroundColor: JetLagColors.midnightNavy,
                      foregroundColor: JetLagColors.cardPureWhite,
                    ),
                    icon: const Icon(Icons.camera_alt_outlined, size: 17),
                    label: const Text('Take & Save'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _busy
                        ? null
                        : () => _captureAndSave(
                              PhotoPickSource.gallery,
                              photoQuestions,
                            ),
                    icon: const Icon(Icons.photo_library_outlined, size: 17),
                    label: const Text('Import Gallery'),
                  ),
                ),
              ],
            ),
            if (_busy)
              const Padding(
                padding: EdgeInsets.only(top: 8),
                child: LinearProgressIndicator(minHeight: 3),
              ),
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
            const SizedBox(height: 10),
            Flexible(
              child: vaultAsync.when(
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (err, _) => Text('Failed to load Vault: $err'),
                data: (items) {
                  if (items.isEmpty) {
                    return Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: JetLagColors.cardPureWhite,
                        borderRadius: BorderRadius.circular(
                          JetLagRadii.tileRadius,
                        ),
                        border: Border.all(
                          color: JetLagColors.midnightNavy.withValues(alpha: 0.12),
                        ),
                      ),
                      child: const Text(
                        'No pre-taken photos saved yet.\nWalk around your hiding zone before Endgame and snap station, street, tree, or park shots so you can answer in 1 tap later!',
                        style: TextStyle(fontSize: 12.5, height: 1.35),
                      ),
                    );
                  }
                  return GridView.builder(
                    shrinkWrap: true,
                    gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                      maxCrossAxisExtent: 190,
                      crossAxisSpacing: 8,
                      mainAxisSpacing: 8,
                      childAspectRatio: 0.92,
                    ),
                    itemCount: items.length,
                    itemBuilder: (context, index) {
                      final item = items[index];
                      return InkWell(
                        borderRadius: BorderRadius.circular(
                          JetLagRadii.tileRadius,
                        ),
                        onTap: widget.pickMode
                            ? () => Navigator.of(context).pop(item)
                            : null,
                        child: Container(
                          decoration: BoxDecoration(
                            color: JetLagColors.cardPureWhite,
                            borderRadius: BorderRadius.circular(
                              JetLagRadii.tileRadius,
                            ),
                            border: Border.all(
                              color: JetLagColors.midnightNavy.withValues(
                                alpha: 0.16,
                              ),
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Expanded(
                                child: ClipRRect(
                                  borderRadius: const BorderRadius.vertical(
                                    top: Radius.circular(6),
                                  ),
                                  child: Image.network(
                                    item.photoUrl,
                                    fit: BoxFit.cover,
                                    errorBuilder: (_, _, _) => Container(
                                      color: JetLagColors.trayOffWhite,
                                      alignment: Alignment.center,
                                      child: const Icon(
                                        Icons.photo_outlined,
                                        color: JetLagColors.midnightNavy,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              Padding(
                                padding: const EdgeInsets.fromLTRB(8, 5, 4, 5),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        item.label,
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                    IconButton(
                                      visualDensity: VisualDensity.compact,
                                      iconSize: 16,
                                      tooltip: 'Delete Vault Photo',
                                      onPressed: _busy
                                          ? null
                                          : () => _deleteItem(item),
                                      icon: const Icon(
                                        Icons.delete_outline,
                                        color: JetLagColors.signalRed,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
