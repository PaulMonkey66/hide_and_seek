import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../app/design_tokens.dart';
import '../../../core/models/area_pack.dart';
import '../../../core/models/region_data.dart';

/// Inspector tab 1: Pack identity, starter presets, unit system & municipalities.
class MunicipalitySelectorPanel extends StatefulWidget {
  const MunicipalitySelectorPanel({
    super.key,
    required this.pack,
    required this.region,
    required this.onNameChanged,
    required this.onUnitSystemChanged,
    required this.onToggleMunicipality,
    required this.onSelectMunicipalities,
    required this.onApplyPreset,
  });

  final AreaPack pack;
  final RegionData region;
  final ValueChanged<String> onNameChanged;
  final ValueChanged<String> onUnitSystemChanged;
  final ValueChanged<String> onToggleMunicipality;
  final ValueChanged<List<String>> onSelectMunicipalities;
  final ValueChanged<String> onApplyPreset;

  @override
  State<MunicipalitySelectorPanel> createState() =>
      _MunicipalitySelectorPanelState();
}

class _MunicipalitySelectorPanelState extends State<MunicipalitySelectorPanel> {
  late final TextEditingController _nameController;
  String _search = '';

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.pack.name);
  }

  @override
  void didUpdateWidget(covariant MunicipalitySelectorPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.pack.name != _nameController.text &&
        widget.pack.id != oldWidget.pack.id) {
      _nameController.text = widget.pack.name;
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final selectedSet = widget.pack.selectedMunicipalityIds.toSet();
    final filteredMunis = widget.region.municipalities.where((m) {
      if (_search.trim().isEmpty) return true;
      return m.name.toLowerCase().contains(_search.trim().toLowerCase());
    }).toList();

    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        TextField(
          controller: _nameController,
          decoration: const InputDecoration(
            labelText: 'Area Pack Name',
            border: OutlineInputBorder(),
            isDense: true,
          ),
          onChanged: widget.onNameChanged,
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Text(
              'UNITS',
              style: GoogleFonts.montserrat(
                fontSize: 11,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.6,
                color: JetLagColors.midnightNavy,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: SegmentedButton<String>(
                segments: const [
                  ButtonSegment(value: 'metric', label: Text('Metric (km/m)')),
                  ButtonSegment(
                    value: 'imperial',
                    label: Text('Imperial (mi/ft)'),
                  ),
                ],
                selected: {widget.pack.unitSystem},
                onSelectionChanged: (sel) {
                  if (sel.isNotEmpty) {
                    widget.onUnitSystemChanged(sel.first);
                  }
                },
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        Text(
          'QUICK PRESETS',
          style: GoogleFonts.montserrat(
            fontSize: 11,
            fontWeight: FontWeight.w800,
            letterSpacing: 0.6,
            color: JetLagColors.midnightNavy,
          ),
        ),
        const SizedBox(height: 6),
        Wrap(
          spacing: 8,
          runSpacing: 6,
          children: [
            ActionChip(
              avatar: const Icon(Icons.landscape_outlined, size: 16),
              label: const Text('North Shore Only'),
              onPressed: () {
                _nameController.text = 'North Shore Only';
                widget.onApplyPreset('north_shore');
              },
            ),
            ActionChip(
              avatar: const Icon(Icons.location_city, size: 16),
              label: const Text('Vancouver Only'),
              onPressed: () {
                _nameController.text = 'Vancouver Only';
                widget.onApplyPreset('vancouver_only');
              },
            ),
            ActionChip(
              avatar: const Icon(Icons.public, size: 16),
              label: const Text('Metro Vancouver'),
              onPressed: () {
                _nameController.text = 'Metro Vancouver';
                widget.onApplyPreset('metro_vancouver');
              },
            ),
          ],
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(
              child: Text(
                'MUNICIPALITIES (${selectedSet.length}/${widget.region.municipalities.length})',
                style: GoogleFonts.montserrat(
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.6,
                  color: JetLagColors.midnightNavy,
                ),
              ),
            ),
            TextButton(
              onPressed: () => widget.onSelectMunicipalities(
                widget.region.municipalities.map((m) => m.id).toList(),
              ),
              child: const Text('All'),
            ),
            TextButton(
              onPressed: () => widget.onSelectMunicipalities(const <String>[]),
              child: const Text('None'),
            ),
          ],
        ),
        TextField(
          decoration: const InputDecoration(
            hintText: 'Filter municipalities...',
            prefixIcon: Icon(Icons.search, size: 18),
            isDense: true,
            border: OutlineInputBorder(),
          ),
          onChanged: (v) => setState(() => _search = v),
        ),
        const SizedBox(height: 8),
        for (final muni in filteredMunis)
          CheckboxListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            value: selectedSet.contains(muni.id),
            onChanged: (_) => widget.onToggleMunicipality(muni.id),
            title: Text(
              muni.name,
              style: GoogleFonts.plusJakartaSans(
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
            subtitle: muni.isElectoralArea
                ? const Text('Electoral Area', style: TextStyle(fontSize: 11))
                : null,
          ),
      ],
    );
  }
}
