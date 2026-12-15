import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

import '../../app/design_tokens.dart';
import '../../core/models/game_session.dart';
import '../../core/models/transit_data.dart';
import '../../core/widgets/jetlag_hud/placeholder_card.dart';
import '../area_packs/region_repository.dart';
import '../auth/auth_provider.dart';
import '../gameplay/map/game_map_widget.dart';
import '../gameplay/map/gtfs_repository.dart';
import '../gameplay/map/map_dot_icons.dart';
import '../gameplay/map/station_viewport_filter.dart';
import '../gameplay/transit/stop_details_sheet.dart';
import 'game_repository.dart';

/// Basic Active Game Shell rendered once Host taps "Start Round" (Step 10).
/// Timers (Step 11), GPS (Step 12), Questions (Step 14) & Deck (Step 17)
/// plug cleanly into this shell in subsequent steps.
class ActiveGameShellScreen extends ConsumerStatefulWidget {
  const ActiveGameShellScreen({super.key, required this.gameId});

  final String gameId;

  @override
  ConsumerState<ActiveGameShellScreen> createState() =>
      _ActiveGameShellScreenState();
}

class _ActiveGameShellScreenState extends ConsumerState<ActiveGameShellScreen> {
  double _cameraZoom = kMetroVancouverDefaultZoom;
  LatLngBounds? _visibleRegion;

  @override
  Widget build(BuildContext context) {
    final sessionAsync = ref.watch(gameSessionProvider(widget.gameId));
    final currentUid = ref.watch(
      authControllerProvider.select((s) => s.profile?.uid ?? ''),
    );
    final region = ref.watch(lowerMainlandRegionProvider).valueOrNull;
    final gtfs = ref.watch(lowerMainlandGtfsProvider).valueOrNull;
    final dotIcons =
        ref.watch(mapDotIconsProvider).valueOrNull ?? MapDotIconSet.fallback();

    return sessionAsync.when(
      loading: () =>
          const Scaffold(body: Center(child: CircularProgressIndicator())),
      error: (err, _) =>
          Scaffold(body: Center(child: Text('Error loading game: $err'))),
      data: (session) {
        if (session == null || session.status == GameStatus.abandoned) {
          return Scaffold(
            appBar: AppBar(title: const Text('Active Game')),
            body: Center(
              child: FilledButton(
                onPressed: () => context.go('/play/home'),
                child: const Text('Return to Home'),
              ),
            ),
          );
        }

        final areaPack = ref
            .watch(
              areaPackSnapshotProvider(session.snapshotPaths.areaPackPath),
            )
            .valueOrNull;
        final myRole = session.roleFor(currentUid) ?? PlayerRole.seeker;
        final initialBounds =
            areaPack?.cachedBounds?.toLatLngBounds() ??
            session.areaPackSummary.bounds?.toLatLngBounds();

        var overlays = const AreaPackMapOverlays(
          polygons: <Polygon>{},
          polylines: <Polyline>{},
          markers: <Marker>{},
          renderedStationCount: 0,
        );
        if (areaPack != null && region != null) {
          final activeStations = gtfs != null
              ? areaPack.resolveActiveStations(region, gtfs)
              : const <TransitHub>[];
          overlays = buildAreaPackMapOverlays(
            pack: areaPack,
            region: region,
            gtfs: gtfs,
            activeStations: activeStations,
            zoom: _cameraZoom,
            visibleRegion: _visibleRegion,
            dotIcons: dotIcons,
            onHubTap: (hub) => showStopDetailsSheet(context, hub),
          );
        }

        return Scaffold(
          appBar: AppBar(
            title: Text(
              'Round ${session.roundNumber} • ${session.roomCode}',
            ),
            actions: [
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: Chip(
                  backgroundColor: myRole == PlayerRole.hider
                      ? JetLagColors.signalRed
                      : JetLagColors.measuringGreen,
                  label: Text(
                    myRole.label,
                    style: GoogleFonts.montserrat(
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                      color: JetLagColors.cardPureWhite,
                    ),
                  ),
                ),
              ),
              if (session.isHost(currentUid))
                IconButton(
                  tooltip: 'Abandon Game',
                  onPressed: () async {
                    await ref.read(gameRepositoryProvider).updateLobby(
                      gameId: session.gameId,
                      action: 'abandon_game',
                    );
                    if (context.mounted) context.go('/play/home');
                  },
                  icon: const Icon(Icons.flag_outlined),
                ),
            ],
          ),
          body: Column(
            children: [
              Expanded(
                flex: 3,
                child: GameMapWidget(
                  showHeader: false,
                  showEtaPlaceholder: true,
                  showTransitDebugToggle: false,
                  initialBounds: initialBounds,
                  extraPolygons: overlays.polygons,
                  extraPolylines: overlays.polylines,
                  extraMarkers: overlays.markers,
                  zoomHintText: overlays.zoomHintText,
                  statusBadgeText:
                      '${session.areaPackSummary.name.toUpperCase()} • ${session.scale.label.toUpperCase()}',
                  onCameraViewportChanged: (zoom, bounds) {
                    setState(() {
                      _cameraZoom = zoom;
                      _visibleRegion = bounds;
                    });
                  },
                ),
              ),
              Expanded(
                flex: 2,
                child: ListView(
                  padding: const EdgeInsets.all(14),
                  children: [
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'ROUND ${session.roundNumber} ROSTER & POLICY',
                              style: GoogleFonts.montserrat(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 0.7,
                                color: JetLagColors.midnightNavy,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Wrap(
                              spacing: 6,
                              runSpacing: 6,
                              children: session.players
                                  .map(
                                    (p) => Chip(
                                      visualDensity: VisualDensity.compact,
                                      label: Text(
                                        '${p.displayName} (${p.role.label})',
                                        style: const TextStyle(fontSize: 11),
                                      ),
                                    ),
                                  )
                                  .toList(),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              'Deck: ${session.cardPackSummary.name} • '
                              'Policy: ${session.answeringPolicy.defaultMode.label}',
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    const StepPlaceholderCard(
                      title: 'Round Timers, GPS, Q&A & Hider Deck',
                      description:
                          'Broadcast Timers arrive in Step 11, Live GPS in Step 12, Question Workflow in Step 14, and Digital Deck in Step 17.',
                      stepBadge: 'Next: Step 11',
                      accentColor: JetLagColors.midnightNavy,
                      icon: Icons.timer_outlined,
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
