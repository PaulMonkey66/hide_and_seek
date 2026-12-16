import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

import '../../../app/design_tokens.dart';
import '../../../core/models/game_session.dart' as session_models;
import '../../../core/models/question_def.dart';
import '../../../core/models/round_question.dart';
import '../../../core/models/transit_data.dart';
import '../location/location_service.dart';
import '../map/what_if_preview_overlay.dart';
import 'answer_mode_selector.dart';
import 'photo_picker_service.dart';
import 'question_repository.dart';

/// Opens the Seeker Question Confirmation & Parameter Input Sheet.
Future<bool?> showAskQuestionSheet(
  BuildContext context, {
  required session_models.GameSession session,
  required String roundId,
  required QuestionDef def,
  required int askCountForDef,
  required bool canAsk,
  required bool isDevMode,
  LatLng? liveSeekerLatLng,
  List<TransitHub> remainingStations = const <TransitHub>[],
}) {
  return showModalBottomSheet<bool>(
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
      child: AskQuestionSheetBody(
        session: session,
        roundId: roundId,
        def: def,
        askCountForDef: askCountForDef,
        canAsk: canAsk,
        isDevMode: isDevMode,
        liveSeekerLatLng: liveSeekerLatLng,
        remainingStations: remainingStations,
      ),
    ),
  );
}

class AskQuestionSheetBody extends ConsumerStatefulWidget {
  const AskQuestionSheetBody({
    super.key,
    required this.session,
    required this.roundId,
    required this.def,
    required this.askCountForDef,
    required this.canAsk,
    required this.isDevMode,
    this.liveSeekerLatLng,
    this.remainingStations = const <TransitHub>[],
  });

  final session_models.GameSession session;
  final String roundId;
  final QuestionDef def;
  final int askCountForDef;
  final bool canAsk;
  final bool isDevMode;
  final LatLng? liveSeekerLatLng;
  final List<TransitHub> remainingStations;

  @override
  ConsumerState<AskQuestionSheetBody> createState() =>
      _AskQuestionSheetBodyState();
}

class _AskQuestionSheetBodyState extends ConsumerState<AskQuestionSheetBody> {
  final TextEditingController _customDistCtrl = TextEditingController(text: '3');
  final TextEditingController _noteCtrl = TextEditingController();

  String _customUnit = 'km';
  late session_models.AnsweringMode _selectedMode;
  bool _useQuickDevTimer = false;
  bool _busy = false;
  String? _error;

  LatLng? _thermStart;
  int? _thermStartEpochMs;
  LatLng? _thermEnd;

  PickedPhotoBytes? _transitScreenshot;

  @override
  void initState() {
    super.initState();
    _customUnit = widget.session.unitSystem == 'imperial' ? 'mi' : 'km';
    _selectedMode = widget.session.answeringPolicy.modeForCategory(
      widget.def.category.jsonValue,
    );
  }

  @override
  void dispose() {
    _customDistCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  LatLng _fallbackPin() {
    return widget.liveSeekerLatLng ?? const LatLng(49.2827, -123.1207);
  }

  double? _radarRadiusMetersForDef() {
    final isImperial = widget.session.unitSystem == 'imperial';
    switch (widget.def.id) {
      case 'radar_01_500_m':
        return isImperial ? 402 : 500;
      case 'radar_02_1_km':
        return isImperial ? 805 : 1000;
      case 'radar_03_2_km':
        return isImperial ? 1609 : 2000;
      case 'radar_04_5_km':
        return isImperial ? 4828 : 5000;
      case 'radar_05_10_km':
        return isImperial ? 8047 : 10000;
      case 'radar_06_15_km':
        return isImperial ? 16093 : 15000;
      case 'radar_07_40_km':
        return isImperial ? 40234 : 40000;
      case 'radar_08_80_km':
        return isImperial ? 80467 : 80000;
      case 'radar_09_160_km':
        return isImperial ? 160934 : 160000;
      case 'radar_10_choose_custom':
        final v = double.tryParse(_customDistCtrl.text.trim());
        if (v == null || v <= 0) return null;
        return switch (_customUnit) {
          'm' => v,
          'mi' => v * 1609.344,
          _ => v * 1000,
        };
      default:
        return null;
    }
  }

  Future<void> _attachTransitScreenshot(PhotoPickSource source) async {
    setState(() => _error = null);
    try {
      final picked = await ref
          .read(photoPickerServiceProvider)
          .pickCompressedPhoto(source);
      if (picked != null && mounted) {
        setState(() => _transitScreenshot = picked);
      }
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
    }
  }

  Future<void> _submitAsk() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });

    try {
      final catalogScale = toCatalogScale(widget.session.scale);
      final catalogUnits = toCatalogUnits(widget.session.unitSystem);
      var promptText = widget.def.resolvedPrompt(catalogScale, catalogUnits);

      double? customVal;
      if (widget.def.id == 'radar_10_choose_custom') {
        customVal = double.tryParse(_customDistCtrl.text.trim());
        if (customVal == null || customVal <= 0) {
          throw Exception('Enter a valid positive Radar distance.');
        }
        promptText =
            'Are you within $customVal $_customUnit of me? (Custom Radar)';
      }

      if (widget.def.category == QuestionCategory.thermometer) {
        if (_thermStart == null) {
          throw Exception('Drop Start Pin before sending a Thermometer.');
        }
        _thermEnd ??= _fallbackPin();
      }

      final repo = ref.read(questionRepositoryProvider);
      String? transitUrl;
      if (_transitScreenshot != null) {
        final uploaded = await repo.uploadQuestionPhoto(
          gameId: widget.session.gameId,
          roundId: widget.roundId,
          bytes: _transitScreenshot!.bytes,
          folder: 'seeker_attachments',
        );
        transitUrl = uploaded.downloadUrl;
      }

      final currentPin = widget.liveSeekerLatLng ?? _fallbackPin();
      final traveledM = (_thermStart != null && _thermEnd != null)
          ? approxMetersBetween(
              _thermStart!.latitude,
              _thermStart!.longitude,
              _thermEnd!.latitude,
              _thermEnd!.longitude,
            ).round()
          : null;

      await repo.askQuestion(
        gameId: widget.session.gameId,
        def: widget.def,
        promptText: promptText,
        answerModeRequested: _selectedMode.wireValue,
        seekerInput: QuestionSeekerInput(
          seekerLat: currentPin.latitude,
          seekerLng: currentPin.longitude,
          thermometerStartLat: _thermStart?.latitude,
          thermometerStartLng: _thermStart?.longitude,
          thermometerStartAtEpochMs: _thermStartEpochMs,
          thermometerEndLat: _thermEnd?.latitude,
          thermometerEndLng: _thermEnd?.longitude,
          thermometerTraveledMeters: traveledM,
          customDistanceValue: customVal,
          customDistanceUnit: customVal != null ? _customUnit : null,
          transitLinePhotoUrl: transitUrl,
          clarificationNote: _noteCtrl.text.trim().isNotEmpty
              ? _noteCtrl.text.trim()
              : null,
        ),
        devTimeLimitSec: (widget.isDevMode && _useQuickDevTimer) ? 15 : null,
      );

      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) {
        setState(() => _error = e.toString().replaceFirst('Exception: ', ''));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final catalogScale = toCatalogScale(widget.session.scale);
    final catalogUnits = toCatalogUnits(widget.session.unitSystem);
    final title = widget.def.resolvedTitle(catalogUnits);
    final prompt = widget.def.resolvedPrompt(catalogScale, catalogUnits);
    final clarifications = widget.def.resolvedClarifications(
      catalogScale,
      catalogUnits,
    );
    final timeMins = widget.def.timeLimitMinutes(catalogScale);
    final nextMultiplier = widget.askCountForDef + 1;
    final traveledM = (_thermStart != null && _thermEnd != null)
        ? approxMetersBetween(
            _thermStart!.latitude,
            _thermStart!.longitude,
            _thermEnd!.latitude,
            _thermEnd!.longitude,
          ).round()
        : (_thermStart != null && widget.liveSeekerLatLng != null)
        ? approxMetersBetween(
            _thermStart!.latitude,
            _thermStart!.longitude,
            widget.liveSeekerLatLng!.latitude,
            widget.liveSeekerLatLng!.longitude,
          ).round()
        : 0;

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
                Flexible(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: widget.def.category.accentColor,
                      borderRadius: BorderRadius.circular(
                        JetLagRadii.tileRadius,
                      ),
                    ),
                    child: Text(
                      '${widget.def.category.displayName} • ${widget.def.drawCostLabel}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.montserrat(
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.5,
                        color:
                            widget.def.category == QuestionCategory.thermometer
                            ? JetLagColors.midnightNavy
                            : JetLagColors.cardPureWhite,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  '${timeMins}m limit',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                IconButton(
                  onPressed: () => Navigator.of(context).pop(false),
                  icon: const Icon(Icons.close),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              title,
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
            ),
            const SizedBox(height: 6),
            Text(prompt, style: const TextStyle(fontSize: 13.5, height: 1.35)),
            if (clarifications.isNotEmpty) ...[
              const SizedBox(height: 8),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: JetLagColors.cardPureWhite,
                  borderRadius: BorderRadius.circular(JetLagRadii.tileRadius),
                  border: Border.all(
                    color: JetLagColors.midnightNavy.withValues(alpha: 0.14),
                  ),
                ),
                child: Text(
                  clarifications,
                  style: const TextStyle(fontSize: 12, height: 1.35),
                ),
              ),
            ],
            if (widget.askCountForDef > 0) ...[
              const SizedBox(height: 8),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 7,
                ),
                decoration: BoxDecoration(
                  color: JetLagColors.warmMarigold.withValues(alpha: 0.25),
                  borderRadius: BorderRadius.circular(JetLagRadii.tileRadius),
                  border: Border.all(color: JetLagColors.warmMarigold),
                ),
                child: Text(
                  'Re-Ask ($nextMultiplier×): Previously asked ${widget.askCountForDef}×. Hider will draw ${widget.def.rewardDraw * nextMultiplier}, keep ${widget.def.rewardKeep * nextMultiplier} sequentially.',
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
            if (widget.def.id == 'radar_10_choose_custom') ...[
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _customDistCtrl,
                      onChanged: (_) => setState(() {}),
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      decoration: InputDecoration(
                        isDense: true,
                        labelText: 'Custom Radar Distance',
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(
                            JetLagRadii.tileRadius,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  SegmentedButton<String>(
                    segments: const [
                      ButtonSegment(value: 'km', label: Text('km')),
                      ButtonSegment(value: 'm', label: Text('m')),
                      ButtonSegment(value: 'mi', label: Text('mi')),
                    ],
                    selected: {_customUnit},
                    onSelectionChanged: (s) =>
                        setState(() => _customUnit = s.first),
                  ),
                ],
              ),
            ],
            if (widget.def.category == QuestionCategory.thermometer) ...[
              const SizedBox(height: 10),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: JetLagColors.cardPureWhite,
                  borderRadius: BorderRadius.circular(JetLagRadii.tileRadius),
                  border: Border.all(color: JetLagColors.thermometerYellow),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '2-STEP THERMOMETER (${widget.def.displayDistance(catalogUnits) ?? ""})',
                      style: GoogleFonts.montserrat(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w800,
                        color: JetLagColors.midnightNavy,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      _thermStart == null
                          ? 'Step 1: Drop your Start Pin before moving.'
                          : _thermEnd == null
                          ? 'Start Pin locked! Travel ${widget.def.displayDistance(catalogUnits) ?? ""}, then Drop End Pin. (Current travel: ${(traveledM / 1000).toStringAsFixed(2)} km)'
                          : 'Both pins locked! Traveled ${(traveledM / 1000).toStringAsFixed(2)} km — ready to send.',
                      style: const TextStyle(fontSize: 12),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        OutlinedButton.icon(
                          onPressed: _busy
                              ? null
                              : () {
                                  setState(() {
                                    _thermStart = _fallbackPin();
                                    _thermStartEpochMs =
                                        DateTime.now().millisecondsSinceEpoch;
                                    _thermEnd = null;
                                  });
                                },
                          icon: const Icon(Icons.push_pin_outlined, size: 16),
                          label: Text(
                            _thermStart == null
                                ? 'Drop Start Pin'
                                : 'Reset Start Pin',
                          ),
                        ),
                        if (_thermStart != null)
                          FilledButton.icon(
                            onPressed: _busy
                                ? null
                                : () {
                                    setState(() {
                                      _thermEnd = _fallbackPin();
                                    });
                                  },
                            icon: const Icon(Icons.flag, size: 16),
                            label: const Text('Drop End Pin'),
                          ),
                        if (widget.isDevMode && _thermStart != null)
                          ActionChip(
                            avatar: const Icon(Icons.directions_train, size: 15),
                            label: const Text('Dev: Sim 1.5 km Travel'),
                            onPressed: () {
                              setState(() {
                                _thermEnd = LatLng(
                                  _thermStart!.latitude + 0.0135,
                                  _thermStart!.longitude + 0.005,
                                );
                              });
                            },
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
            if (widget.def.category == QuestionCategory.radar &&
                widget.remainingStations.isNotEmpty) ...[
              const SizedBox(height: 8),
              Builder(
                builder: (context) {
                  final rM = _radarRadiusMetersForDef();
                  if (rM == null) return const SizedBox.shrink();
                  final split = computeRadarWhatIfSplit(
                    remainingStations: widget.remainingStations,
                    center: _fallbackPin(),
                    radiusMeters: rM,
                  );
                  return _WhatIfAskSplitChip(split: split);
                },
              ),
            ],
            if (widget.def.category == QuestionCategory.thermometer &&
                _thermStart != null &&
                _thermEnd != null &&
                widget.remainingStations.isNotEmpty) ...[
              const SizedBox(height: 8),
              _WhatIfAskSplitChip(
                split: computeThermometerWhatIfSplit(
                  remainingStations: widget.remainingStations,
                  start: _thermStart!,
                  end: _thermEnd!,
                ),
              ),
            ],
            if (widget.def.id == 'matching_02_transit_line') ...[
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  OutlinedButton.icon(
                    onPressed: _busy
                        ? null
                        : () => _attachTransitScreenshot(
                              PhotoPickSource.gallery,
                            ),
                    icon: const Icon(Icons.image_outlined, size: 17),
                    label: Text(
                      _transitScreenshot == null
                          ? 'Attach Line Screenshot (Optional)'
                          : 'Change Screenshot',
                    ),
                  ),
                ],
              ),
              if (_transitScreenshot != null)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(JetLagRadii.tileRadius),
                    child: SizedBox(
                      height: 90,
                      width: double.infinity,
                      child: Image.memory(
                        Uint8List.fromList(_transitScreenshot!.bytes),
                        fit: BoxFit.cover,
                      ),
                    ),
                  ),
                ),
            ],
            const SizedBox(height: 10),
            AnswerModeSelector(
              category: widget.def.category,
              policy: widget.session.answeringPolicy,
              selectedMode: _selectedMode,
              onChanged: (mode) => setState(() => _selectedMode = mode),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _noteCtrl,
              decoration: InputDecoration(
                isDense: true,
                labelText: 'Clarification / Ambiguity Note (Optional)',
                hintText: 'e.g., Counting "Station" suffix in name length',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(JetLagRadii.tileRadius),
                ),
              ),
            ),
            if (widget.isDevMode && widget.canAsk) ...[
              const SizedBox(height: 6),
              SwitchListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                value: _useQuickDevTimer,
                onChanged: (v) => setState(() => _useQuickDevTimer = v),
                title: const Text('Dev Mode: Quick 15s Timer'),
                subtitle: const Text(
                  'Lets you test overdue auto clock-pause in 15 seconds.',
                ),
              ),
            ],
            const SizedBox(height: 10),
            if (widget.canAsk)
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: _busy ||
                          (widget.def.category == QuestionCategory.thermometer &&
                              (_thermStart == null || _thermEnd == null))
                      ? null
                      : _submitAsk,
                  style: FilledButton.styleFrom(
                    backgroundColor: JetLagColors.signalRed,
                    foregroundColor: JetLagColors.cardPureWhite,
                  ),
                  icon: const Icon(Icons.send, size: 17),
                  label: Text(
                    switch (_selectedMode) {
                      session_models.AnsweringMode.manual =>
                        'Ask Question (Manual Reply)',
                      session_models.AnsweringMode.autoSuggest =>
                        'Ask Question (Auto-Suggest + Confirm)',
                      session_models.AnsweringMode.autoSend =>
                        'Ask Question (Auto-Send ${widget.session.answeringPolicy.autoSendGraceSec}s)',
                      session_models.AnsweringMode.askEach =>
                        'Ask Question (Ask Hider Mode)',
                    },
                  ),
                ),
              )
            else
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: JetLagColors.cardPureWhite,
                  borderRadius: BorderRadius.circular(JetLagRadii.tileRadius),
                ),
                child: const Text(
                  'Only Seekers can ask questions while Seeking is active.',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                ),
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
          ],
        ),
      ),
    );
  }
}

class _WhatIfAskSplitChip extends StatelessWidget {
  const _WhatIfAskSplitChip({required this.split});

  final WhatIfSplitResult split;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: JetLagColors.cardPureWhite,
        borderRadius: BorderRadius.circular(JetLagRadii.tileRadius),
        border: Border.all(
          color: split.isBalanced
              ? JetLagColors.measuringGreen
              : JetLagColors.radarOrange,
        ),
      ),
      child: Row(
        children: [
          Icon(
            Icons.pie_chart_outline,
            size: 16,
            color: split.isBalanced
                ? JetLagColors.measuringGreen
                : JetLagColors.radarOrange,
          ),
          const SizedBox(width: 7),
          Expanded(
            child: Text(
              split.summaryText,
              style: const TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
