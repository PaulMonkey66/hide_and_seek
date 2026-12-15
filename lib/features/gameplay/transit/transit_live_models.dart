import 'package:flutter/material.dart';

/// Single upcoming departure for a stop or hub (strictly future only).
class StopDeparture {
  const StopDeparture({
    required this.stopId,
    required this.routeId,
    required this.routeShortName,
    required this.routeLongName,
    required this.colorHex,
    required this.tier,
    required this.headsign,
    required this.departureEpochSec,
    required this.minutesUntil,
    required this.isRealtime,
    this.delaySeconds,
  });

  final String stopId;
  final String routeId;
  final String routeShortName;
  final String routeLongName;
  final String colorHex;
  final String tier;
  final String headsign;
  final int departureEpochSec;
  final int minutesUntil;
  final bool isRealtime;
  final int? delaySeconds;

  Color get routeColor {
    final cleaned = colorHex.replaceFirst('#', '').trim();
    if (cleaned.length == 6) {
      final parsed = int.tryParse('FF$cleaned', radix: 16);
      if (parsed != null) return Color(parsed);
    }
    return const Color(0xFF1E2B3A);
  }

  DateTime get departureTimeLocal =>
      DateTime.fromMillisecondsSinceEpoch(departureEpochSec * 1000).toLocal();

  factory StopDeparture.fromJson(Map<String, dynamic> json) {
    return StopDeparture(
      stopId: (json['stopId'] ?? '').toString(),
      routeId: (json['routeId'] ?? '').toString(),
      routeShortName: (json['routeShortName'] ?? '').toString(),
      routeLongName: (json['routeLongName'] ?? '').toString(),
      colorHex: (json['colorHex'] ?? '#1E2B3A').toString(),
      tier: (json['tier'] ?? 'ftn_bus').toString(),
      headsign: (json['headsign'] ?? '').toString(),
      departureEpochSec: (json['departureEpochSec'] as num?)?.toInt() ?? 0,
      minutesUntil: (json['minutesUntil'] as num?)?.toInt() ?? 0,
      isRealtime: json['isRealtime'] == true,
      delaySeconds: (json['delaySeconds'] as num?)?.toInt(),
    );
  }
}

/// Active GTFS-RT service alert matching the tapped stop or its routes.
class TransitServiceAlert {
  const TransitServiceAlert({
    required this.id,
    required this.headerText,
    required this.descriptionText,
    this.effect,
    this.cause,
  });

  final String id;
  final String headerText;
  final String descriptionText;
  final String? effect;
  final String? cause;

  factory TransitServiceAlert.fromJson(Map<String, dynamic> json) {
    return TransitServiceAlert(
      id: (json['id'] ?? '').toString(),
      headerText: (json['headerText'] ?? '').toString(),
      descriptionText: (json['descriptionText'] ?? '').toString(),
      effect: json['effect']?.toString(),
      cause: json['cause']?.toString(),
    );
  }
}

/// Response returned by `getStopDepartures`.
class StopDeparturesResponse {
  const StopDeparturesResponse({
    required this.regionId,
    required this.fetchedAtEpochSec,
    required this.fromCache,
    required this.dailyApiCalls,
    required this.departures,
    required this.alerts,
  });

  final String regionId;
  final int fetchedAtEpochSec;
  final bool fromCache;
  final int dailyApiCalls;
  final List<StopDeparture> departures;
  final List<TransitServiceAlert> alerts;

  factory StopDeparturesResponse.fromJson(Map<String, dynamic> json) {
    final rawDeps = (json['departures'] as List<dynamic>? ?? const []);
    final rawAlerts = (json['alerts'] as List<dynamic>? ?? const []);
    return StopDeparturesResponse(
      regionId: (json['regionId'] ?? 'lower_mainland_bc').toString(),
      fetchedAtEpochSec: (json['fetchedAtEpochSec'] as num?)?.toInt() ?? 0,
      fromCache: json['fromCache'] == true,
      dailyApiCalls: (json['dailyApiCalls'] as num?)?.toInt() ?? 0,
      departures: rawDeps
          .whereType<Map>()
          .map((e) => StopDeparture.fromJson(Map<String, dynamic>.from(e)))
          .toList(),
      alerts: rawAlerts
          .whereType<Map>()
          .map((e) => TransitServiceAlert.fromJson(Map<String, dynamic>.from(e)))
          .toList(),
    );
  }
}

/// One walk or transit segment returned by Google Routes API (`computeRoutes`).
class TransitEtaLeg {
  const TransitEtaLeg({
    required this.mode,
    required this.durationMin,
    required this.distanceMeters,
    this.lineShortName,
    this.lineName,
    this.lineColorHex,
    this.vehicleType,
    this.headsign,
    this.departureStop,
    this.arrivalStop,
    this.departureTimeIso,
    this.stopCount,
  });

  final String mode;
  final int durationMin;
  final int distanceMeters;
  final String? lineShortName;
  final String? lineName;
  final String? lineColorHex;
  final String? vehicleType;
  final String? headsign;
  final String? departureStop;
  final String? arrivalStop;
  final String? departureTimeIso;
  final int? stopCount;

  bool get isWalk => mode == 'WALK';

  Color get legColor {
    final raw = lineColorHex;
    if (raw != null) {
      final cleaned = raw.replaceFirst('#', '').trim();
      if (cleaned.length == 6) {
        final parsed = int.tryParse('FF$cleaned', radix: 16);
        if (parsed != null) return Color(parsed);
      }
    }
    return isWalk ? const Color(0xFF5B6B7A) : const Color(0xFF1E2B3A);
  }

  factory TransitEtaLeg.fromJson(Map<String, dynamic> json) {
    return TransitEtaLeg(
      mode: (json['mode'] ?? 'WALK').toString(),
      durationMin: (json['durationMin'] as num?)?.toInt() ?? 1,
      distanceMeters: (json['distanceMeters'] as num?)?.toInt() ?? 0,
      lineShortName: json['lineShortName']?.toString(),
      lineName: json['lineName']?.toString(),
      lineColorHex: json['lineColorHex']?.toString(),
      vehicleType: json['vehicleType']?.toString(),
      headsign: json['headsign']?.toString(),
      departureStop: json['departureStop']?.toString(),
      arrivalStop: json['arrivalStop']?.toString(),
      departureTimeIso: json['departureTimeIso']?.toString(),
      stopCount: (json['stopCount'] as num?)?.toInt(),
    );
  }
}

/// Response returned by `getTransitEta`.
class TransitEtaResult {
  const TransitEtaResult({
    required this.durationSec,
    required this.durationText,
    required this.distanceMeters,
    required this.legs,
    required this.cached,
  });

  final int durationSec;
  final String durationText;
  final int distanceMeters;
  final List<TransitEtaLeg> legs;
  final bool cached;

  factory TransitEtaResult.fromJson(Map<String, dynamic> json) {
    final rawLegs = (json['legs'] as List<dynamic>? ?? const []);
    return TransitEtaResult(
      durationSec: (json['durationSec'] as num?)?.toInt() ?? 0,
      durationText: (json['durationText'] ?? '').toString(),
      distanceMeters: (json['distanceMeters'] as num?)?.toInt() ?? 0,
      legs: rawLegs
          .whereType<Map>()
          .map((e) => TransitEtaLeg.fromJson(Map<String, dynamic>.from(e)))
          .toList(),
      cached: json['cached'] == true,
    );
  }
}
