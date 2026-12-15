import 'package:google_maps_flutter/google_maps_flutter.dart';

/// All 15 point-of-interest & geographic feature categories used by Questions.
enum PoiCategory {
  commercialAirport('commercial_airport', 'Commercial Airports'),
  amusementPark('amusement_park', 'Amusement Parks'),
  zoo('zoo', 'Zoos'),
  aquarium('aquarium', 'Aquariums'),
  golfCourse('golf_course', 'Golf Courses'),
  museum('museum', 'Museums'),
  movieTheater('movie_theater', 'Movie Theaters'),
  hospital('hospital', 'Hospitals'),
  library('library', 'Libraries'),
  foreignConsulate('foreign_consulate', 'Foreign Consulates'),
  park('park', 'Parks'),
  mountain('mountain', 'Mountains'),
  bodyOfWater('body_of_water', 'Bodies of Water'),
  coastline('coastline', 'Coastline'),
  highSpeedRail('high_speed_rail', 'High-Speed Rail');

  const PoiCategory(this.wireValue, this.label);

  final String wireValue;
  final String label;

  static PoiCategory fromWire(String? raw) {
    for (final cat in PoiCategory.values) {
      if (cat.wireValue == raw) {
        return cat;
      }
    }
    return PoiCategory.park;
  }
}

/// Curatable geographic point-of-interest seeded from OpenStreetMap.
class PoiItem {
  const PoiItem({
    required this.id,
    required this.category,
    required this.name,
    required this.lat,
    required this.lng,
    this.osmId = '',
    this.active = true,
    this.elevationM,
  });

  final String id;
  final PoiCategory category;
  final String name;
  final double lat;
  final double lng;
  final String osmId;
  final bool active;
  final double? elevationM;

  LatLng get latLng => LatLng(lat, lng);

  PoiItem copyWith({
    String? id,
    PoiCategory? category,
    String? name,
    double? lat,
    double? lng,
    String? osmId,
    bool? active,
    double? elevationM,
  }) {
    return PoiItem(
      id: id ?? this.id,
      category: category ?? this.category,
      name: name ?? this.name,
      lat: lat ?? this.lat,
      lng: lng ?? this.lng,
      osmId: osmId ?? this.osmId,
      active: active ?? this.active,
      elevationM: elevationM ?? this.elevationM,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'category': category.wireValue,
      'name': name,
      'lat': lat,
      'lng': lng,
      'osmId': osmId,
      'active': active,
      if (elevationM != null) 'elevationM': elevationM,
    };
  }

  factory PoiItem.fromJson(Map<String, dynamic> json) {
    return PoiItem(
      id: (json['id'] ?? '').toString(),
      category: PoiCategory.fromWire(json['category']?.toString()),
      name: (json['name'] ?? '').toString(),
      lat: (json['lat'] as num).toDouble(),
      lng: (json['lng'] as num).toDouble(),
      osmId: (json['osmId'] ?? '').toString(),
      active: json['active'] != false,
      elevationM: (json['elevationM'] as num?)?.toDouble(),
    );
  }
}
