import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

import '../../../app/design_tokens.dart';
import '../../../core/models/transit_data.dart';
import '../location/location_service.dart';

/// Result of a local "What-If" split calculation over currently remaining stations.
class WhatIfSplitResult {
  const WhatIfSplitResult({
    required this.primaryLabel,
    required this.primaryCount,
    required this.secondaryLabel,
    required this.secondaryCount,
  });

  final String primaryLabel;
  final int primaryCount;
  final String secondaryLabel;
  final int secondaryCount;

  int get totalCount => primaryCount + secondaryCount;

  double get primaryRatio =>
      totalCount == 0 ? 0.5 : primaryCount / totalCount;

  bool get isBalanced =>
      totalCount >= 2 && primaryRatio >= 0.35 && primaryRatio <= 0.65;

  String get summaryText =>
      'Splits $totalCount remaining → $primaryCount $primaryLabel / $secondaryCount $secondaryLabel';
}

/// Computes exact Radar split across [remainingStations] for a proposed [radiusMeters].
WhatIfSplitResult computeRadarWhatIfSplit({
  required List<TransitHub> remainingStations,
  required LatLng center,
  required double radiusMeters,
}) {
  var yesCount = 0;
  var noCount = 0;
  for (final hub in remainingStations) {
    final distM = approxMetersBetween(
      center.latitude,
      center.longitude,
      hub.lat,
      hub.lng,
    );
    if (distM <= radiusMeters) {
      yesCount++;
    } else {
      noCount++;
    }
  }
  return WhatIfSplitResult(
    primaryLabel: 'Yes',
    primaryCount: yesCount,
    secondaryLabel: 'No',
    secondaryCount: noCount,
  );
}

/// Computes exact Thermometer bisector split across [remainingStations].
WhatIfSplitResult computeThermometerWhatIfSplit({
  required List<TransitHub> remainingStations,
  required LatLng start,
  required LatLng end,
}) {
  var hotterCount = 0;
  var colderCount = 0;
  for (final hub in remainingStations) {
    final distStart = approxMetersBetween(
      start.latitude,
      start.longitude,
      hub.lat,
      hub.lng,
    );
    final distEnd = approxMetersBetween(
      end.latitude,
      end.longitude,
      hub.lat,
      hub.lng,
    );
    if (distEnd < distStart) {
      hotterCount++;
    } else {
      colderCount++;
    }
  }
  return WhatIfSplitResult(
    primaryLabel: 'Hotter',
    primaryCount: hotterCount,
    secondaryLabel: 'Colder',
    secondaryCount: colderCount,
  );
}

/// Formats the straight-line Thermometer A↔B travel distance cleanly.
String formatWhatIfThermDistance(
  LatLng start,
  LatLng end,
  String unitSystem,
) {
  final distM = approxMetersBetween(
    start.latitude,
    start.longitude,
    end.latitude,
    end.longitude,
  );
  if (unitSystem == 'imperial') {
    final mi = distM / 1609.344;
    return mi >= 0.25 ? '${mi.toStringAsFixed(2)} mi' : '${(distM * 3.28084).round()} ft';
  }
  return distM >= 1000
      ? '${(distM / 1000).toStringAsFixed(2)} km'
      : '${distM.round()} m';
}

/// Builds preview Google Maps `Circle`, `Polyline`, and `Marker` overlays for
/// a proposed Radar or Thermometer "What-If" split.
({Set<Circle> circles, Set<Polyline> polylines, Set<Marker> markers})
buildWhatIfMapOverlays({
  required LatLng seekerPin,
  double? radarRadiusMeters,
  LatLng? thermStart,
  LatLng? thermEnd,
}) {
  final circles = <Circle>{};
  final polylines = <Polyline>{};
  final markers = <Marker>{};

  if (radarRadiusMeters != null && radarRadiusMeters > 0) {
    circles.add(
      Circle(
        circleId: const CircleId('what_if_radar_circle'),
        center: seekerPin,
        radius: radarRadiusMeters,
        fillColor: JetLagColors.radarOrange.withValues(alpha: 0.14),
        strokeColor: JetLagColors.radarOrange,
        strokeWidth: 3,
        zIndex: 8,
      ),
    );
  }

  if (thermStart != null) {
    markers.add(
      Marker(
        markerId: const MarkerId('what_if_therm_start'),
        position: thermStart,
        icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueYellow),
        infoWindow: const InfoWindow(title: 'Thermometer Start (A)'),
      ),
    );
  }

  if (thermStart != null && thermEnd != null) {
    markers.add(
      Marker(
        markerId: const MarkerId('what_if_therm_end'),
        position: thermEnd,
        icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueRed),
        infoWindow: const InfoWindow(title: 'Thermometer End (B)'),
      ),
    );
    polylines.add(
      Polyline(
        polylineId: const PolylineId('what_if_therm_travel'),
        points: [thermStart, thermEnd],
        color: JetLagColors.thermometerYellow,
        width: 3,
        zIndex: 8,
      ),
    );

    // Draw perpendicular bisector line across ±30 km from midpoint.
    final midLat = (thermStart.latitude + thermEnd.latitude) / 2.0;
    final midLng = (thermStart.longitude + thermEnd.longitude) / 2.0;
    final cosLat = math.max(0.15, math.cos(midLat * math.pi / 180.0));
    final dxKm = (thermEnd.longitude - thermStart.longitude) * cosLat * 111.32;
    final dyKm = (thermEnd.latitude - thermStart.latitude) * 111.32;
    final len = math.sqrt(dxKm * dxKm + dyKm * dyKm);
    if (len > 0.01) {
      final px = -dyKm / len;
      final py = dxKm / len;
      const extentKm = 30.0;
      final pA = LatLng(
        midLat + (py * extentKm) / 111.32,
        midLng + (px * extentKm) / (111.32 * cosLat),
      );
      final pB = LatLng(
        midLat - (py * extentKm) / 111.32,
        midLng - (px * extentKm) / (111.32 * cosLat),
      );
      polylines.add(
        Polyline(
          polylineId: const PolylineId('what_if_therm_bisector'),
          points: [pA, pB],
          color: JetLagColors.signalRed,
          width: 3,
          patterns: [PatternItem.dash(18), PatternItem.gap(10)],
          zIndex: 9,
        ),
      );
    }
  }

  return (circles: circles, polylines: polylines, markers: markers);
}

enum WhatIfMode { radar, thermometer }

/// Interactive "What-If" Split Preview control card embedded in ActiveGameShell.
class WhatIfPreviewCard extends StatelessWidget {
  const WhatIfPreviewCard({
    super.key,
    required this.mode,
    required this.unitSystem,
    required this.selectedRadarMeters,
    required this.remainingStations,
    required this.seekerPin,
    this.thermStart,
    this.thermEnd,
    required this.onModeChanged,
    required this.onRadarRadiusChanged,
    required this.onSetThermStart,
    required this.onSetThermEnd,
    this.onClearThermPins,
    this.onPickThermOnMap,
    required this.onClose,
  });

  final WhatIfMode mode;
  final String unitSystem;
  final double selectedRadarMeters;
  final List<TransitHub> remainingStations;
  final LatLng seekerPin;
  final LatLng? thermStart;
  final LatLng? thermEnd;
  final ValueChanged<WhatIfMode> onModeChanged;
  final ValueChanged<double> onRadarRadiusChanged;
  final VoidCallback onSetThermStart;
  final VoidCallback onSetThermEnd;
  final VoidCallback? onClearThermPins;
  final VoidCallback? onPickThermOnMap;
  final VoidCallback onClose;

  static const _metricOptions = <(String, double)>[
    ('500 m', 500),
    ('1 km', 1000),
    ('2 km', 2000),
    ('5 km', 5000),
    ('10 km', 10000),
    ('15 km', 15000),
    ('40 km', 40000),
  ];

  static const _imperialOptions = <(String, double)>[
    ('0.25 mi', 402),
    ('0.5 mi', 805),
    ('1 mi', 1609),
    ('3 mi', 4828),
    ('5 mi', 8047),
    ('10 mi', 16093),
    ('25 mi', 40234),
  ];

  @override
  Widget build(BuildContext context) {
    final options =
        unitSystem == 'imperial' ? _imperialOptions : _metricOptions;
    final split = mode == WhatIfMode.radar
        ? computeRadarWhatIfSplit(
            remainingStations: remainingStations,
            center: seekerPin,
            radiusMeters: selectedRadarMeters,
          )
        : (thermStart != null && thermEnd != null)
        ? computeThermometerWhatIfSplit(
            remainingStations: remainingStations,
            start: thermStart!,
            end: thermEnd!,
          )
        : null;

    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      color: JetLagColors.cardPureWhite,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(JetLagRadii.tileRadius),
        side: const BorderSide(color: JetLagColors.radarOrange, width: 1.5),
      ),
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(
                  Icons.pie_chart_outline,
                  size: 16,
                  color: JetLagColors.radarOrange,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    '"WHAT-IF" SPLIT PREVIEW (LOCAL)',
                    style: GoogleFonts.montserrat(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.6,
                      color: JetLagColors.midnightNavy,
                    ),
                  ),
                ),
                SegmentedButton<WhatIfMode>(
                  style: SegmentedButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    textStyle: const TextStyle(fontSize: 11),
                  ),
                  segments: const [
                    ButtonSegment(value: WhatIfMode.radar, label: Text('Radar')),
                    ButtonSegment(
                      value: WhatIfMode.thermometer,
                      label: Text('Therm'),
                    ),
                  ],
                  selected: {mode},
                  onSelectionChanged: (s) => onModeChanged(s.first),
                ),
                IconButton(
                  tooltip: 'Close What-If Preview',
                  visualDensity: VisualDensity.compact,
                  onPressed: onClose,
                  icon: const Icon(Icons.close, size: 18),
                ),
              ],
            ),
            const SizedBox(height: 6),
            if (mode == WhatIfMode.radar)
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final opt in options)
                    ChoiceChip(
                      label: Text(opt.$1, style: const TextStyle(fontSize: 11)),
                      selected: (selectedRadarMeters - opt.$2).abs() < 20,
                      onSelected: (_) => onRadarRadiusChanged(opt.$2),
                    ),
                ],
              )
            else
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  if (onPickThermOnMap != null)
                    FilledButton.icon(
                      onPressed: onPickThermOnMap,
                      style: FilledButton.styleFrom(
                        backgroundColor: JetLagColors.midnightNavy,
                        foregroundColor: JetLagColors.cardPureWhite,
                      ),
                      icon: const Icon(Icons.touch_app_outlined, size: 15),
                      label: Text(
                        thermStart == null
                            ? 'Tap Map: Start (A)'
                            : thermEnd == null
                            ? 'Tap Map: End (B)'
                            : 'Tap Map: Redrop A & B',
                      ),
                    ),
                  OutlinedButton.icon(
                    onPressed: onSetThermStart,
                    icon: const Icon(Icons.push_pin_outlined, size: 15),
                    label: Text(
                      thermStart == null ? 'Use GPS as A' : 'Reset A to GPS',
                    ),
                  ),
                  if (thermStart != null && thermEnd == null)
                    OutlinedButton.icon(
                      onPressed: onSetThermEnd,
                      icon: const Icon(Icons.flag, size: 15),
                      label: const Text('Use GPS as B'),
                    ),
                  if (onClearThermPins != null &&
                      (thermStart != null || thermEnd != null))
                    TextButton.icon(
                      onPressed: onClearThermPins,
                      icon: const Icon(Icons.clear, size: 15),
                      label: const Text('Clear'),
                    ),
                ],
              ),
            const SizedBox(height: 8),
            if (split != null) ...[
              if (mode == WhatIfMode.thermometer &&
                  thermStart != null &&
                  thermEnd != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Text(
                    'A ↔ B Travel: ${formatWhatIfThermDistance(thermStart!, thermEnd!, unitSystem)}',
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: JetLagColors.radarOrange,
                    ),
                  ),
                ),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      split.summaryText,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  if (split.isBalanced)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: JetLagColors.measuringGreen.withValues(
                          alpha: 0.16,
                        ),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Text(
                        'EVEN SPLIT',
                        style: GoogleFonts.montserrat(
                          fontSize: 9.5,
                          fontWeight: FontWeight.w800,
                          color: JetLagColors.measuringGreen,
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 5),
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(
                  value: split.primaryRatio,
                  minHeight: 7,
                  color: mode == WhatIfMode.radar
                      ? JetLagColors.radarOrange
                      : JetLagColors.thermometerYellow,
                  backgroundColor: JetLagColors.midnightNavy.withValues(
                    alpha: 0.15,
                  ),
                ),
              ),
            ] else
              Text(
                thermStart == null
                    ? 'Tap any two points on the map (Start A, then End B) to draw the perpendicular bisector and preview the station split.'
                    : 'Start pin (A) dropped — tap the map for End pin (B) to draw the bisector.',
                style: const TextStyle(fontSize: 12),
              ),
          ],
        ),
      ),
    );
  }
}
