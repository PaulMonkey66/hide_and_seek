import 'dart:math' as math;

import 'package:google_maps_flutter/google_maps_flutter.dart';

import '../../core/utils/geo_polygon_utils.dart';
import 'game_session.dart';
import 'region_data.dart';
import 'transit_data.dart';

/// Public Step 16 Fog-of-War & remaining-station state on `rounds/{roundId}`.
class RoundCutdownState {
  const RoundCutdownState({
    this.version = 1,
    this.appliedQuestionCount = 0,
    this.remainingRings = const <GeoRing>[],
    this.remainingExcludedRings = const <GeoRing>[],
    this.remainingStationIds = const <String>[],
    this.totalStationCount = 0,
    this.remainingAreaSqKm = 0.0,
    this.totalAreaSqKm = 0.0,
    this.lastCutSummary,
    this.updatedAtEpochMs = 0,
  });

  final int version;
  final int appliedQuestionCount;
  final List<GeoRing> remainingRings;
  final List<GeoRing> remainingExcludedRings;
  final List<String> remainingStationIds;
  final int totalStationCount;
  final double remainingAreaSqKm;
  final double totalAreaSqKm;
  final String? lastCutSummary;
  final int updatedAtEpochMs;

  Set<String> get remainingStationIdSet => remainingStationIds.toSet();

  factory RoundCutdownState.fromJson(Map<String, dynamic> json) {
    return RoundCutdownState(
      version: (json['version'] as num?)?.toInt() ?? 1,
      appliedQuestionCount: (json['appliedQuestionCount'] as num?)?.toInt() ?? 0,
      remainingRings: (json['remainingRings'] as List<dynamic>? ?? const [])
          .whereType<Map>()
          .map((e) => GeoRing.fromJson(Map<String, dynamic>.from(e)))
          .toList(),
      remainingExcludedRings:
          (json['remainingExcludedRings'] as List<dynamic>? ?? const [])
              .whereType<Map>()
              .map((e) => GeoRing.fromJson(Map<String, dynamic>.from(e)))
              .toList(),
      remainingStationIds:
          (json['remainingStationIds'] as List<dynamic>? ?? const [])
              .map((e) => e.toString())
              .toList(),
      totalStationCount: (json['totalStationCount'] as num?)?.toInt() ?? 0,
      remainingAreaSqKm:
          (json['remainingAreaSqKm'] as num?)?.toDouble() ?? 0.0,
      totalAreaSqKm: (json['totalAreaSqKm'] as num?)?.toDouble() ?? 0.0,
      lastCutSummary: json['lastCutSummary']?.toString(),
      updatedAtEpochMs: (json['updatedAtEpochMs'] as num?)?.toInt() ?? 0,
    );
  }
}

/// Phase inside a live round state machine.
enum RoundPhase {
  prep('prep', 'Prep', 'PREP'),
  hiding('hiding', 'Hiding Period', 'HIDE'),
  seeking('seeking', 'Seeking', 'SEEK'),
  endgame('endgame', 'Endgame', 'ENDGAME'),
  found('found', 'Found', 'FOUND');

  const RoundPhase(this.wireValue, this.label, this.badgeLabel);

  final String wireValue;
  final String label;
  final String badgeLabel;

  static RoundPhase fromWire(String? raw) {
    for (final p in RoundPhase.values) {
      if (p.wireValue == raw) return p;
    }
    return RoundPhase.prep;
  }
}

/// Server-anchored timestamps & cumulative pause counters for `rounds/{roundId}`.
class RoundTimers {
  const RoundTimers({
    required this.prepStartedAtEpochMs,
    required this.prepEndsAtEpochMs,
    this.prepDurationSec = 600,
    this.hidingStartedAtEpochMs,
    this.hidingEndsAtEpochMs,
    this.hidingDurationSec,
    this.seekingStartedAtEpochMs,
    this.pausedAtEpochMs,
    this.totalPausedSec = 0,
    this.seekingPausedSec = 0,
    this.endgameStartedAtEpochMs,
    this.foundAtEpochMs,
  });

  final int prepStartedAtEpochMs;
  final int prepEndsAtEpochMs;
  final int prepDurationSec;
  final int? hidingStartedAtEpochMs;
  final int? hidingEndsAtEpochMs;
  final int? hidingDurationSec;
  final int? seekingStartedAtEpochMs;
  final int? pausedAtEpochMs;
  final int totalPausedSec;
  final int seekingPausedSec;
  final int? endgameStartedAtEpochMs;
  final int? foundAtEpochMs;

  bool get isPaused => pausedAtEpochMs != null;

  factory RoundTimers.fromJson(Map<String, dynamic>? json) {
    if (json == null) {
      return const RoundTimers(
        prepStartedAtEpochMs: 0,
        prepEndsAtEpochMs: 600000,
      );
    }
    return RoundTimers(
      prepStartedAtEpochMs: (json['prepStartedAtEpochMs'] as num?)?.toInt() ?? 0,
      prepEndsAtEpochMs: (json['prepEndsAtEpochMs'] as num?)?.toInt() ?? 600000,
      prepDurationSec: (json['prepDurationSec'] as num?)?.toInt() ?? 600,
      hidingStartedAtEpochMs:
          (json['hidingStartedAtEpochMs'] as num?)?.toInt(),
      hidingEndsAtEpochMs: (json['hidingEndsAtEpochMs'] as num?)?.toInt(),
      hidingDurationSec: (json['hidingDurationSec'] as num?)?.toInt(),
      seekingStartedAtEpochMs:
          (json['seekingStartedAtEpochMs'] as num?)?.toInt(),
      pausedAtEpochMs: (json['pausedAtEpochMs'] as num?)?.toInt(),
      totalPausedSec: (json['totalPausedSec'] as num?)?.toInt() ?? 0,
      seekingPausedSec: (json['seekingPausedSec'] as num?)?.toInt() ?? 0,
      endgameStartedAtEpochMs:
          (json['endgameStartedAtEpochMs'] as num?)?.toInt(),
      foundAtEpochMs: (json['foundAtEpochMs'] as num?)?.toInt(),
    );
  }
}

/// Public round state stored at `games/{gameId}/rounds/{roundId}`.
class RoundState {
  const RoundState({
    required this.roundId,
    required this.roundNumber,
    required this.hiderUid,
    required this.seekerUids,
    required this.phase,
    required this.scale,
    required this.unitSystem,
    required this.zoneRadiusMeters,
    this.startStationId,
    this.startStationName,
    this.hidingZoneLocked = false,
    this.hidingZoneLockedAtEpochMs,
    required this.timers,
    this.activeQuestionId,
    this.latePauseQuestionId,
    this.cutdownState,
    this.finalRawHidingSec,
    this.updatedAtEpochMs = 0,
  });

  final String roundId;
  final int roundNumber;
  final String hiderUid;
  final List<String> seekerUids;
  final RoundPhase phase;
  final GameScale scale;
  final String unitSystem;
  final int zoneRadiusMeters;
  final String? startStationId;
  final String? startStationName;
  final bool hidingZoneLocked;
  final int? hidingZoneLockedAtEpochMs;
  final RoundTimers timers;
  final String? activeQuestionId;
  final String? latePauseQuestionId;
  final RoundCutdownState? cutdownState;
  final int? finalRawHidingSec;
  final int updatedAtEpochMs;

  bool get isPaused => timers.isPaused;
  bool get isLateQuestionPaused =>
      isPaused && latePauseQuestionId != null && latePauseQuestionId!.isNotEmpty;

  String get formattedZoneRadius {
    if (unitSystem == 'imperial') {
      return zoneRadiusMeters >= 700 ? '½ mi' : '¼ mi';
    }
    if (zoneRadiusMeters >= 1000 && zoneRadiusMeters % 1000 == 0) {
      return '${zoneRadiusMeters ~/ 1000} km';
    }
    return '$zoneRadiusMeters m';
  }

  /// Returns a viewer-scoped copy of this round where Endgame phase is
  /// activated **strictly for the Hider** via [hiderPrivate].
  RoundState forViewer({
    required bool isHider,
    required HiderPrivateState? hiderPrivate,
  }) {
    if (!isHider ||
        phase != RoundPhase.seeking ||
        hiderPrivate == null ||
        !hiderPrivate.isEndgameActive) {
      return this;
    }
    return RoundState(
      roundId: roundId,
      roundNumber: roundNumber,
      hiderUid: hiderUid,
      seekerUids: seekerUids,
      phase: RoundPhase.endgame,
      scale: scale,
      unitSystem: unitSystem,
      zoneRadiusMeters: zoneRadiusMeters,
      startStationId: startStationId,
      startStationName: startStationName,
      hidingZoneLocked: hidingZoneLocked,
      hidingZoneLockedAtEpochMs: hidingZoneLockedAtEpochMs,
      timers: RoundTimers(
        prepStartedAtEpochMs: timers.prepStartedAtEpochMs,
        prepEndsAtEpochMs: timers.prepEndsAtEpochMs,
        prepDurationSec: timers.prepDurationSec,
        hidingStartedAtEpochMs: timers.hidingStartedAtEpochMs,
        hidingEndsAtEpochMs: timers.hidingEndsAtEpochMs,
        hidingDurationSec: timers.hidingDurationSec,
        seekingStartedAtEpochMs: timers.seekingStartedAtEpochMs,
        pausedAtEpochMs: timers.pausedAtEpochMs,
        totalPausedSec: timers.totalPausedSec,
        seekingPausedSec: timers.seekingPausedSec,
        endgameStartedAtEpochMs: hiderPrivate.endgameTriggeredAtEpochMs,
        foundAtEpochMs: timers.foundAtEpochMs,
      ),
      activeQuestionId: activeQuestionId,
      latePauseQuestionId: latePauseQuestionId,
      cutdownState: cutdownState,
      finalRawHidingSec: finalRawHidingSec,
      updatedAtEpochMs: updatedAtEpochMs,
    );
  }

  factory RoundState.fromJson(String docId, Map<String, dynamic> json) {
    final scale = GameScale.fromWire(json['scale']?.toString());
    final unitSystem = (json['unitSystem'] ?? 'metric').toString();
    return RoundState(
      roundId: (json['roundId'] ?? docId).toString(),
      roundNumber: (json['roundNumber'] as num?)?.toInt() ?? 1,
      hiderUid: (json['hiderUid'] ?? '').toString(),
      seekerUids: (json['seekerUids'] as List<dynamic>? ?? const [])
          .map((e) => e.toString())
          .toList(),
      phase: RoundPhase.fromWire(json['phase']?.toString()),
      scale: scale,
      unitSystem: unitSystem,
      zoneRadiusMeters:
          (json['zoneRadiusMeters'] as num?)?.toInt() ??
          defaultZoneRadiusMeters(scale, unitSystem),
      startStationId: json['startStationId']?.toString(),
      startStationName: json['startStationName']?.toString(),
      hidingZoneLocked: json['hidingZoneLocked'] == true,
      hidingZoneLockedAtEpochMs:
          (json['hidingZoneLockedAtEpochMs'] as num?)?.toInt(),
      timers: RoundTimers.fromJson(
        json['timers'] is Map
            ? Map<String, dynamic>.from(json['timers'] as Map)
            : null,
      ),
      activeQuestionId: json['activeQuestionId']?.toString(),
      latePauseQuestionId: json['latePauseQuestionId']?.toString(),
      cutdownState: json['cutdownState'] is Map
          ? RoundCutdownState.fromJson(
              Map<String, dynamic>.from(json['cutdownState'] as Map),
            )
          : null,
      finalRawHidingSec: (json['finalRawHidingSec'] as num?)?.toInt(),
      updatedAtEpochMs: (json['updatedAtEpochMs'] as num?)?.toInt() ?? 0,
    );
  }
}

/// Strictly Hider-private round document at `rounds/{roundId}/hiderPrivate/state`.
class HiderPrivateState {
  const HiderPrivateState({
    required this.hiderUid,
    this.chosenStationId,
    this.chosenStationName,
    this.zoneCenterLat,
    this.zoneCenterLng,
    this.zoneRadiusMeters = 500,
    this.lockedAtEpochMs,
    this.autoLocked = false,
    this.endgameTriggeredAtEpochMs,
    this.endgameTriggerSource,
    this.endgameTriggeredBySeekerUid,
    this.tricksterChargesRemaining = 0,
  });

  final String hiderUid;
  final String? chosenStationId;
  final String? chosenStationName;
  final double? zoneCenterLat;
  final double? zoneCenterLng;
  final int zoneRadiusMeters;
  final int? lockedAtEpochMs;
  final bool autoLocked;
  final int? endgameTriggeredAtEpochMs;
  final String? endgameTriggerSource;
  final String? endgameTriggeredBySeekerUid;
  final int tricksterChargesRemaining;

  bool get isEndgameActive => endgameTriggeredAtEpochMs != null;

  bool get hasZone =>
      chosenStationId != null &&
      chosenStationId!.isNotEmpty &&
      zoneCenterLat != null &&
      zoneCenterLng != null;

  LatLng? get zoneCenter =>
      zoneCenterLat != null && zoneCenterLng != null
          ? LatLng(zoneCenterLat!, zoneCenterLng!)
          : null;

  factory HiderPrivateState.fromJson(Map<String, dynamic> json) {
    return HiderPrivateState(
      hiderUid: (json['hiderUid'] ?? '').toString(),
      chosenStationId: json['chosenStationId']?.toString(),
      chosenStationName: json['chosenStationName']?.toString(),
      zoneCenterLat: (json['zoneCenterLat'] as num?)?.toDouble(),
      zoneCenterLng: (json['zoneCenterLng'] as num?)?.toDouble(),
      zoneRadiusMeters: (json['zoneRadiusMeters'] as num?)?.toInt() ?? 500,
      lockedAtEpochMs: (json['lockedAtEpochMs'] as num?)?.toInt(),
      autoLocked: json['autoLocked'] == true,
      endgameTriggeredAtEpochMs:
          (json['endgameTriggeredAtEpochMs'] as num?)?.toInt(),
      endgameTriggerSource: json['endgameTriggerSource']?.toString(),
      endgameTriggeredBySeekerUid:
          json['endgameTriggeredBySeekerUid']?.toString(),
      tricksterChargesRemaining:
          (json['tricksterChargesRemaining'] as num?)?.toInt() ?? 0,
    );
  }
}

/// Computed live clock snapshot used by the Broadcast HUD & controls.
class RoundClockSnapshot {
  const RoundClockSnapshot({
    required this.phase,
    required this.primaryDuration,
    required this.formattedClock,
    required this.isCountdown,
    required this.isPaused,
    required this.isExpired,
    required this.liveHidingSec,
    required this.pausedThisSessionSec,
    required this.totalPausedSec,
  });

  final RoundPhase phase;
  final Duration primaryDuration;
  final String formattedClock;
  final bool isCountdown;
  final bool isPaused;
  final bool isExpired;
  final int liveHidingSec;
  final int pausedThisSessionSec;
  final int totalPausedSec;
}

/// Standing row displayed inside `BroadcastTimerCard`.
class BroadcastStandingRow {
  const BroadcastStandingRow({
    required this.rank,
    required this.uid,
    required this.displayName,
    this.photoUrl,
    required this.totalSec,
    required this.isLiveHider,
  });

  final int rank;
  final String uid;
  final String displayName;
  final String? photoUrl;
  final int totalSec;
  final bool isLiveHider;

  String get formattedTime => formatBroadcastClock(Duration(seconds: totalSec));
}

/// Official Metric Edition whole-number zone radii (or Imperial equivalents).
int defaultZoneRadiusMeters(GameScale scale, String unitSystem) {
  if (unitSystem == 'imperial') {
    return scale == GameScale.large ? 805 : 402;
  }
  return scale == GameScale.large ? 1000 : 500;
}

/// Formats a [Duration] into tabular `HH:MM:SS`.
String formatBroadcastClock(Duration d) {
  final totalSec = math.max(0, d.inSeconds);
  final hours = totalSec ~/ 3600;
  final minutes = (totalSec % 3600) ~/ 60;
  final seconds = totalSec % 60;
  final hh = hours.toString().padLeft(2, '0');
  final mm = minutes.toString().padLeft(2, '0');
  final ss = seconds.toString().padLeft(2, '0');
  return '$hh:$mm:$ss';
}

/// Computes the synchronized round clock from server-anchored timestamps.
RoundClockSnapshot computeRoundClock({
  required RoundState round,
  required int serverNowEpochMs,
}) {
  final timers = round.timers;
  final pausedAt = timers.pausedAtEpochMs;
  final isPaused = pausedAt != null;
  final effectiveNowMs = pausedAt ?? serverNowEpochMs;
  final pausedThisSessionSec = pausedAt == null
      ? 0
      : math.max(0, ((serverNowEpochMs - pausedAt) / 1000).floor());
  final totalPaused = timers.totalPausedSec + pausedThisSessionSec;

  switch (round.phase) {
    case RoundPhase.prep:
      final remainingMs = math.max(
        0,
        timers.prepEndsAtEpochMs - effectiveNowMs,
      );
      final duration = Duration(milliseconds: remainingMs);
      return RoundClockSnapshot(
        phase: RoundPhase.prep,
        primaryDuration: duration,
        formattedClock: formatBroadcastClock(duration),
        isCountdown: true,
        isPaused: isPaused,
        isExpired: remainingMs <= 0,
        liveHidingSec: 0,
        pausedThisSessionSec: pausedThisSessionSec,
        totalPausedSec: totalPaused,
      );

    case RoundPhase.hiding:
      final endsAt =
          timers.hidingEndsAtEpochMs ?? timers.prepEndsAtEpochMs;
      final remainingMs = math.max(0, endsAt - effectiveNowMs);
      final duration = Duration(milliseconds: remainingMs);
      return RoundClockSnapshot(
        phase: RoundPhase.hiding,
        primaryDuration: duration,
        formattedClock: formatBroadcastClock(duration),
        isCountdown: true,
        isPaused: isPaused,
        isExpired: remainingMs <= 0,
        liveHidingSec: 0,
        pausedThisSessionSec: pausedThisSessionSec,
        totalPausedSec: totalPaused,
      );

    case RoundPhase.seeking:
    case RoundPhase.endgame:
      final startMs = timers.seekingStartedAtEpochMs ?? effectiveNowMs;
      final elapsedMs = math.max(
        0,
        effectiveNowMs - startMs - timers.seekingPausedSec * 1000,
      );
      final liveSec = elapsedMs ~/ 1000;
      final duration = Duration(seconds: liveSec);
      return RoundClockSnapshot(
        phase: round.phase,
        primaryDuration: duration,
        formattedClock: formatBroadcastClock(duration),
        isCountdown: false,
        isPaused: isPaused,
        isExpired: false,
        liveHidingSec: liveSec,
        pausedThisSessionSec: pausedThisSessionSec,
        totalPausedSec: totalPaused,
      );

    case RoundPhase.found:
      final finalSec = round.finalRawHidingSec ?? 0;
      final duration = Duration(seconds: finalSec);
      return RoundClockSnapshot(
        phase: RoundPhase.found,
        primaryDuration: duration,
        formattedClock: formatBroadcastClock(duration),
        isCountdown: false,
        isPaused: false,
        isExpired: false,
        liveHidingSec: finalSec,
        pausedThisSessionSec: 0,
        totalPausedSec: timers.totalPausedSec,
      );
  }
}

/// Builds 1st/2nd/3rd Broadcast standings rows combining completed & active runs.
List<BroadcastStandingRow> buildBroadcastStandings({
  required GameSession session,
  required RoundState? round,
  required int liveHidingSec,
}) {
  final bestByUid = <String, ({String name, String? photoUrl, int sec, bool live})>{};

  for (final done in session.completedRounds) {
    final existing = bestByUid[done.hiderUid];
    if (existing == null || done.totalSec > existing.sec) {
      bestByUid[done.hiderUid] = (
        name: done.hiderName,
        photoUrl: done.hiderPhotoUrl,
        sec: done.totalSec,
        live: false,
      );
    }
  }

  final activeHider = session.hider;
  if (activeHider != null &&
      round != null &&
      (round.phase == RoundPhase.seeking || round.phase == RoundPhase.endgame)) {
    final existing = bestByUid[activeHider.uid];
    if (existing == null || liveHidingSec >= existing.sec) {
      bestByUid[activeHider.uid] = (
        name: activeHider.displayName,
        photoUrl: activeHider.photoUrl,
        sec: liveHidingSec,
        live: true,
      );
    }
  }

  if (bestByUid.isEmpty) {
    for (final p in session.players) {
      bestByUid[p.uid] = (
        name: p.displayName,
        photoUrl: p.photoUrl,
        sec: 0,
        live: p.role == PlayerRole.hider,
      );
    }
  }

  final sorted = bestByUid.entries.toList()
    ..sort((a, b) {
      final bySec = b.value.sec.compareTo(a.value.sec);
      if (bySec != 0) return bySec;
      if (a.value.live != b.value.live) return a.value.live ? -1 : 1;
      return a.value.name.compareTo(b.value.name);
    });

  return [
    for (var i = 0; i < math.min(3, sorted.length); i++)
      BroadcastStandingRow(
        rank: i + 1,
        uid: sorted[i].key,
        displayName: sorted[i].value.name,
        photoUrl: sorted[i].value.photoUrl,
        totalSec: sorted[i].value.sec,
        isLiveHider: sorted[i].value.live,
      ),
  ];
}

/// Finds the closest valid [TransitHub] to [target] (used for auto-lock fallback).
TransitHub? findNearestStation(LatLng target, List<TransitHub> stations) {
  if (stations.isEmpty) return null;
  TransitHub? best;
  var bestDist = double.infinity;
  for (final hub in stations) {
    final dLat = (hub.lat - target.latitude) * 111320.0;
    final cosLat = math.cos(target.latitude * math.pi / 180.0);
    final dLng = (hub.lng - target.longitude) * 111320.0 * cosLat;
    final distSq = dLat * dLat + dLng * dLng;
    if (distSq < bestDist) {
      bestDist = distSq;
      best = hub;
    }
  }
  return best;
}
