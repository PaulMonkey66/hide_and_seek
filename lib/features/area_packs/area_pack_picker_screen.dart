import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

import '../../../app/design_tokens.dart';
import '../../../core/models/area_pack.dart';
import '../../../core/models/region_data.dart';
import '../../../core/models/transit_data.dart';
import '../../../core/utils/geo_polygon_utils.dart';
import '../../../core/widgets/jetlag_hud/placeholder_card.dart';
import '../auth/auth_provider.dart';
import '../gameplay/map/game_map_widget.dart';
import '../gameplay/map/gtfs_repository.dart';
import '../gameplay/map/map_dot_icons.dart';
import '../gameplay/map/station_viewport_filter.dart';
import '../gameplay/transit/stop_details_sheet.dart';
import 'area_pack_repository.dart';
import 'region_repository.dart';

/// Shared Area Pack browser used on both Web Curator Studio & Mobile Picker.
class AreaPackPickerScreen extends ConsumerWidget {
  const AreaPackPickerScreen({
    super.key,
    this.isCuratorMode = false,
    this.showScaffoldAppBar = true,
    this.editRoute = '/curator/areas/edit',
    this.previewRoute = '/play/area-packs/preview',
  });

  final bool isCuratorMode;
  final bool showScaffoldAppBar;
  final String editRoute;
  final String previewRoute;

  Future<void> _openOrCreatePreset(
    BuildContext context,
    WidgetRef ref,
    String key,
    RegionData region,
    GtfsDataset? gtfs,
  ) async {
    final uid = ref.read(authControllerProvider).profile?.uid ?? 'local-user';
    final template = switch (key) {
      'north_shore' => AreaPackTemplates.northShoreOnly(
        ownerUid: uid,
        region: region,
        gtfs: gtfs,
      ),
      'vancouver_only' => AreaPackTemplates.vancouverOnly(
        ownerUid: uid,
        region: region,
        gtfs: gtfs,
      ),
      _ => AreaPackTemplates.metroVancouver(
        ownerUid: uid,
        region: region,
        gtfs: gtfs,
      ),
    };

    if (isCuratorMode) {
      if (!context.mounted) return;
      context.push(editRoute, extra: template);
      return;
    }

    final saved = await ref.read(areaPackRepositoryProvider).savePack(template);
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Created "${saved.name}" Area Pack')),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final packsAsync = ref.watch(userAreaPacksProvider);
    final regionAsync = ref.watch(lowerMainlandRegionProvider);
    final gtfsAsync = ref.watch(lowerMainlandGtfsProvider);
    final region = regionAsync.valueOrNull;
    final gtfs = gtfsAsync.valueOrNull;

    final body = ListView(
      padding: const EdgeInsets.all(16),
      children: [
        JetLagBannerHeader(
          compact: true,
          title: isCuratorMode
              ? 'AREA PACK CURATOR STUDIO'
              : 'METRO VANCOUVER AREA PACKS',
          subtitle: isCuratorMode
              ? 'Build & edit Metro Vancouver municipality, border & POI packs'
              : 'Inspect saved maps, auto-fitted bounds & quick-clone packs',
          color: JetLagColors.measuringGreen,
        ),
        const SizedBox(height: 14),
        if (region != null) ...[
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: JetLagColors.cardPureWhite,
              borderRadius: BorderRadius.circular(JetLagRadii.hudCardRadius),
              border: Border.all(
                color: JetLagColors.midnightNavy.withValues(alpha: 0.14),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'STARTER PRESET TEMPLATES',
                  style: GoogleFonts.montserrat(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.7,
                    color: JetLagColors.midnightNavy,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  region.summaryLabel,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    FilledButton.icon(
                      onPressed: () => _openOrCreatePreset(
                        context,
                        ref,
                        'north_shore',
                        region,
                        gtfs,
                      ),
                      icon: const Icon(Icons.landscape_outlined, size: 17),
                      label: const Text('North Shore Only'),
                    ),
                    FilledButton.icon(
                      onPressed: () => _openOrCreatePreset(
                        context,
                        ref,
                        'vancouver_only',
                        region,
                        gtfs,
                      ),
                      icon: const Icon(Icons.location_city, size: 17),
                      label: const Text('Vancouver Only'),
                    ),
                    FilledButton.icon(
                      onPressed: () => _openOrCreatePreset(
                        context,
                        ref,
                        'metro_vancouver',
                        region,
                        gtfs,
                      ),
                      icon: const Icon(Icons.public, size: 17),
                      label: const Text('Metro Vancouver'),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
        ] else if (regionAsync.isLoading)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 16),
            child: Center(child: CircularProgressIndicator()),
          ),
        Text(
          'SAVED AREA PACKS',
          style: GoogleFonts.montserrat(
            fontSize: 11,
            fontWeight: FontWeight.w800,
            letterSpacing: 0.8,
            color: JetLagColors.midnightNavy,
          ),
        ),
        const SizedBox(height: 8),
        packsAsync.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (err, _) => Text('Failed to load Area Packs: $err'),
          data: (packs) {
            if (packs.isEmpty) {
              return Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text(
                    isCuratorMode
                        ? 'No saved Area Packs yet. Pick one of the starter templates above to customize and save.'
                        : 'No saved Area Packs yet. Tap a starter template above or build one in Web Curator Studio.',
                  ),
                ),
              );
            }
            return Column(
              children: [
                for (final pack in packs)
                  _AreaPackCard(
                    pack: pack,
                    isCuratorMode: isCuratorMode,
                    onPreview: () => context.push(
                      isCuratorMode ? editRoute : previewRoute,
                      extra: pack,
                    ),
                    onClone: () async {
                      final uid =
                          ref.read(authControllerProvider).profile?.uid ??
                          pack.ownerUid;
                      await ref
                          .read(areaPackRepositoryProvider)
                          .duplicatePack(pack, ownerUid: uid);
                    },
                    onDelete: () => ref
                        .read(areaPackRepositoryProvider)
                        .deletePack(pack.id),
                  ),
              ],
            );
          },
        ),
      ],
    );

    if (!showScaffoldAppBar) return body;
    return Scaffold(
      appBar: AppBar(title: const Text('Area Packs')),
      body: body,
    );
  }
}

class _AreaPackCard extends StatelessWidget {
  const _AreaPackCard({
    required this.pack,
    required this.isCuratorMode,
    required this.onPreview,
    required this.onClone,
    required this.onDelete,
  });

  final AreaPack pack;
  final bool isCuratorMode;
  final VoidCallback onPreview;
  final VoidCallback onClone;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final areaText = pack.unitSystem == 'imperial'
        ? '${sqKmToSqMi(pack.cachedAreaSqKm)} sq mi'
        : '${pack.cachedAreaSqKm} km²';
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    pack.name,
                    style: GoogleFonts.montserrat(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      color: JetLagColors.midnightNavy,
                    ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: JetLagColors.measuringGreen.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(JetLagRadii.tileRadius),
                  ),
                  child: Text(
                    pack.effectiveScale.label.toUpperCase(),
                    style: GoogleFonts.montserrat(
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                      color: JetLagColors.measuringGreen,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              '${pack.selectedMunicipalityIds.length} municipalities • '
              '${pack.cachedStationCount} stations • '
              '${pack.activePois.length} POIs • $areaText',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                FilledButton.tonalIcon(
                  onPressed: onPreview,
                  icon: Icon(
                    isCuratorMode ? Icons.edit_outlined : Icons.map_outlined,
                    size: 16,
                  ),
                  label: Text(isCuratorMode ? 'Edit in Studio' : 'Preview Map'),
                ),
                OutlinedButton.icon(
                  onPressed: onClone,
                  icon: const Icon(Icons.copy_outlined, size: 16),
                  label: const Text('Clone'),
                ),
                IconButton(
                  tooltip: 'Delete Area Pack',
                  onPressed: onDelete,
                  icon: const Icon(Icons.delete_outline, size: 18),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Mobile read-only map preview auto-fitted cleanly to the pack's playable bounds.
class AreaPackPreviewScreen extends ConsumerStatefulWidget {
  const AreaPackPreviewScreen({super.key, required this.pack});

  final AreaPack pack;

  @override
  ConsumerState<AreaPackPreviewScreen> createState() =>
      _AreaPackPreviewScreenState();
}

class _AreaPackPreviewScreenState extends ConsumerState<AreaPackPreviewScreen> {
  double _cameraZoom = kMetroVancouverDefaultZoom;
  LatLngBounds? _visibleRegion;
  late Set<TransitTier> _previewTiers;

  @override
  void initState() {
    super.initState();
    _previewTiers = widget.pack.enabledTransitTiers.toSet();
  }

  String _shortTierLabel(TransitTier tier) {
    return switch (tier) {
      TransitTier.railFerry => 'SkyTrain / SeaBus',
      TransitTier.rapidBus => 'RapidBus',
      TransitTier.wce => 'WCE',
      TransitTier.ftnBus => 'Buses',
    };
  }

  @override
  Widget build(BuildContext context) {
    final pack = widget.pack;
    final effectivePreviewPack = pack.copyWith(
      enabledTransitTiers: _previewTiers.toList(),
    );
    final region = ref.watch(lowerMainlandRegionProvider).valueOrNull;
    final gtfs = ref.watch(lowerMainlandGtfsProvider).valueOrNull;
    final dotIcons =
        ref.watch(mapDotIconsProvider).valueOrNull ?? MapDotIconSet.fallback();

    LatLngBounds? playableBounds = pack.cachedBounds?.toLatLngBounds();
    AreaPackMapOverlays overlays = const AreaPackMapOverlays(
      polygons: <Polygon>{},
      polylines: <Polyline>{},
      markers: <Marker>{},
      renderedStationCount: 0,
    );
    var totalStations = pack.cachedStationCount;

    if (region != null) {
      final playable = effectivePreviewPack.resolvePlayableRings(region);
      playableBounds ??= computeBoundsForRings(playable)?.toLatLngBounds();
      final activeStations = gtfs != null
          ? effectivePreviewPack.resolveActiveStations(region, gtfs)
          : const <TransitHub>[];
      if (gtfs != null) {
        totalStations = activeStations.length;
      }
      overlays = buildAreaPackMapOverlays(
        pack: effectivePreviewPack,
        region: region,
        gtfs: gtfs,
        activeStations: activeStations,
        zoom: _cameraZoom,
        visibleRegion: _visibleRegion,
        dotIcons: dotIcons,
        overrideEnabledTiers: _previewTiers,
        onHubTap: (hub) => showStopDetailsSheet(context, hub),
      );
    }

    final areaText = pack.unitSystem == 'imperial'
        ? '${sqKmToSqMi(pack.cachedAreaSqKm)} sq mi'
        : '${pack.cachedAreaSqKm} km²';

    return Scaffold(
      appBar: AppBar(title: Text(pack.name)),
      body: Column(
        children: [
          Container(
            width: double.infinity,
            color: JetLagColors.cardPureWhite,
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (final tier in TransitTier.values)
                    Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: FilterChip(
                        visualDensity: VisualDensity.compact,
                        selected: _previewTiers.contains(tier),
                        label: Text(
                          _shortTierLabel(tier),
                          style: GoogleFonts.montserrat(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        onSelected: (selected) {
                          setState(() {
                            if (selected) {
                              _previewTiers.add(tier);
                            } else {
                              _previewTiers.remove(tier);
                            }
                          });
                        },
                      ),
                    ),
                ],
              ),
            ),
          ),
          Expanded(
            child: GameMapWidget(
              showHeader: false,
              showEtaPlaceholder: true,
              showTransitDebugToggle: false,
              initialBounds: playableBounds,
              extraPolygons: overlays.polygons,
              extraPolylines: overlays.polylines,
              extraMarkers: overlays.markers,
              zoomHintText: overlays.zoomHintText,
              statusBadgeText:
                  '${pack.effectiveScale.label.toUpperCase()} • ${overlays.renderedStationCount}/$totalStations STOPS IN VIEW • $areaText',
              onCameraViewportChanged: (zoom, regionBounds) {
                setState(() {
                  _cameraZoom = zoom;
                  _visibleRegion = regionBounds;
                });
              },
            ),
          ),
          Container(
            width: double.infinity,
            color: JetLagColors.cardPureWhite,
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${pack.effectiveScale.label} Scale (${pack.effectiveScale.summary})',
                        style: GoogleFonts.montserrat(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          color: JetLagColors.midnightNavy,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${pack.selectedMunicipalityIds.length} municipalities • ${pack.activePois.length} active POIs',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                OutlinedButton.icon(
                  onPressed: () async {
                    final uid =
                        ref.read(authControllerProvider).profile?.uid ??
                        pack.ownerUid;
                    await ref
                        .read(areaPackRepositoryProvider)
                        .duplicatePack(pack, ownerUid: uid);
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text('Cloned "${pack.name}"')),
                      );
                    }
                  },
                  icon: const Icon(Icons.copy_outlined, size: 16),
                  label: const Text('Clone'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
