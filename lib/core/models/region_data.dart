import 'package:google_maps_flutter/google_maps_flutter.dart';

import 'poi_item.dart';

/// Axis-aligned geographic bounding box (`minLat`, `maxLat`, `minLng`, `maxLng`).
class GeoBounds {
  const GeoBounds({
    required this.minLat,
    required this.maxLat,
    required this.minLng,
    required this.maxLng,
  });

  final double minLat;
  final double maxLat;
  final double minLng;
  final double maxLng;

  LatLngBounds toLatLngBounds() {
    return LatLngBounds(
      southwest: LatLng(minLat, minLng),
      northeast: LatLng(maxLat, maxLng),
    );
  }

  LatLng get center => LatLng((minLat + maxLat) / 2.0, (minLng + maxLng) / 2.0);

  GeoBounds expandToInclude(GeoBounds other) {
    return GeoBounds(
      minLat: minLat < other.minLat ? minLat : other.minLat,
      maxLat: maxLat > other.maxLat ? maxLat : other.maxLat,
      minLng: minLng < other.minLng ? minLng : other.minLng,
      maxLng: maxLng > other.maxLng ? maxLng : other.maxLng,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'minLat': minLat,
      'maxLat': maxLat,
      'minLng': minLng,
      'maxLng': maxLng,
    };
  }

  factory GeoBounds.fromJson(Map<String, dynamic> json) {
    return GeoBounds(
      minLat: (json['minLat'] as num).toDouble(),
      maxLat: (json['maxLat'] as num).toDouble(),
      minLng: (json['minLng'] as num).toDouble(),
      maxLng: (json['maxLng'] as num).toDouble(),
    );
  }
}

/// Firestore-safe closed polygon ring stored as flat `[lat0, lng0, lat1, lng1, ...]`.
class GeoRing {
  const GeoRing({required this.points});

  final List<LatLng> points;

  Map<String, dynamic> toJson() {
    final flat = <double>[];
    for (final pt in points) {
      flat.add(pt.latitude);
      flat.add(pt.longitude);
    }
    return {'pts': flat};
  }

  factory GeoRing.fromJson(Map<String, dynamic> json) {
    final rawPts = json['pts'] as List<dynamic>? ?? const [];
    final coords = <LatLng>[];
    for (var i = 0; i + 1 < rawPts.length; i += 2) {
      coords.add(
        LatLng(
          (rawPts[i] as num).toDouble(),
          (rawPts[i + 1] as num).toDouble(),
        ),
      );
    }
    return GeoRing(points: coords);
  }
}

LatLng _parseLatLngMap(Map<String, dynamic>? map) {
  if (map == null) return const LatLng(49.2827, -123.1207);
  return LatLng(
    (map['lat'] as num?)?.toDouble() ?? 49.2827,
    (map['lng'] as num?)?.toDouble() ?? -123.1207,
  );
}

Map<String, dynamic> _encodeLatLngMap(LatLng pt) => {
  'lat': pt.latitude,
  'lng': pt.longitude,
};

/// Administrative boundary (municipality `adminLevel=8` or neighborhood `10`).
class AdminBoundary {
  const AdminBoundary({
    required this.id,
    required this.name,
    required this.adminLevel,
    required this.center,
    required this.bbox,
    required this.rings,
    this.osmId = '',
    this.isElectoralArea = false,
    this.parentMunicipality,
  });

  final String id;
  final String name;
  final int adminLevel;
  final LatLng center;
  final GeoBounds bbox;
  final List<GeoRing> rings;
  final String osmId;
  final bool isElectoralArea;
  final String? parentMunicipality;

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'adminLevel': adminLevel,
      'osmId': osmId,
      'isElectoralArea': isElectoralArea,
      if (parentMunicipality != null) 'parentMunicipality': parentMunicipality,
      'center': _encodeLatLngMap(center),
      'bbox': bbox.toJson(),
      'rings': rings.map((r) => r.toJson()).toList(),
    };
  }

  factory AdminBoundary.fromJson(Map<String, dynamic> json) {
    return AdminBoundary(
      id: (json['id'] ?? '').toString(),
      name: (json['name'] ?? '').toString(),
      adminLevel: (json['adminLevel'] as num?)?.toInt() ?? 8,
      osmId: (json['osmId'] ?? '').toString(),
      isElectoralArea: json['isElectoralArea'] == true,
      parentMunicipality: json['parentMunicipality']?.toString(),
      center: _parseLatLngMap(json['center'] as Map<String, dynamic>?),
      bbox: GeoBounds.fromJson(
        json['bbox'] as Map<String, dynamic>? ??
            const {'minLat': 49.0, 'maxLat': 49.5, 'minLng': -123.4, 'maxLng': -122.4},
      ),
      rings: (json['rings'] as List<dynamic>? ?? const [])
          .map((e) => GeoRing.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }
}

/// Island or Mainland landmass boundary for Measuring Landmass questions.
class LandmassPolygon {
  const LandmassPolygon({
    required this.id,
    required this.name,
    required this.center,
    required this.bbox,
    required this.rings,
    this.osmId = '',
    this.isMainlandFallback = false,
  });

  final String id;
  final String name;
  final LatLng center;
  final GeoBounds bbox;
  final List<GeoRing> rings;
  final String osmId;
  final bool isMainlandFallback;

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'osmId': osmId,
      'isMainlandFallback': isMainlandFallback,
      'center': _encodeLatLngMap(center),
      'bbox': bbox.toJson(),
      'rings': rings.map((r) => r.toJson()).toList(),
    };
  }

  factory LandmassPolygon.fromJson(Map<String, dynamic> json) {
    return LandmassPolygon(
      id: (json['id'] ?? '').toString(),
      name: (json['name'] ?? '').toString(),
      osmId: (json['osmId'] ?? '').toString(),
      isMainlandFallback: json['isMainlandFallback'] == true,
      center: _parseLatLngMap(json['center'] as Map<String, dynamic>?),
      bbox: GeoBounds.fromJson(
        json['bbox'] as Map<String, dynamic>? ??
            const {'minLat': 49.0, 'maxLat': 49.5, 'minLng': -123.4, 'maxLng': -122.4},
      ),
      rings: (json['rings'] as List<dynamic>? ?? const [])
          .map((e) => GeoRing.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }
}

/// Regular lat/lng DEM elevation grid supporting bilinear elevation lookup.
class ElevationGrid {
  const ElevationGrid({
    required this.minLat,
    required this.maxLat,
    required this.minLng,
    required this.maxLng,
    required this.rows,
    required this.cols,
    required this.valuesM,
  });

  final double minLat;
  final double maxLat;
  final double minLng;
  final double maxLng;
  final int rows;
  final int cols;
  final List<double> valuesM;

  double sampleElevationM(double lat, double lng) {
    if (rows < 2 ||
        cols < 2 ||
        maxLat <= minLat ||
        maxLng <= minLng ||
        valuesM.length < rows * cols) {
      return 0.0;
    }
    final normR = (((lat - minLat) / (maxLat - minLat)) * (rows - 1))
        .clamp(0.0, (rows - 1).toDouble());
    final normC = (((lng - minLng) / (maxLng - minLng)) * (cols - 1))
        .clamp(0.0, (cols - 1).toDouble());

    final r0 = normR.floor().clamp(0, rows - 2);
    final c0 = normC.floor().clamp(0, cols - 2);
    final dr = normR - r0;
    final dc = normC - c0;

    final v00 = valuesM[r0 * cols + c0];
    final v01 = valuesM[r0 * cols + (c0 + 1)];
    final v10 = valuesM[(r0 + 1) * cols + c0];
    final v11 = valuesM[(r0 + 1) * cols + (c0 + 1)];

    final top = v00 * (1.0 - dc) + v01 * dc;
    final bottom = v10 * (1.0 - dc) + v11 * dc;
    return double.parse((top * (1.0 - dr) + bottom * dr).toStringAsFixed(1));
  }

  Map<String, dynamic> toJson() {
    return {
      'minLat': minLat,
      'maxLat': maxLat,
      'minLng': minLng,
      'maxLng': maxLng,
      'rows': rows,
      'cols': cols,
      'valuesM': valuesM,
    };
  }

  factory ElevationGrid.fromJson(Map<String, dynamic> json) {
    return ElevationGrid(
      minLat: (json['minLat'] as num).toDouble(),
      maxLat: (json['maxLat'] as num).toDouble(),
      minLng: (json['minLng'] as num).toDouble(),
      maxLng: (json['maxLng'] as num).toDouble(),
      rows: (json['rows'] as num).toInt(),
      cols: (json['cols'] as num).toInt(),
      valuesM: (json['valuesM'] as List<dynamic>? ?? const [])
          .map((e) => (e as num).toDouble())
          .toList(),
    );
  }
}

/// Complete seeded region document stored at `regions/{regionId}` in Firestore.
class RegionData {
  const RegionData({
    required this.regionId,
    required this.name,
    required this.country,
    required this.storagePath,
    required this.updatedAtUtc,
    required this.elevationGrid,
    required this.municipalities,
    required this.neighborhoods,
    required this.landmasses,
    required this.defaultPois,
  });

  final String regionId;
  final String name;
  final String country;
  final String storagePath;
  final String updatedAtUtc;
  final ElevationGrid elevationGrid;
  final List<AdminBoundary> municipalities;
  final List<AdminBoundary> neighborhoods;
  final List<LandmassPolygon> landmasses;
  final List<PoiItem> defaultPois;

  List<AdminBoundary> get officialMunicipalities =>
      municipalities.where((m) => !m.isElectoralArea).toList();

  String get summaryLabel =>
      '$name seed synced: ${officialMunicipalities.length} municipalities • '
      '${neighborhoods.length} neighborhoods • ${landmasses.length} landmasses • '
      '${defaultPois.length} POIs';

  Map<PoiCategory, List<PoiItem>> get poisByCategory {
    final grouped = <PoiCategory, List<PoiItem>>{};
    for (final poi in defaultPois) {
      grouped.putIfAbsent(poi.category, () => <PoiItem>[]).add(poi);
    }
    return grouped;
  }

  Map<String, dynamic> toJson() {
    return {
      'schemaVersion': 1,
      'regionId': regionId,
      'name': name,
      'country': country,
      'storagePath': storagePath,
      'updatedAtUtc': updatedAtUtc,
      'elevationGrid': elevationGrid.toJson(),
      'municipalities': municipalities.map((m) => m.toJson()).toList(),
      'neighborhoods': neighborhoods.map((n) => n.toJson()).toList(),
      'landmasses': landmasses.map((l) => l.toJson()).toList(),
      'defaultPois': defaultPois.map((p) => p.toJson()).toList(),
    };
  }

  factory RegionData.fromJson(Map<String, dynamic> json) {
    return RegionData(
      regionId: (json['regionId'] ?? 'lower_mainland_bc').toString(),
      name: (json['name'] ?? 'Lower Mainland, BC').toString(),
      country: (json['country'] ?? 'CA').toString(),
      storagePath: (json['storagePath'] ?? '').toString(),
      updatedAtUtc: (json['updatedAtUtc'] ?? '').toString(),
      elevationGrid: ElevationGrid.fromJson(
        json['elevationGrid'] as Map<String, dynamic>? ??
            const {
              'minLat': 49.0,
              'maxLat': 49.45,
              'minLng': -123.38,
              'maxLng': -122.4,
              'rows': 2,
              'cols': 2,
              'valuesM': [0, 0, 0, 0],
            },
      ),
      municipalities: (json['municipalities'] as List<dynamic>? ?? const [])
          .map((e) => AdminBoundary.fromJson(e as Map<String, dynamic>))
          .toList(),
      neighborhoods: (json['neighborhoods'] as List<dynamic>? ?? const [])
          .map((e) => AdminBoundary.fromJson(e as Map<String, dynamic>))
          .toList(),
      landmasses: (json['landmasses'] as List<dynamic>? ?? const [])
          .map((e) => LandmassPolygon.fromJson(e as Map<String, dynamic>))
          .toList(),
      defaultPois: (json['defaultPois'] as List<dynamic>? ?? const [])
          .map((e) => PoiItem.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }
}
