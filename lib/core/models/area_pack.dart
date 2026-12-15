import 'package:cloud_firestore/cloud_firestore.dart';

import '../utils/geo_polygon_utils.dart';
import 'poi_item.dart';
import 'region_data.dart';
import 'transit_data.dart';

/// Safety or out-of-bounds cutout drawn inside an Area Pack.
class ExclusionZone {
  const ExclusionZone({
    required this.id,
    required this.name,
    required this.ring,
  });

  final String id;
  final String name;
  final GeoRing ring;

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'ring': ring.toJson(),
  };

  factory ExclusionZone.fromJson(Map<String, dynamic> json) {
    return ExclusionZone(
      id: (json['id'] ?? '').toString(),
      name: (json['name'] ?? 'Excluded Zone').toString(),
      ring: GeoRing.fromJson(
        json['ring'] as Map<String, dynamic>? ?? const {'pts': <double>[]},
      ),
    );
  }
}

/// User-added custom station or ferry landing curated inside an Area Pack.
class CustomStation {
  const CustomStation({
    required this.hubId,
    required this.name,
    required this.lat,
    required this.lng,
    this.tier = TransitTier.ftnBus,
  });

  final String hubId;
  final String name;
  final double lat;
  final double lng;
  final TransitTier tier;

  TransitHub toTransitHub() {
    return TransitHub(
      hubId: hubId,
      name: name,
      nameLength: name.length,
      lat: lat,
      lng: lng,
      childStopIds: const <String>[],
      routeIds: const <String>[],
      routeShortNames: const ['Custom'],
      tiers: <TransitTier>[tier],
      primaryTier: tier,
      peakOnly: tier == TransitTier.wce,
    );
  }

  Map<String, dynamic> toJson() => {
    'hubId': hubId,
    'name': name,
    'lat': lat,
    'lng': lng,
    'tier': tier.wireValue,
  };

  factory CustomStation.fromJson(Map<String, dynamic> json) {
    return CustomStation(
      hubId: (json['hubId'] ?? '').toString(),
      name: (json['name'] ?? 'Custom Stop').toString(),
      lat: (json['lat'] as num).toDouble(),
      lng: (json['lng'] as num).toDouble(),
      tier: TransitTier.fromWire(json['tier']?.toString()),
    );
  }
}

/// Curated playable territory, transit layers, stations, and POIs saved to Firestore.
class AreaPack {
  const AreaPack({
    required this.id,
    required this.ownerUid,
    this.sharedWithUids = const <String>[],
    required this.name,
    this.regionId = 'lower_mainland_bc',
    this.unitSystem = 'metric',
    this.suggestedScale = GameScale.small,
    this.scaleOverride,
    this.selectedMunicipalityIds = const <String>[],
    this.customBoundaryRings = const <GeoRing>[],
    this.excludedZones = const <ExclusionZone>[],
    this.enabledTransitTiers = const <TransitTier>[
      TransitTier.railFerry,
      TransitTier.rapidBus,
    ],
    this.removedHubIds = const <String>[],
    this.addedHubIds = const <String>[],
    this.customStations = const <CustomStation>[],
    this.pois = const <PoiItem>[],
    this.enabledLandmassIds = const <String>[],
    this.cachedStationCount = 0,
    this.cachedAreaSqKm = 0.0,
    this.cachedBounds,
    this.updatedAt,
    this.usageCount = 0,
  });

  final String id;
  final String ownerUid;
  final List<String> sharedWithUids;
  final String name;
  final String regionId;
  final String unitSystem;
  final GameScale suggestedScale;
  final GameScale? scaleOverride;
  final List<String> selectedMunicipalityIds;
  final List<GeoRing> customBoundaryRings;
  final List<ExclusionZone> excludedZones;
  final List<TransitTier> enabledTransitTiers;
  final List<String> removedHubIds;
  final List<String> addedHubIds;
  final List<CustomStation> customStations;
  final List<PoiItem> pois;
  final List<String> enabledLandmassIds;
  final int cachedStationCount;
  final double cachedAreaSqKm;
  final GeoBounds? cachedBounds;
  final DateTime? updatedAt;
  final int usageCount;

  GameScale get effectiveScale => scaleOverride ?? suggestedScale;

  List<PoiItem> get activePois => pois.where((p) => p.active).toList();

  List<GeoRing> get excludedRings => excludedZones.map((e) => e.ring).toList();

  /// Returns active outer rings from either Custom Border Override or selected municipalities.
  List<GeoRing> resolvePlayableRings(RegionData region) {
    if (customBoundaryRings.isNotEmpty) {
      return customBoundaryRings;
    }
    final selectedSet = selectedMunicipalityIds.toSet();
    final rings = <GeoRing>[];
    for (final muni in region.municipalities) {
      if (selectedSet.contains(muni.id)) {
        rings.addAll(muni.rings);
      }
    }
    return rings;
  }

  /// Resolves active transit hubs inside playable bounds minus exclusions + overrides.
  List<TransitHub> resolveActiveStations(RegionData region, GtfsDataset gtfs) {
    final playable = resolvePlayableRings(region);
    final excluded = excludedRings;
    final enabledTiers = enabledTransitTiers.toSet();
    final removedSet = removedHubIds.toSet();
    final addedSet = addedHubIds.toSet();

    final result = <TransitHub>[];
    for (final hub in gtfs.hubs) {
      if (removedSet.contains(hub.hubId)) continue;
      if (addedSet.contains(hub.hubId)) {
        result.add(hub);
        continue;
      }
      final matchesTier = hub.tiers.any(enabledTiers.contains);
      if (!matchesTier) continue;
      if (isPointPlayable(
        hub.latLng,
        playableRings: playable,
        excludedRings: excluded,
      )) {
        result.add(hub);
      }
    }
    for (final custom in customStations) {
      result.add(custom.toTransitHub());
    }
    return result;
  }

  /// Updates cached bounds, area, station count, and Scale Advisor suggestion.
  AreaPack recomputeSummaries(RegionData region, GtfsDataset? gtfs) {
    final playable = resolvePlayableRings(region);
    final bounds = computeBoundsForRings(playable);
    final areaSqKm = estimateRingsAreaSqKm(playable);
    final stationCount = gtfs != null
        ? resolveActiveStations(region, gtfs).length
        : cachedStationCount;
    final suggested = suggestGameScale(
      stationCount: stationCount,
      areaSqKm: areaSqKm,
    );
    return copyWith(
      cachedBounds: bounds,
      clearCachedBounds: bounds == null,
      cachedAreaSqKm: areaSqKm,
      cachedStationCount: stationCount,
      suggestedScale: suggested,
    );
  }

  AreaPack copyWith({
    String? id,
    String? ownerUid,
    List<String>? sharedWithUids,
    String? name,
    String? regionId,
    String? unitSystem,
    GameScale? suggestedScale,
    GameScale? scaleOverride,
    bool clearScaleOverride = false,
    List<String>? selectedMunicipalityIds,
    List<GeoRing>? customBoundaryRings,
    List<ExclusionZone>? excludedZones,
    List<TransitTier>? enabledTransitTiers,
    List<String>? removedHubIds,
    List<String>? addedHubIds,
    List<CustomStation>? customStations,
    List<PoiItem>? pois,
    List<String>? enabledLandmassIds,
    int? cachedStationCount,
    double? cachedAreaSqKm,
    GeoBounds? cachedBounds,
    bool clearCachedBounds = false,
    DateTime? updatedAt,
    int? usageCount,
  }) {
    return AreaPack(
      id: id ?? this.id,
      ownerUid: ownerUid ?? this.ownerUid,
      sharedWithUids: sharedWithUids ?? this.sharedWithUids,
      name: name ?? this.name,
      regionId: regionId ?? this.regionId,
      unitSystem: unitSystem ?? this.unitSystem,
      suggestedScale: suggestedScale ?? this.suggestedScale,
      scaleOverride: clearScaleOverride
          ? null
          : (scaleOverride ?? this.scaleOverride),
      selectedMunicipalityIds:
          selectedMunicipalityIds ?? this.selectedMunicipalityIds,
      customBoundaryRings: customBoundaryRings ?? this.customBoundaryRings,
      excludedZones: excludedZones ?? this.excludedZones,
      enabledTransitTiers: enabledTransitTiers ?? this.enabledTransitTiers,
      removedHubIds: removedHubIds ?? this.removedHubIds,
      addedHubIds: addedHubIds ?? this.addedHubIds,
      customStations: customStations ?? this.customStations,
      pois: pois ?? this.pois,
      enabledLandmassIds: enabledLandmassIds ?? this.enabledLandmassIds,
      cachedStationCount: cachedStationCount ?? this.cachedStationCount,
      cachedAreaSqKm: cachedAreaSqKm ?? this.cachedAreaSqKm,
      cachedBounds: clearCachedBounds
          ? null
          : (cachedBounds ?? this.cachedBounds),
      updatedAt: updatedAt ?? this.updatedAt,
      usageCount: usageCount ?? this.usageCount,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'ownerUid': ownerUid,
      'sharedWithUids': sharedWithUids,
      'name': name,
      'regionId': regionId,
      'unitSystem': unitSystem,
      'suggestedScale': suggestedScale.wireValue,
      if (scaleOverride != null) 'scaleOverride': scaleOverride!.wireValue,
      'selectedMunicipalityIds': selectedMunicipalityIds,
      'customBoundaryRings': customBoundaryRings
          .map((r) => r.toJson())
          .toList(),
      'excludedZones': excludedZones.map((e) => e.toJson()).toList(),
      'enabledTransitTiers': enabledTransitTiers
          .map((t) => t.wireValue)
          .toList(),
      'removedHubIds': removedHubIds,
      'addedHubIds': addedHubIds,
      'customStations': customStations.map((s) => s.toJson()).toList(),
      'pois': pois.map((p) => p.toJson()).toList(),
      'enabledLandmassIds': enabledLandmassIds,
      'cachedStationCount': cachedStationCount,
      'cachedAreaSqKm': cachedAreaSqKm,
      if (cachedBounds != null) 'cachedBounds': cachedBounds!.toJson(),
      'updatedAt': (updatedAt ?? DateTime.now()).toUtc().toIso8601String(),
      'usageCount': usageCount,
    };
  }

  factory AreaPack.fromJson(Map<String, dynamic> json, {String? docId}) {
    DateTime? parsedUpdatedAt;
    final rawUpdated = json['updatedAt'];
    if (rawUpdated is Timestamp) {
      parsedUpdatedAt = rawUpdated.toDate();
    } else if (rawUpdated is String) {
      parsedUpdatedAt = DateTime.tryParse(rawUpdated);
    }

    return AreaPack(
      id: docId ?? (json['id'] ?? '').toString(),
      ownerUid: (json['ownerUid'] ?? '').toString(),
      sharedWithUids: (json['sharedWithUids'] as List<dynamic>? ?? const [])
          .map((e) => e.toString())
          .toList(),
      name: (json['name'] ?? 'Untitled Area Pack').toString(),
      regionId: (json['regionId'] ?? 'lower_mainland_bc').toString(),
      unitSystem: (json['unitSystem'] ?? 'metric').toString(),
      suggestedScale: GameScale.fromWire(json['suggestedScale']?.toString()),
      scaleOverride: json['scaleOverride'] != null
          ? GameScale.fromWire(json['scaleOverride']?.toString())
          : null,
      selectedMunicipalityIds:
          (json['selectedMunicipalityIds'] as List<dynamic>? ?? const [])
              .map((e) => e.toString())
              .toList(),
      customBoundaryRings:
          (json['customBoundaryRings'] as List<dynamic>? ?? const [])
              .map((e) => GeoRing.fromJson(e as Map<String, dynamic>))
              .toList(),
      excludedZones: (json['excludedZones'] as List<dynamic>? ?? const [])
          .map((e) => ExclusionZone.fromJson(e as Map<String, dynamic>))
          .toList(),
      enabledTransitTiers:
          (json['enabledTransitTiers'] as List<dynamic>? ?? const [])
              .map((e) => TransitTier.fromWire(e.toString()))
              .toList(),
      removedHubIds: (json['removedHubIds'] as List<dynamic>? ?? const [])
          .map((e) => e.toString())
          .toList(),
      addedHubIds: (json['addedHubIds'] as List<dynamic>? ?? const [])
          .map((e) => e.toString())
          .toList(),
      customStations: (json['customStations'] as List<dynamic>? ?? const [])
          .map((e) => CustomStation.fromJson(e as Map<String, dynamic>))
          .toList(),
      pois: (json['pois'] as List<dynamic>? ?? const [])
          .map((e) => PoiItem.fromJson(e as Map<String, dynamic>))
          .toList(),
      enabledLandmassIds:
          (json['enabledLandmassIds'] as List<dynamic>? ?? const [])
              .map((e) => e.toString())
              .toList(),
      cachedStationCount: (json['cachedStationCount'] as num?)?.toInt() ?? 0,
      cachedAreaSqKm: (json['cachedAreaSqKm'] as num?)?.toDouble() ?? 0.0,
      cachedBounds: json['cachedBounds'] is Map<String, dynamic>
          ? GeoBounds.fromJson(json['cachedBounds'] as Map<String, dynamic>)
          : null,
      updatedAt: parsedUpdatedAt,
      usageCount: (json['usageCount'] as num?)?.toInt() ?? 0,
    );
  }
}

/// Starter presets matching the curated Lower Mainland game packs.
class AreaPackTemplates {
  static List<String> _matchMunicipalityIds(
    RegionData region,
    List<String> targetNames,
  ) {
    final loweredTargets = targetNames.map((e) => e.toLowerCase()).toSet();
    return region.municipalities
        .where((m) {
          final lowerName = m.name.toLowerCase();
          if (loweredTargets.contains(lowerName)) return true;
          return loweredTargets.any((t) => lowerName.startsWith('$t '));
        })
        .map((m) => m.id)
        .toList();
  }

  static List<PoiItem> _filterSeedPois(
    RegionData region,
    List<GeoRing> playableRings,
  ) {
    final filtered = <PoiItem>[];
    for (final poi in region.defaultPois) {
      final inside = pointInAnyRing(poi.latLng, playableRings);
      if (inside || poi.category == PoiCategory.commercialAirport) {
        filtered.add(poi);
      }
    }
    return filtered;
  }

  static AreaPack _buildPreset({
    required String idPrefix,
    required String ownerUid,
    required String name,
    required RegionData region,
    required List<String> municipalityNames,
    required List<TransitTier> tiers,
    GtfsDataset? gtfs,
  }) {
    final muniIds = municipalityNames.isEmpty
        ? region.municipalities.map((m) => m.id).toList()
        : _matchMunicipalityIds(region, municipalityNames);
    final base = AreaPack(
      id: '${idPrefix}_${DateTime.now().millisecondsSinceEpoch}',
      ownerUid: ownerUid,
      name: name,
      regionId: region.regionId,
      selectedMunicipalityIds: muniIds,
      enabledTransitTiers: tiers,
      enabledLandmassIds: region.landmasses.map((l) => l.id).toList(),
    );
    final playable = base.resolvePlayableRings(region);
    final withPois = base.copyWith(pois: _filterSeedPois(region, playable));
    return withPois.recomputeSummaries(region, gtfs);
  }

  static AreaPack northShoreOnly({
    required String ownerUid,
    required RegionData region,
    GtfsDataset? gtfs,
  }) {
    return _buildPreset(
      idPrefix: 'north_shore',
      ownerUid: ownerUid,
      name: 'North Shore Only',
      region: region,
      municipalityNames: const [
        'North Vancouver',
        'District of North Vancouver',
        'West Vancouver',
      ],
      tiers: const [
        TransitTier.railFerry,
        TransitTier.rapidBus,
        TransitTier.ftnBus,
      ],
      gtfs: gtfs,
    );
  }

  static AreaPack vancouverOnly({
    required String ownerUid,
    required RegionData region,
    GtfsDataset? gtfs,
  }) {
    return _buildPreset(
      idPrefix: 'vancouver_only',
      ownerUid: ownerUid,
      name: 'Vancouver Only',
      region: region,
      municipalityNames: const ['Vancouver', 'University Endowment Lands'],
      tiers: const [TransitTier.railFerry, TransitTier.rapidBus],
      gtfs: gtfs,
    );
  }

  static AreaPack metroVancouver({
    required String ownerUid,
    required RegionData region,
    GtfsDataset? gtfs,
  }) {
    return _buildPreset(
      idPrefix: 'metro_vancouver',
      ownerUid: ownerUid,
      name: 'Metro Vancouver',
      region: region,
      municipalityNames: const <String>[],
      tiers: const [
        TransitTier.railFerry,
        TransitTier.rapidBus,
        TransitTier.wce,
      ],
      gtfs: gtfs,
    );
  }
}
