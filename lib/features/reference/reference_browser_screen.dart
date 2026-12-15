import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../app/design_tokens.dart';
import '../../core/models/card_def.dart';
import '../../core/models/question_def.dart';
import '../../core/widgets/jetlag_hud/placeholder_card.dart';
import 'reference_repository.dart';

/// Combined searchable Reference Browser (80 Questions, 180 Cards, Scale Matrix).
class ReferenceBrowserScreen extends StatelessWidget {
  const ReferenceBrowserScreen({super.key, this.showScaffoldAppBar = true});

  final bool showScaffoldAppBar;

  @override
  Widget build(BuildContext context) {
    final content = DefaultTabController(
      length: 3,
      child: Column(
        children: [
          Material(
            color: JetLagColors.midnightNavy,
            child: TabBar(
              indicatorColor: JetLagColors.warmMarigold,
              indicatorWeight: 3,
              labelColor: JetLagColors.cardPureWhite,
              unselectedLabelColor: JetLagColors.cardPureWhite.withValues(
                alpha: 0.65,
              ),
              labelStyle: GoogleFonts.montserrat(
                fontSize: 11,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.6,
              ),
              tabs: const [
                Tab(text: 'QUESTIONS (80)'),
                Tab(text: 'CARDS (180)'),
                Tab(text: 'RULES & SCALES'),
              ],
            ),
          ),
          const Expanded(
            child: TabBarView(
              children: [
                QuestionsReferenceView(),
                CardsReferenceView(),
                RulesMatrixView(),
              ],
            ),
          ),
        ],
      ),
    );

    if (!showScaffoldAppBar) {
      return content;
    }

    return Scaffold(
      appBar: AppBar(title: const Text('RULES, QUESTIONS & CARDS')),
      body: content,
    );
  }
}

/// Shared search, S/M/L game scale, and Metric/Imperial controls.
class _ReferenceControlsBar extends ConsumerStatefulWidget {
  const _ReferenceControlsBar({
    required this.searchHint,
    required this.query,
    required this.onQueryChanged,
  });

  final String searchHint;
  final String query;
  final ValueChanged<String> onQueryChanged;

  @override
  ConsumerState<_ReferenceControlsBar> createState() =>
      _ReferenceControlsBarState();
}

class _ReferenceControlsBarState extends ConsumerState<_ReferenceControlsBar> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.query);
  }

  @override
  void didUpdateWidget(covariant _ReferenceControlsBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.query != _controller.text) {
      _controller.text = widget.query;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scale = ref.watch(referenceScaleProvider);
    final units = ref.watch(referenceUnitsProvider);

    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      color: JetLagColors.cardPureWhite,
      child: Wrap(
        spacing: 10,
        runSpacing: 8,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 180, maxWidth: 320),
            child: TextField(
              controller: _controller,
              onChanged: widget.onQueryChanged,
              decoration: InputDecoration(
                isDense: true,
                hintText: widget.searchHint,
                prefixIcon: const Icon(Icons.search, size: 18),
                suffixIcon: widget.query.isEmpty
                    ? null
                    : IconButton(
                        tooltip: 'Clear search',
                        icon: const Icon(Icons.close, size: 16),
                        onPressed: () {
                          _controller.clear();
                          widget.onQueryChanged('');
                        },
                      ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(JetLagRadii.tileRadius),
                ),
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 8,
                ),
              ),
            ),
          ),
          SegmentedButton<GameScale>(
            showSelectedIcon: false,
            style: SegmentedButton.styleFrom(
              visualDensity: VisualDensity.compact,
              selectedBackgroundColor: JetLagColors.midnightNavy,
              selectedForegroundColor: JetLagColors.cardPureWhite,
              textStyle: GoogleFonts.montserrat(
                fontSize: 11,
                fontWeight: FontWeight.w800,
              ),
            ),
            segments: const [
              ButtonSegment(value: GameScale.small, label: Text('S')),
              ButtonSegment(value: GameScale.medium, label: Text('M')),
              ButtonSegment(value: GameScale.large, label: Text('L')),
            ],
            selected: {scale},
            onSelectionChanged: (sel) {
              ref.read(referenceScaleProvider.notifier).state = sel.first;
            },
          ),
          SegmentedButton<UnitSystem>(
            showSelectedIcon: false,
            style: SegmentedButton.styleFrom(
              visualDensity: VisualDensity.compact,
              selectedBackgroundColor: JetLagColors.signalRed,
              selectedForegroundColor: JetLagColors.cardPureWhite,
              textStyle: GoogleFonts.montserrat(
                fontSize: 11,
                fontWeight: FontWeight.w800,
              ),
            ),
            segments: const [
              ButtonSegment(value: UnitSystem.metric, label: Text('KM')),
              ButtonSegment(value: UnitSystem.imperial, label: Text('MI')),
            ],
            selected: {units},
            onSelectionChanged: (sel) {
              ref.read(referenceUnitsProvider.notifier).state = sel.first;
            },
          ),
        ],
      ),
    );
  }
}

/// 6-color Question Menu browser modeled after Question Overview.png.
class QuestionsReferenceView extends ConsumerStatefulWidget {
  const QuestionsReferenceView({super.key});

  @override
  ConsumerState<QuestionsReferenceView> createState() =>
      _QuestionsReferenceViewState();
}

class _QuestionsReferenceViewState
    extends ConsumerState<QuestionsReferenceView> {
  String _query = '';
  QuestionCategory? _selectedCategory;

  @override
  Widget build(BuildContext context) {
    final catalogAsync = ref.watch(gameCatalogProvider);
    final scale = ref.watch(referenceScaleProvider);
    final units = ref.watch(referenceUnitsProvider);

    return catalogAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (err, _) => Center(child: Text('Failed to load questions: $err')),
      data: (catalog) {
        final qLower = _query.trim().toLowerCase();
        List<QuestionDef> filterList(List<QuestionDef> items) {
          return items.where((q) {
            if (_selectedCategory != null && q.category != _selectedCategory) {
              return false;
            }
            if (qLower.isEmpty) return true;
            return q.title.toLowerCase().contains(qLower) ||
                q.resolvedTitle(units).toLowerCase().contains(qLower) ||
                q.subcategory.toLowerCase().contains(qLower) ||
                q.clarifications.toLowerCase().contains(qLower);
          }).toList();
        }

        final visibleQuestions = filterList(catalog.questions);

        return Column(
          children: [
            JetLagBannerHeader(
              title: 'QUESTION MENU',
              subtitle:
                  '${visibleQuestions.length} of ${catalog.questions.length} Questions • ${scale.displayName} (${units.displayName}) • Live Q&A in Step 14',
              color: JetLagColors.menuBannerRed,
            ),
            _ReferenceControlsBar(
              searchHint: 'Search Coastline, Zoo, 5 km...',
              query: _query,
              onQueryChanged: (v) => setState(() => _query = v),
            ),
            SizedBox(
              height: 44,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                children: [
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: ChoiceChip(
                      label: Text('ALL (${catalog.questions.length})'),
                      selected: _selectedCategory == null,
                      onSelected: (_) =>
                          setState(() => _selectedCategory = null),
                    ),
                  ),
                  for (final cat in QuestionCategory.values)
                    Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: ChoiceChip(
                        label: Text(
                          '${cat.displayName} (${catalog.questionsForCategory(cat).length})',
                        ),
                        selected: _selectedCategory == cat,
                        onSelected: (_) => setState(() {
                          _selectedCategory = _selectedCategory == cat
                              ? null
                              : cat;
                        }),
                      ),
                    ),
                ],
              ),
            ),
            const Divider(height: 1),
            Expanded(
              child: visibleQuestions.isEmpty
                  ? const Center(
                      child: Text('No questions match your current filter.'),
                    )
                  : LayoutBuilder(
                      builder: (context, constraints) {
                        final isWide =
                            constraints.maxWidth >= 960 &&
                            _selectedCategory == null;
                        if (isWide) {
                          return SingleChildScrollView(
                            padding: const EdgeInsets.all(16),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                for (final cat in QuestionCategory.values)
                                  Expanded(
                                    child: Padding(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 6,
                                      ),
                                      child: _QuestionCategorySection(
                                        category: cat,
                                        questions: visibleQuestions
                                            .where((q) => q.category == cat)
                                            .toList(),
                                        scale: scale,
                                        units: units,
                                        crossAxisCount: 3,
                                        onTapQuestion: (q) =>
                                            _showQuestionDetailModal(
                                              context,
                                              q,
                                              scale,
                                              units,
                                            ),
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          );
                        }

                        final catsToShow = _selectedCategory != null
                            ? <QuestionCategory>[_selectedCategory!]
                            : QuestionCategory.values;
                        final gridColumns = constraints.maxWidth >= 600 ? 6 : 4;

                        return ListView(
                          padding: const EdgeInsets.all(14),
                          children: [
                            for (final cat in catsToShow)
                              if (visibleQuestions.any(
                                (q) => q.category == cat,
                              ))
                                Padding(
                                  padding: const EdgeInsets.only(bottom: 18),
                                  child: _QuestionCategorySection(
                                    category: cat,
                                    questions: visibleQuestions
                                        .where((q) => q.category == cat)
                                        .toList(),
                                    scale: scale,
                                    units: units,
                                    crossAxisCount: gridColumns,
                                    onTapQuestion: (q) =>
                                        _showQuestionDetailModal(
                                          context,
                                          q,
                                          scale,
                                          units,
                                        ),
                                  ),
                                ),
                          ],
                        );
                      },
                    ),
            ),
          ],
        );
      },
    );
  }
}

class _QuestionCategorySection extends StatelessWidget {
  const _QuestionCategorySection({
    required this.category,
    required this.questions,
    required this.scale,
    required this.units,
    required this.crossAxisCount,
    required this.onTapQuestion,
  });

  final QuestionCategory category;
  final List<QuestionDef> questions;
  final GameScale scale;
  final UnitSystem units;
  final int crossAxisCount;
  final ValueChanged<QuestionDef> onTapQuestion;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: JetLagColors.cardPureWhite,
        borderRadius: BorderRadius.circular(JetLagRadii.tileRadius),
        border: Border.all(
          color: JetLagColors.midnightNavy.withValues(alpha: 0.1),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 28,
                height: 28,
                padding: const EdgeInsets.all(5),
                decoration: BoxDecoration(
                  color: category.accentColor,
                  borderRadius: BorderRadius.circular(JetLagRadii.tileRadius),
                ),
                child: SvgPicture.asset(
                  'assets/icons/questions/${category.jsonValue}.svg',
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      category.displayName,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.montserrat(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        color: JetLagColors.midnightNavy,
                      ),
                    ),
                    Text(
                      category.drawCostLabel,
                      style: GoogleFonts.montserrat(
                        fontSize: 9,
                        fontWeight: FontWeight.w700,
                        color: JetLagColors.midnightNavy.withValues(alpha: 0.65),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Container(height: 2.5, color: category.accentColor),
          const SizedBox(height: 10),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: crossAxisCount,
              crossAxisSpacing: 8,
              mainAxisSpacing: 8,
              childAspectRatio: 0.85,
            ),
            itemCount: questions.length,
            itemBuilder: (context, index) {
              final q = questions[index];
              final available = q.isAvailableIn(scale);
              return InkWell(
                onTap: () => onTapQuestion(q),
                borderRadius: BorderRadius.circular(JetLagRadii.tileRadius),
                child: Opacity(
                  opacity: available ? 1.0 : 0.38,
                  child: Column(
                    children: [
                      Expanded(
                        child: AspectRatio(
                          aspectRatio: 1,
                          child: Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: category.accentColor,
                              borderRadius: BorderRadius.circular(
                                JetLagRadii.tileRadius,
                              ),
                            ),
                            child: SvgPicture.asset(q.iconAsset),
                          ),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        q.resolvedTitle(units),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 10,
                          height: 1.1,
                          fontWeight: FontWeight.w700,
                          color: JetLagColors.midnightNavy,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

void _showQuestionDetailModal(
  BuildContext context,
  QuestionDef question,
  GameScale scale,
  UnitSystem units,
) {
  final available = question.isAvailableIn(scale);
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: JetLagColors.cardPureWhite,
    builder: (context) {
      return SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            JetLagBannerHeader(
              title: '${question.category.displayName}: ${question.resolvedTitle(units)}',
              subtitle:
                  '${question.subcategory} • ${question.drawCostLabel} • ${question.timeLimitMinutes(scale)} min limit',
              color: question.category.accentColor,
            ),
            Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (!available)
                    Container(
                      padding: const EdgeInsets.all(10),
                      margin: const EdgeInsets.only(bottom: 12),
                      decoration: BoxDecoration(
                        color: JetLagColors.warmMarigold.withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(
                          JetLagRadii.tileRadius,
                        ),
                      ),
                      child: Text(
                        'Unavailable in ${scale.displayName} games (available in ${question.availableScales.map((s) => s.displayName).join(", ")}).',
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: JetLagColors.midnightNavy,
                        ),
                      ),
                    ),
                  Text(
                    'PROMPT FORMAT',
                    style: GoogleFonts.montserrat(
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.8,
                      color: JetLagColors.midnightNavy.withValues(alpha: 0.6),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    question.resolvedPrompt(scale, units),
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: JetLagColors.midnightNavy,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      _InfoTag(label: 'Reward', value: question.drawCostLabel),
                      _InfoTag(
                        label: 'Time Limit',
                        value: '${question.timeLimitMinutes(scale)} min',
                      ),
                      _InfoTag(
                        label: 'Valid Answers',
                        value: question.validAnswers.join(' / '),
                      ),
                      if (question.displayDistance(units) != null)
                        _InfoTag(
                          label: 'Distance',
                          value: question.displayDistance(units)!,
                        ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Text(
                    'RULEBOOK CLARIFICATIONS',
                    style: GoogleFonts.montserrat(
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.8,
                      color: JetLagColors.midnightNavy.withValues(alpha: 0.6),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    question.resolvedClarifications(scale, units),
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      height: 1.4,
                      color: JetLagColors.midnightNavy,
                    ),
                  ),
                  const SizedBox(height: 16),
                ],
              ),
            ),
          ],
        ),
      );
    },
  );
}

class _InfoTag extends StatelessWidget {
  const _InfoTag({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: JetLagColors.trayOffWhite,
        borderRadius: BorderRadius.circular(JetLagRadii.tileRadius),
        border: Border.all(
          color: JetLagColors.midnightNavy.withValues(alpha: 0.14),
        ),
      ),
      child: RichText(
        text: TextSpan(
          style: GoogleFonts.plusJakartaSans(
            fontSize: 11,
            color: JetLagColors.midnightNavy,
          ),
          children: [
            TextSpan(
              text: '$label: ',
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
            TextSpan(
              text: value,
              style: const TextStyle(fontWeight: FontWeight.w800),
            ),
          ],
        ),
      ),
    );
  }
}

/// 180-Card Hider Deck & 74-Curse browser modeled after Hand.png & Card Selection.png.
class CardsReferenceView extends ConsumerStatefulWidget {
  const CardsReferenceView({super.key});

  @override
  ConsumerState<CardsReferenceView> createState() => _CardsReferenceViewState();
}

class _CardsReferenceViewState extends ConsumerState<CardsReferenceView> {
  String _query = '';
  final Set<CardSet> _selectedSets = <CardSet>{};
  final Set<CardType> _selectedTypes = <CardType>{};

  @override
  Widget build(BuildContext context) {
    final catalogAsync = ref.watch(gameCatalogProvider);
    final scale = ref.watch(referenceScaleProvider);
    final units = ref.watch(referenceUnitsProvider);

    return catalogAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (err, _) => Center(child: Text('Failed to load cards: $err')),
      data: (catalog) {
        final qLower = _query.trim().toLowerCase();
        final filtered = catalog.cards.where((c) {
          if (_selectedSets.isNotEmpty && !_selectedSets.contains(c.set)) {
            return false;
          }
          if (_selectedTypes.isNotEmpty && !_selectedTypes.contains(c.type)) {
            return false;
          }
          if (qLower.isEmpty) return true;
          return c.title.toLowerCase().contains(qLower) ||
              c.dynamicDisplayTitle(scale).toLowerCase().contains(qLower) ||
              c.resolvedEffect(scale, units).toLowerCase().contains(qLower) ||
              (c.resolvedCastingCost(scale, units)?.toLowerCase().contains(
                    qLower,
                  ) ??
                  false);
        }).toList();

        final totalFilteredCopies = filtered.fold(0, (s, c) => s + c.qty);

        return Column(
          children: [
            JetLagBannerHeader(
              title: 'HIDER DECK REFERENCE',
              subtitle:
                  '${filtered.length} Unique • $totalFilteredCopies Copies • ${scale.displayName} (${units.jsonValue.toUpperCase()}) • Read-Only',
              color: JetLagColors.expansionPurple,
            ),
            _ReferenceControlsBar(
              searchHint: 'Search Okaihau, Trickster, Veto...',
              query: _query,
              onQueryChanged: (v) => setState(() => _query = v),
            ),
            SizedBox(
              height: 46,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                children: [
                  _setChip('Base', CardSet.base),
                  _setChip('Expansion 1', CardSet.expansion1),
                  _typeChip('Time Bonus', CardType.timeBonus),
                  _typeChip('Power-Up', CardType.powerUp),
                  _typeChip('Curse', CardType.curse),
                ],
              ),
            ),
            Expanded(
              child: Container(
                width: double.infinity,
                color: JetLagColors.handMatSlate,
                child: filtered.isEmpty
                    ? Center(
                        child: Text(
                          'No cards match your filter.',
                          style: GoogleFonts.montserrat(
                            color: JetLagColors.cardPureWhite,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      )
                    : LayoutBuilder(
                        builder: (context, constraints) {
                          final columns = constraints.maxWidth >= 1000
                              ? 4
                              : constraints.maxWidth >= 640
                              ? 3
                              : 2;
                          return GridView.builder(
                            padding: const EdgeInsets.all(14),
                            gridDelegate:
                                SliverGridDelegateWithFixedCrossAxisCount(
                                  crossAxisCount: columns,
                                  crossAxisSpacing: 10,
                                  mainAxisSpacing: 10,
                                  childAspectRatio: 0.72,
                                ),
                            itemCount: filtered.length,
                            itemBuilder: (context, index) {
                              final card = filtered[index];
                              return _HandStyleCardTile(
                                card: card,
                                scale: scale,
                                units: units,
                                onTap: () => _showCardDetailModal(
                                  context,
                                  card,
                                  scale,
                                  units,
                                  catalog.okaihauExpressLyrics,
                                ),
                              );
                            },
                          );
                        },
                      ),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _setChip(String label, CardSet set) {
    final selected = _selectedSets.contains(set);
    return Padding(
      padding: const EdgeInsets.only(right: 6),
      child: FilterChip(
        label: Text(label),
        selected: selected,
        onSelected: (on) {
          setState(() {
            if (on) {
              _selectedSets.add(set);
            } else {
              _selectedSets.remove(set);
            }
          });
        },
      ),
    );
  }

  Widget _typeChip(String label, CardType type) {
    final selected = _selectedTypes.contains(type);
    return Padding(
      padding: const EdgeInsets.only(right: 6),
      child: FilterChip(
        label: Text(label),
        selected: selected,
        onSelected: (on) {
          setState(() {
            if (on) {
              _selectedTypes.add(type);
            } else {
              _selectedTypes.remove(type);
            }
          });
        },
      ),
    );
  }
}

class _HandStyleCardTile extends StatelessWidget {
  const _HandStyleCardTile({
    required this.card,
    required this.scale,
    required this.units,
    required this.onTap,
  });

  final CardDef card;
  final GameScale scale;
  final UnitSystem units;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isCurse = card.type == CardType.curse;
    final dynamicTitle = card.dynamicDisplayTitle(scale);
    final resolvedCost = card.resolvedCastingCost(scale, units);

    return Material(
      color: JetLagColors.cardPureWhite,
      borderRadius: BorderRadius.circular(JetLagRadii.cardRadius),
      elevation: 2,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(JetLagRadii.cardRadius),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              height: 5,
              decoration: BoxDecoration(
                color: card.cardAccentColor,
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(JetLagRadii.cardRadius),
                ),
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(10),
                child: Column(
                  crossAxisAlignment: isCurse
                      ? CrossAxisAlignment.start
                      : CrossAxisAlignment.center,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 5,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: card.set.badgeColor,
                            borderRadius: BorderRadius.circular(2),
                          ),
                          child: Text(
                            card.set == CardSet.base ? 'BASE' : 'EXP 1',
                            style: GoogleFonts.montserrat(
                              fontSize: 8,
                              fontWeight: FontWeight.w800,
                              color: JetLagColors.cardPureWhite,
                            ),
                          ),
                        ),
                        Text(
                          '×${card.qty}',
                          style: GoogleFonts.montserrat(
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                            fontFeatures: const [FontFeature.tabularFigures()],
                            color: JetLagColors.midnightNavy.withValues(
                              alpha: 0.7,
                            ),
                          ),
                        ),
                      ],
                    ),
                    if (!isCurse) ...[
                      const Spacer(),
                      SvgPicture.asset(
                        card.iconAsset,
                        width: 46,
                        height: 46,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        dynamicTitle,
                        textAlign: TextAlign.center,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.montserrat(
                          fontSize: 12,
                          fontWeight: FontWeight.w900,
                          color: JetLagColors.midnightNavy,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        card.resolvedEffect(scale, units),
                        textAlign: TextAlign.center,
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 10,
                          height: 1.25,
                          color: JetLagColors.midnightNavy.withValues(
                            alpha: 0.75,
                          ),
                        ),
                      ),
                      const Spacer(),
                    ] else ...[
                      const SizedBox(height: 8),
                      Text(
                        dynamicTitle,
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.montserrat(
                          fontSize: 11,
                          fontWeight: FontWeight.w900,
                          height: 1.15,
                          color: JetLagColors.midnightNavy,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Expanded(
                        child: Text(
                          card.resolvedEffect(scale, units),
                          maxLines: 5,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 10,
                            height: 1.28,
                            color: JetLagColors.midnightNavy.withValues(
                              alpha: 0.85,
                            ),
                          ),
                        ),
                      ),
                      if (resolvedCost != null) ...[
                        const SizedBox(height: 6),
                        Text(
                          'CASTING COST: $resolvedCost',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.montserrat(
                            fontSize: 9,
                            fontWeight: FontWeight.w800,
                            height: 1.2,
                            color: JetLagColors.midnightNavy,
                          ),
                        ),
                      ],
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

void _showCardDetailModal(
  BuildContext context,
  CardDef card,
  GameScale scale,
  UnitSystem units,
  String okaihauLyrics,
) {
  final resolvedEffect = card.resolvedEffect(scale, units);
  final resolvedCost = card.resolvedCastingCost(scale, units);
  final resolvedNotes = card.resolvedNotes(scale, units);

  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: JetLagColors.cardPureWhite,
    builder: (context) {
      return SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            JetLagBannerHeader(
              title: card.dynamicDisplayTitle(scale),
              subtitle:
                  '${card.set.badgeLabel} • ${card.type.displayName} • ${card.qty}× in Full Deck',
              color: card.cardAccentColor,
            ),
            Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      SvgPicture.asset(card.iconAsset, width: 42, height: 42),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          card.title,
                          style: GoogleFonts.montserrat(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                            color: JetLagColors.midnightNavy,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  if (card.bonusByScale != null && !card.isPercentage) ...[
                    Container(
                      padding: const EdgeInsets.all(10),
                      margin: const EdgeInsets.only(bottom: 14),
                      decoration: BoxDecoration(
                        color: JetLagColors.trayOffWhite,
                        borderRadius: BorderRadius.circular(
                          JetLagRadii.tileRadius,
                        ),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceAround,
                        children: [
                          for (final s in GameScale.values)
                            Column(
                              children: [
                                Text(
                                  s.displayName.toUpperCase(),
                                  style: GoogleFonts.montserrat(
                                    fontSize: 9,
                                    fontWeight: FontWeight.w800,
                                    color: JetLagColors.midnightNavy.withValues(
                                      alpha: 0.65,
                                    ),
                                  ),
                                ),
                                Text(
                                  '${card.valueForScale(s)}m',
                                  style: GoogleFonts.montserrat(
                                    fontSize: 14,
                                    fontWeight: s == scale
                                        ? FontWeight.w900
                                        : FontWeight.w700,
                                    color: s == scale
                                        ? JetLagColors.signalRed
                                        : JetLagColors.midnightNavy,
                                  ),
                                ),
                              ],
                            ),
                        ],
                      ),
                    ),
                  ],
                  Text(
                    'EFFECT',
                    style: GoogleFonts.montserrat(
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.8,
                      color: JetLagColors.midnightNavy.withValues(alpha: 0.6),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    resolvedEffect,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      height: 1.45,
                      color: JetLagColors.midnightNavy,
                    ),
                  ),
                  if (resolvedCost != null) ...[
                    const SizedBox(height: 14),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: JetLagColors.expansionPurple.withValues(
                          alpha: 0.09,
                        ),
                        borderRadius: BorderRadius.circular(
                          JetLagRadii.tileRadius,
                        ),
                        border: Border.all(
                          color: JetLagColors.expansionPurple.withValues(
                            alpha: 0.35,
                          ),
                        ),
                      ),
                      child: Text(
                        'CASTING COST: $resolvedCost',
                        style: GoogleFonts.montserrat(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          color: JetLagColors.midnightNavy,
                        ),
                      ),
                    ),
                  ],
                  if (resolvedNotes != null) ...[
                    const SizedBox(height: 14),
                    Text(
                      'RULEBOOK NOTES',
                      style: GoogleFonts.montserrat(
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.8,
                        color: JetLagColors.midnightNavy.withValues(alpha: 0.6),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      resolvedNotes,
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        height: 1.4,
                        color: JetLagColors.midnightNavy.withValues(
                          alpha: 0.85,
                        ),
                      ),
                    ),
                  ],
                  if (card.hasLyricsAppendix && okaihauLyrics.isNotEmpty) ...[
                    const SizedBox(height: 14),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: JetLagColors.trayOffWhite,
                        borderRadius: BorderRadius.circular(
                          JetLagRadii.tileRadius,
                        ),
                        border: Border.all(
                          color: JetLagColors.midnightNavy.withValues(
                            alpha: 0.16,
                          ),
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'OFFICIAL LYRICS: OKAIHAU EXPRESS (PETER CAPE)',
                            style: GoogleFonts.montserrat(
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                              color: JetLagColors.midnightNavy,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            okaihauLyrics,
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 12,
                              height: 1.45,
                              color: JetLagColors.midnightNavy,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 16),
                ],
              ),
            ),
          ],
        ),
      );
    },
  );
}

/// Official Metric vs. Imperial scale matrix & key rules summary.
class RulesMatrixView extends ConsumerWidget {
  const RulesMatrixView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final units = ref.watch(referenceUnitsProvider);
    final isMetric = units == UnitSystem.metric;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        JetLagBannerHeader(
          title: 'OFFICIAL GAME SCALES & RULES',
          subtitle: isMetric
              ? 'Official Metric Edition (Lower Mainland Default)'
              : 'Official Imperial Edition',
          color: JetLagColors.midnightNavy,
        ),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: DataTable(
                columns: const [
                  DataColumn(label: Text('Parameter')),
                  DataColumn(label: Text('Small')),
                  DataColumn(label: Text('Medium')),
                  DataColumn(label: Text('Large')),
                ],
                rows: [
                  const DataRow(
                    cells: [
                      DataCell(Text('Hiding Period')),
                      DataCell(Text('30 min')),
                      DataCell(Text('60 min')),
                      DataCell(Text('180 min')),
                    ],
                  ),
                  DataRow(
                    cells: [
                      const DataCell(Text('Zone Radius')),
                      DataCell(Text(isMetric ? '500 m' : '¼ mi')),
                      DataCell(Text(isMetric ? '500 m' : '¼ mi')),
                      DataCell(Text(isMetric ? '1 km' : '½ mi')),
                    ],
                  ),
                  DataRow(
                    cells: [
                      const DataCell(Text('Thermometer')),
                      DataCell(Text(isMetric ? '1, 5 km' : '0.5, 3 mi')),
                      DataCell(Text(isMetric ? '1, 5, 15 km' : '0.5, 3, 10 mi')),
                      DataCell(
                        Text(isMetric ? '1, 5, 15, 75 km' : '0.5, 3, 10, 50 mi'),
                      ),
                    ],
                  ),
                  DataRow(
                    cells: [
                      const DataCell(Text('Tentacles')),
                      const DataCell(Text('Disabled')),
                      DataCell(Text(isMetric ? '4 cats (2 km)' : '4 cats (1 mi)')),
                      DataCell(
                        Text(isMetric ? '8 cats (2 / 25 km)' : '8 cats (1 / 15 mi)'),
                      ),
                    ],
                  ),
                  const DataRow(
                    cells: [
                      DataCell(Text('Photo Time Limit')),
                      DataCell(Text('10 min')),
                      DataCell(Text('10 min')),
                      DataCell(Text('20 min')),
                    ],
                  ),
                  const DataRow(
                    cells: [
                      DataCell(Text('Photo Subjects')),
                      DataCell(Text('6')),
                      DataCell(Text('14')),
                      DataCell(Text('18')),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 12),
        StepPlaceholderCard(
          title: 'Core Endgame & Catch Cutoffs',
          description: isMetric
              ? 'Final hiding spot must be publicly accessible within 3 m of a mapped walking path/road. Seekers catch the Hider by physically spotting them within 2 m.'
              : 'Final hiding spot must be publicly accessible within 10 ft of a mapped walking path/road. Seekers catch the Hider by physically spotting them within 5 ft.',
          stepBadge: 'Official Rules',
          accentColor: JetLagColors.signalRed,
          icon: Icons.rule_outlined,
        ),
        const StepPlaceholderCard(
          title: 'Option A Auto-Send & Deck Balance',
          description:
              'Auto-Send computes objective answers with a 45s Hider reaction grace window (Send Now / Hold up to 4:55 / Veto / Randomize / Drained Brain / Lie). Deck guideline: ~50% Time Bonuses, 25% Power-Ups, 25% Curses.',
          stepBadge: 'Lower Mainland',
          accentColor: JetLagColors.expansionPurple,
          icon: Icons.balance_outlined,
        ),
      ],
    );
  }
}
