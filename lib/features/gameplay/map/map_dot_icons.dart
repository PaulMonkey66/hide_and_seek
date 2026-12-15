import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

import '../../../app/design_tokens.dart';
import '../../../core/models/transit_data.dart';

/// Cached crisp circular dot marker descriptors styled for Jet Lag maps.
class MapDotIconSet {
  const MapDotIconSet({
    required this.railFerry,
    required this.rapidBus,
    required this.wce,
    required this.ftnBus,
    required this.poi,
    required this.draftVertex,
  });

  final BitmapDescriptor railFerry;
  final BitmapDescriptor rapidBus;
  final BitmapDescriptor wce;
  final BitmapDescriptor ftnBus;
  final BitmapDescriptor poi;
  final BitmapDescriptor draftVertex;

  factory MapDotIconSet.fallback() {
    return MapDotIconSet(
      railFerry: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueAzure),
      rapidBus: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueGreen),
      wce: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueViolet),
      ftnBus: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueCyan),
      poi: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueOrange),
      draftVertex: BitmapDescriptor.defaultMarkerWithHue(
        BitmapDescriptor.hueYellow,
      ),
    );
  }

  BitmapDescriptor forTier(TransitTier tier) {
    return switch (tier) {
      TransitTier.railFerry => railFerry,
      TransitTier.rapidBus => rapidBus,
      TransitTier.wce => wce,
      TransitTier.ftnBus => ftnBus,
    };
  }

  static Future<MapDotIconSet> load() async {
    try {
      final results = await Future.wait([
        renderDotMarker(
          logicalSize: 16,
          fill: JetLagColors.stationPillNavy,
          border: JetLagColors.cardPureWhite,
          borderWidth: 2.5,
        ),
        renderDotMarker(
          logicalSize: 12,
          fill: JetLagColors.measuringGreen,
          border: JetLagColors.cardPureWhite,
          borderWidth: 2.0,
        ),
        renderDotMarker(
          logicalSize: 12,
          fill: JetLagColors.expansionPurple,
          border: JetLagColors.cardPureWhite,
          borderWidth: 2.0,
        ),
        renderDotMarker(
          logicalSize: 8,
          fill: const Color(0xFF3B536B),
          border: JetLagColors.cardPureWhite,
          borderWidth: 1.5,
        ),
        renderDotMarker(
          logicalSize: 10,
          fill: JetLagColors.sunsetOrange,
          border: JetLagColors.cardPureWhite,
          borderWidth: 1.5,
        ),
        renderDotMarker(
          logicalSize: 10,
          fill: JetLagColors.warmMarigold,
          border: JetLagColors.midnightNavy,
          borderWidth: 1.5,
        ),
      ]);
      return MapDotIconSet(
        railFerry: results[0],
        rapidBus: results[1],
        wce: results[2],
        ftnBus: results[3],
        poi: results[4],
        draftVertex: results[5],
      );
    } catch (_) {
      return MapDotIconSet.fallback();
    }
  }
}

/// Renders a crisp 2x anti-aliased circular dot PNG for [BitmapDescriptor.bytes].
Future<BitmapDescriptor> renderDotMarker({
  required double logicalSize,
  required Color fill,
  required Color border,
  double borderWidth = 2.0,
}) async {
  const scale = 2.0;
  final px = (logicalSize * scale).ceil();
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  final center = Offset(px / 2.0, px / 2.0);
  final radius = (px / 2.0) - 1.0;

  final borderPaint = Paint()
    ..color = border
    ..isAntiAlias = true
    ..style = PaintingStyle.fill;
  canvas.drawCircle(center, radius, borderPaint);

  final innerRadius = (radius - borderWidth * scale).clamp(1.0, radius);
  final fillPaint = Paint()
    ..color = fill
    ..isAntiAlias = true
    ..style = PaintingStyle.fill;
  canvas.drawCircle(center, innerRadius, fillPaint);

  final image = await recorder.endRecording().toImage(px, px);
  final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
  if (byteData == null) {
    return BitmapDescriptor.defaultMarker;
  }
  return BitmapDescriptor.bytes(
    byteData.buffer.asUint8List(),
    width: logicalSize,
    height: logicalSize,
  );
}

final mapDotIconsProvider = FutureProvider<MapDotIconSet>((ref) {
  return MapDotIconSet.load();
});
