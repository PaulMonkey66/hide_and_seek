import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../app/design_tokens.dart';
import '../../../core/models/area_pack.dart';
import '../../../core/models/poi_item.dart';
import '../../../core/models/region_data.dart';
import 'border_drawer.dart';

/// Inspector tab 4: Curated POIs across all 15 categories + Landmass toggles.
class PoiEditorPanel extends StatefulWidget {
  const PoiEditorPanel({
    super.key,
    required this.pack,
    required this.region,
    required this.selectedCategory,
    required this.mapMode,
    required this.onSelectCategory,
    required this.onTogglePoiActive,
    required this.onEditPoi,
    required this.onDeletePoi,
    required this.onAddPoiManually,
    required this.onStartPlacePoiOnMap,
    required this.onToggleLandmass,
  });

  final AreaPack pack;
  final RegionData region;
  final PoiCategory? selectedCategory;
  final CuratorMapMode mapMode;
  final ValueChanged<PoiCategory?> onSelectCategory;
  final ValueChanged<String> onTogglePoiActive;
  final ValueChanged<PoiItem> onEditPoi;
  final ValueChanged<String> onDeletePoi;
  final Future<void> Function() onAddPoiManually;
  final VoidCallback onStartPlacePoiOnMap;
  final ValueChanged<String> onToggleLandmass;

  @override
  State<PoiEditorPanel> createState() => _PoiEditorPanelState();
}

class _PoiEditorPanelState extends State<PoiEditorPanel> {
  String _search = '';

  @override
  Widget build(BuildContext context) {
    final enabledLandmasses = widget.pack.enabledLandmassIds.toSet();
    final query = _search.trim().toLowerCase();
    final filtered = widget.pack.pois.where((poi) {
      if (widget.selectedCategory != null &&
          poi.category != widget.selectedCategory) {
        return false;
      }
      if (query.isEmpty) return true;
      return poi.name.toLowerCase().contains(query);
    }).toList();

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 14, 14, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'POIS (${widget.pack.activePois.length}/${widget.pack.pois.length} ACTIVE)',
                      style: GoogleFonts.montserrat(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.6,
                        color: JetLagColors.midnightNavy,
                      ),
                    ),
                  ),
                  FilledButton.tonalIcon(
                    onPressed: widget.onAddPoiManually,
                    icon: const Icon(Icons.add, size: 16),
                    label: const Text('Add Custom POI'),
                  ),
                  const SizedBox(width: 4),
                  TextButton(
                    onPressed: widget.onStartPlacePoiOnMap,
                    child: Text(
                      widget.mapMode == CuratorMapMode.placeCustomPoi
                          ? 'Tap Map...'
                          : 'Tap Map',
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              SizedBox(
                height: 36,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: ChoiceChip(
                        label: const Text('All'),
                        selected: widget.selectedCategory == null,
                        onSelected: (_) => widget.onSelectCategory(null),
                      ),
                    ),
                    for (final cat in PoiCategory.values)
                      Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: ChoiceChip(
                          label: Text(cat.label),
                          selected: widget.selectedCategory == cat,
                          onSelected: (_) => widget.onSelectCategory(cat),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                decoration: const InputDecoration(
                  hintText: 'Filter POIs by name...',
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
          child: filtered.isEmpty
              ? const Center(child: Text('No POIs match current filter.'))
              : ListView.builder(
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  itemCount: filtered.length,
                  itemBuilder: (context, index) {
                    final poi = filtered[index];
                    return ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      leading: Checkbox(
                        value: poi.active,
                        onChanged: (_) => widget.onTogglePoiActive(poi.id),
                      ),
                      title: Text(
                        poi.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      subtitle: Text(
                        '${poi.category.label} • ${poi.lat.toStringAsFixed(4)}, ${poi.lng.toStringAsFixed(4)}',
                        style: const TextStyle(fontSize: 11),
                      ),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            tooltip: 'Edit POI',
                            icon: const Icon(Icons.edit_outlined, size: 18),
                            onPressed: () => widget.onEditPoi(poi),
                          ),
                          IconButton(
                            tooltip: 'Delete POI',
                            icon: const Icon(Icons.delete_outline, size: 18),
                            onPressed: () => widget.onDeletePoi(poi.id),
                          ),
                        ],
                      ),
                    );
                  },
                ),
        ),
        ExpansionTile(
          dense: true,
          title: Text(
            'LANDMASSES (${enabledLandmasses.length}/${widget.region.landmasses.length})',
            style: GoogleFonts.montserrat(
              fontSize: 11,
              fontWeight: FontWeight.w800,
              color: JetLagColors.midnightNavy,
            ),
          ),
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
              child: Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final land in widget.region.landmasses)
                    FilterChip(
                      selected: enabledLandmasses.contains(land.id),
                      label: Text(land.name),
                      onSelected: (_) => widget.onToggleLandmass(land.id),
                    ),
                ],
              ),
            ),
          ],
        ),
      ],
    );
  }
}
