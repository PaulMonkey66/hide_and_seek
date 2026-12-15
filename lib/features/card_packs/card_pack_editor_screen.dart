import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../app/design_tokens.dart';
import '../../core/models/card_def.dart';
import '../../core/models/card_pack.dart';
import '../../core/models/question_def.dart';
import 'card_pack_list_screen.dart';
import 'card_pack_repository.dart';

/// Filter categories for the Card Pack Editor list.
enum _EditorCardFilter {
  all('ALL'),
  timeBonus('TIME BONUS'),
  powerUp('POWER-UP'),
  curse('CURSE'),
  custom('CUSTOM');

  const _EditorCardFilter(this.label);

  final String label;
}

/// Interactive Card Pack Editor supporting set toggles, quick curse filters,
/// quantity steppers, inline edits, rule defaults, and custom card creation.
class CardPackEditorScreen extends ConsumerStatefulWidget {
  const CardPackEditorScreen({super.key, required this.initialPack});

  final CardPack initialPack;

  @override
  ConsumerState<CardPackEditorScreen> createState() =>
      _CardPackEditorScreenState();
}

class _CardPackEditorScreenState extends ConsumerState<CardPackEditorScreen> {
  late CardPack _pack;
  late final TextEditingController _nameController;
  late final TextEditingController _searchController;
  late final TextEditingController _moveSmallController;
  late final TextEditingController _moveMediumController;
  late final TextEditingController _moveLargeController;
  late final TextEditingController _timeTrapController;

  _EditorCardFilter _filter = _EditorCardFilter.all;
  String _query = '';
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _pack = widget.initialPack;
    _nameController = TextEditingController(text: _pack.name);
    _searchController = TextEditingController();
    final cfg = _pack.cardRulesConfig;
    _moveSmallController = TextEditingController(
      text: '${cfg.moveMinutesForScale(GameScale.small)}',
    );
    _moveMediumController = TextEditingController(
      text: '${cfg.moveMinutesForScale(GameScale.medium)}',
    );
    _moveLargeController = TextEditingController(
      text: '${cfg.moveMinutesForScale(GameScale.large)}',
    );
    _timeTrapController = TextEditingController(
      text: '${cfg.timeTrapPerHourMin}',
    );
  }

  @override
  void dispose() {
    _nameController.dispose();
    _searchController.dispose();
    _moveSmallController.dispose();
    _moveMediumController.dispose();
    _moveLargeController.dispose();
    _timeTrapController.dispose();
    super.dispose();
  }

  void _syncRuleNumbersFromControllers() {
    final s = int.tryParse(_moveSmallController.text.trim()) ?? 10;
    final m = int.tryParse(_moveMediumController.text.trim()) ?? 20;
    final l = int.tryParse(_moveLargeController.text.trim()) ?? 60;
    final trap = int.tryParse(_timeTrapController.text.trim()) ?? 10;

    setState(() {
      _pack = _pack.copyWith(
        cardRulesConfig: _pack.cardRulesConfig.copyWith(
          moveMinutes: <int>[s.clamp(1, 300), m.clamp(1, 300), l.clamp(1, 300)],
          timeTrapPerHourMin: trap.clamp(0, 120),
        ),
      );
    });
  }

  Future<void> _savePack() async {
    _syncRuleNumbersFromControllers();
    final trimmedName = _nameController.text.trim();
    final packToSave = _pack.copyWith(
      name: trimmedName.isEmpty ? 'Custom Card Pack' : trimmedName,
    );

    setState(() => _saving = true);
    try {
      await ref.read(cardPackRepositoryProvider).savePack(packToSave);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Saved "${packToSave.name}" to Firestore.')),
      );
      Navigator.of(context).pop();
    } catch (error) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Save failed: $error')));
    }
  }

  Future<void> _openCardModal({CardPackEntry? existing}) async {
    final isNewCustom = existing == null;
    final baseEntry =
        existing ??
        CardPackEntry(
          id: 'custom_${DateTime.now().microsecondsSinceEpoch}',
          type: CardType.curse,
          title: '',
          set: CardSet.expansion1,
          qty: 1,
          enabled: true,
          isCustom: true,
          effect: '',
          castingCost: 'Discard 1 card.',
          iconAsset: CardPackEntry.defaultIconForType(CardType.curse),
        );

    final result = await showDialog<CardPackEntry>(
      context: context,
      builder: (context) => _CardEntryEditorDialog(
        entry: baseEntry,
        isNewCustom: isNewCustom,
      ),
    );

    if (result == null || !mounted) return;
    setState(() {
      _pack = isNewCustom
          ? _pack.withCustomCard(result)
          : _pack.withUpdatedCard(result);
    });
  }

  @override
  Widget build(BuildContext context) {
    final qLower = _query.trim().toLowerCase();
    final visibleCards = _pack.setScopedCards.where((c) {
      final matchesFilter = switch (_filter) {
        _EditorCardFilter.all => true,
        _EditorCardFilter.timeBonus => c.type == CardType.timeBonus,
        _EditorCardFilter.powerUp => c.type == CardType.powerUp,
        _EditorCardFilter.curse => c.type == CardType.curse,
        _EditorCardFilter.custom => c.isCustom,
      };
      if (!matchesFilter) return false;
      if (qLower.isEmpty) return true;
      return c.title.toLowerCase().contains(qLower) ||
          c.effect.toLowerCase().contains(qLower) ||
          (c.castingCost?.toLowerCase().contains(qLower) ?? false);
    }).toList();

    return Scaffold(
      appBar: AppBar(
        title: Text('EDIT PACK (${_pack.totalCardCount})'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: FilledButton.icon(
              onPressed: _saving ? null : _savePack,
              style: FilledButton.styleFrom(
                backgroundColor: JetLagColors.signalRed,
                foregroundColor: JetLagColors.cardPureWhite,
              ),
              icon: _saving
                  ? const SizedBox(
                      width: 14,
                      height: 14,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: JetLagColors.cardPureWhite,
                      ),
                    )
                  : const Icon(Icons.save_outlined, size: 18),
              label: Text(
                'SAVE PACK',
                style: GoogleFonts.montserrat(
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ),
        ],
      ),
      body: CustomScrollView(
        slivers: [
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextField(
                    controller: _nameController,
                    onChanged: (v) => _pack = _pack.copyWith(name: v),
                    decoration: const InputDecoration(
                      labelText: 'Pack Name',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'DECK BALANCE VS. 50 / 25 / 25 GUIDELINE (${_pack.totalCardCount} ACTIVE CARDS)',
                            style: GoogleFonts.montserrat(
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                              color: JetLagColors.midnightNavy,
                            ),
                          ),
                          const SizedBox(height: 8),
                          DeckBalanceBar(balance: _pack.balance),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Card(
                    child: Column(
                      children: [
                        SwitchListTile(
                          title: const Text('Include Base Game (100)'),
                          value: _pack.includeBase,
                          onChanged: (on) {
                            setState(() {
                              _pack = _pack.copyWith(includeBase: on);
                            });
                          },
                        ),
                        const Divider(height: 1),
                        SwitchListTile(
                          title: const Text('Include Expansion Pack Vol. 1 (80)'),
                          value: _pack.includeExpansion1,
                          onChanged: (on) {
                            setState(() {
                              _pack = _pack.copyWith(includeExpansion1: on);
                            });
                          },
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      ActionChip(
                        avatar: const Icon(Icons.money_off, size: 16),
                        label: const Text('Hide Money Curses'),
                        onPressed: () {
                          setState(() {
                            _pack = _pack.withMoneyCursesHidden();
                          });
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('Disabled money-spending curses.'),
                            ),
                          );
                        },
                      ),
                      ActionChip(
                        avatar: const Icon(Icons.visibility, size: 16),
                        label: const Text('Enable All Curses'),
                        onPressed: () {
                          setState(() {
                            _pack = _pack.withAllCursesEnabled();
                          });
                        },
                      ),
                      FilledButton.icon(
                        onPressed: () => _openCardModal(),
                        style: FilledButton.styleFrom(
                          backgroundColor: JetLagColors.expansionPurple,
                          foregroundColor: JetLagColors.cardPureWhite,
                        ),
                        icon: const Icon(Icons.add_card, size: 16),
                        label: const Text('ADD CUSTOM CARD'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Card(
                    child: ExpansionTile(
                      title: Text(
                        'CARD RULES CONFIG (MOVE, TIME TRAP, NOTHING)',
                        style: GoogleFonts.montserrat(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          color: JetLagColors.midnightNavy,
                        ),
                      ),
                      childrenPadding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: TextField(
                                controller: _moveSmallController,
                                keyboardType: TextInputType.number,
                                onChanged: (_) =>
                                    _syncRuleNumbersFromControllers(),
                                decoration: const InputDecoration(
                                  labelText: 'Move S (min)',
                                  isDense: true,
                                  border: OutlineInputBorder(),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: TextField(
                                controller: _moveMediumController,
                                keyboardType: TextInputType.number,
                                onChanged: (_) =>
                                    _syncRuleNumbersFromControllers(),
                                decoration: const InputDecoration(
                                  labelText: 'Move M (min)',
                                  isDense: true,
                                  border: OutlineInputBorder(),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: TextField(
                                controller: _moveLargeController,
                                keyboardType: TextInputType.number,
                                onChanged: (_) =>
                                    _syncRuleNumbersFromControllers(),
                                decoration: const InputDecoration(
                                  labelText: 'Move L (min)',
                                  isDense: true,
                                  border: OutlineInputBorder(),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        TextField(
                          controller: _timeTrapController,
                          keyboardType: TextInputType.number,
                          onChanged: (_) => _syncRuleNumbersFromControllers(),
                          decoration: const InputDecoration(
                            labelText: 'Time Trap Bonus (min / hr untriggered)',
                            isDense: true,
                            border: OutlineInputBorder(),
                          ),
                        ),
                        const SizedBox(height: 10),
                        DropdownButtonFormField<NothingCardBehavior>(
                          initialValue: _pack.cardRulesConfig.nothingBehavior,
                          isExpanded: true,
                          decoration: const InputDecoration(
                            labelText: '"Nothing" Card Behavior',
                            isDense: true,
                            border: OutlineInputBorder(),
                          ),
                          items: [
                            for (final b in NothingCardBehavior.values)
                              DropdownMenuItem(
                                value: b,
                                child: Text(
                                  b.label,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                          ],
                          onChanged: (selected) {
                            if (selected == null) return;
                            setState(() {
                              _pack = _pack.copyWith(
                                cardRulesConfig: _pack.cardRulesConfig.copyWith(
                                  nothingBehavior: selected,
                                ),
                              );
                            });
                          },
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _searchController,
                    onChanged: (v) => setState(() => _query = v),
                    decoration: InputDecoration(
                      isDense: true,
                      hintText: 'Search cards in pack...',
                      prefixIcon: const Icon(Icons.search, size: 18),
                      suffixIcon: _query.isEmpty
                          ? null
                          : IconButton(
                              icon: const Icon(Icons.close, size: 16),
                              onPressed: () {
                                _searchController.clear();
                                setState(() => _query = '');
                              },
                            ),
                      border: const OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 8),
                  SizedBox(
                    height: 38,
                    child: ListView(
                      scrollDirection: Axis.horizontal,
                      children: [
                        for (final f in _EditorCardFilter.values)
                          Padding(
                            padding: const EdgeInsets.only(right: 6),
                            child: ChoiceChip(
                              label: Text(f.label),
                              selected: _filter == f,
                              onSelected: (_) => setState(() => _filter = f),
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (visibleCards.isEmpty)
            const SliverFillRemaining(
              hasScrollBody: false,
              child: Center(child: Text('No cards match this filter.')),
            )
          else
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
              sliver: SliverList.builder(
                itemCount: visibleCards.length,
                itemBuilder: (context, index) {
                  final entry = visibleCards[index];
                  final cardDef = entry.toCardDef();
                  return Card(
                    margin: const EdgeInsets.only(bottom: 8),
                    child: Opacity(
                      opacity: entry.enabled ? 1.0 : 0.48,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 8,
                              height: 44,
                              decoration: BoxDecoration(
                                color: cardDef.cardAccentColor,
                                borderRadius: BorderRadius.circular(2),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          entry.title,
                                          overflow: TextOverflow.ellipsis,
                                          style: GoogleFonts.montserrat(
                                            fontSize: 13,
                                            fontWeight: FontWeight.w800,
                                            color: JetLagColors.midnightNavy,
                                          ),
                                        ),
                                      ),
                                      if (entry.isCustom)
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 6,
                                            vertical: 2,
                                          ),
                                          decoration: BoxDecoration(
                                            color: JetLagColors.measuringGreen
                                                .withValues(alpha: 0.14),
                                            borderRadius: BorderRadius.circular(
                                              2,
                                            ),
                                          ),
                                          child: Text(
                                            'CUSTOM',
                                            style: GoogleFonts.montserrat(
                                              fontSize: 8.5,
                                              fontWeight: FontWeight.w800,
                                              color:
                                                  JetLagColors.measuringGreen,
                                            ),
                                          ),
                                        ),
                                    ],
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    '${entry.type.displayName} • ${entry.set == CardSet.base ? "Base" : "Exp 1"}${entry.tags.contains("money") ? " • Money Spend" : ""}',
                                    style: Theme.of(context).textTheme.bodySmall
                                        ?.copyWith(
                                          color: JetLagColors.midnightNavy
                                              .withValues(alpha: 0.68),
                                        ),
                                  ),
                                ],
                              ),
                            ),
                            IconButton(
                              tooltip: 'Decrease quantity',
                              visualDensity: VisualDensity.compact,
                              icon: const Icon(
                                Icons.remove_circle_outline,
                                size: 20,
                              ),
                              onPressed: entry.qty <= 0
                                  ? null
                                  : () {
                                      setState(() {
                                        _pack = _pack.withUpdatedCard(
                                          entry.copyWith(qty: entry.qty - 1),
                                        );
                                      });
                                    },
                            ),
                            Text(
                              '×${entry.qty}',
                              style: GoogleFonts.montserrat(
                                fontSize: 12,
                                fontWeight: FontWeight.w800,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                            IconButton(
                              tooltip: 'Increase quantity',
                              visualDensity: VisualDensity.compact,
                              icon: const Icon(
                                Icons.add_circle_outline,
                                size: 20,
                              ),
                              onPressed: () {
                                setState(() {
                                  _pack = _pack.withUpdatedCard(
                                    entry.copyWith(qty: entry.qty + 1),
                                  );
                                });
                              },
                            ),
                            IconButton(
                              tooltip: 'Edit card',
                              visualDensity: VisualDensity.compact,
                              icon: const Icon(Icons.edit_outlined, size: 19),
                              onPressed: () => _openCardModal(existing: entry),
                            ),
                            if (entry.isCustom)
                              IconButton(
                                tooltip: 'Delete custom card',
                                visualDensity: VisualDensity.compact,
                                icon: const Icon(
                                  Icons.delete_outline,
                                  size: 19,
                                  color: JetLagColors.signalRed,
                                ),
                                onPressed: () {
                                  setState(() {
                                    _pack = _pack.withoutCard(entry.id);
                                  });
                                },
                              ),
                            Switch(
                              value: entry.enabled,
                              onChanged: (on) {
                                setState(() {
                                  _pack = _pack.withUpdatedCard(
                                    entry.copyWith(enabled: on),
                                  );
                                });
                              },
                            ),
                          ],
                        ),
                      ),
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

/// Modal editing an existing or new custom card alongside a live Hand.png preview.
class _CardEntryEditorDialog extends StatefulWidget {
  const _CardEntryEditorDialog({
    required this.entry,
    required this.isNewCustom,
  });

  final CardPackEntry entry;
  final bool isNewCustom;

  @override
  State<_CardEntryEditorDialog> createState() => _CardEntryEditorDialogState();
}

class _CardEntryEditorDialogState extends State<_CardEntryEditorDialog> {
  late CardPackEntry _draft;
  late final TextEditingController _titleController;
  late final TextEditingController _effectController;
  late final TextEditingController _costController;
  late final TextEditingController _notesController;
  late final TextEditingController _sValController;
  late final TextEditingController _mValController;
  late final TextEditingController _lValController;

  @override
  void initState() {
    super.initState();
    _draft = widget.entry;
    _titleController = TextEditingController(text: _draft.title);
    _effectController = TextEditingController(text: _draft.effect);
    _costController = TextEditingController(text: _draft.castingCost ?? '');
    _notesController = TextEditingController(text: _draft.notes ?? '');
    _sValController = TextEditingController(
      text: '${_draft.bonusByScale?[GameScale.small] ?? 5}',
    );
    _mValController = TextEditingController(
      text: '${_draft.bonusByScale?[GameScale.medium] ?? 10}',
    );
    _lValController = TextEditingController(
      text: '${_draft.bonusByScale?[GameScale.large] ?? 15}',
    );
  }

  @override
  void dispose() {
    _titleController.dispose();
    _effectController.dispose();
    _costController.dispose();
    _notesController.dispose();
    _sValController.dispose();
    _mValController.dispose();
    _lValController.dispose();
    super.dispose();
  }

  void _syncDraft() {
    Map<GameScale, int>? updatedBonus;
    if (_draft.bonusByScale != null) {
      updatedBonus = <GameScale, int>{
        GameScale.small: int.tryParse(_sValController.text.trim()) ?? 0,
        GameScale.medium: int.tryParse(_mValController.text.trim()) ?? 0,
        GameScale.large: int.tryParse(_lValController.text.trim()) ?? 0,
      };
    }

    final cost = _costController.text.trim();
    final notes = _notesController.text.trim();

    setState(() {
      _draft = _draft.copyWith(
        title: _titleController.text.trim(),
        effect: _effectController.text.trim(),
        castingCost: cost,
        clearCastingCost: cost.isEmpty,
        notes: notes,
        clearNotes: notes.isEmpty,
        bonusByScale: updatedBonus,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final def = _draft.toCardDef();
    final isCurse = _draft.type == CardType.curse;

    return AlertDialog(
      title: Text(widget.isNewCustom ? 'Add Custom Card' : 'Edit Card'),
      content: SizedBox(
        width: 440,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Live Hand.png Pure White + Midnight Navy Card-Face Preview
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: JetLagColors.handMatSlate,
                  borderRadius: BorderRadius.circular(JetLagRadii.tileRadius),
                ),
                child: Center(
                  child: Container(
                    width: 210,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: JetLagColors.cardPureWhite,
                      borderRadius: BorderRadius.circular(
                        JetLagRadii.cardRadius,
                      ),
                      border: Border(
                        top: BorderSide(
                          color: def.cardAccentColor,
                          width: 5,
                        ),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: isCurse
                          ? CrossAxisAlignment.start
                          : CrossAxisAlignment.center,
                      children: [
                        if (!isCurse) ...[
                          SvgPicture.asset(
                            def.iconAsset,
                            width: 36,
                            height: 36,
                          ),
                          const SizedBox(height: 6),
                        ],
                        Text(
                          (_draft.title.trim().isEmpty
                                  ? 'CARD TITLE'
                                  : def.dynamicDisplayTitle(GameScale.medium))
                              .toUpperCase(),
                          textAlign: isCurse
                              ? TextAlign.left
                              : TextAlign.center,
                          style: GoogleFonts.montserrat(
                            fontSize: 12,
                            fontWeight: FontWeight.w900,
                            color: JetLagColors.midnightNavy,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          _draft.effect.trim().isEmpty
                              ? 'Card effect text appears here...'
                              : def.resolvedEffect(
                                  GameScale.medium,
                                  UnitSystem.metric,
                                ),
                          textAlign: isCurse
                              ? TextAlign.left
                              : TextAlign.center,
                          maxLines: 4,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 10.5,
                            color: JetLagColors.midnightNavy.withValues(
                              alpha: 0.85,
                            ),
                          ),
                        ),
                        if (isCurse &&
                            (_draft.castingCost ?? '').isNotEmpty) ...[
                          const SizedBox(height: 8),
                          Text(
                            'CASTING COST: ${_draft.castingCost}',
                            style: GoogleFonts.montserrat(
                              fontSize: 9.5,
                              fontWeight: FontWeight.w800,
                              color: JetLagColors.midnightNavy,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              if (widget.isNewCustom) ...[
                DropdownButtonFormField<CardType>(
                  initialValue: _draft.type,
                  decoration: const InputDecoration(
                    labelText: 'Card Type',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                  items: [
                    for (final t in CardType.values)
                      DropdownMenuItem(value: t, child: Text(t.displayName)),
                  ],
                  onChanged: (selected) {
                    if (selected == null) return;
                    setState(() {
                      _draft = _draft.copyWith(
                        type: selected,
                        iconAsset: CardPackEntry.defaultIconForType(selected),
                        bonusByScale: selected == CardType.timeBonus
                            ? const <GameScale, int>{
                                GameScale.small: 5,
                                GameScale.medium: 10,
                                GameScale.large: 15,
                              }
                            : null,
                      );
                    });
                  },
                ),
                const SizedBox(height: 10),
              ],
              TextField(
                controller: _titleController,
                onChanged: (_) => _syncDraft(),
                decoration: const InputDecoration(
                  labelText: 'Card Title',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  const Text('Quantity:'),
                  const SizedBox(width: 8),
                  IconButton(
                    icon: const Icon(Icons.remove_circle_outline),
                    onPressed: _draft.qty <= 1
                        ? null
                        : () => setState(
                            () => _draft = _draft.copyWith(qty: _draft.qty - 1),
                          ),
                  ),
                  Text(
                    '${_draft.qty}',
                    style: GoogleFonts.montserrat(fontWeight: FontWeight.w800),
                  ),
                  IconButton(
                    icon: const Icon(Icons.add_circle_outline),
                    onPressed: () => setState(
                      () => _draft = _draft.copyWith(qty: _draft.qty + 1),
                    ),
                  ),
                ],
              ),
              if (_draft.bonusByScale != null) ...[
                const SizedBox(height: 6),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _sValController,
                        keyboardType: TextInputType.number,
                        onChanged: (_) => _syncDraft(),
                        decoration: const InputDecoration(
                          labelText: 'Small',
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: _mValController,
                        keyboardType: TextInputType.number,
                        onChanged: (_) => _syncDraft(),
                        decoration: const InputDecoration(
                          labelText: 'Medium',
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: _lValController,
                        keyboardType: TextInputType.number,
                        onChanged: (_) => _syncDraft(),
                        decoration: const InputDecoration(
                          labelText: 'Large',
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
              ],
              TextField(
                controller: _effectController,
                maxLines: 3,
                onChanged: (_) => _syncDraft(),
                decoration: const InputDecoration(
                  labelText: 'Effect',
                  border: OutlineInputBorder(),
                ),
              ),
              if (isCurse) ...[
                const SizedBox(height: 10),
                TextField(
                  controller: _costController,
                  onChanged: (_) => _syncDraft(),
                  decoration: const InputDecoration(
                    labelText: 'Casting Cost',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
              ],
              const SizedBox(height: 10),
              TextField(
                controller: _notesController,
                maxLines: 2,
                onChanged: (_) => _syncDraft(),
                decoration: const InputDecoration(
                  labelText: 'Rulebook Notes (optional)',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('CANCEL'),
        ),
        FilledButton(
          onPressed: () {
            _syncDraft();
            if (_draft.title.trim().isEmpty) {
              return;
            }
            Navigator.of(context).pop(_draft);
          },
          child: const Text('APPLY'),
        ),
      ],
    );
  }
}
