import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

import '../../../app/design_tokens.dart';
import '../../../core/models/transit_data.dart';

/// Four proportional camera-zoom buckets for scaling map dots cleanly.
enum MapDotZoomBucket { far, mid, near, street }

/// Maps camera zoom to one of the four cached dot-size buckets:
/// - `< 11.5`: Whole Metro Vancouver (`far`)
/// - `11.5 – 13.4`: City / North Shore overview (`mid`)
/// - `13.5 – 15.1`: Neighborhood / corridor (`near`)
/// - `>= 15.2`: Street / intersection (`street`)
MapDotZoomBucket dotZoomBucketForZoom(double zoom) {
  if (zoom < 11.5) return MapDotZoomBucket.far;
  if (zoom < 13.5) return MapDotZoomBucket.mid;
  if (zoom < 15.2) return MapDotZoomBucket.near;
  return MapDotZoomBucket.street;
}

class _BucketDotIcons {
  const _BucketDotIcons({
    required this.railFerry,
    required this.rapidBus,
    required this.wce,
    required this.ftnBus,
    required this.poi,
  });

  final BitmapDescriptor railFerry;
  final BitmapDescriptor rapidBus;
  final BitmapDescriptor wce;
  final BitmapDescriptor ftnBus;
  final BitmapDescriptor poi;
}

/// Cached crisp circular dot marker descriptors scaled across 4 zoom buckets.
class MapDotIconSet {
  const MapDotIconSet._({
    required Map<MapDotZoomBucket, _BucketDotIcons> buckets,
    required this.draftVertex,
  }) : _buckets = buckets;

  final Map<MapDotZoomBucket, _BucketDotIcons> _buckets;
  final BitmapDescriptor draftVertex;

  static const Color ftnBusFillColor = Color(0xFF2E6F95);

  factory MapDotIconSet.fallback() {
    final shared = _BucketDotIcons(
      railFerry: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueAzure),
      rapidBus: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueGreen),
      wce: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueViolet),
      ftnBus: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueCyan),
      poi: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueOrange),
    );
    return MapDotIconSet._(
      buckets: {for (final b in MapDotZoomBucket.values) b: shared},
      draftVertex: BitmapDescriptor.defaultMarkerWithHue(
        BitmapDescriptor.hueYellow,
      ),
    );
  }

  _BucketDotIcons _bucketFor(double zoom) =>
      _buckets[dotZoomBucketForZoom(zoom)]!;

  BitmapDescriptor forTier(TransitTier tier, {double zoom = 14.0}) {
    final bucket = _bucketFor(zoom);
    return switch (tier) {
      TransitTier.railFerry => bucket.railFerry,
      TransitTier.rapidBus => bucket.rapidBus,
      TransitTier.wce => bucket.wce,
      TransitTier.ftnBus => bucket.ftnBus,
    };
  }

  BitmapDescriptor railFerryForZoom(double zoom) => _bucketFor(zoom).railFerry;

  BitmapDescriptor poiForZoom(double zoom) => _bucketFor(zoom).poi;

  static Future<MapDotIconSet> load() async {
    try {
      const specs = {
        MapDotZoomBucket.far: (
          rail: (9.0, 1.5),
          rapid: (7.0, 1.5),
          wce: (7.0, 1.5),
          bus: (7.0, 1.2),
          poi: (7.0, 1.2),
        ),
        MapDotZoomBucket.mid: (
          rail: (12.0, 2.0),
          rapid: (10.0, 1.8),
          wce: (10.0, 1.8),
          bus: (9.0, 1.5),
          poi: (9.0, 1.5),
        ),
        MapDotZoomBucket.near: (
          rail: (16.0, 2.5),
          rapid: (13.0, 2.0),
          wce: (13.0, 2.0),
          bus: (11.0, 1.8),
          poi: (11.0, 1.6),
        ),
        MapDotZoomBucket.street: (
          rail: (20.0, 3.0),
          rapid: (17.0, 2.5),
          wce: (17.0, 2.5),
          bus: (15.0, 2.2),
          poi: (13.0, 2.0),
        ),
      };

      final futures = <MapDotZoomBucket, Future<_BucketDotIcons>>{};
      for (final entry in specs.entries) {
        final s = entry.value;
        futures[entry.key] = () async {
          final icons = await Future.wait([
            renderDotMarker(
              logicalSize: s.rail.$1,
              fill: JetLagColors.stationPillNavy,
              border: JetLagColors.cardPureWhite,
              borderWidth: s.rail.$2,
            ),
            renderDotMarker(
              logicalSize: s.rapid.$1,
              fill: JetLagColors.measuringGreen,
              border: JetLagColors.cardPureWhite,
              borderWidth: s.rapid.$2,
            ),
            renderDotMarker(
              logicalSize: s.wce.$1,
              fill: JetLagColors.expansionPurple,
              border: JetLagColors.cardPureWhite,
              borderWidth: s.wce.$2,
            ),
            renderDotMarker(
              logicalSize: s.bus.$1,
              fill: ftnBusFillColor,
              border: JetLagColors.cardPureWhite,
              borderWidth: s.bus.$2,
            ),
            renderDotMarker(
              logicalSize: s.poi.$1,
              fill: JetLagColors.sunsetOrange,
              border: JetLagColors.cardPureWhite,
              borderWidth: s.poi.$2,
            ),
          ]);
          return _BucketDotIcons(
            railFerry: icons[0],
            rapidBus: icons[1],
            wce: icons[2],
            ftnBus: icons[3],
            poi: icons[4],
          );
        }();
      }

      final draftFuture = renderDotMarker(
        logicalSize: 12,
        fill: JetLagColors.warmMarigold,
        border: JetLagColors.midnightNavy,
        borderWidth: 1.8,
      );

      final resolvedEntries = await Future.wait(
        futures.entries.map((e) async => MapEntry(e.key, await e.value)),
      );
      final draftIcon = await draftFuture;

      return MapDotIconSet._(
        buckets: Map<MapDotZoomBucket, _BucketDotIcons>.fromEntries(
          resolvedEntries,
        ),
        draftVertex: draftIcon,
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
  final radius = (px / 2.0) - 0.5;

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
