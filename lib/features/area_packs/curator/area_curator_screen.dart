import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

import '../../../app/design_tokens.dart';
import '../../../core/models/area_pack.dart';
import '../../../core/models/poi_item.dart';
import '../../../core/models/region_data.dart';
import '../../../core/models/transit_data.dart';
import '../../../core/utils/geo_polygon_utils.dart';
import '../../gameplay/map/game_map_widget.dart';
import '../../gameplay/map/gtfs_repository.dart';
import '../area_pack_repository.dart';
import '../region_repository.dart';
import 'border_drawer.dart';
import 'municipality_selector.dart';
import 'poi_editor_panel.dart';
import 'station_filter_panel.dart';

/// Interactive Area Pack Curator Studio (split-pane on desktop Web, tabbed on narrow viewports).
class AreaCuratorScreen extends ConsumerStatefulWidget {
  const AreaCuratorScreen({super.key, required this.initialPack});

  final AreaPack initialPack;

  @override
  ConsumerState<AreaCuratorScreen> createState() => _AreaCuratorScreenState();
}

class _AreaCuratorScreenState extends ConsumerState<AreaCuratorScreen>
    with SingleTickerProviderStateMixin {
  late AreaPack _pack;
  late final TabController _tabController;
  CuratorMapMode _mapMode = CuratorMapMode.inspect;
  final List<LatLng> _draftVertices = <LatLng>[];
  PoiCategory? _selectedPoiCategory;
  bool _initializedWithRegion = false;
  bool _initializedWithGtfs = false;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _pack = widget.initialPack;
    _tabController = TabController(length: 4, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  void _syncSummariesIfNeeded(RegionData? region, GtfsDataset? gtfs) {
    if (region == null) return;
    if (!_initializedWithRegion || (!_initializedWithGtfs && gtfs != null)) {
      _initializedWithRegion = true;
      if (gtfs != null) _initializedWithGtfs = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        setState(() {
          _pack = _pack.recomputeSummaries(region, gtfs);
        });
      });
    }
  }

  void _updatePack(AreaPack updated, RegionData region, GtfsDataset? gtfs) {
    setState(() {
      _pack = updated.recomputeSummaries(region, gtfs);
    });
  }

  void _applyPreset(String presetKey, RegionData region, GtfsDataset? gtfs) {
    final preset = switch (presetKey) {
      'north_shore' => AreaPackTemplates.northShoreOnly(
        ownerUid: _pack.ownerUid,
        region: region,
        gtfs: gtfs,
      ),
      'vancouver_only' => AreaPackTemplates.vancouverOnly(
        ownerUid: _pack.ownerUid,
        region: region,
        gtfs: gtfs,
      ),
      _ => AreaPackTemplates.metroVancouver(
        ownerUid: _pack.ownerUid,
        region: region,
        gtfs: gtfs,
      ),
    };
    setState(() {
      _pack = preset.copyWith(
        id: _pack.id,
        unitSystem: _pack.unitSystem,
        usageCount: _pack.usageCount,
      );
      _draftVertices.clear();
      _mapMode = CuratorMapMode.inspect;
    });
  }

  Future<void> _handleMapTap(
    LatLng point,
    RegionData region,
    GtfsDataset? gtfs,
  ) async {
    switch (_mapMode) {
      case CuratorMapMode.inspect:
        return;
      case CuratorMapMode.drawCustomBorder:
      case CuratorMapMode.drawExclusionZone:
        setState(() => _draftVertices.add(point));
      case CuratorMapMode.placeCustomStation:
        setState(() => _mapMode = CuratorMapMode.inspect);
        await _showAddStationDialog(region, gtfs, initialPoint: point);
      case CuratorMapMode.placeCustomPoi:
        setState(() => _mapMode = CuratorMapMode.inspect);
        await _showPoiDialog(region, gtfs, initialPoint: point);
    }
  }

  void _finishDraftPolygon(RegionData region, GtfsDataset? gtfs) {
    if (_draftVertices.length < 3) return;
    final ring = GeoRing(points: List<LatLng>.from(_draftVertices));
    if (_mapMode == CuratorMapMode.drawCustomBorder) {
      _updatePack(_pack.copyWith(customBoundaryRings: [ring]), region, gtfs);
    } else if (_mapMode == CuratorMapMode.drawExclusionZone) {
      final zone = ExclusionZone(
        id: 'excl_${DateTime.now().millisecondsSinceEpoch}',
        name: 'Exclusion Zone ${_pack.excludedZones.length + 1}',
        ring: ring,
      );
      _updatePack(
        _pack.copyWith(excludedZones: [..._pack.excludedZones, zone]),
        region,
        gtfs,
      );
    }
    setState(() {
      _draftVertices.clear();
      _mapMode = CuratorMapMode.inspect;
    });
  }

  Future<void> _showPoiDialog(
    RegionData region,
    GtfsDataset? gtfs, {
    PoiItem? existing,
    LatLng? initialPoint,
  }) async {
    final center =
        initialPoint ??
        existing?.latLng ??
        _pack.cachedBounds?.center ??
        kMetroVancouverCenter;

    final savedPoi = await showDialog<PoiItem>(
      context: context,
      builder: (_) => _PoiEditorDialog(
        existing: existing,
        initialCenter: center,
        defaultCategory: _selectedPoiCategory ?? PoiCategory.museum,
      ),
    );

    if (savedPoi == null || !mounted) return;
    final nextPois = existing == null
        ? [savedPoi, ..._pack.pois]
        : _pack.pois.map((p) => p.id == existing.id ? savedPoi : p).toList();
    _updatePack(_pack.copyWith(pois: nextPois), region, gtfs);
  }

  Future<void> _showAddStationDialog(
    RegionData region,
    GtfsDataset? gtfs, {
    LatLng? initialPoint,
  }) async {
    final center =
        initialPoint ?? _pack.cachedBounds?.center ?? kMetroVancouverCenter;

    final created = await showDialog<CustomStation>(
      context: context,
      builder: (_) => _StationEditorDialog(initialCenter: center),
    );

    if (created == null || !mounted) return;
    _updatePack(
      _pack.copyWith(customStations: [..._pack.customStations, created]),
      region,
      gtfs,
    );
  }

  Future<void> _savePack(RegionData region, GtfsDataset? gtfs) async {
    setState(() => _isSaving = true);
    try {
      final prepared = _pack.recomputeSummaries(region, gtfs);
      await ref.read(areaPackRepositoryProvider).savePack(prepared);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Saved Area Pack "${prepared.name}"')),
      );
      await Navigator.of(context).maybePop();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Failed to save Area Pack: $e')));
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  ({Set<Polygon> polygons, Set<Marker> markers, Set<Polyline> polylines})
  _buildMapOverlays(
    RegionData region,
    GtfsDataset? gtfs,
    List<TransitHub> activeStations,
  ) {
    final polygons = <Polygon>{};
    final playable = _pack.resolvePlayableRings(region);
    for (var i = 0; i < playable.length; i++) {
      final pts = playable[i].points;
      if (pts.length < 3) continue;
      polygons.add(
        Polygon(
          polygonId: PolygonId('playable_$i'),
          points: pts,
          strokeColor: JetLagColors.measuringGreen,
          strokeWidth: 2,
          fillColor: JetLagColors.measuringGreen.withValues(alpha: 0.16),
        ),
      );
    }
    for (final zone in _pack.excludedZones) {
      if (zone.ring.points.length < 3) continue;
      polygons.add(
        Polygon(
          polygonId: PolygonId('excl_${zone.id}'),
          points: zone.ring.points,
          strokeColor: JetLagColors.signalRed,
          strokeWidth: 2,
          fillColor: JetLagColors.signalRed.withValues(alpha: 0.30),
        ),
      );
    }
    if (_draftVertices.length >= 3) {
      polygons.add(
        Polygon(
          polygonId: const PolygonId('draft_poly'),
          points: _draftVertices,
          strokeColor: JetLagColors.warmMarigold,
          strokeWidth: 2,
          fillColor: JetLagColors.warmMarigold.withValues(alpha: 0.25),
        ),
      );
    }

    final markers = <Marker>{};
    for (var i = 0; i < activeStations.length && i < 250; i++) {
      final hub = activeStations[i];
      markers.add(
        Marker(
          markerId: MarkerId('hub_${hub.hubId}'),
          position: hub.latLng,
          icon: BitmapDescriptor.defaultMarkerWithHue(
            hub.primaryTier == TransitTier.railFerry
                ? BitmapDescriptor.hueAzure
                : BitmapDescriptor.hueGreen,
          ),
          infoWindow: InfoWindow(
            title: hub.name,
            snippet: hub.routeShortNames.take(4).join(' • '),
          ),
        ),
      );
    }

    final poisToPlot = _selectedPoiCategory != null
        ? _pack.activePois
              .where((p) => p.category == _selectedPoiCategory)
              .toList()
        : _pack.activePois.take(40).toList();
    for (final poi in poisToPlot) {
      markers.add(
        Marker(
          markerId: MarkerId('poi_${poi.id}'),
          position: poi.latLng,
          icon: BitmapDescriptor.defaultMarkerWithHue(
            BitmapDescriptor.hueOrange,
          ),
          infoWindow: InfoWindow(title: poi.name, snippet: poi.category.label),
        ),
      );
    }

    for (var i = 0; i < _draftVertices.length; i++) {
      markers.add(
        Marker(
          markerId: MarkerId('draft_pt_$i'),
          position: _draftVertices[i],
          icon: BitmapDescriptor.defaultMarkerWithHue(
            BitmapDescriptor.hueYellow,
          ),
        ),
      );
    }

    final polylines = <Polyline>{};
    if (gtfs != null) {
      final enabledTiers = _pack.enabledTransitTiers.toSet();
      for (final route in gtfs.routes) {
        if (!enabledTiers.contains(route.tier)) continue;
        for (var i = 0; i < route.polylines.length; i++) {
          polylines.add(
            Polyline(
              polylineId: PolylineId('pack_route_${route.routeId}_$i'),
              points: route.polylines[i],
              color: route.color,
              width: route.tier == TransitTier.railFerry ? 4 : 2,
            ),
          );
        }
      }
    }
    if (_draftVertices.length >= 2) {
      polylines.add(
        Polyline(
          polylineId: const PolylineId('draft_line'),
          points: _draftVertices,
          color: JetLagColors.warmMarigold,
          width: 3,
        ),
      );
    }

    return (polygons: polygons, markers: markers, polylines: polylines);
  }

  Widget _buildInspector(
    RegionData region,
    GtfsDataset? gtfs,
    List<TransitHub> activeStations,
  ) {
    return Column(
      children: [
        TabBar(
          controller: _tabController,
          labelStyle: GoogleFonts.montserrat(
            fontSize: 11,
            fontWeight: FontWeight.w800,
          ),
          tabs: const [
            Tab(text: 'Area'),
            Tab(text: 'Borders'),
            Tab(text: 'Stations'),
            Tab(text: 'POIs'),
          ],
        ),
        Expanded(
          child: TabBarView(
            controller: _tabController,
            children: [
              MunicipalitySelectorPanel(
                pack: _pack,
                region: region,
                onNameChanged: (val) =>
                    setState(() => _pack = _pack.copyWith(name: val)),
                onUnitSystemChanged: (unit) => _updatePack(
                  _pack.copyWith(unitSystem: unit),
                  region,
                  gtfs,
                ),
                onToggleMunicipality: (muniId) {
                  final next = _pack.selectedMunicipalityIds.toSet();
                  if (!next.add(muniId)) next.remove(muniId);
                  _updatePack(
                    _pack.copyWith(selectedMunicipalityIds: next.toList()),
                    region,
                    gtfs,
                  );
                },
                onSelectMunicipalities: (ids) => _updatePack(
                  _pack.copyWith(selectedMunicipalityIds: ids),
                  region,
                  gtfs,
                ),
                onApplyPreset: (key) => _applyPreset(key, region, gtfs),
              ),
              BorderDrawerPanel(
                pack: _pack,
                mapMode: _mapMode,
                draftVertices: _draftVertices,
                onStartCustomBorder: () => setState(() {
                  _draftVertices.clear();
                  _mapMode = CuratorMapMode.drawCustomBorder;
                }),
                onStartExclusionZone: () => setState(() {
                  _draftVertices.clear();
                  _mapMode = CuratorMapMode.drawExclusionZone;
                }),
                onUndoVertex: () {
                  if (_draftVertices.isNotEmpty) {
                    setState(() => _draftVertices.removeLast());
                  }
                },
                onFinishPolygon: () => _finishDraftPolygon(region, gtfs),
                onCancelDrawing: () => setState(() {
                  _draftVertices.clear();
                  _mapMode = CuratorMapMode.inspect;
                }),
                onClearCustomBorder: () => _updatePack(
                  _pack.copyWith(customBoundaryRings: const <GeoRing>[]),
                  region,
                  gtfs,
                ),
                onDeleteExclusionZone: (zoneId) => _updatePack(
                  _pack.copyWith(
                    excludedZones: _pack.excludedZones
                        .where((z) => z.id != zoneId)
                        .toList(),
                  ),
                  region,
                  gtfs,
                ),
              ),
              StationFilterPanel(
                pack: _pack,
                activeStations: activeStations,
                mapMode: _mapMode,
                onToggleTier: (tier) {
                  final next = _pack.enabledTransitTiers.toSet();
                  if (!next.add(tier)) next.remove(tier);
                  _updatePack(
                    _pack.copyWith(enabledTransitTiers: next.toList()),
                    region,
                    gtfs,
                  );
                },
                onToggleHubExcluded: (hubId) => _updatePack(
                  _pack.copyWith(
                    removedHubIds: [..._pack.removedHubIds, hubId],
                  ),
                  region,
                  gtfs,
                ),
                onRemoveCustomStation: (hubId) => _updatePack(
                  _pack.copyWith(
                    customStations: _pack.customStations
                        .where((s) => s.hubId != hubId)
                        .toList(),
                  ),
                  region,
                  gtfs,
                ),
                onStartPlaceCustomStation: () => setState(() {
                  _mapMode = _mapMode == CuratorMapMode.placeCustomStation
                      ? CuratorMapMode.inspect
                      : CuratorMapMode.placeCustomStation;
                }),
                onAddCustomStationManually: () =>
                    _showAddStationDialog(region, gtfs),
              ),
              PoiEditorPanel(
                pack: _pack,
                region: region,
                selectedCategory: _selectedPoiCategory,
                mapMode: _mapMode,
                onSelectCategory: (cat) =>
                    setState(() => _selectedPoiCategory = cat),
                onTogglePoiActive: (poiId) => _updatePack(
                  _pack.copyWith(
                    pois: _pack.pois
                        .map(
                          (p) =>
                              p.id == poiId ? p.copyWith(active: !p.active) : p,
                        )
                        .toList(),
                  ),
                  region,
                  gtfs,
                ),
                onEditPoi: (poi) =>
                    _showPoiDialog(region, gtfs, existing: poi),
                onDeletePoi: (poiId) => _updatePack(
                  _pack.copyWith(
                    pois: _pack.pois.where((p) => p.id != poiId).toList(),
                  ),
                  region,
                  gtfs,
                ),
                onAddPoiManually: () => _showPoiDialog(region, gtfs),
                onStartPlacePoiOnMap: () => setState(() {
                  _mapMode = _mapMode == CuratorMapMode.placeCustomPoi
                      ? CuratorMapMode.inspect
                      : CuratorMapMode.placeCustomPoi;
                }),
                onToggleLandmass: (landId) {
                  final next = _pack.enabledLandmassIds.toSet();
                  if (!next.add(landId)) next.remove(landId);
                  _updatePack(
                    _pack.copyWith(enabledLandmassIds: next.toList()),
                    region,
                    gtfs,
                  );
                },
              ),
            ],
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final regionAsync = ref.watch(lowerMainlandRegionProvider);
    final gtfsAsync = ref.watch(lowerMainlandGtfsProvider);
    final region = regionAsync.valueOrNull;
    final gtfs = gtfsAsync.valueOrNull;

    _syncSummariesIfNeeded(region, gtfs);

    if (region == null) {
      return Scaffold(
        appBar: AppBar(title: Text(_pack.name)),
        body: regionAsync.when(
          data: (_) => const Center(
            child: Text('Region seed missing. Run ingest_osm.py first.'),
          ),
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (err, _) =>
              Center(child: Text('Failed to load Lower Mainland region: $err')),
        ),
      );
    }

    final activeStations = gtfs != null
        ? _pack.resolveActiveStations(region, gtfs)
        : const <TransitHub>[];
    final stationCount = gtfs != null
        ? activeStations.length
        : _pack.cachedStationCount;
    final areaLabel = _pack.unitSystem == 'imperial'
        ? '${sqKmToSqMi(_pack.cachedAreaSqKm)} sq mi'
        : '${_pack.cachedAreaSqKm} km²';
    final overlays = _buildMapOverlays(region, gtfs, activeStations);
    final playableBounds = _pack.cachedBounds?.toLatLngBounds();

    final mapWidget = GameMapWidget(
      showHeader: false,
      showEtaPlaceholder: false,
      showTransitDebugToggle: false,
      initialBounds: playableBounds,
      extraPolygons: overlays.polygons,
      extraMarkers: overlays.markers,
      extraPolylines: overlays.polylines,
      statusBadgeText: activeStations.length > 250
          ? '$stationCount STATIONS ($areaLabel) • SHOWING 250 PINS'
          : '$stationCount STATIONS • $areaLabel • STREET VIEW OFF',
      onTap: (pt) => _handleMapTap(pt, region, gtfs),
    );

    final isWide = MediaQuery.sizeOf(context).width >= 900;

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              _pack.name.isEmpty ? 'Untitled Area Pack' : _pack.name,
              style: GoogleFonts.montserrat(
                fontSize: 15,
                fontWeight: FontWeight.w800,
              ),
            ),
            Text(
              'Scale: ${_pack.effectiveScale.label} ($stationCount stops • $areaLabel)',
              style: GoogleFonts.plusJakartaSans(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: JetLagColors.cardPureWhite.withValues(alpha: 0.85),
              ),
            ),
          ],
        ),
        actions: [
          DropdownButtonHideUnderline(
            child: DropdownButton<GameScale?>(
              dropdownColor: JetLagColors.midnightNavy,
              value: _pack.scaleOverride,
              hint: Text(
                'AUTO: ${_pack.suggestedScale.label.toUpperCase()}',
                style: GoogleFonts.montserrat(
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  color: JetLagColors.warmMarigold,
                ),
              ),
              style: GoogleFonts.montserrat(
                fontSize: 11,
                fontWeight: FontWeight.w800,
                color: JetLagColors.cardPureWhite,
              ),
              items: [
                DropdownMenuItem<GameScale?>(
                  value: null,
                  child: Text('Auto (${_pack.suggestedScale.label})'),
                ),
                for (final scale in GameScale.values)
                  DropdownMenuItem<GameScale?>(
                    value: scale,
                    child: Text('Force ${scale.label}'),
                  ),
              ],
              onChanged: (val) => setState(() {
                _pack = val == null
                    ? _pack.copyWith(clearScaleOverride: true)
                    : _pack.copyWith(scaleOverride: val);
              }),
            ),
          ),
          const SizedBox(width: 8),
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: FilledButton.icon(
              onPressed: _isSaving ? null : () => _savePack(region, gtfs),
              style: FilledButton.styleFrom(
                backgroundColor: JetLagColors.measuringGreen,
                foregroundColor: JetLagColors.cardPureWhite,
              ),
              icon: _isSaving
                  ? const SizedBox(
                      width: 14,
                      height: 14,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: JetLagColors.cardPureWhite,
                      ),
                    )
                  : const Icon(Icons.save_outlined, size: 17),
              label: const Text('SAVE PACK'),
            ),
          ),
        ],
      ),
      body: isWide
          ? Row(
              children: [
                SizedBox(
                  width: 430,
                  child: Material(
                    color: JetLagColors.cardPureWhite,
                    child: _buildInspector(region, gtfs, activeStations),
                  ),
                ),
                const VerticalDivider(width: 1),
                Expanded(child: mapWidget),
              ],
            )
          : Column(
              children: [
                SizedBox(height: 240, child: mapWidget),
                Expanded(child: _buildInspector(region, gtfs, activeStations)),
              ],
            ),
    );
  }
}

class _PoiEditorDialog extends StatefulWidget {
  const _PoiEditorDialog({
    required this.existing,
    required this.initialCenter,
    required this.defaultCategory,
  });

  final PoiItem? existing;
  final LatLng initialCenter;
  final PoiCategory defaultCategory;

  @override
  State<_PoiEditorDialog> createState() => _PoiEditorDialogState();
}

class _PoiEditorDialogState extends State<_PoiEditorDialog> {
  late final TextEditingController _nameCtrl;
  late final TextEditingController _latCtrl;
  late final TextEditingController _lngCtrl;
  late PoiCategory _category;

  @override
  void initState() {
    super.initState();
    _nameCtrl = TextEditingController(text: widget.existing?.name ?? '');
    _latCtrl = TextEditingController(
      text: widget.initialCenter.latitude.toStringAsFixed(5),
    );
    _lngCtrl = TextEditingController(
      text: widget.initialCenter.longitude.toStringAsFixed(5),
    );
    _category = widget.existing?.category ?? widget.defaultCategory;
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _latCtrl.dispose();
    _lngCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.existing == null ? 'Add Custom POI' : 'Edit POI'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _nameCtrl,
              decoration: const InputDecoration(
                labelText: 'POI Name',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 10),
            DropdownButtonFormField<PoiCategory>(
              initialValue: _category,
              decoration: const InputDecoration(
                labelText: 'Category',
                border: OutlineInputBorder(),
              ),
              items: PoiCategory.values
                  .map(
                    (cat) => DropdownMenuItem(value: cat, child: Text(cat.label)),
                  )
                  .toList(),
              onChanged: (val) {
                if (val != null) setState(() => _category = val);
              },
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _latCtrl,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                      signed: true,
                    ),
                    decoration: const InputDecoration(
                      labelText: 'Latitude',
                      border: OutlineInputBorder(),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    controller: _lngCtrl,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                      signed: true,
                    ),
                    decoration: const InputDecoration(
                      labelText: 'Longitude',
                      border: OutlineInputBorder(),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () {
            final name = _nameCtrl.text.trim();
            final lat = double.tryParse(_latCtrl.text.trim());
            final lng = double.tryParse(_lngCtrl.text.trim());
            if (name.isEmpty || lat == null || lng == null) return;
            Navigator.of(context).pop(
              PoiItem(
                id:
                    widget.existing?.id ??
                    'poi_custom_${DateTime.now().millisecondsSinceEpoch}',
                category: _category,
                name: name,
                lat: lat,
                lng: lng,
                osmId: widget.existing?.osmId ?? 'custom',
                active: widget.existing?.active ?? true,
              ),
            );
          },
          child: const Text('Apply'),
        ),
      ],
    );
  }
}

class _StationEditorDialog extends StatefulWidget {
  const _StationEditorDialog({required this.initialCenter});

  final LatLng initialCenter;

  @override
  State<_StationEditorDialog> createState() => _StationEditorDialogState();
}

class _StationEditorDialogState extends State<_StationEditorDialog> {
  late final TextEditingController _nameCtrl;
  late final TextEditingController _latCtrl;
  late final TextEditingController _lngCtrl;
  TransitTier _tier = TransitTier.ftnBus;

  @override
  void initState() {
    super.initState();
    _nameCtrl = TextEditingController();
    _latCtrl = TextEditingController(
      text: widget.initialCenter.latitude.toStringAsFixed(5),
    );
    _lngCtrl = TextEditingController(
      text: widget.initialCenter.longitude.toStringAsFixed(5),
    );
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _latCtrl.dispose();
    _lngCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Add Custom Station'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: _nameCtrl,
            decoration: const InputDecoration(
              labelText: 'Station / Stop Name',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 10),
          DropdownButtonFormField<TransitTier>(
            initialValue: _tier,
            decoration: const InputDecoration(
              labelText: 'Transit Tier',
              border: OutlineInputBorder(),
            ),
            items: TransitTier.values
                .map((t) => DropdownMenuItem(value: t, child: Text(t.label)))
                .toList(),
            onChanged: (val) {
              if (val != null) setState(() => _tier = val);
            },
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _latCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Latitude',
                    border: OutlineInputBorder(),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: TextField(
                  controller: _lngCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Longitude',
                    border: OutlineInputBorder(),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () {
            final name = _nameCtrl.text.trim();
            final lat = double.tryParse(_latCtrl.text.trim());
            final lng = double.tryParse(_lngCtrl.text.trim());
            if (name.isEmpty || lat == null || lng == null) return;
            Navigator.of(context).pop(
              CustomStation(
                hubId: 'custom_stn_${DateTime.now().millisecondsSinceEpoch}',
                name: name,
                lat: lat,
                lng: lng,
                tier: _tier,
              ),
            );
          },
          child: const Text('Add'),
        ),
      ],
    );
  }
}
