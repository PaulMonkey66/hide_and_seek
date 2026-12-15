import 'dart:math' as math;

import 'package:google_maps_flutter/google_maps_flutter.dart';

import '../models/region_data.dart';

/// Official game scale thresholds suggested by Area Pack size & station count.
enum GameScale {
  small('small', 'Small', '30m hide • 500 m zone'),
  medium('medium', 'Medium', '60m hide • 500 m zone'),
  large('large', 'Large', '180m hide • 1 km zone');

  const GameScale(this.wireValue, this.label, this.summary);

  final String wireValue;
  final String label;
  final String summary;

  static GameScale fromWire(String? raw) {
    for (final scale in GameScale.values) {
      if (scale.wireValue == raw) {
        return scale;
      }
    }
    return GameScale.small;
  }
}

/// Suggest Small (<=100 stations), Medium (101–500), or Large (>500).
GameScale suggestGameScale({
  required int stationCount,
  required double areaSqKm,
}) {
  if (stationCount <= 100 && areaSqKm < 650.0) {
    return GameScale.small;
  }
  if (stationCount <= 500 && areaSqKm < 1800.0) {
    return GameScale.medium;
  }
  return GameScale.large;
}

/// Axis-aligned bounding check.
bool boundsContains(GeoBounds bounds, LatLng point) {
  return point.latitude >= bounds.minLat &&
      point.latitude <= bounds.maxLat &&
      point.longitude >= bounds.minLng &&
      point.longitude <= bounds.maxLng;
}

/// Ray-casting point-in-polygon test against a closed or open [ring].
bool pointInRing(LatLng point, List<LatLng> ring) {
  if (ring.length < 3) return false;
  var inside = false;
  final px = point.longitude;
  final py = point.latitude;

  var j = ring.length - 1;
  for (var i = 0; i < ring.length; i++) {
    final xi = ring[i].longitude;
    final yi = ring[i].latitude;
    final xj = ring[j].longitude;
    final yj = ring[j].latitude;

    final intersects =
        ((yi > py) != (yj > py)) &&
        (px < (xj - xi) * (py - yi) / ((yj - yi) == 0 ? 1e-12 : (yj - yi)) + xi);
    if (intersects) {
      inside = !inside;
    }
    j = i;
  }
  return inside;
}

/// Returns true if [point] lies inside at least one polygon ring.
bool pointInAnyRing(LatLng point, List<GeoRing> rings) {
  for (final ring in rings) {
    if (pointInRing(point, ring.points)) {
      return true;
    }
  }
  return false;
}

/// Returns true if [point] is inside [playableRings] and outside [excludedRings].
bool isPointPlayable(
  LatLng point, {
  required List<GeoRing> playableRings,
  required List<GeoRing> excludedRings,
}) {
  if (playableRings.isEmpty) return false;
  if (!pointInAnyRing(point, playableRings)) return false;
  if (excludedRings.isNotEmpty && pointInAnyRing(point, excludedRings)) {
    return false;
  }
  return true;
}

/// Computes the tightest bounding box enclosing all points across [rings].
GeoBounds? computeBoundsForRings(List<GeoRing> rings) {
  double? minLat;
  double? maxLat;
  double? minLng;
  double? maxLng;

  for (final ring in rings) {
    for (final pt in ring.points) {
      minLat = minLat == null ? pt.latitude : math.min(minLat, pt.latitude);
      maxLat = maxLat == null ? pt.latitude : math.max(maxLat, pt.latitude);
      minLng = minLng == null ? pt.longitude : math.min(minLng, pt.longitude);
      maxLng = maxLng == null ? pt.longitude : math.max(maxLng, pt.longitude);
    }
  }

  if (minLat == null || maxLat == null || minLng == null || maxLng == null) {
    return null;
  }
  return GeoBounds(
    minLat: minLat,
    maxLat: maxLat,
    minLng: minLng,
    maxLng: maxLng,
  );
}

/// Approximates total geodesic polygon area in square kilometers via shoelace.
double estimateRingsAreaSqKm(List<GeoRing> rings) {
  const kmPerDegLat = 111.32;
  var totalSqKm = 0.0;

  for (final ring in rings) {
    final pts = ring.points;
    if (pts.length < 3) continue;
    final avgLatRad =
        (pts.map((p) => p.latitude).reduce((a, b) => a + b) / pts.length) *
        (math.pi / 180.0);
    final kmPerDegLng = kmPerDegLat * math.cos(avgLatRad);

    var doubleArea = 0.0;
    for (var i = 0; i < pts.length; i++) {
      final p1 = pts[i];
      final p2 = pts[(i + 1) % pts.length];
      final x1 = p1.longitude * kmPerDegLng;
      final y1 = p1.latitude * kmPerDegLat;
      final x2 = p2.longitude * kmPerDegLng;
      final y2 = p2.latitude * kmPerDegLat;
      doubleArea += (x1 * y2) - (x2 * y1);
    }
    totalSqKm += doubleArea.abs() * 0.5;
  }
  return double.parse(totalSqKm.toStringAsFixed(1));
}

double sqKmToSqMi(double sqKm) =>
    double.parse((sqKm * 0.386102).toStringAsFixed(1));
