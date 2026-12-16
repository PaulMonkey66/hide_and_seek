import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

import '../../../app/design_tokens.dart';
import '../../../core/models/transit_data.dart';

/// Opens a station picker modal from the active Area Pack stations.
/// Used both for picking the Hider's private Center Transit Station
/// (`isHidingZone: true`) and optionally choosing the shared Starting Station.
Future<TransitHub?> showStationPickerSheet(
  BuildContext context, {
  required List<TransitHub> stations,
  required String title,
  required String subtitle,
  String? currentStationId,
  String confirmVerb = 'Lock Station',
}) {
  return showModalBottomSheet<TransitHub>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: JetLagColors.trayOffWhite,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
    ),
    builder: (context) => SafeArea(
      top: false,
      left: false,
      right: false,
      bottom: true,
      child: _StationPickerSheet(
        stations: stations,
        title: title,
        subtitle: subtitle,
        currentStationId: currentStationId,
        confirmVerb: confirmVerb,
      ),
    ),
  );
}

class _StationPickerSheet extends StatefulWidget {
  const _StationPickerSheet({
    required this.stations,
    required this.title,
    required this.subtitle,
    this.currentStationId,
    required this.confirmVerb,
  });

  final List<TransitHub> stations;
  final String title;
  final String subtitle;
  final String? currentStationId;
  final String confirmVerb;

  @override
  State<_StationPickerSheet> createState() => _StationPickerSheetState();
}

class _StationPickerSheetState extends State<_StationPickerSheet> {
  final _searchCtrl = TextEditingController();
  String _query = '';
  LatLng? _myLatLng;
  TransitHub? _selected;

  @override
  void initState() {
    super.initState();
    for (final s in widget.stations) {
      if (s.hubId == widget.currentStationId) {
        _selected = s;
        break;
      }
    }
    _loadLastKnownLocation();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadLastKnownLocation() async {
    try {
      final pos = await Geolocator.getLastKnownPosition();
      if (!mounted || pos == null) return;
      setState(() {
        _myLatLng = LatLng(pos.latitude, pos.longitude);
      });
    } catch (_) {
      // Ignore if location permission hasn't been granted yet.
    }
  }

  double _approxMeters(LatLng a, LatLng b) {
    final dLat = (a.latitude - b.latitude) * 111320.0;
    final cosLat = math.cos(a.latitude * math.pi / 180.0);
    final dLng = (a.longitude - b.longitude) * 111320.0 * cosLat;
    return math.sqrt(dLat * dLat + dLng * dLng);
  }

  String _formatDistance(double meters) {
    if (meters < 1000) return '${meters.round()} m';
    return '${(meters / 1000).toStringAsFixed(1)} km';
  }

  @override
  Widget build(BuildContext context) {
    final q = _query.trim().toLowerCase();
    final filtered = widget.stations.where((hub) {
      if (q.isEmpty) return true;
      return hub.name.toLowerCase().contains(q) ||
          hub.routeShortNames.any((r) => r.toLowerCase().contains(q));
    }).toList();

    filtered.sort((a, b) {
      final my = _myLatLng;
      if (my != null) {
        final da = _approxMeters(my, a.latLng);
        final db = _approxMeters(my, b.latLng);
        final cmp = da.compareTo(db);
        if (cmp != 0) return cmp;
      }
      final tierCmp = a.primaryTier.index.compareTo(b.primaryTier.index);
      if (tierCmp != 0) return tierCmp;
      return a.name.compareTo(b.name);
    });

    final capped = filtered.take(80).toList();

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.78,
      minChildSize: 0.45,
      maxChildSize: 0.94,
      builder: (context, scrollCtrl) {
        return Column(
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
              decoration: const BoxDecoration(
                color: JetLagColors.midnightNavy,
                borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 36,
                      height: 4,
                      margin: const EdgeInsets.only(bottom: 10),
                      decoration: BoxDecoration(
                        color: JetLagColors.cardPureWhite.withValues(alpha: 0.3),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  Text(
                    widget.title.toUpperCase(),
                    style: GoogleFonts.montserrat(
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.8,
                      color: JetLagColors.cardPureWhite,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    widget.subtitle,
                    style: const TextStyle(
                      fontSize: 12,
                      color: Color(0xFFD7E2EE),
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
              child: TextField(
                controller: _searchCtrl,
                onChanged: (v) => setState(() => _query = v),
                decoration: InputDecoration(
                  hintText: 'Search ${widget.stations.length} valid stops or routes...',
                  prefixIcon: const Icon(Icons.search, size: 20),
                  suffixIcon: _query.isEmpty
                      ? null
                      : IconButton(
                          onPressed: () {
                            _searchCtrl.clear();
                            setState(() => _query = '');
                          },
                          icon: const Icon(Icons.close, size: 18),
                        ),
                  filled: true,
                  fillColor: JetLagColors.cardPureWhite,
                  isDense: true,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(JetLagRadii.tileRadius),
                  ),
                ),
              ),
            ),
            Expanded(
              child: capped.isEmpty
                  ? const Center(
                      child: Text('No valid transit stops match your search.'),
                    )
                  : ListView.separated(
                      controller: scrollCtrl,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 4,
                      ),
                      itemCount: capped.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 6),
                      itemBuilder: (context, index) {
                        final hub = capped[index];
                        final isSelected = _selected?.hubId == hub.hubId;
                        final my = _myLatLng;
                        final distText = my != null
                            ? _formatDistance(_approxMeters(my, hub.latLng))
                            : null;
                        return Material(
                          color: isSelected
                              ? JetLagColors.midnightNavy.withValues(alpha: 0.08)
                              : JetLagColors.cardPureWhite,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(
                              JetLagRadii.tileRadius,
                            ),
                            side: BorderSide(
                              color: isSelected
                                  ? JetLagColors.signalRed
                                  : JetLagColors.midnightNavy.withValues(
                                      alpha: 0.14,
                                    ),
                              width: isSelected ? 1.8 : 1,
                            ),
                          ),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(
                              JetLagRadii.tileRadius,
                            ),
                            onTap: () => setState(() => _selected = hub),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 10,
                              ),
                              child: Row(
                                children: [
                                  Icon(
                                    hub.primaryTier == TransitTier.railFerry
                                        ? Icons.directions_transit
                                        : Icons.directions_bus,
                                    size: 20,
                                    color: isSelected
                                        ? JetLagColors.signalRed
                                        : JetLagColors.midnightNavy,
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          hub.name,
                                          style: GoogleFonts.plusJakartaSans(
                                            fontSize: 13.5,
                                            fontWeight: FontWeight.w700,
                                            color: JetLagColors.midnightNavy,
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          [
                                            hub.primaryTier.label,
                                            if (hub.routeShortNames.isNotEmpty)
                                              hub.routeShortNames
                                                  .take(4)
                                                  .join(' • '),
                                          ].join(' — '),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontSize: 11.5,
                                            color: JetLagColors.midnightNavy
                                                .withValues(alpha: 0.68),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  if (distText != null) ...[
                                    const SizedBox(width: 8),
                                    Text(
                                      distText,
                                      style: GoogleFonts.montserrat(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w700,
                                        fontFeatures: const [
                                          FontFeature.tabularFigures(),
                                        ],
                                        color: JetLagColors.midnightNavy,
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ),
                        );
                      },
                    ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 8, 14, 14),
              child: SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: _selected == null
                      ? null
                      : () => Navigator.of(context).pop(_selected),
                  style: FilledButton.styleFrom(
                    backgroundColor: JetLagColors.signalRed,
                    foregroundColor: JetLagColors.cardPureWhite,
                    padding: const EdgeInsets.symmetric(vertical: 13),
                  ),
                  icon: const Icon(Icons.lock_outline),
                  label: Text(
                    _selected == null
                        ? 'Select a transit stop'
                        : '${widget.confirmVerb}: ${_selected!.name}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}
