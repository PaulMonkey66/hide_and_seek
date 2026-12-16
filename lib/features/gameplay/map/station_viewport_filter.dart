import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

import '../../../app/design_tokens.dart';
import '../../../core/models/area_pack.dart';
import '../../../core/models/region_data.dart';
import '../../../core/models/transit_data.dart';
import '../../../core/utils/geo_polygon_utils.dart';
import 'map_dot_icons.dart';

/// Minimum zoom where RapidBus & WCE dots appear on medium/large maps.
const double kRapidBusMinZoom = 12.0;

/// Minimum zoom where local/FTN bus stop dots reveal cleanly at neighborhood/corridor level.
const double kLocalBusMinZoom = 13.5;

/// Filtered transit hubs for the active map viewport & zoom level.
class ViewportStationResult {
  const ViewportStationResult({
    required this.visibleStations,
    required this.hiddenBusCount,
    this.zoomHintText,
  });

  final List<TransitHub> visibleStations;
  final int hiddenBusCount;
  final String? zoomHintText;
}

/// Complete map overlay bundle shared between Web Curator and Mobile Preview.
class AreaPackMapOverlays {
  const AreaPackMapOverlays({
    required this.polygons,
    required this.polylines,
    required this.markers,
    required this.renderedStationCount,
    this.zoomHintText,
  });

  final Set<Polygon> polygons;
  final Set<Polyline> polylines;
  final Set<Marker> markers;
  final int renderedStationCount;
  final String? zoomHintText;
}

GeoBounds? _paddedBounds(LatLngBounds? region) {
  if (region == null) return null;
  final latSpan = (region.northeast.latitude - region.southwest.latitude).abs();
  final lngSpan = (region.northeast.longitude - region.southwest.longitude)
      .abs();
  final padLat = math.max(latSpan * 0.12, 0.002);
  final padLng = math.max(lngSpan * 0.12, 0.002);
  return GeoBounds(
    minLat: region.southwest.latitude - padLat,
    maxLat: region.northeast.latitude + padLat,
    minLng: region.southwest.longitude - padLng,
    maxLng: region.northeast.longitude + padLng,
  );
}

/// Option B zoom-tiered + viewport-filtered station selector:
/// - SkyTrain + SeaBus (`railFerry`) are always visible in viewport.
/// - RapidBus & WCE stay visible when zoomed out on small/bus-spine packs
///   (like North Shore Only), otherwise reveal at `zoom >= 12.0`.
/// - Local/FTN bus stops reveal 100% inside the visible viewport at `zoom >= 13.5`.
ViewportStationResult filterStationsForCamera({
  required List<TransitHub> allStations,
  required double zoom,
  required LatLngBounds? visibleRegion,
  required GameScale packScale,
}) {
  final railCount = allStations
      .where((h) => h.primaryTier == TransitTier.railFerry)
      .length;
  final isSmallBusSpine = packScale == GameScale.small || railCount <= 3;
  final padded = _paddedBounds(visibleRegion);

  final visible = <TransitHub>[];
  var hiddenBusCount = 0;

  for (final hub in allStations) {
    final inViewport = padded == null || boundsContains(padded, hub.latLng);
    switch (hub.primaryTier) {
      case TransitTier.railFerry:
        if (inViewport) visible.add(hub);
      case TransitTier.rapidBus:
        if ((isSmallBusSpine || zoom >= kRapidBusMinZoom) && inViewport) {
          visible.add(hub);
        }
      case TransitTier.wce:
        if (zoom >= kRapidBusMinZoom && inViewport) {
          visible.add(hub);
        }
      case TransitTier.ftnBus:
        if (zoom < kLocalBusMinZoom) {
          hiddenBusCount++;
        } else if (visibleRegion != null && inViewport) {
          visible.add(hub);
        }
    }
  }

  final hint = hiddenBusCount > 0
      ? 'Zoom in for $hiddenBusCount bus stops'
      : null;

  return ViewportStationResult(
    visibleStations: visible,
    hiddenBusCount: hiddenBusCount,
    zoomHintText: hint,
  );
}

/// Builds boundary polygons, route polylines, and Option B zoom-proportional dot markers.
AreaPackMapOverlays buildAreaPackMapOverlays({
  required AreaPack pack,
  required RegionData region,
  required GtfsDataset? gtfs,
  required List<TransitHub> activeStations,
  required double zoom,
  required LatLngBounds? visibleRegion,
  required MapDotIconSet dotIcons,
  Set<TransitTier>? overrideEnabledTiers,
  bool suppressPackFogMask = false,
  Set<String>? remainingStationIds,
  Set<String> manualStruckStationIds = const <String>{},
  void Function(TransitHub hub)? onHubTap,
}) {
  final polygons = <Polygon>{};
  final polylines = <Polyline>{};
  final playable = pack.resolvePlayableRings(region);
  if (playable.isNotEmpty) {
    final unionedHoles = unionPlayableRings(playable);
    if (unionedHoles.isNotEmpty) {
      if (!suppressPackFogMask) {
        polygons.add(
          Polygon(
            polygonId: const PolygonId('pack_fog_mask'),
            points: buildFogOfWarOuterRing(),
            holes: unionedHoles,
            strokeWidth: 0,
            fillColor: JetLagColors.fogOfWarSlate.withValues(alpha: 0.30),
            zIndex: 1,
          ),
        );
      }
      for (var i = 0; i < unionedHoles.length; i++) {
        final ring = unionedHoles[i];
        if (ring.length < 3) continue;
        polylines.add(
          Polyline(
            polylineId: PolylineId('pack_perimeter_$i'),
            points: [...ring, ring.first],
            color: JetLagColors.midnightNavy.withValues(alpha: 0.85),
            width: 2,
            zIndex: 2,
            jointType: JointType.round,
          ),
        );
      }
    }

    for (var i = 0; i < playable.length; i++) {
      final pts = playable[i].points;
      if (pts.length < 3) continue;
      polygons.add(
        Polygon(
          polygonId: PolygonId('pack_muni_border_$i'),
          points: pts,
          fillColor: Colors.transparent,
          strokeColor: JetLagColors.midnightNavy.withValues(alpha: 0.35),
          strokeWidth: 1,
          zIndex: 2,
        ),
      );
    }
  }
  for (final zone in pack.excludedZones) {
    if (zone.ring.points.length < 3) continue;
    polygons.add(
      Polygon(
        polygonId: PolygonId('pack_excl_${zone.id}'),
        points: zone.ring.points,
        strokeColor: JetLagColors.signalRed,
        strokeWidth: 2,
        fillColor: JetLagColors.signalRed.withValues(alpha: 0.30),
        zIndex: 3,
      ),
    );
  }

  if (gtfs != null) {
    final enabledTiers =
        overrideEnabledTiers ?? pack.enabledTransitTiers.toSet();
    for (final route in gtfs.routes) {
      if (!enabledTiers.contains(route.tier)) continue;
      for (var i = 0; i < route.polylines.length; i++) {
        polylines.add(
          Polyline(
            polylineId: PolylineId('pack_route_${route.routeId}_$i'),
            points: route.polylines[i],
            color: route.color,
            width: route.tier == TransitTier.railFerry ? 4 : 2,
            zIndex: 4,
            jointType: JointType.round,
            startCap: Cap.roundCap,
            endCap: Cap.roundCap,
          ),
        );
      }
    }
  }

  final filtered = filterStationsForCamera(
    allStations: activeStations,
    zoom: zoom,
    visibleRegion: visibleRegion,
    packScale: pack.effectiveScale,
  );

  final markers = <Marker>{};
  for (final hub in filtered.visibleStations) {
    final isEliminated =
        remainingStationIds != null && !remainingStationIds.contains(hub.hubId);
    final isStruck = manualStruckStationIds.contains(hub.hubId);
    final isDimmed = isEliminated || isStruck;
    final zIndex = switch (hub.primaryTier) {
      TransitTier.railFerry => 30,
      TransitTier.rapidBus || TransitTier.wce => 20,
      TransitTier.ftnBus => 10,
    };
    final routeSummary = hub.routeShortNames.isEmpty
        ? hub.primaryTier.label
        : hub.routeShortNames.take(5).join(' • ');
    final statusPrefix = isEliminated
        ? '[Eliminated] '
        : isStruck
        ? '[Struck] '
        : '';
    markers.add(
      Marker(
        markerId: MarkerId('hub_${hub.hubId}'),
        position: hub.latLng,
        anchor: const Offset(0.5, 0.5),
        alpha: isDimmed ? 0.25 : 1.0,
        zIndexInt: isDimmed ? 1 : zIndex,
        icon: dotIcons.forTier(hub.primaryTier, zoom: zoom),
        onTap: onHubTap != null ? () => onHubTap(hub) : null,
        infoWindow: InfoWindow(
          title: hub.name,
          snippet: '$statusPrefix$routeSummary',
        ),
      ),
    );
  }

  return AreaPackMapOverlays(
    polygons: polygons,
    polylines: polylines,
    markers: markers,
    renderedStationCount: filtered.visibleStations.length,
    zoomHintText: filtered.zoomHintText,
  );
}
