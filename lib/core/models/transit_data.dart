import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

/// Gameplay tier classification for TransLink / regional transit routes & hubs.
enum TransitTier {
  railFerry('rail_ferry', 'SkyTrain + SeaBus'),
  rapidBus('rapidbus', 'RapidBus / B-Line'),
  wce('wce', 'West Coast Express'),
  ftnBus('ftn_bus', 'Frequent / Local Bus');

  const TransitTier(this.wireValue, this.label);

  final String wireValue;
  final String label;

  static TransitTier fromWire(String? raw) {
    for (final tier in TransitTier.values) {
      if (tier.wireValue == raw) {
        return tier;
      }
    }
    return TransitTier.ftnBus;
  }
}

/// Clustered logical station or directional bus stop hub.
class TransitHub {
  const TransitHub({
    required this.hubId,
    required this.name,
    required this.nameLength,
    required this.lat,
    required this.lng,
    required this.childStopIds,
    required this.routeIds,
    required this.routeShortNames,
    required this.tiers,
    required this.primaryTier,
    required this.peakOnly,
    this.elevationM,
  });

  final String hubId;
  final String name;
  final int nameLength;
  final double lat;
  final double lng;
  final List<String> childStopIds;
  final List<String> routeIds;
  final List<String> routeShortNames;
  final List<TransitTier> tiers;
  final TransitTier primaryTier;
  final bool peakOnly;
  final double? elevationM;

  LatLng get latLng => LatLng(lat, lng);

  factory TransitHub.fromJson(Map<String, dynamic> json) {
    final name = (json['name'] ?? '').toString();
    final rawTiers = (json['tiers'] as List<dynamic>? ?? const [])
        .map((e) => TransitTier.fromWire(e.toString()))
        .toList();
    return TransitHub(
      hubId: (json['hubId'] ?? '').toString(),
      name: name,
      nameLength: (json['nameLength'] as num?)?.toInt() ?? name.length,
      lat: (json['lat'] as num).toDouble(),
      lng: (json['lng'] as num).toDouble(),
      childStopIds: (json['childStopIds'] as List<dynamic>? ?? const [])
          .map((e) => e.toString())
          .toList(),
      routeIds: (json['routeIds'] as List<dynamic>? ?? const [])
          .map((e) => e.toString())
          .toList(),
      routeShortNames: (json['routeShortNames'] as List<dynamic>? ?? const [])
          .map((e) => e.toString())
          .toList(),
      tiers: rawTiers,
      primaryTier: TransitTier.fromWire(json['primaryTier']?.toString()),
      peakOnly: json['peakOnly'] == true,
      elevationM: (json['elevationM'] as num?)?.toDouble(),
    );
  }
}

/// Normalized GTFS route with tier, display hex color, and simplified polylines.
class TransitRouteLine {
  const TransitRouteLine({
    required this.routeId,
    required this.shortName,
    required this.longName,
    required this.tier,
    required this.colorHex,
    required this.peakOnly,
    required this.polylines,
  });

  final String routeId;
  final String shortName;
  final String longName;
  final TransitTier tier;
  final String colorHex;
  final bool peakOnly;
  final List<List<LatLng>> polylines;

  Color get color {
    final cleaned = colorHex.replaceFirst('#', '').trim();
    if (cleaned.length == 6) {
      final parsed = int.tryParse('FF$cleaned', radix: 16);
      if (parsed != null) return Color(parsed);
    }
    return const Color(0xFF1E2B3A);
  }

  factory TransitRouteLine.fromJson(Map<String, dynamic> json) {
    final rawPolylines = json['polylines'] as List<dynamic>? ?? const [];
    final parsedPolylines = <List<LatLng>>[];
    for (final poly in rawPolylines) {
      if (poly is! List) continue;
      final points = <LatLng>[];
      for (final coord in poly) {
        if (coord is List && coord.length >= 2) {
          points.add(
            LatLng(
              (coord[0] as num).toDouble(),
              (coord[1] as num).toDouble(),
            ),
          );
        }
      }
      if (points.length >= 2) {
        parsedPolylines.add(points);
      }
    }
    return TransitRouteLine(
      routeId: (json['routeId'] ?? '').toString(),
      shortName: (json['shortName'] ?? '').toString(),
      longName: (json['longName'] ?? '').toString(),
      tier: TransitTier.fromWire(json['tier']?.toString()),
      colorHex: (json['colorHex'] ?? '#1E2B3A').toString(),
      peakOnly: json['peakOnly'] == true,
      polylines: parsedPolylines,
    );
  }
}

/// Normalized GTFS Static bundle loaded from Cloud Storage (`gtfs_normalized.json`).
class GtfsDataset {
  const GtfsDataset({
    required this.regionId,
    required this.displayName,
    required this.attribution,
    required this.generatedAtUtc,
    required this.routes,
    required this.hubs,
  });

  final String regionId;
  final String displayName;
  final String attribution;
  final String generatedAtUtc;
  final List<TransitRouteLine> routes;
  final List<TransitHub> hubs;

  List<TransitHub> get railFerryHubs => hubs
      .where((hub) => hub.primaryTier == TransitTier.railFerry)
      .toList();

  List<TransitRouteLine> get railFerryRoutes =>
      routes.where((route) => route.tier == TransitTier.railFerry).toList();

  factory GtfsDataset.fromJson(Map<String, dynamic> json) {
    final routes = (json['routes'] as List<dynamic>? ?? const [])
        .map((item) => TransitRouteLine.fromJson(item as Map<String, dynamic>))
        .toList();
    final hubs = (json['hubs'] as List<dynamic>? ?? const [])
        .map((item) => TransitHub.fromJson(item as Map<String, dynamic>))
        .toList();
    return GtfsDataset(
      regionId: (json['regionId'] ?? 'lower_mainland_bc').toString(),
      displayName: (json['displayName'] ?? 'Lower Mainland, BC').toString(),
      attribution: (json['attribution'] ?? '').toString(),
      generatedAtUtc: (json['generatedAtUtc'] ?? '').toString(),
      routes: routes,
      hubs: hubs,
    );
  }
}
