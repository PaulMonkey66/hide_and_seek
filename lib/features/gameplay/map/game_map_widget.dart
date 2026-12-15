import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

import '../../../app/design_tokens.dart';
import '../../../core/widgets/jetlag_hud/placeholder_card.dart';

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
    this.streetViewDisabled = true,
  });

  final LatLng initialCenter;
  final double initialZoom;
  final String? mapStyleJson;
  final bool streetViewDisabled;
}

typedef GameMapSurfaceBuilder =
    Widget Function(BuildContext context, GameMapSurfaceConfig config);

/// Optional override so headless widget tests can inspect map configuration
/// without requiring native Android/Web Google Maps platform views.
final gameMapSurfaceBuilderProvider = Provider<GameMapSurfaceBuilder?>(
  (ref) => null,
);

/// Live Google Map configured with the Jet Lag uncluttered cartographic style
/// and Street View strictly disabled.
class GameMapWidget extends ConsumerStatefulWidget {
  const GameMapWidget({
    super.key,
    this.initialCenter = kMetroVancouverCenter,
    this.initialZoom = kMetroVancouverDefaultZoom,
    this.showHeader = true,
    this.showEtaPlaceholder = true,
    this.statusBadgeText = 'STREET VIEW DISABLED • BASE STYLE',
  });

  final LatLng initialCenter;
  final double initialZoom;
  final bool showHeader;
  final bool showEtaPlaceholder;
  final String statusBadgeText;

  @override
  ConsumerState<GameMapWidget> createState() => _GameMapWidgetState();
}

class _GameMapWidgetState extends ConsumerState<GameMapWidget> {
  GoogleMapController? _mapController;

  @override
  void dispose() {
    _mapController?.dispose();
    super.dispose();
  }

  Future<void> _recenterCamera() async {
    final controller = _mapController;
    if (controller == null) return;
    await controller.animateCamera(
      CameraUpdate.newCameraPosition(
        CameraPosition(target: widget.initialCenter, zoom: widget.initialZoom),
      ),
    );
  }

  Widget _buildMapSurface(String? styleJson) {
    final overrideBuilder = ref.watch(gameMapSurfaceBuilderProvider);
    if (overrideBuilder != null) {
      return overrideBuilder(
        context,
        GameMapSurfaceConfig(
          initialCenter: widget.initialCenter,
          initialZoom: widget.initialZoom,
          mapStyleJson: styleJson,
          streetViewDisabled: true,
        ),
      );
    }

    return GoogleMap(
      initialCameraPosition: CameraPosition(
        target: widget.initialCenter,
        zoom: widget.initialZoom,
      ),
      style: styleJson,
      mapType: MapType.normal,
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
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final styleAsync = ref.watch(unclutteredMapStyleProvider);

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
                  data: (styleJson) => _buildMapSurface(styleJson),
                  loading: () => const ColoredBox(
                    color: JetLagColors.mapWater,
                    child: Center(
                      child: CircularProgressIndicator(
                        color: JetLagColors.midnightNavy,
                      ),
                    ),
                  ),
                  error: (_, _) => _buildMapSurface(null),
                ),
              ),
              if (widget.showEtaPlaceholder)
                Positioned(
                  top: 12,
                  right: 12,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: JetLagColors.curseFloatingPurple.withValues(
                        alpha: 0.92,
                      ),
                      borderRadius: BorderRadius.circular(
                        JetLagRadii.cursePillRadius,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: JetLagColors.midnightNavy.withValues(
                            alpha: 0.22,
                          ),
                          blurRadius: 8,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: Text(
                      'ETA TOGGLE: OFF (STEP 9)',
                      style: GoogleFonts.montserrat(
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.5,
                        color: JetLagColors.cardPureWhite,
                      ),
                    ),
                  ),
                ),
              Positioned(
                left: 12,
                bottom: 14,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: JetLagColors.stationPillNavy.withValues(alpha: 0.92),
                    borderRadius: BorderRadius.circular(
                      JetLagRadii.tileRadius,
                    ),
                    border: Border.all(
                      color: JetLagColors.cardPureWhite.withValues(alpha: 0.22),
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
                      Text(
                        widget.statusBadgeText,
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
              Positioned(
                right: 12,
                bottom: 14,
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
