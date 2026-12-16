import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

import '../../../app/design_tokens.dart';
import '../../../core/models/transit_data.dart';
import '../../../core/widgets/jetlag_hud/placeholder_card.dart';
import '../transit/eta_toggle_provider.dart';
import '../transit/stop_details_sheet.dart';
import 'gtfs_repository.dart';
import 'map_dot_icons.dart';

/// Default camera center: Downtown / Metro Vancouver transit hub.
const LatLng kMetroVancouverCenter = LatLng(49.2827, -123.1207);

/// Default camera zoom framing Vancouver, North Shore, Burnaby & Richmond.
const double kMetroVancouverDefaultZoom = 11.8;

/// Asset path for the Jet Lag uncluttered cartographic base map style.
const String kUnclutteredMapStyleAsset =
    'assets/map_styles/uncluttered_transit.json';

/// Loads the Jet Lag cartographic map style JSON from app assets.
final unclutteredMapStyleProvider = FutureProvider<String>((ref) {
  return rootBundle.loadString(kUnclutteredMapStyleAsset);
});

/// Configuration passed to optional test/preview map surface builders.
class GameMapSurfaceConfig {
  const GameMapSurfaceConfig({
    required this.initialCenter,
    required this.initialZoom,
    required this.mapStyleJson,
    this.initialBounds,
    this.streetViewDisabled = true,
    this.markers = const <Marker>{},
    this.polylines = const <Polyline>{},
    this.polygons = const <Polygon>{},
    this.circles = const <Circle>{},
    this.tileOverlays = const <TileOverlay>{},
  });

  final LatLng initialCenter;
  final double initialZoom;
  final LatLngBounds? initialBounds;
  final String? mapStyleJson;
  final bool streetViewDisabled;
  final Set<Marker> markers;
  final Set<Polyline> polylines;
  final Set<Polygon> polygons;
  final Set<Circle> circles;
  final Set<TileOverlay> tileOverlays;
}

typedef GameMapSurfaceBuilder =
    Widget Function(BuildContext context, GameMapSurfaceConfig config);

/// Optional override so headless widget tests can inspect map configuration
/// without requiring native Android/Web Google Maps platform views.
final gameMapSurfaceBuilderProvider = Provider<GameMapSurfaceBuilder?>(
  (ref) => null,
);

/// Live Google Map configured with the Jet Lag uncluttered cartographic style,
/// Street View disabled, auto-fit playable bounds, and optional GTFS debug layer.
class GameMapWidget extends ConsumerStatefulWidget {
  const GameMapWidget({
    super.key,
    this.initialCenter = kMetroVancouverCenter,
    this.initialZoom = kMetroVancouverDefaultZoom,
    this.initialBounds,
    this.boundsPadding = 36.0,
    this.showHeader = true,
    this.showEtaPlaceholder = true,
    this.showTransitDebugToggle = true,
    this.statusBadgeText = 'STREET VIEW DISABLED • BASE STYLE',
    this.zoomHintText,
    this.extraPolygons = const <Polygon>{},
    this.extraMarkers = const <Marker>{},
    this.extraPolylines = const <Polyline>{},
    this.extraCircles = const <Circle>{},
    this.extraTileOverlays = const <TileOverlay>{},
    this.focusTarget,
    this.focusZoom = 14.2,
    this.focusRequestNonce = 0,
    this.bottomOverlayOffset = 0.0,
    this.onTap,
    this.onCameraViewportChanged,
  });

  final LatLng initialCenter;
  final double initialZoom;
  final LatLngBounds? initialBounds;
  final double boundsPadding;
  final bool showHeader;
  final bool showEtaPlaceholder;
  final bool showTransitDebugToggle;
  final String statusBadgeText;
  final String? zoomHintText;
  final Set<Polygon> extraPolygons;
  final Set<Marker> extraMarkers;
  final Set<Polyline> extraPolylines;
  final Set<Circle> extraCircles;
  final Set<TileOverlay> extraTileOverlays;
  final LatLng? focusTarget;
  final double focusZoom;
  final int focusRequestNonce;
  final double bottomOverlayOffset;
  final void Function(LatLng)? onTap;
  final void Function(double zoom, LatLngBounds? visibleRegion)?
  onCameraViewportChanged;

  @override
  ConsumerState<GameMapWidget> createState() => _GameMapWidgetState();
}

class _GameMapWidgetState extends ConsumerState<GameMapWidget> {
  GoogleMapController? _mapController;
  bool _showRailFerryOverlay = false;
  late double _currentZoom;
  late MapDotZoomBucket _lastZoomBucket;

  @override
  void initState() {
    super.initState();
    _currentZoom = widget.initialZoom;
    _lastZoomBucket = dotZoomBucketForZoom(widget.initialZoom);
  }

  @override
  void dispose() {
    _mapController?.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant GameMapWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.focusTarget != null &&
        widget.focusRequestNonce != oldWidget.focusRequestNonce) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _focusCamera(widget.focusTarget!, widget.focusZoom);
      });
      return;
    }
    if (widget.initialBounds != null &&
        widget.initialBounds != oldWidget.initialBounds) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _fitCameraToBounds(widget.initialBounds!);
      });
    }
  }

  Future<void> _focusCamera(LatLng target, double zoom) async {
    final controller = _mapController;
    if (controller == null) return;
    try {
      await controller.animateCamera(
        CameraUpdate.newCameraPosition(
          CameraPosition(target: target, zoom: zoom),
        ),
      );
      await _notifyViewportChanged();
    } catch (_) {
      // Ignore transient platform-view sizing exceptions.
    }
  }

  LatLng get _computedInitialCenter {
    final b = widget.initialBounds;
    if (b == null) return widget.initialCenter;
    return LatLng(
      (b.southwest.latitude + b.northeast.latitude) / 2.0,
      (b.southwest.longitude + b.northeast.longitude) / 2.0,
    );
  }

  Future<void> _notifyViewportChanged() async {
    final cb = widget.onCameraViewportChanged;
    final controller = _mapController;
    if (cb == null || controller == null) return;
    try {
      final region = await controller.getVisibleRegion();
      if (!mounted) return;
      _lastZoomBucket = dotZoomBucketForZoom(_currentZoom);
      cb(_currentZoom, region);
    } catch (_) {
      if (mounted) cb(_currentZoom, null);
    }
  }

  Future<void> _fitCameraToBounds(LatLngBounds bounds) async {
    final controller = _mapController;
    if (controller == null) return;
    try {
      await controller.animateCamera(
        CameraUpdate.newLatLngBounds(bounds, widget.boundsPadding),
      );
      await _notifyViewportChanged();
    } catch (_) {
      // Ignore transient platform-view sizing exceptions on early layout frames.
    }
  }

  Future<void> _recenterCamera() async {
    final bounds = widget.initialBounds;
    if (bounds != null) {
      await _fitCameraToBounds(bounds);
      return;
    }
    final controller = _mapController;
    if (controller == null) return;
    await controller.animateCamera(
      CameraUpdate.newCameraPosition(
        CameraPosition(target: widget.initialCenter, zoom: widget.initialZoom),
      ),
    );
  }

  ({Set<Marker> markers, Set<Polyline> polylines}) _buildTransitOverlays(
    GtfsDataset? dataset,
    MapDotIconSet dotIcons,
  ) {
    if (!_showRailFerryOverlay || dataset == null) {
      return (markers: const <Marker>{}, polylines: const <Polyline>{});
    }

    final markers = dataset.railFerryHubs.map((hub) {
      return Marker(
        markerId: MarkerId('debug_${hub.hubId}'),
        position: hub.latLng,
        anchor: const Offset(0.5, 0.5),
        icon: dotIcons.railFerryForZoom(_currentZoom),
        onTap: () => showStopDetailsSheet(context, hub),
        infoWindow: InfoWindow(
          title: hub.name,
          snippet: hub.routeShortNames.isEmpty
              ? hub.primaryTier.label
              : hub.routeShortNames.join(' • '),
        ),
      );
    }).toSet();

    final polylines = <Polyline>{};
    for (final route in dataset.railFerryRoutes) {
      for (var i = 0; i < route.polylines.length; i++) {
        polylines.add(
          Polyline(
            polylineId: PolylineId('debug_${route.routeId}_$i'),
            points: route.polylines[i],
            color: route.color,
            width: 4,
            jointType: JointType.round,
            startCap: Cap.roundCap,
            endCap: Cap.roundCap,
          ),
        );
      }
    }
    return (markers: markers, polylines: polylines);
  }

  Widget _buildMapSurface(
    String? styleJson, {
    required Set<Marker> markers,
    required Set<Polyline> polylines,
  }) {
    final mergedMarkers = {...widget.extraMarkers, ...markers};
    final mergedPolylines = {...widget.extraPolylines, ...polylines};
    final mergedPolygons = widget.extraPolygons;
    final mergedCircles = widget.extraCircles;

    final overrideBuilder = ref.watch(gameMapSurfaceBuilderProvider);
    if (overrideBuilder != null) {
      return overrideBuilder(
        context,
        GameMapSurfaceConfig(
          initialCenter: _computedInitialCenter,
          initialZoom: widget.initialZoom,
          initialBounds: widget.initialBounds,
          mapStyleJson: styleJson,
          streetViewDisabled: true,
          markers: mergedMarkers,
          polylines: mergedPolylines,
          polygons: mergedPolygons,
          circles: mergedCircles,
          tileOverlays: widget.extraTileOverlays,
        ),
      );
    }

    return GoogleMap(
      initialCameraPosition: CameraPosition(
        target: _computedInitialCenter,
        zoom: widget.initialZoom,
      ),
      style: styleJson,
      mapType: MapType.normal,
      markers: mergedMarkers,
      polylines: mergedPolylines,
      polygons: mergedPolygons,
      circles: mergedCircles,
      tileOverlays: widget.extraTileOverlays,
      onTap: widget.onTap,
      onCameraMove: (pos) {
        _currentZoom = pos.zoom;
        final bucket = dotZoomBucketForZoom(pos.zoom);
        if (bucket != _lastZoomBucket) {
          _lastZoomBucket = bucket;
          _notifyViewportChanged();
        }
      },
      onCameraIdle: _notifyViewportChanged,
      // Honor anti-Street-View gameplay rule on mobile & web.
      mapToolbarEnabled: false,
      buildingsEnabled: false,
      indoorViewEnabled: false,
      trafficEnabled: false,
      tiltGesturesEnabled: false,
      compassEnabled: true,
      zoomControlsEnabled: kIsWeb,
      myLocationEnabled: false,
      myLocationButtonEnabled: false,
      onMapCreated: (controller) {
        _mapController = controller;
        final b = widget.initialBounds;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (b != null) {
            _fitCameraToBounds(b);
          } else {
            _notifyViewportChanged();
          }
        });
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final styleAsync = ref.watch(unclutteredMapStyleProvider);
    final dotIcons =
        ref.watch(mapDotIconsProvider).valueOrNull ?? MapDotIconSet.fallback();
    final gtfsAsync = (_showRailFerryOverlay && widget.showTransitDebugToggle)
        ? ref.watch(lowerMainlandGtfsProvider)
        : null;
    final loadedDataset = gtfsAsync?.valueOrNull;
    final overlays = _buildTransitOverlays(loadedDataset, dotIcons);

    String transitChipLabel = 'SKYTRAIN + SEABUS: OFF';
    if (_showRailFerryOverlay) {
      if (gtfsAsync != null && gtfsAsync.isLoading && loadedDataset == null) {
        transitChipLabel = 'SKYTRAIN + SEABUS: LOADING...';
      } else if (gtfsAsync != null && gtfsAsync.hasError) {
        transitChipLabel = 'SKYTRAIN + SEABUS: ERROR';
      } else if (loadedDataset != null) {
        transitChipLabel =
            'SKYTRAIN + SEABUS: ${loadedDataset.railFerryHubs.length}';
      }
    }

    return Column(
      children: [
        if (widget.showHeader)
          const JetLagBannerHeader(
            compact: true,
            title: 'Metro Vancouver Transit Grid',
            subtitle: '49.2827° N, 123.1207° W • Street View Disabled',
            color: JetLagColors.midnightNavy,
          ),
        Expanded(
          child: Stack(
            children: [
              Positioned.fill(
                child: styleAsync.when(
                  data: (styleJson) => _buildMapSurface(
                    styleJson,
                    markers: overlays.markers,
                    polylines: overlays.polylines,
                  ),
                  loading: () => const ColoredBox(
                    color: JetLagColors.mapWater,
                    child: Center(
                      child: CircularProgressIndicator(
                        color: JetLagColors.midnightNavy,
                      ),
                    ),
                  ),
                  error: (_, _) => _buildMapSurface(
                    null,
                    markers: overlays.markers,
                    polylines: overlays.polylines,
                  ),
                ),
              ),
              if (widget.showTransitDebugToggle)
                Positioned(
                  top: 12,
                  left: 12,
                  child: Material(
                    color: _showRailFerryOverlay
                        ? JetLagColors.measuringGreen
                        : JetLagColors.midnightNavy.withValues(alpha: 0.92),
                    borderRadius: BorderRadius.circular(JetLagRadii.tileRadius),
                    elevation: 3,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(
                        JetLagRadii.tileRadius,
                      ),
                      onTap: () {
                        setState(() {
                          _showRailFerryOverlay = !_showRailFerryOverlay;
                        });
                      },
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 7,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              _showRailFerryOverlay
                                  ? Icons.directions_transit
                                  : Icons.directions_transit_outlined,
                              size: 14,
                              color: JetLagColors.cardPureWhite,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              transitChipLabel,
                              style: GoogleFonts.montserrat(
                                fontSize: 10,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 0.5,
                                color: JetLagColors.cardPureWhite,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              if (widget.showEtaPlaceholder)
                Positioned(
                  top: 12,
                  right: 12,
                  child: Consumer(
                    builder: (context, ref, _) {
                      final etaEnabled = ref.watch(etaEnabledProvider);
                      return Material(
                        color: etaEnabled
                            ? JetLagColors.measuringGreen.withValues(alpha: 0.94)
                            : JetLagColors.curseFloatingPurple.withValues(
                                alpha: 0.92,
                              ),
                        borderRadius: BorderRadius.circular(
                          JetLagRadii.cursePillRadius,
                        ),
                        elevation: 3,
                        child: InkWell(
                          borderRadius: BorderRadius.circular(
                            JetLagRadii.cursePillRadius,
                          ),
                          onTap: () {
                            ref.read(etaEnabledProvider.notifier).state =
                                !etaEnabled;
                          },
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 11,
                              vertical: 6,
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  etaEnabled
                                      ? Icons.near_me
                                      : Icons.near_me_disabled_outlined,
                                  size: 13,
                                  color: JetLagColors.cardPureWhite,
                                ),
                                const SizedBox(width: 5),
                                Text(
                                  etaEnabled ? 'ETA: ON' : 'ETA: OFF',
                                  style: GoogleFonts.montserrat(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: 0.5,
                                    color: JetLagColors.cardPureWhite,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              Positioned(
                left: 12,
                right: 72,
                bottom: 36 + widget.bottomOverlayOffset,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (widget.zoomHintText != null)
                      Container(
                        margin: const EdgeInsets.only(bottom: 6),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: JetLagColors.midnightNavy.withValues(
                            alpha: 0.90,
                          ),
                          borderRadius: BorderRadius.circular(
                            JetLagRadii.tileRadius,
                          ),
                          border: Border.all(
                            color: JetLagColors.warmMarigold.withValues(
                              alpha: 0.7,
                            ),
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.zoom_in,
                              size: 13,
                              color: JetLagColors.warmMarigold,
                            ),
                            const SizedBox(width: 5),
                            Flexible(
                              child: Text(
                                widget.zoomHintText!,
                                overflow: TextOverflow.ellipsis,
                                style: GoogleFonts.montserrat(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w700,
                                  color: JetLagColors.cardPureWhite,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    if (_showRailFerryOverlay && loadedDataset != null)
                      Container(
                        margin: const EdgeInsets.only(bottom: 6),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: JetLagColors.cardPureWhite.withValues(
                            alpha: 0.92,
                          ),
                          borderRadius: BorderRadius.circular(
                            JetLagRadii.tileRadius,
                          ),
                          border: Border.all(
                            color: JetLagColors.midnightNavy.withValues(
                              alpha: 0.18,
                            ),
                          ),
                        ),
                        child: Text(
                          'Data provided by permission of TransLink',
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            color: JetLagColors.midnightNavy,
                          ),
                        ),
                      ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: JetLagColors.stationPillNavy.withValues(
                          alpha: 0.92,
                        ),
                        borderRadius: BorderRadius.circular(
                          JetLagRadii.tileRadius,
                        ),
                        border: Border.all(
                          color: JetLagColors.cardPureWhite.withValues(
                            alpha: 0.22,
                          ),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.block,
                            size: 13,
                            color: JetLagColors.warmMarigold,
                          ),
                          const SizedBox(width: 6),
                          Flexible(
                            child: Text(
                              widget.statusBadgeText,
                              overflow: TextOverflow.ellipsis,
                              style: GoogleFonts.montserrat(
                                fontSize: 10,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 0.5,
                                color: JetLagColors.cardPureWhite,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              Positioned(
                right: 12,
                bottom: 14 + widget.bottomOverlayOffset,
                child: FloatingActionButton.small(
                  heroTag: null,
                  tooltip: 'Recenter on Metro Vancouver',
                  backgroundColor: JetLagColors.midnightNavy,
                  foregroundColor: JetLagColors.cardPureWhite,
                  onPressed: _recenterCamera,
                  child: const Icon(Icons.my_location, size: 18),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
