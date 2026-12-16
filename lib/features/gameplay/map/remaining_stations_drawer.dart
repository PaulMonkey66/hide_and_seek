import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../app/design_tokens.dart';
import '../../../core/models/round_state.dart';
import '../../../core/models/transit_data.dart';

/// Filter tabs for Step 16 Remaining Possible Stations drawer.
enum StationDrawerFilter { remaining, eliminated, struck }

/// Opens the searchable Step 16 Remaining Stations drawer with reversible
/// manual strikethrough toggles for Photo clue deductions.
Future<void> showRemainingStationsDrawer(
  BuildContext context, {
  required List<TransitHub> allStations,
  required RoundCutdownState? cutdown,
  required Set<String> manualStruckIds,
  required void Function(String hubId) onToggleManualStrike,
  required void Function(TransitHub hub) onZoomToStation,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: JetLagColors.trayOffWhite,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
    ),
    builder: (ctx) => SafeArea(
      top: false,
      left: false,
      right: false,
      bottom: true,
      child: SizedBox(
        height: MediaQuery.of(ctx).size.height * 0.78,
        child: RemainingStationsDrawerBody(
          allStations: allStations,
          cutdown: cutdown,
          manualStruckIds: manualStruckIds,
          onToggleManualStrike: onToggleManualStrike,
          onZoomToStation: (hub) {
            Navigator.of(ctx).pop();
            onZoomToStation(hub);
          },
        ),
      ),
    ),
  );
}

class RemainingStationsDrawerBody extends StatefulWidget {
  const RemainingStationsDrawerBody({
    super.key,
    required this.allStations,
    required this.cutdown,
    required this.manualStruckIds,
    required this.onToggleManualStrike,
    required this.onZoomToStation,
  });

  final List<TransitHub> allStations;
  final RoundCutdownState? cutdown;
  final Set<String> manualStruckIds;
  final void Function(String hubId) onToggleManualStrike;
  final void Function(TransitHub hub) onZoomToStation;

  @override
  State<RemainingStationsDrawerBody> createState() =>
      _RemainingStationsDrawerBodyState();
}

class _RemainingStationsDrawerBodyState
    extends State<RemainingStationsDrawerBody> {
  final TextEditingController _searchCtrl = TextEditingController();
  StationDrawerFilter _filter = StationDrawerFilter.remaining;
  String _query = '';
  late Set<String> _localStruckIds;

  @override
  void initState() {
    super.initState();
    _localStruckIds = Set<String>.from(widget.manualStruckIds);
  }

  @override
  void didUpdateWidget(covariant RemainingStationsDrawerBody oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.manualStruckIds != oldWidget.manualStruckIds) {
      _localStruckIds = Set<String>.from(widget.manualStruckIds);
    }
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cutdown = widget.cutdown;
    final hasCut = cutdown != null && cutdown.appliedQuestionCount > 0;
    final mathRemainingSet = hasCut
        ? cutdown.remainingStationIdSet
        : widget.allStations.map((s) => s.hubId).toSet();

    final remainingCount = widget.allStations
        .where((s) => mathRemainingSet.contains(s.hubId))
        .length;
    final struckInRemainingCount = widget.allStations
        .where(
          (s) =>
              mathRemainingSet.contains(s.hubId) &&
              _localStruckIds.contains(s.hubId),
        )
        .length;
    final totalCount = (cutdown != null && cutdown.totalStationCount > 0)
        ? cutdown.totalStationCount
        : widget.allStations.length;
    final eliminatedCount =
        (totalCount - remainingCount).clamp(0, totalCount);

    final queryLower = _query.trim().toLowerCase();
    final filtered = widget.allStations.where((hub) {
      final isMathRemaining = mathRemainingSet.contains(hub.hubId);
      final isStruck = _localStruckIds.contains(hub.hubId);
      final matchesTab = switch (_filter) {
        StationDrawerFilter.remaining => isMathRemaining && !isStruck,
        StationDrawerFilter.eliminated => !isMathRemaining,
        StationDrawerFilter.struck => isStruck,
      };
      if (!matchesTab) return false;
      if (queryLower.isEmpty) return true;
      return hub.name.toLowerCase().contains(queryLower) ||
          hub.routeShortNames.any((r) => r.toLowerCase().contains(queryLower));
    }).toList()..sort((a, b) => a.name.compareTo(b.name));

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '$remainingCount of $totalCount Stations Remaining',
                      style: GoogleFonts.montserrat(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: JetLagColors.midnightNavy,
                      ),
                    ),
                    if (cutdown != null && cutdown.totalAreaSqKm > 0)
                      Text(
                        '${cutdown.remainingAreaSqKm.toStringAsFixed(1)} / ${cutdown.totalAreaSqKm.toStringAsFixed(1)} km²'
                        '${struckInRemainingCount > 0 ? " • $struckInRemainingCount struck manually" : ""}',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                  ],
                ),
              ),
              IconButton(
                onPressed: () => Navigator.of(context).pop(),
                icon: const Icon(Icons.close),
              ),
            ],
          ),
          if (cutdown?.lastCutSummary != null &&
              cutdown!.lastCutSummary!.isNotEmpty) ...[
            const SizedBox(height: 6),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: JetLagColors.fogOfWarSlate.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(JetLagRadii.tileRadius),
              ),
              child: Text(
                'Latest Cut: ${cutdown.lastCutSummary!}',
                style: const TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color: JetLagColors.midnightNavy,
                ),
              ),
            ),
          ],
          const SizedBox(height: 10),
          TextField(
            controller: _searchCtrl,
            onChanged: (v) => setState(() => _query = v),
            decoration: InputDecoration(
              isDense: true,
              prefixIcon: const Icon(Icons.search, size: 18),
              hintText: 'Search station or route...',
              filled: true,
              fillColor: JetLagColors.cardPureWhite,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(JetLagRadii.tileRadius),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              ChoiceChip(
                label: Text(
                  'Possible (${remainingCount - struckInRemainingCount})',
                ),
                selected: _filter == StationDrawerFilter.remaining,
                onSelected: (_) =>
                    setState(() => _filter = StationDrawerFilter.remaining),
              ),
              ChoiceChip(
                label: Text('Eliminated ($eliminatedCount)'),
                selected: _filter == StationDrawerFilter.eliminated,
                onSelected: (_) =>
                    setState(() => _filter = StationDrawerFilter.eliminated),
              ),
              ChoiceChip(
                label: Text('Manual Strikethrough (${_localStruckIds.length})'),
                selected: _filter == StationDrawerFilter.struck,
                onSelected: (_) =>
                    setState(() => _filter = StationDrawerFilter.struck),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Expanded(
            child: filtered.isEmpty
                ? Center(
                    child: Text(
                      'No stations match this filter.',
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                  )
                : ListView.separated(
                    itemCount: filtered.length,
                    separatorBuilder: (_, _) => const Divider(height: 1),
                    itemBuilder: (context, index) {
                      final hub = filtered[index];
                      final isEliminated = !mathRemainingSet.contains(hub.hubId);
                      final isStruck = _localStruckIds.contains(hub.hubId);
                      final isCrossedOut = isEliminated || isStruck;
                      return ListTile(
                        dense: true,
                        onTap: () => widget.onZoomToStation(hub),
                        leading: CircleAvatar(
                          radius: 13,
                          backgroundColor: isCrossedOut
                              ? JetLagColors.midnightNavy.withValues(alpha: 0.16)
                              : JetLagColors.measuringGreen.withValues(
                                  alpha: 0.18,
                                ),
                          child: Icon(
                            hub.primaryTier == TransitTier.railFerry
                                ? Icons.directions_transit
                                : Icons.directions_bus,
                            size: 14,
                            color: JetLagColors.midnightNavy,
                          ),
                        ),
                        title: Text(
                          hub.name,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            decoration: isCrossedOut
                                ? TextDecoration.lineThrough
                                : null,
                            color: isCrossedOut
                                ? JetLagColors.midnightNavy.withValues(alpha: 0.5)
                                : JetLagColors.midnightNavy,
                          ),
                        ),
                        subtitle: Text(
                          '${hub.primaryTier.label}'
                          '${hub.routeShortNames.isEmpty ? "" : " • ${hub.routeShortNames.take(4).join(", ")}"}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 11),
                        ),
                        trailing: IconButton(
                          tooltip: isStruck
                              ? 'Restore station'
                              : 'Cross out manually (Photo deduction)',
                          icon: Icon(
                            isStruck
                                ? Icons.undo
                                : Icons.strikethrough_s_outlined,
                            size: 18,
                            color: isStruck
                                ? JetLagColors.measuringGreen
                                : JetLagColors.signalRed,
                          ),
                          onPressed: () {
                            setState(() {
                              if (isStruck) {
                                _localStruckIds.remove(hub.hubId);
                              } else {
                                _localStruckIds.add(hub.hubId);
                              }
                            });
                            widget.onToggleManualStrike(hub.hubId);
                          },
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
