import 'dart:async';

import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

import '../../../core/models/transit_data.dart';
import 'transit_live_models.dart';

/// Abstract service fetching live TransLink future departures and toggleable Transit ETA.
abstract class TransitLiveService {
  Future<StopDeparturesResponse> getStopDepartures({
    required TransitHub hub,
    String regionId = 'lower_mainland_bc',
    int limit = 12,
  });

  Future<TransitEtaResult> getTransitEta({
    required LatLng origin,
    required TransitHub destination,
  });

  Future<LatLng> getCurrentLocation();
}

/// Production implementation backed by Firebase Callables + Geolocator GPS.
class FirebaseTransitLiveService implements TransitLiveService {
  FirebaseTransitLiveService({FirebaseFunctions? functions})
    : _functions =
          functions ?? FirebaseFunctions.instanceFor(region: 'us-central1');

  final FirebaseFunctions _functions;

  @override
  Future<StopDeparturesResponse> getStopDepartures({
    required TransitHub hub,
    String regionId = 'lower_mainland_bc',
    int limit = 12,
  }) async {
    final callable = _functions.httpsCallable('getStopDepartures');
    final result = await callable.call<Map<String, dynamic>>({
      'stopIds': hub.childStopIds,
      'routeIds': hub.routeIds,
      'regionId': regionId,
      'limit': limit,
    });
    return StopDeparturesResponse.fromJson(
      Map<String, dynamic>.from(result.data),
    );
  }

  @override
  Future<TransitEtaResult> getTransitEta({
    required LatLng origin,
    required TransitHub destination,
  }) async {
    final callable = _functions.httpsCallable('getTransitEta');
    final result = await callable.call<Map<String, dynamic>>({
      'originLat': origin.latitude,
      'originLng': origin.longitude,
      'destLat': destination.lat,
      'destLng': destination.lng,
    });
    return TransitEtaResult.fromJson(Map<String, dynamic>.from(result.data));
  }

  @override
  Future<LatLng> getCurrentLocation() async {
    final serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      throw Exception('Location services are disabled on this device.');
    }

    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.denied ||
        permission == LocationPermission.deniedForever) {
      throw Exception(
        'Location permission denied. Enable location access to calculate Transit ETA.',
      );
    }

    final lastKnown = await Geolocator.getLastKnownPosition();
    if (lastKnown != null &&
        DateTime.now().difference(lastKnown.timestamp).inSeconds <= 120) {
      return LatLng(lastKnown.latitude, lastKnown.longitude);
    }

    try {
      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.medium,
          timeLimit: Duration(seconds: 12),
        ),
      );
      return LatLng(position.latitude, position.longitude);
    } on TimeoutException {
      final fallback = await Geolocator.getLastKnownPosition();
      if (fallback != null) {
        return LatLng(fallback.latitude, fallback.longitude);
      }
      throw Exception(
        'Could not get a GPS lock indoors — step near a window and retry.',
      );
    }
  }
}

final transitLiveServiceProvider = Provider<TransitLiveService>(
  (ref) => FirebaseTransitLiveService(),
);
