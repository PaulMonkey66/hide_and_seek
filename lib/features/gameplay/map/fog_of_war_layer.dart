import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

import '../../../app/design_tokens.dart';
import '../../../core/models/region_data.dart';
import '../../../core/models/round_state.dart';
import '../../../core/utils/geo_polygon_utils.dart';

/// Map overlay bundle produced by Step 16's Fog-of-War renderer.
class FogOfWarLayerResult {
  const FogOfWarLayerResult({
    required this.polygons,
    required this.polylines,
    required this.tileOverlays,
  });

  final Set<Polygon> polygons;
  final Set<Polyline> polylines;
  final Set<TileOverlay> tileOverlays;
}

double _signedRingAreaLngLat(List<LatLng> pts) {
  var doubleArea = 0.0;
  for (var i = 0; i < pts.length; i++) {
    final a = pts[i];
    final b = pts[(i + 1) % pts.length];
    doubleArea += (a.longitude * b.latitude) - (b.longitude * a.latitude);
  }
  return doubleArea * 0.5;
}

/// Ensures clockwise winding for Google Maps `Polygon.holes` against the CCW outer ring.
List<LatLng> ensureClockwiseHoleRing(List<LatLng> pts) {
  if (pts.length < 3) return const <LatLng>[];
  if (_signedRingAreaLngLat(pts) > 0) {
    return pts.reversed.toList(growable: false);
  }
  return pts;
}

/// Builds the inverted deep slate-navy (`#1E3A52`) `Polygon.holes` Fog-of-War mask,
/// any interior Radar-No excluded hole polygons, perimeter strokes, and optional
/// 256×256 diagonal-hatch PNG tile overlay.
FogOfWarLayerResult buildFogOfWarLayer({
  required RoundCutdownState cutdown,
  bool showHatchOverlay = true,
}) {
  final polygons = <Polygon>{};
  final polylines = <Polyline>{};
  final tileOverlays = <TileOverlay>{};

  final holes = cutdown.remainingRings
      .map((r) => ensureClockwiseHoleRing(r.points))
      .where((pts) => pts.length >= 3)
      .toList();

  polygons.add(
    Polygon(
      polygonId: const PolygonId('round_fog_of_war_mask'),
      points: buildFogOfWarOuterRing(),
      holes: holes,
      strokeWidth: 0,
      fillColor: JetLagColors.fogOfWarSlate.withValues(alpha: 0.68),
      zIndex: 5,
    ),
  );

  for (var i = 0; i < cutdown.remainingExcludedRings.length; i++) {
    final ring = cutdown.remainingExcludedRings[i].points;
    if (ring.length < 3) continue;
    polygons.add(
      Polygon(
        polygonId: PolygonId('round_fog_excluded_hole_$i'),
        points: ring,
        strokeWidth: 0,
        fillColor: JetLagColors.fogOfWarSlate.withValues(alpha: 0.68),
        zIndex: 6,
      ),
    );
    polylines.add(
      Polyline(
        polylineId: PolylineId('round_fog_excluded_border_$i'),
        points: [...ring, ring.first],
        color: JetLagColors.midnightNavy.withValues(alpha: 0.85),
        width: 2,
        zIndex: 7,
        jointType: JointType.round,
      ),
    );
  }

  for (var i = 0; i < holes.length; i++) {
    final ring = holes[i];
    polylines.add(
      Polyline(
        polylineId: PolylineId('round_fog_perimeter_$i'),
        points: [...ring, ring.first],
        color: JetLagColors.midnightNavy.withValues(alpha: 0.90),
        width: 2,
        zIndex: 7,
        jointType: JointType.round,
      ),
    );
  }

  if (showHatchOverlay) {
    tileOverlays.add(
      TileOverlay(
        tileOverlayId: TileOverlayId(
          'fog_diagonal_hatch_v${cutdown.appliedQuestionCount}_${cutdown.updatedAtEpochMs}',
        ),
        tileProvider: DiagonalHatchTileProvider(
          remainingRings: cutdown.remainingRings,
          excludedRings: cutdown.remainingExcludedRings,
        ),
        zIndex: 4,
      ),
    );
  }

  return FogOfWarLayerResult(
    polygons: polygons,
    polylines: polylines,
    tileOverlays: tileOverlays,
  );
}

/// Renders crisp transparent 256×256 diagonal-hatch PNG tiles clipped outside
/// remaining valid rings (`Seeker Map.png` aesthetic).
class DiagonalHatchTileProvider implements TileProvider {
  DiagonalHatchTileProvider({
    required this.remainingRings,
    required this.excludedRings,
  }) : _ringBounds = remainingRings
           .where((r) => r.points.isNotEmpty)
           .map((r) => computeBoundsForRings([r]))
           .whereType<GeoBounds>()
           .toList();

  final List<GeoRing> remainingRings;
  final List<GeoRing> excludedRings;
  final List<GeoBounds> _ringBounds;

  static const int _tilePx = 256;
  static Future<Uint8List>? _fullHatchCache;

  double _tileLng(int x, int zoom) => (x / math.pow(2, zoom)) * 360.0 - 180.0;

  double _tileLat(int y, int zoom) {
    final n = math.pi - (2.0 * math.pi * y) / math.pow(2, zoom);
    return (180.0 / math.pi) *
        math.atan(0.5 * (math.exp(n) - math.exp(-n)));
  }

  double _lngToTilePx(double lng, int tileX, int zoom) {
    final worldX = ((lng + 180.0) / 360.0) * math.pow(2, zoom);
    return (worldX - tileX) * _tilePx;
  }

  double _latToTilePy(double lat, int tileY, int zoom) {
    final latRad = lat * (math.pi / 180.0);
    final mercN = math.log(math.tan(latRad) + 1.0 / math.cos(latRad));
    final worldY = (0.5 - mercN / (2.0 * math.pi)) * math.pow(2, zoom);
    return (worldY - tileY) * _tilePx;
  }

  void _paintDiagonalStripes(ui.Canvas canvas) {
    final paint = ui.Paint()
      ..color = const Color(0x451E3A52)
      ..strokeWidth = 2.0
      ..style = ui.PaintingStyle.stroke;
    const step = 14.0;
    for (var offset = -_tilePx.toDouble();
        offset <= _tilePx * 2.0;
        offset += step) {
      canvas.drawLine(
        ui.Offset(offset, 0),
        ui.Offset(offset - _tilePx, _tilePx.toDouble()),
        paint,
      );
    }
  }

  static Future<Uint8List> _getFullHatchPng() {
    return _fullHatchCache ??= () async {
      final recorder = ui.PictureRecorder();
      final canvas = ui.Canvas(
        recorder,
        const ui.Rect.fromLTWH(0, 0, 256, 256),
      );
      final paint = ui.Paint()
        ..color = const Color(0x451E3A52)
        ..strokeWidth = 2.0
        ..style = ui.PaintingStyle.stroke;
      for (var offset = -256.0; offset <= 512.0; offset += 14.0) {
        canvas.drawLine(
          ui.Offset(offset, 0),
          ui.Offset(offset - 256.0, 256.0),
          paint,
        );
      }
      final picture = recorder.endRecording();
      final img = await picture.toImage(_tilePx, _tilePx);
      final byteData = await img.toByteData(format: ui.ImageByteFormat.png);
      return byteData?.buffer.asUint8List() ?? Uint8List(0);
    }();
  }

  ui.Path _buildTilePath(List<LatLng> ring, int tileX, int tileY, int zoom) {
    final path = ui.Path();
    for (var i = 0; i < ring.length; i++) {
      final px = _lngToTilePx(ring[i].longitude, tileX, zoom);
      final py = _latToTilePy(ring[i].latitude, tileY, zoom);
      if (i == 0) {
        path.moveTo(px, py);
      } else {
        path.lineTo(px, py);
      }
    }
    path.close();
    return path;
  }

  @override
  Future<Tile> getTile(int x, int y, int? zoom) async {
    final z = zoom ?? 12;
    final minLng = _tileLng(x, z);
    final maxLng = _tileLng(x + 1, z);
    final maxLat = _tileLat(y, z);
    final minLat = _tileLat(y + 1, z);

    final intersectsRemaining = _ringBounds.any(
      (b) =>
          b.maxLat >= minLat &&
          b.minLat <= maxLat &&
          b.maxLng >= minLng &&
          b.minLng <= maxLng,
    );

    if (!intersectsRemaining) {
      final bytes = await _getFullHatchPng();
      return Tile(_tilePx, _tilePx, bytes);
    }

    final recorder = ui.PictureRecorder();
    final canvas = ui.Canvas(
      recorder,
      const ui.Rect.fromLTWH(0, 0, 256, 256),
    );
    canvas.saveLayer(const ui.Rect.fromLTWH(0, 0, 256, 256), ui.Paint());
    _paintDiagonalStripes(canvas);

    // Clear un-eliminated territory so surviving play areas stay bright off-white.
    final clearPaint = ui.Paint()
      ..blendMode = ui.BlendMode.dstOut
      ..style = ui.PaintingStyle.fill;
    for (final ring in remainingRings) {
      if (ring.points.length < 3) continue;
      canvas.drawPath(_buildTilePath(ring.points, x, y, z), clearPaint);
    }
    canvas.restore();

    // Restore hatch inside Radar-No interior excluded holes.
    if (excludedRings.isNotEmpty) {
      canvas.save();
      final clip = ui.Path();
      for (final ring in excludedRings) {
        if (ring.points.length < 3) continue;
        clip.addPath(_buildTilePath(ring.points, x, y, z), ui.Offset.zero);
      }
      canvas.clipPath(clip);
      _paintDiagonalStripes(canvas);
      canvas.restore();
    }

    final picture = recorder.endRecording();
    final img = await picture.toImage(_tilePx, _tilePx);
    final byteData = await img.toByteData(format: ui.ImageByteFormat.png);
    return Tile(
      _tilePx,
      _tilePx,
      byteData?.buffer.asUint8List() ?? Uint8List(0),
    );
  }
}
