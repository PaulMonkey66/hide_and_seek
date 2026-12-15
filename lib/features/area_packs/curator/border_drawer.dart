import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

import '../../../app/design_tokens.dart';
import '../../../core/models/area_pack.dart';

/// Active map-interaction mode inside the Area Pack Curator.
enum CuratorMapMode {
  inspect,
  drawCustomBorder,
  drawExclusionZone,
  placeCustomStation,
  placeCustomPoi,
}

/// Inspector tab 2: Custom Border Override & Safety Exclusion Zones.
class BorderDrawerPanel extends StatelessWidget {
  const BorderDrawerPanel({
    super.key,
    required this.pack,
    required this.mapMode,
    required this.draftVertices,
    required this.onStartCustomBorder,
    required this.onStartExclusionZone,
    required this.onUndoVertex,
    required this.onFinishPolygon,
    required this.onCancelDrawing,
    required this.onClearCustomBorder,
    required this.onDeleteExclusionZone,
  });

  final AreaPack pack;
  final CuratorMapMode mapMode;
  final List<LatLng> draftVertices;
  final VoidCallback onStartCustomBorder;
  final VoidCallback onStartExclusionZone;
  final VoidCallback onUndoVertex;
  final VoidCallback onFinishPolygon;
  final VoidCallback onCancelDrawing;
  final VoidCallback onClearCustomBorder;
  final ValueChanged<String> onDeleteExclusionZone;

  @override
  Widget build(BuildContext context) {
    final isDrawingPoly =
        mapMode == CuratorMapMode.drawCustomBorder ||
        mapMode == CuratorMapMode.drawExclusionZone;

    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        Text(
          'PLAYABLE BOUNDARY OVERRIDE',
          style: GoogleFonts.montserrat(
            fontSize: 11,
            fontWeight: FontWeight.w800,
            letterSpacing: 0.6,
            color: JetLagColors.midnightNavy,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          pack.customBoundaryRings.isEmpty
              ? 'Using selected municipality boundaries. Draw a custom polygon below to override.'
              : 'Custom border override active (${pack.customBoundaryRings.first.points.length} vertices).',
          style: Theme.of(context).textTheme.bodySmall,
        ),
        const SizedBox(height: 10),
        if (!isDrawingPoly) ...[
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              FilledButton.icon(
                onPressed: onStartCustomBorder,
                icon: const Icon(Icons.polyline, size: 17),
                label: const Text('Draw Custom Border'),
              ),
              OutlinedButton.icon(
                onPressed: onStartExclusionZone,
                icon: const Icon(Icons.block, size: 17),
                label: const Text('Draw Exclusion Zone'),
              ),
              if (pack.customBoundaryRings.isNotEmpty)
                TextButton.icon(
                  onPressed: onClearCustomBorder,
                  icon: const Icon(Icons.layers_clear, size: 17),
                  label: const Text('Revert to Municipalities'),
                ),
            ],
          ),
        ] else ...[
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: JetLagColors.warmMarigold.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(JetLagRadii.tileRadius),
              border: Border.all(color: JetLagColors.warmMarigold),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  mapMode == CuratorMapMode.drawCustomBorder
                      ? 'DRAWING CUSTOM BORDER (${draftVertices.length} pts)'
                      : 'DRAWING EXCLUSION ZONE (${draftVertices.length} pts)',
                  style: GoogleFonts.montserrat(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    color: JetLagColors.midnightNavy,
                  ),
                ),
                const SizedBox(height: 4),
                const Text(
                  'Tap points on the map to add vertices, then tap Finish Polygon.',
                  style: TextStyle(fontSize: 12),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    FilledButton(
                      onPressed: draftVertices.length >= 3
                          ? onFinishPolygon
                          : null,
                      child: const Text('Finish Polygon'),
                    ),
                    OutlinedButton(
                      onPressed: draftVertices.isNotEmpty ? onUndoVertex : null,
                      child: const Text('Undo Point'),
                    ),
                    TextButton(
                      onPressed: onCancelDrawing,
                      child: const Text('Cancel'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 18),
        Text(
          'EXCLUSION ZONES (${pack.excludedZones.length})',
          style: GoogleFonts.montserrat(
            fontSize: 11,
            fontWeight: FontWeight.w800,
            letterSpacing: 0.6,
            color: JetLagColors.midnightNavy,
          ),
        ),
        const SizedBox(height: 6),
        if (pack.excludedZones.isEmpty)
          Text(
            'No industrial/safety cutouts defined yet.',
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: JetLagColors.midnightNavy.withValues(alpha: 0.6),
            ),
          )
        else
          for (final zone in pack.excludedZones)
            Card(
              margin: const EdgeInsets.only(bottom: 8),
              child: ListTile(
                dense: true,
                leading: const Icon(
                  Icons.dangerous_outlined,
                  color: JetLagColors.signalRed,
                ),
                title: Text(zone.name),
                subtitle: Text('${zone.ring.points.length} vertices'),
                trailing: IconButton(
                  tooltip: 'Delete exclusion zone',
                  icon: const Icon(Icons.delete_outline),
                  onPressed: () => onDeleteExclusionZone(zone.id),
                ),
              ),
            ),
      ],
    );
  }
}
