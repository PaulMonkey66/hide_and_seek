import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../app/design_tokens.dart';
import '../../core/models/area_pack.dart';
import '../../core/models/card_pack.dart';
import '../../core/models/game_session.dart';
import '../../core/utils/geo_polygon_utils.dart';
import '../area_packs/area_pack_repository.dart';
import '../area_packs/region_repository.dart';
import '../auth/auth_provider.dart';
import '../card_packs/card_pack_repository.dart';
import '../gameplay/map/gtfs_repository.dart';
import '../gameplay/transit/eta_toggle_provider.dart';
import '../reference/reference_repository.dart';
import 'game_repository.dart';

/// Host game setup screen: Area Pack, Card Pack, Scale, Units & Answering Policy.
class CreateGameScreen extends ConsumerStatefulWidget {
  const CreateGameScreen({super.key});

  @override
  ConsumerState<CreateGameScreen> createState() => _CreateGameScreenState();
}

class _CreateGameScreenState extends ConsumerState<CreateGameScreen> {
  String _selectedAreaKey = 'north_shore';
  String _selectedCardKey = 'base_exp1';
  GameScale? _scaleOverride;
  String _unitSystem = 'metric';
  AnsweringMode _defaultAnsweringMode = AnsweringMode.autoSend;
  int _autoSendGraceSec = 45;
  final Map<String, AnsweringMode?> _categoryOverrides = {
    'matching': null,
    'measuring': null,
    'radar': null,
    'thermometer': null,
    'tentacles': null,
  };
  bool _etaDefaultEnabled = false;
  bool _isDevMode = false;
  bool _submitting = false;
  String? _errorText;

  static const _categoryLabels = <String, String>{
    'matching': 'Matching',
    'measuring': 'Measuring',
    'radar': 'Radar',
    'thermometer': 'Thermometer',
    'tentacles': 'Tentacles',
  };

  List<({String key, String subtitle, AreaPack pack})> _areaOptions({
    required String uid,
    required List<AreaPack> savedPacks,
    required dynamic region,
    required dynamic gtfs,
  }) {
    final items = <({String key, String subtitle, AreaPack pack})>[];
    for (final pack in savedPacks) {
      items.add((
        key: 'saved_${pack.id}',
        subtitle:
            'Saved • ${pack.cachedStationCount} stops • ${pack.cachedAreaSqKm} km²',
        pack: pack,
      ));
    }
    if (region != null) {
      final ns = AreaPackTemplates.northShoreOnly(
        ownerUid: uid,
        region: region,
        gtfs: gtfs,
      );
      final van = AreaPackTemplates.vancouverOnly(
        ownerUid: uid,
        region: region,
        gtfs: gtfs,
      );
      final metro = AreaPackTemplates.metroVancouver(
        ownerUid: uid,
        region: region,
        gtfs: gtfs,
      );
      items.addAll([
        (
          key: 'north_shore',
          subtitle:
              'Starter • ${ns.cachedStationCount} stops • ${ns.cachedAreaSqKm} km²',
          pack: ns,
        ),
        (
          key: 'vancouver_only',
          subtitle:
              'Starter • ${van.cachedStationCount} stops • ${van.cachedAreaSqKm} km²',
          pack: van,
        ),
        (
          key: 'metro_vancouver',
          subtitle:
              'Starter • ${metro.cachedStationCount} stops • ${metro.cachedAreaSqKm} km²',
          pack: metro,
        ),
      ]);
    }
    return items;
  }

  List<({String key, String subtitle, CardPack pack})> _cardOptions({
    required String uid,
    required List<CardPack> savedPacks,
    required dynamic catalog,
  }) {
    final items = <({String key, String subtitle, CardPack pack})>[];
    for (final pack in savedPacks) {
      items.add((
        key: 'saved_card_${pack.id}',
        subtitle:
            'Saved • ${pack.totalCardCount} cards${pack.includeExpansion1 ? " • +Exp 1" : ""}',
        pack: pack,
      ));
    }
    if (catalog != null) {
      final baseExp = CardPack.baseAndExpansion1(
        ownerUid: uid,
        catalog: catalog,
      );
      final baseOnly = CardPack.standardBase(
        ownerUid: uid,
        catalog: catalog,
      );
      items.addAll([
        (
          key: 'base_exp1',
          subtitle: 'Official • ${baseExp.totalCardCount} cards • Base + Exp 1',
          pack: baseExp,
        ),
        (
          key: 'base_only',
          subtitle: 'Official • ${baseOnly.totalCardCount} cards • Base only',
          pack: baseOnly,
        ),
      ]);
    }
    return items;
  }

  Future<void> _createRoom({
    required AreaPack areaPack,
    required CardPack cardPack,
  }) async {
    final profile = ref.read(authControllerProvider).profile;
    final scale = _scaleOverride ?? areaPack.effectiveScale;
    final cleanOverrides = <String, AnsweringMode>{
      for (final e in _categoryOverrides.entries)
        if (e.value != null) e.key: e.value!,
    };
    final policy = AnsweringPolicy(
      defaultMode: _defaultAnsweringMode,
      autoSendGraceSec: _autoSendGraceSec,
      categoryOverrides: cleanOverrides,
    );

    setState(() {
      _submitting = true;
      _errorText = null;
    });

    try {
      final res = await ref.read(gameRepositoryProvider).createGame(
        areaPack: areaPack,
        cardPack: cardPack,
        scale: scale,
        unitSystem: _unitSystem,
        answeringPolicy: policy,
        etaDefaultEnabled: _etaDefaultEnabled,
        isDevMode: _isDevMode,
        hostDisplayName: profile?.displayName ?? 'Host',
        hostPhotoUrl: profile?.photoUrl,
      );
      ref.read(etaEnabledProvider.notifier).state = _etaDefaultEnabled;
      if (!mounted) return;
      context.pushReplacement('/play/lobby/${res.gameId}');
    } catch (e) {
      if (!mounted) return;
      final msg = e is FirebaseFunctionsException
          ? (e.message ?? 'Could not create game (${e.code}).')
          : e.toString().replaceFirst('Exception: ', '');
      setState(() {
        _errorText = msg;
        _submitting = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final uid = ref.watch(
      authControllerProvider.select((s) => s.profile?.uid ?? 'guest'),
    );
    final region = ref.watch(lowerMainlandRegionProvider).valueOrNull;
    final gtfs = ref.watch(lowerMainlandGtfsProvider).valueOrNull;
    final savedAreas =
        ref.watch(userAreaPacksProvider).valueOrNull ?? const <AreaPack>[];
    final catalog = ref.watch(gameCatalogProvider).valueOrNull;
    final savedCards =
        ref.watch(userCardPacksProvider).valueOrNull ?? const <CardPack>[];

    final areaOptions = _areaOptions(
      uid: uid,
      savedPacks: savedAreas,
      region: region,
      gtfs: gtfs,
    );
    final cardOptions = _cardOptions(
      uid: uid,
      savedPacks: savedCards,
      catalog: catalog,
    );

    final activeArea = areaOptions.isEmpty
        ? null
        : areaOptions.firstWhere(
            (o) => o.key == _selectedAreaKey,
            orElse: () => areaOptions.first,
          );
    final activeCard = cardOptions.isEmpty
        ? null
        : cardOptions.firstWhere(
            (o) => o.key == _selectedCardKey,
            orElse: () => cardOptions.first,
          );

    final effectiveScale =
        _scaleOverride ?? activeArea?.pack.effectiveScale ?? GameScale.small;

    return Scaffold(
      appBar: AppBar(title: const Text('Host Game Room')),
      body: (activeArea == null || activeCard == null)
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                _SectionHeader(
                  title: '1. SELECT AREA PACK (TRANSIT-ONLY)',
                  subtitle: 'Snapshotted immutably when the room is created.',
                ),
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(
                  initialValue: activeArea.key,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    border: OutlineInputBorder(),
                    filled: true,
                    fillColor: JetLagColors.cardPureWhite,
                  ),
                  items: [
                    for (final opt in areaOptions)
                      DropdownMenuItem(
                        value: opt.key,
                        child: Text(
                          '${opt.pack.name} (${opt.subtitle})',
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                  ],
                  onChanged: (val) {
                    if (val != null) {
                      setState(() {
                        _selectedAreaKey = val;
                        _scaleOverride = null;
                      });
                    }
                  },
                ),
                const SizedBox(height: 16),
                _SectionHeader(
                  title: '2. SELECT CARD PACK',
                  subtitle: 'Custom modifications are snapshotted for fairness.',
                ),
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(
                  initialValue: activeCard.key,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    border: OutlineInputBorder(),
                    filled: true,
                    fillColor: JetLagColors.cardPureWhite,
                  ),
                  items: [
                    for (final opt in cardOptions)
                      DropdownMenuItem(
                        value: opt.key,
                        child: Text(
                          '${opt.pack.name} (${opt.subtitle})',
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                  ],
                  onChanged: (val) {
                    if (val != null) setState(() => _selectedCardKey = val);
                  },
                ),
                const SizedBox(height: 16),
                _SectionHeader(
                  title: '3. GAME SCALE & UNIT SYSTEM',
                  subtitle:
                      'Metric uses official whole-number cutoffs (500 m / 1 km zones).',
                ),
                const SizedBox(height: 8),
                SegmentedButton<GameScale>(
                  segments: const [
                    ButtonSegment(value: GameScale.small, label: Text('Small')),
                    ButtonSegment(value: GameScale.medium, label: Text('Medium')),
                    ButtonSegment(value: GameScale.large, label: Text('Large')),
                  ],
                  selected: {effectiveScale},
                  onSelectionChanged: (sel) {
                    setState(() => _scaleOverride = sel.first);
                  },
                ),
                const SizedBox(height: 10),
                SegmentedButton<String>(
                  segments: const [
                    ButtonSegment(
                      value: 'metric',
                      label: Text('Metric (m / km)'),
                    ),
                    ButtonSegment(
                      value: 'imperial',
                      label: Text('Imperial (mi / ft)'),
                    ),
                  ],
                  selected: {_unitSystem},
                  onSelectionChanged: (sel) {
                    setState(() => _unitSystem = sel.first);
                  },
                ),
                const SizedBox(height: 16),
                _SectionHeader(
                  title: '4. QUESTION ANSWERING POLICY',
                  subtitle: 'Photos always require manual framing & upload.',
                ),
                const SizedBox(height: 8),
                for (final mode in AnsweringMode.values)
                  Card(
                    margin: const EdgeInsets.only(bottom: 6),
                    child: RadioListTile<AnsweringMode>(
                      value: mode,
                      // ignore: deprecated_member_use
                      groupValue: _defaultAnsweringMode,
                      // ignore: deprecated_member_use
                      onChanged: (v) {
                        if (v != null) setState(() => _defaultAnsweringMode = v);
                      },
                      title: Text(
                        mode.label,
                        style: GoogleFonts.montserrat(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      subtitle: Text(
                        mode.description,
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ),
                  ),
                if (_defaultAnsweringMode == AnsweringMode.autoSend) ...[
                  const SizedBox(height: 6),
                  Text(
                    'AUTO-SEND GRACE REACTION WINDOW',
                    style: GoogleFonts.montserrat(
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.7,
                      color: JetLagColors.midnightNavy,
                    ),
                  ),
                  const SizedBox(height: 6),
                  SegmentedButton<int>(
                    segments: const [
                      ButtonSegment(value: 30, label: Text('30s')),
                      ButtonSegment(value: 45, label: Text('45s')),
                      ButtonSegment(value: 60, label: Text('60s')),
                    ],
                    selected: {_autoSendGraceSec},
                    onSelectionChanged: (sel) {
                      setState(() => _autoSendGraceSec = sel.first);
                    },
                  ),
                ],
                const SizedBox(height: 10),
                ExpansionTile(
                  tilePadding: EdgeInsets.zero,
                  title: Text(
                    'Per-Category Overrides (Photos Locked Manual)',
                    style: GoogleFonts.montserrat(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  children: [
                    for (final entry in _categoryLabels.entries)
                      ListTile(
                        dense: true,
                        title: Text(entry.value),
                        trailing: DropdownButton<AnsweringMode?>(
                          value: _categoryOverrides[entry.key],
                          items: [
                            const DropdownMenuItem<AnsweringMode?>(
                              value: null,
                              child: Text('Use Default'),
                            ),
                            for (final m in AnsweringMode.values)
                              DropdownMenuItem<AnsweringMode?>(
                                value: m,
                                child: Text(m.label),
                              ),
                          ],
                          onChanged: (val) {
                            setState(() => _categoryOverrides[entry.key] = val);
                          },
                        ),
                      ),
                    const ListTile(
                      dense: true,
                      title: Text('Photos'),
                      trailing: Chip(
                        label: Text('Manual (Locked)'),
                        visualDensity: VisualDensity.compact,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                SwitchListTile.adaptive(
                  contentPadding: EdgeInsets.zero,
                  value: _etaDefaultEnabled,
                  onChanged: (v) => setState(() => _etaDefaultEnabled = v),
                  title: Text(
                    'Enable Point-to-Point Transit ETA by Default',
                    style: GoogleFonts.montserrat(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  subtitle: Text(
                    'Players can toggle ETA ON/OFF anytime on the map.',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ),
                Card(
                  margin: const EdgeInsets.only(top: 6),
                  child: SwitchListTile(
                    value: _isDevMode,
                    onChanged: (v) => setState(() => _isDevMode = v),
                    secondary: const Icon(
                      Icons.build_circle_outlined,
                      color: JetLagColors.expansionPurple,
                    ),
                    title: Text(
                      'Developer Test Mode',
                      style: GoogleFonts.montserrat(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    subtitle: Text(
                      'Host-only tools: solo 1-player start, jump/rewind steps, role swap & Seeker preview. Excluded from real stats.',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ),
                ),
                if (_errorText != null) ...[
                  const SizedBox(height: 10),
                  Text(
                    _errorText!,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: JetLagColors.signalRed,
                    ),
                  ),
                ],
                const SizedBox(height: 16),
                SizedBox(
                  height: 48,
                  child: FilledButton.icon(
                    onPressed: _submitting
                        ? null
                        : () => _createRoom(
                              areaPack: activeArea.pack,
                              cardPack: activeCard.pack,
                            ),
                    icon: _submitting
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: JetLagColors.cardPureWhite,
                            ),
                          )
                        : const Icon(Icons.meeting_room_outlined),
                    label: Text(
                      _submitting
                          ? 'Snapshotting Packs & Creating Room...'
                          : 'Create Room',
                    ),
                  ),
                ),
              ],
            ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.title, required this.subtitle});

  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: GoogleFonts.montserrat(
            fontSize: 11,
            fontWeight: FontWeight.w800,
            letterSpacing: 0.7,
            color: JetLagColors.midnightNavy,
          ),
        ),
        const SizedBox(height: 2),
        Text(subtitle, style: Theme.of(context).textTheme.bodySmall),
      ],
    );
  }
}
