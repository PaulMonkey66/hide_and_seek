import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../app/design_tokens.dart';
import '../../../core/models/area_pack.dart';
import '../../../core/models/transit_data.dart';
import 'border_drawer.dart';

/// Inspector tab 3: Transit tiers & individual station inclusion/overrides.
class StationFilterPanel extends StatefulWidget {
  const StationFilterPanel({
    super.key,
    required this.pack,
    required this.activeStations,
    required this.mapMode,
    required this.onToggleTier,
    required this.onToggleHubExcluded,
    required this.onRemoveCustomStation,
    required this.onStartPlaceCustomStation,
    required this.onAddCustomStationManually,
  });

  final AreaPack pack;
  final List<TransitHub> activeStations;
  final CuratorMapMode mapMode;
  final ValueChanged<TransitTier> onToggleTier;
  final ValueChanged<String> onToggleHubExcluded;
  final ValueChanged<String> onRemoveCustomStation;
  final VoidCallback onStartPlaceCustomStation;
  final Future<void> Function() onAddCustomStationManually;

  @override
  State<StationFilterPanel> createState() => _StationFilterPanelState();
}

class _StationFilterPanelState extends State<StationFilterPanel> {
  String _search = '';

  @override
  Widget build(BuildContext context) {
    final enabledTiers = widget.pack.enabledTransitTiers.toSet();
    final customIds = widget.pack.customStations.map((c) => c.hubId).toSet();
    final query = _search.trim().toLowerCase();
    final visible = widget.activeStations.where((hub) {
      if (query.isEmpty) return true;
      return hub.name.toLowerCase().contains(query) ||
          hub.routeShortNames.any((r) => r.toLowerCase().contains(query));
    }).toList();

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 14, 14, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'TRANSIT TIERS',
                style: GoogleFonts.montserrat(
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.6,
                  color: JetLagColors.midnightNavy,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final tier in TransitTier.values)
                    FilterChip(
                      selected: enabledTiers.contains(tier),
                      label: Text(tier.label),
                      onSelected: (_) => widget.onToggleTier(tier),
                    ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'ACTIVE STATIONS (${widget.activeStations.length})',
                      style: GoogleFonts.montserrat(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.6,
                        color: JetLagColors.midnightNavy,
                      ),
                    ),
                  ),
                  TextButton.icon(
                    onPressed: widget.onAddCustomStationManually,
                    icon: const Icon(Icons.add_location_alt_outlined, size: 16),
                    label: const Text('Add Stop'),
                  ),
                  TextButton(
                    onPressed: widget.onStartPlaceCustomStation,
                    child: Text(
                      widget.mapMode == CuratorMapMode.placeCustomStation
                          ? 'Tap Map...'
                          : 'Tap Map',
                    ),
                  ),
                ],
              ),
              TextField(
                decoration: const InputDecoration(
                  hintText: 'Search active stops or routes...',
                  prefixIcon: Icon(Icons.search, size: 18),
                  isDense: true,
                  border: OutlineInputBorder(),
                ),
                onChanged: (v) => setState(() => _search = v),
              ),
            ],
          ),
        ),
        Expanded(
          child: visible.isEmpty
              ? const Center(
                  child: Padding(
                    padding: EdgeInsets.all(16),
                    child: Text(
                      'No stations match current boundary and transit tiers.',
                      textAlign: TextAlign.center,
                    ),
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  itemCount: visible.length,
                  itemBuilder: (context, index) {
                    final hub = visible[index];
                    final isCustom = customIds.contains(hub.hubId);
                    return ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(
                        hub.primaryTier == TransitTier.railFerry
                            ? Icons.subway_outlined
                            : Icons.directions_bus_outlined,
                        size: 18,
                        color: JetLagColors.midnightNavy,
                      ),
                      title: Text(
                        hub.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      subtitle: Text(
                        '${hub.primaryTier.label} • ${hub.routeShortNames.take(4).join(", ")}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 11),
                      ),
                      trailing: IconButton(
                        tooltip: isCustom
                            ? 'Delete custom station'
                            : 'Exclude station from pack',
                        icon: Icon(
                          isCustom
                              ? Icons.delete_outline
                              : Icons.remove_circle_outline,
                          size: 18,
                        ),
                        onPressed: () {
                          if (isCustom) {
                            widget.onRemoveCustomStation(hub.hubId);
                          } else {
                            widget.onToggleHubExcluded(hub.hubId);
                          }
                        },
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }
}
