import 'dart:async';

import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';

import '../../../app/design_tokens.dart';
import '../../../core/models/transit_data.dart';
import 'eta_toggle_provider.dart';
import 'transit_live_models.dart';
import 'transit_live_service.dart';

/// Opens the Jet Lag stop details modal sheet for upcoming departures & toggleable ETA.
Future<void> showStopDetailsSheet(
  BuildContext context,
  TransitHub hub, {
  String? primaryActionLabel,
  IconData? primaryActionIcon,
  VoidCallback? onPrimaryAction,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) => SafeArea(
      top: false,
      left: false,
      right: false,
      bottom: true,
      child: DraggableScrollableSheet(
        initialChildSize: 0.62,
        minChildSize: 0.38,
        maxChildSize: 0.90,
        expand: false,
        builder: (_, scrollController) => StopDetailsSheet(
          hub: hub,
          scrollController: scrollController,
          primaryActionLabel: primaryActionLabel,
          primaryActionIcon: primaryActionIcon,
          onPrimaryAction: onPrimaryAction,
        ),
      ),
    ),
  );
}

/// Shows live upcoming departures (zero past departures) and toggleable Transit ETA.
class StopDetailsSheet extends ConsumerStatefulWidget {
  const StopDetailsSheet({
    super.key,
    required this.hub,
    this.scrollController,
    this.primaryActionLabel,
    this.primaryActionIcon,
    this.onPrimaryAction,
  });

  final TransitHub hub;
  final ScrollController? scrollController;
  final String? primaryActionLabel;
  final IconData? primaryActionIcon;
  final VoidCallback? onPrimaryAction;

  @override
  ConsumerState<StopDetailsSheet> createState() => _StopDetailsSheetState();
}

class _StopDetailsSheetState extends ConsumerState<StopDetailsSheet> {
  StopDeparturesResponse? _departuresResponse;
  bool _loadingDepartures = true;
  String? _departuresError;

  TransitEtaResult? _etaResult;
  bool _loadingEta = false;
  String? _etaError;

  static final DateFormat _timeFmt = DateFormat('h:mm a');

  @override
  void initState() {
    super.initState();
    _loadDepartures();
  }

  Future<void> _loadDepartures() async {
    setState(() {
      _loadingDepartures = true;
      _departuresError = null;
    });
    try {
      final service = ref.read(transitLiveServiceProvider);
      final resp = await service.getStopDepartures(hub: widget.hub);
      if (!mounted) return;
      setState(() {
        _departuresResponse = resp;
        _loadingDepartures = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _departuresError = _formatError(e);
        _loadingDepartures = false;
      });
    }
  }

  String _formatError(Object error) {
    if (error is FirebaseFunctionsException) {
      final msg = error.message?.trim();
      if (msg != null && msg.isNotEmpty) return msg;
      return 'Transit service unavailable (${error.code}).';
    }
    if (error is TimeoutException) {
      return 'Request timed out. Check your connection and try again.';
    }
    final raw = error.toString().replaceFirst('Exception: ', '').trim();
    final firstLine = raw.split('\n').first.trim();
    return firstLine.isEmpty ? 'Something went wrong.' : firstLine;
  }

  Future<void> _showAlertsDialog(
    BuildContext context,
    List<TransitServiceAlert> alerts,
  ) {
    return showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: JetLagColors.cardPureWhite,
        title: Row(
          children: [
            const Icon(
              Icons.warning_amber_rounded,
              color: JetLagColors.signalRed,
              size: 20,
            ),
            const SizedBox(width: 8),
            Text(
              alerts.length == 1
                  ? 'Active Service Alert'
                  : '${alerts.length} Active Service Alerts',
              style: GoogleFonts.montserrat(
                fontSize: 15,
                fontWeight: FontWeight.w800,
                color: JetLagColors.midnightNavy,
              ),
            ),
          ],
        ),
        content: SizedBox(
          width: double.maxFinite,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (var i = 0; i < alerts.length; i++) ...[
                  if (i > 0) const Divider(height: 18),
                  if (alerts[i].headerText.isNotEmpty)
                    Text(
                      alerts[i].headerText,
                      style: GoogleFonts.montserrat(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w800,
                        color: JetLagColors.midnightNavy,
                      ),
                    ),
                  if (alerts[i].descriptionText.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      alerts[i].descriptionText,
                      style: Theme.of(ctx).textTheme.bodySmall?.copyWith(
                        color: JetLagColors.midnightNavy,
                      ),
                    ),
                  ],
                ],
              ],
            ),
          ),
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  Future<void> _loadTransitEta() async {
    setState(() {
      _loadingEta = true;
      _etaError = null;
    });
    try {
      final service = ref.read(transitLiveServiceProvider);
      final origin = await service.getCurrentLocation();
      final result = await service.getTransitEta(
        origin: origin,
        destination: widget.hub,
      );
      if (!mounted) return;
      setState(() {
        _etaResult = result;
        _loadingEta = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _etaError = _formatError(e);
        _loadingEta = false;
      });
    }
  }

  String _formatCountdown(StopDeparture dep) {
    if (dep.minutesUntil <= 0) return 'Now';
    if (dep.minutesUntil == 1) return 'In 1 min';
    return 'In ${dep.minutesUntil} min';
  }

  @override
  Widget build(BuildContext context) {
    final hub = widget.hub;
    final etaEnabled = ref.watch(etaEnabledProvider);
    final resp = _departuresResponse;

    return Container(
      decoration: const BoxDecoration(
        color: JetLagColors.trayOffWhite,
        borderRadius: BorderRadius.vertical(top: Radius.circular(14)),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          Container(
            width: double.infinity,
            color: JetLagColors.midnightNavy,
            padding: const EdgeInsets.fromLTRB(16, 12, 12, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 36,
                    height: 4,
                    margin: const EdgeInsets.only(bottom: 10),
                    decoration: BoxDecoration(
                      color: JetLagColors.cardPureWhite.withValues(alpha: 0.35),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            hub.name,
                            style: GoogleFonts.montserrat(
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                              color: JetLagColors.cardPureWhite,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            '${hub.primaryTier.label.toUpperCase()} • ${hub.childStopIds.length} STOP(S)',
                            style: GoogleFonts.montserrat(
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.6,
                              color: JetLagColors.warmMarigold,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: 'Refresh Departures',
                      onPressed: _loadingDepartures ? null : _loadDepartures,
                      icon: const Icon(
                        Icons.refresh,
                        color: JetLagColors.cardPureWhite,
                      ),
                    ),
                    IconButton(
                      tooltip: 'Close',
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(
                        Icons.close,
                        color: JetLagColors.cardPureWhite,
                      ),
                    ),
                  ],
                ),
                if (hub.routeShortNames.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    children: hub.routeShortNames
                        .take(10)
                        .map(
                          (name) => Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: JetLagColors.cardPureWhite.withValues(
                                alpha: 0.14,
                              ),
                              borderRadius: BorderRadius.circular(
                                JetLagRadii.tileRadius,
                              ),
                            ),
                            child: Text(
                              name,
                              style: GoogleFonts.montserrat(
                                fontSize: 10,
                                fontWeight: FontWeight.w800,
                                color: JetLagColors.cardPureWhite,
                              ),
                            ),
                          ),
                        )
                        .toList(),
                  ),
                ],
              ],
            ),
          ),
          Expanded(
            child: ListView(
              controller: widget.scrollController,
              padding: const EdgeInsets.all(14),
              children: [
                if (widget.primaryActionLabel != null &&
                    widget.onPrimaryAction != null) ...[
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      key: const Key('stop_sheet_primary_action'),
                      onPressed: () {
                        Navigator.of(context).pop();
                        widget.onPrimaryAction!();
                      },
                      style: FilledButton.styleFrom(
                        backgroundColor: JetLagColors.signalRed,
                        foregroundColor: JetLagColors.cardPureWhite,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 12,
                        ),
                      ),
                      icon: Icon(
                        widget.primaryActionIcon ?? Icons.lock_outline,
                        size: 18,
                      ),
                      label: Text(
                        widget.primaryActionLabel!,
                        style: const TextStyle(fontWeight: FontWeight.w800),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
                _EtaControlCard(
                  etaEnabled: etaEnabled,
                  loadingEta: _loadingEta,
                  etaResult: _etaResult,
                  etaError: _etaError,
                  onToggle: (val) {
                    ref.read(etaEnabledProvider.notifier).state = val;
                    if (!val) {
                      setState(() {
                        _etaResult = null;
                        _etaError = null;
                      });
                    }
                  },
                  onCalculateEta: _loadTransitEta,
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Text(
                      'UPCOMING DEPARTURES',
                      style: GoogleFonts.montserrat(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.8,
                        color: JetLagColors.midnightNavy,
                      ),
                    ),
                    if (resp != null && resp.alerts.isNotEmpty) ...[
                      const SizedBox(width: 8),
                      Material(
                        color: JetLagColors.warmMarigold.withValues(alpha: 0.24),
                        borderRadius: BorderRadius.circular(12),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(12),
                          onTap: () => _showAlertsDialog(context, resp.alerts),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: JetLagColors.sunsetOrange,
                                width: 1,
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  Icons.warning_amber_rounded,
                                  size: 13,
                                  color: JetLagColors.signalRed,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  resp.alerts.length == 1
                                      ? '1 Alert'
                                      : '${resp.alerts.length} Alerts',
                                  style: GoogleFonts.montserrat(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w800,
                                    color: JetLagColors.midnightNavy,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                    const Spacer(),
                    if (resp != null)
                      Text(
                        resp.fromCache ? 'SHARED CACHE' : 'LIVE FEED',
                        style: GoogleFonts.montserrat(
                          fontSize: 9,
                          fontWeight: FontWeight.w700,
                          color: JetLagColors.measuringGreen,
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                if (_loadingDepartures)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 28),
                    child: Center(child: CircularProgressIndicator()),
                  )
                else if (_departuresError != null)
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: JetLagColors.signalRed.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(
                        JetLagRadii.hudCardRadius,
                      ),
                      border: Border.all(color: JetLagColors.signalRed),
                    ),
                    child: Text(
                      'Could not load live departures: $_departuresError',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: JetLagColors.signalRed,
                      ),
                    ),
                  )
                else if (resp == null || resp.departures.isEmpty)
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: JetLagColors.cardPureWhite,
                      borderRadius: BorderRadius.circular(
                        JetLagRadii.hudCardRadius,
                      ),
                    ),
                    child: Text(
                      'No upcoming departures found in the next 2 hours for this stop.',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  )
                else
                  for (final dep in resp.departures)
                    Container(
                      margin: const EdgeInsets.only(bottom: 7),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 11,
                        vertical: 9,
                      ),
                      decoration: BoxDecoration(
                        color: JetLagColors.cardPureWhite,
                        borderRadius: BorderRadius.circular(
                          JetLagRadii.hudCardRadius,
                        ),
                        border: Border.all(
                          color: JetLagColors.midnightNavy.withValues(
                            alpha: 0.10,
                          ),
                        ),
                      ),
                      child: Row(
                        children: [
                          Container(
                            constraints: const BoxConstraints(minWidth: 46),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              color: dep.routeColor,
                              borderRadius: BorderRadius.circular(
                                JetLagRadii.tileRadius,
                              ),
                            ),
                            alignment: Alignment.center,
                            child: Text(
                              dep.routeShortName,
                              style: GoogleFonts.montserrat(
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                                color: JetLagColors.cardPureWhite,
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  dep.headsign,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: GoogleFonts.montserrat(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: JetLagColors.midnightNavy,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  _timeFmt.format(dep.departureTimeLocal),
                                  style: Theme.of(context).textTheme.bodySmall,
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text(
                                _formatCountdown(dep),
                                style: GoogleFonts.montserrat(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w800,
                                  color: dep.isRealtime
                                      ? JetLagColors.measuringGreen
                                      : JetLagColors.midnightNavy,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 5,
                                  vertical: 1.5,
                                ),
                                decoration: BoxDecoration(
                                  color: dep.isRealtime
                                      ? JetLagColors.measuringGreen.withValues(
                                          alpha: 0.14,
                                        )
                                      : JetLagColors.midnightNavy.withValues(
                                          alpha: 0.08,
                                        ),
                                  borderRadius: BorderRadius.circular(3),
                                ),
                                child: Text(
                                  dep.isRealtime ? 'RT' : 'SCHED',
                                  style: GoogleFonts.montserrat(
                                    fontSize: 8.5,
                                    fontWeight: FontWeight.w800,
                                    color: dep.isRealtime
                                        ? JetLagColors.measuringGreen
                                        : JetLagColors.midnightNavy,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _EtaControlCard extends StatelessWidget {
  const _EtaControlCard({
    required this.etaEnabled,
    required this.loadingEta,
    required this.etaResult,
    required this.etaError,
    required this.onToggle,
    required this.onCalculateEta,
  });

  final bool etaEnabled;
  final bool loadingEta;
  final TransitEtaResult? etaResult;
  final String? etaError;
  final ValueChanged<bool> onToggle;
  final VoidCallback onCalculateEta;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(11),
      decoration: BoxDecoration(
        color: JetLagColors.cardPureWhite,
        borderRadius: BorderRadius.circular(JetLagRadii.hudCardRadius),
        border: Border.all(
          color: etaEnabled
              ? JetLagColors.measuringGreen
              : JetLagColors.midnightNavy.withValues(alpha: 0.14),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.directions_transit,
                size: 16,
                color: JetLagColors.midnightNavy,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  'POINT-TO-POINT TRANSIT ETA',
                  style: GoogleFonts.montserrat(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.5,
                    color: JetLagColors.midnightNavy,
                  ),
                ),
              ),
              Switch.adaptive(
                value: etaEnabled,
                onChanged: onToggle,
                activeTrackColor: JetLagColors.measuringGreen,
              ),
            ],
          ),
          if (!etaEnabled)
            Text(
              'ETA lookup is OFF. Toggle ON to compute live transit time from your current location.',
              style: Theme.of(context).textTheme.bodySmall,
            )
          else ...[
            const SizedBox(height: 6),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: loadingEta ? null : onCalculateEta,
                icon: loadingEta
                    ? const SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: JetLagColors.cardPureWhite,
                        ),
                      )
                    : const Icon(Icons.near_me, size: 16),
                label: Text(
                  loadingEta ? 'Calculating ETA...' : 'Transit ETA from Here',
                ),
              ),
            ),
            if (etaError != null) ...[
              const SizedBox(height: 8),
              Text(
                etaError!,
                style: Theme.of(
                  context,
                ).textTheme.bodySmall?.copyWith(color: JetLagColors.signalRed),
              ),
            ],
            if (etaResult != null) ...[
              const SizedBox(height: 10),
              Row(
                children: [
                  Text(
                    etaResult!.durationText,
                    style: GoogleFonts.montserrat(
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                      color: JetLagColors.measuringGreen,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    '• ${(etaResult!.distanceMeters / 1000.0).toStringAsFixed(1)} km',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  const Spacer(),
                  if (etaResult!.cached)
                    Text(
                      '2M CACHE',
                      style: GoogleFonts.montserrat(
                        fontSize: 9,
                        fontWeight: FontWeight.w700,
                        color: JetLagColors.midnightNavy,
                      ),
                    ),
                ],
              ),
              if (etaResult!.legs.isNotEmpty) ...[
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: etaResult!.legs.map((leg) {
                    final label = leg.isWalk
                        ? 'Walk ${leg.durationMin}m'
                        : '${leg.lineShortName ?? leg.lineName ?? 'Transit'} ${leg.durationMin}m';
                    return Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: leg.legColor.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(
                          JetLagRadii.tileRadius,
                        ),
                        border: Border.all(
                          color: leg.legColor.withValues(alpha: 0.55),
                        ),
                      ),
                      child: Text(
                        label,
                        style: GoogleFonts.montserrat(
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          color: JetLagColors.midnightNavy,
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ],
            ],
          ],
        ],
      ),
    );
  }
}
