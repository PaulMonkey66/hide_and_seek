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
  const ReferenceBrowserScreen({
    super.key,
    this.showScaffoldAppBar = true,
    this.initialTabIndex = 0,
  });

  final bool showScaffoldAppBar;
  final int initialTabIndex;

  @override
  Widget build(BuildContext context) {
    final safeIndex = initialTabIndex.clamp(0, 2);
    final content = DefaultTabController(
      length: 3,
      initialIndex: safeIndex,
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

/// Sleek Question Overview matching Reference Images/Question Overview.png:
/// - Mobile: Option A Category Icon Dock + zero-scroll swipeable 5x4 grid.
/// - Web (>= 960 px): 5-column broadcast tray (Thermometer over Tentacles).
/// - Tap-to-Preview bottom bar + tap again or "Details" for full rules.
class QuestionsReferenceView extends ConsumerStatefulWidget {
  const QuestionsReferenceView({super.key});

  @override
  ConsumerState<QuestionsReferenceView> createState() =>
      _QuestionsReferenceViewState();
}

class _QuestionsReferenceViewState
    extends ConsumerState<QuestionsReferenceView> {
  late final PageController _pageController;
  late final TextEditingController _searchController;
  int _activeCategoryIndex = 0;
  bool _searchOpen = false;
  bool _detailedScrollView = false;
  QuestionCategory? _detailedCategoryFilter;
  String _query = '';
  QuestionDef? _selectedQuestion;

  static const _dockShortLabels = <QuestionCategory, String>{
    QuestionCategory.matching: 'MATCH',
    QuestionCategory.measuring: 'MEASURE',
    QuestionCategory.thermometer: 'THERM',
    QuestionCategory.radar: 'RADAR',
    QuestionCategory.tentacles: 'TENTACLE',
    QuestionCategory.photos: 'PHOTO',
  };

  @override
  void initState() {
    super.initState();
    _pageController = PageController(initialPage: _activeCategoryIndex);
    _searchController = TextEditingController();
  }

  @override
  void dispose() {
    _pageController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  void _selectCategory(int index) {
    setState(() {
      _activeCategoryIndex = index;
    });
    if (_pageController.hasClients) {
      _pageController.animateToPage(
        index,
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
      );
    }
  }

  void _handleTileTap(QuestionDef question, GameScale scale, UnitSystem units) {
    if (_selectedQuestion?.id == question.id) {
      _showQuestionDetailModal(context, question, scale, units);
      return;
    }
    setState(() {
      _selectedQuestion = question;
      _activeCategoryIndex = QuestionCategory.values.indexOf(question.category);
    });
  }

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
        final isSearching = qLower.isNotEmpty;
        final filtered = catalog.questions.where((q) {
          if (!isSearching) return true;
          return q.title.toLowerCase().contains(qLower) ||
              q.resolvedTitle(units).toLowerCase().contains(qLower) ||
              q.category.displayName.toLowerCase().contains(qLower) ||
              q.subcategory.toLowerCase().contains(qLower) ||
              q.clarifications.toLowerCase().contains(qLower);
        }).toList();

        final activeCategory = QuestionCategory.values[_activeCategoryIndex];
        final bannerCategory = _selectedQuestion?.category ?? activeCategory;

        return Container(
          color: JetLagColors.trayOffWhite,
          child: Column(
            children: [
              // Compact 1-row utility bar (Search toggle + S/M/L + KM/MI)
              Container(
                color: JetLagColors.cardPureWhite,
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        IconButton(
                          tooltip: 'Search questions',
                          visualDensity: VisualDensity.compact,
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(
                            minWidth: 34,
                            minHeight: 34,
                          ),
                          style: IconButton.styleFrom(
                            backgroundColor: _searchOpen || isSearching
                                ? JetLagColors.midnightNavy
                                : JetLagColors.trayOffWhite,
                            foregroundColor: _searchOpen || isSearching
                                ? JetLagColors.cardPureWhite
                                : JetLagColors.midnightNavy,
                          ),
                          icon: Icon(
                            _searchOpen ? Icons.search_off : Icons.search,
                            size: 18,
                          ),
                          onPressed: () {
                            setState(() {
                              _searchOpen = !_searchOpen;
                              if (!_searchOpen) {
                                _query = '';
                                _searchController.clear();
                              }
                            });
                          },
                        ),
                        const SizedBox(width: 6),
                        IconButton(
                          tooltip: _detailedScrollView
                              ? 'Switch to sleek grid view'
                              : 'Switch to scrollable detailed view',
                          visualDensity: VisualDensity.compact,
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(
                            minWidth: 34,
                            minHeight: 34,
                          ),
                          style: IconButton.styleFrom(
                            backgroundColor: _detailedScrollView
                                ? JetLagColors.midnightNavy
                                : JetLagColors.trayOffWhite,
                            foregroundColor: _detailedScrollView
                                ? JetLagColors.cardPureWhite
                                : JetLagColors.midnightNavy,
                          ),
                          icon: Icon(
                            _detailedScrollView
                                ? Icons.grid_view_rounded
                                : Icons.view_agenda_outlined,
                            size: 18,
                          ),
                          onPressed: () {
                            setState(() {
                              _detailedScrollView = !_detailedScrollView;
                            });
                          },
                        ),
                        const Spacer(),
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
                            ButtonSegment(
                              value: GameScale.small,
                              label: Text('S'),
                            ),
                            ButtonSegment(
                              value: GameScale.medium,
                              label: Text('M'),
                            ),
                            ButtonSegment(
                              value: GameScale.large,
                              label: Text('L'),
                            ),
                          ],
                          selected: {scale},
                          onSelectionChanged: (sel) {
                            ref.read(referenceScaleProvider.notifier).state =
                                sel.first;
                          },
                        ),
                        const SizedBox(width: 6),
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
                            ButtonSegment(
                              value: UnitSystem.metric,
                              label: Text('KM'),
                            ),
                            ButtonSegment(
                              value: UnitSystem.imperial,
                              label: Text('MI'),
                            ),
                          ],
                          selected: {units},
                          onSelectionChanged: (sel) {
                            ref.read(referenceUnitsProvider.notifier).state =
                                sel.first;
                          },
                        ),
                      ],
                    ),
                    if (_searchOpen) ...[
                      const SizedBox(height: 6),
                      TextField(
                        controller: _searchController,
                        autofocus: true,
                        onChanged: (v) => setState(() => _query = v),
                        decoration: InputDecoration(
                          isDense: true,
                          hintText: 'Search Coastline, Zoo, 5 km...',
                          prefixIcon: const Icon(Icons.search, size: 18),
                          suffixIcon: _query.isEmpty
                              ? null
                              : IconButton(
                                  tooltip: 'Clear search',
                                  icon: const Icon(Icons.close, size: 16),
                                  onPressed: () {
                                    _searchController.clear();
                                    setState(() => _query = '');
                                  },
                                ),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(
                              JetLagRadii.tileRadius,
                            ),
                          ),
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 8,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              Expanded(
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final isWide = constraints.maxWidth >= 960;

                    if (_detailedScrollView) {
                      return _DetailedScrollQuestionsView(
                        allQuestions: catalog.questions,
                        filteredQuestions: filtered,
                        selectedCategory: _detailedCategoryFilter,
                        scale: scale,
                        units: units,
                        onSelectCategory: (cat) {
                          setState(() {
                            _detailedCategoryFilter =
                                _detailedCategoryFilter == cat ? null : cat;
                          });
                        },
                        onTapQuestion: (q) {
                          setState(() => _selectedQuestion = q);
                          _showQuestionDetailModal(context, q, scale, units);
                        },
                      );
                    }

                    if (isSearching) {
                      return Column(
                        children: [
                          JetLagBannerHeader(
                            compact: true,
                            title: 'QUESTION MENU',
                            subtitle:
                                '${filtered.length} matching questions • ${scale.displayName} (${units.jsonValue.toUpperCase()})',
                            color: JetLagColors.menuBannerRed,
                          ),
                          Expanded(
                            child: filtered.isEmpty
                                ? const Center(
                                    child: Text(
                                      'No questions match your search.',
                                    ),
                                  )
                                : GridView.builder(
                                    padding: const EdgeInsets.all(14),
                                    gridDelegate:
                                        SliverGridDelegateWithFixedCrossAxisCount(
                                          crossAxisCount: isWide ? 8 : 5,
                                          crossAxisSpacing: 8,
                                          mainAxisSpacing: 8,
                                          childAspectRatio: 0.72,
                                        ),
                                    itemCount: filtered.length,
                                    itemBuilder: (context, index) {
                                      final q = filtered[index];
                                      return _QuestionSquareTile(
                                        question: q,
                                        scale: scale,
                                        units: units,
                                        showLabel:
                                            q.category != QuestionCategory.radar,
                                        isSelected:
                                            _selectedQuestion?.id == q.id,
                                        onTap: () =>
                                            _handleTileTap(q, scale, units),
                                      );
                                    },
                                  ),
                          ),
                        ],
                      );
                    }

                    if (isWide) {
                      return Column(
                        children: [
                          JetLagBannerHeader(
                            compact: true,
                            title: _selectedQuestion == null
                                ? 'QUESTION MENU'
                                : bannerCategory.displayName,
                            subtitle: _selectedQuestion == null
                                ? '80 Official Questions • ${scale.displayName} (${units.displayName})'
                                : '${bannerCategory.drawCostLabel} • ${scale.displayName} (${units.displayName})',
                            color: _selectedQuestion == null
                                ? JetLagColors.menuBannerRed
                                : bannerCategory.accentColor,
                          ),
                          Expanded(
                            child: SingleChildScrollView(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 18,
                                vertical: 14,
                              ),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Expanded(
                                    flex: 5,
                                    child: _BroadcastCategoryBlock(
                                      category: QuestionCategory.matching,
                                      questions: catalog.questionsForCategory(
                                        QuestionCategory.matching,
                                      ),
                                      columns: 5,
                                      scale: scale,
                                      units: units,
                                      selectedId: _selectedQuestion?.id,
                                      onTapQuestion: (q) =>
                                          _handleTileTap(q, scale, units),
                                    ),
                                  ),
                                  const SizedBox(width: 14),
                                  Expanded(
                                    flex: 5,
                                    child: _BroadcastCategoryBlock(
                                      category: QuestionCategory.measuring,
                                      questions: catalog.questionsForCategory(
                                        QuestionCategory.measuring,
                                      ),
                                      columns: 5,
                                      scale: scale,
                                      units: units,
                                      selectedId: _selectedQuestion?.id,
                                      onTapQuestion: (q) =>
                                          _handleTileTap(q, scale, units),
                                    ),
                                  ),
                                  const SizedBox(width: 14),
                                  Expanded(
                                    flex: 3,
                                    child: _BroadcastCategoryBlock(
                                      category: QuestionCategory.radar,
                                      questions: catalog.questionsForCategory(
                                        QuestionCategory.radar,
                                      ),
                                      columns: 3,
                                      scale: scale,
                                      units: units,
                                      selectedId: _selectedQuestion?.id,
                                      onTapQuestion: (q) =>
                                          _handleTileTap(q, scale, units),
                                    ),
                                  ),
                                  const SizedBox(width: 14),
                                  Expanded(
                                    flex: 4,
                                    child: Column(
                                      children: [
                                        _BroadcastCategoryBlock(
                                          category:
                                              QuestionCategory.thermometer,
                                          questions: catalog
                                              .questionsForCategory(
                                                QuestionCategory.thermometer,
                                              ),
                                          columns: 4,
                                          scale: scale,
                                          units: units,
                                          selectedId: _selectedQuestion?.id,
                                          onTapQuestion: (q) =>
                                              _handleTileTap(q, scale, units),
                                        ),
                                        const SizedBox(height: 12),
                                        _BroadcastCategoryBlock(
                                          category: QuestionCategory.tentacles,
                                          questions: catalog
                                              .questionsForCategory(
                                                QuestionCategory.tentacles,
                                              ),
                                          columns: 4,
                                          scale: scale,
                                          units: units,
                                          selectedId: _selectedQuestion?.id,
                                          onTapQuestion: (q) =>
                                              _handleTileTap(q, scale, units),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 14),
                                  Expanded(
                                    flex: 5,
                                    child: _BroadcastCategoryBlock(
                                      category: QuestionCategory.photos,
                                      questions: catalog.questionsForCategory(
                                        QuestionCategory.photos,
                                      ),
                                      columns: 5,
                                      scale: scale,
                                      units: units,
                                      selectedId: _selectedQuestion?.id,
                                      onTapQuestion: (q) =>
                                          _handleTileTap(q, scale, units),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      );
                    }

                    // Mobile Option A: 1-row 6-category dock + Dynamic Banner + Zero-scroll PageView grid
                    return Column(
                      children: [
                        Container(
                          color: JetLagColors.cardPureWhite,
                          padding: const EdgeInsets.fromLTRB(8, 4, 8, 6),
                          child: Row(
                            children: [
                              for (
                                int i = 0;
                                i < QuestionCategory.values.length;
                                i++
                              )
                                Expanded(
                                  child: _CategoryDockItem(
                                    category: QuestionCategory.values[i],
                                    shortLabel:
                                        _dockShortLabels[QuestionCategory
                                            .values[i]]!,
                                    isActive: i == _activeCategoryIndex,
                                    onTap: () => _selectCategory(i),
                                  ),
                                ),
                            ],
                          ),
                        ),
                        JetLagBannerHeader(
                          compact: true,
                          title: activeCategory.displayName,
                          subtitle:
                              '${activeCategory.drawCostLabel} • ${scale.displayName} (${units.jsonValue.toUpperCase()}) • ${activeCategory == QuestionCategory.photos ? (scale == GameScale.large ? "20 min limit" : "10 min limit") : "5 min limit"}',
                          color: activeCategory.accentColor,
                        ),
                        Expanded(
                          child: PageView.builder(
                            controller: _pageController,
                            itemCount: QuestionCategory.values.length,
                            onPageChanged: (index) {
                              setState(() {
                                _activeCategoryIndex = index;
                              });
                            },
                            itemBuilder: (context, index) {
                              final cat = QuestionCategory.values[index];
                              final catQuestions = catalog.questionsForCategory(
                                cat,
                              );
                              final cols = switch (cat) {
                                QuestionCategory.matching ||
                                QuestionCategory.measuring ||
                                QuestionCategory.photos => 5,
                                QuestionCategory.radar ||
                                QuestionCategory.thermometer ||
                                QuestionCategory.tentacles => 4,
                              };
                              final disabledInSmall =
                                  cat == QuestionCategory.tentacles &&
                                  scale == GameScale.small;

                              return SingleChildScrollView(
                                padding: const EdgeInsets.fromLTRB(
                                  14,
                                  12,
                                  14,
                                  12,
                                ),
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    if (disabledInSmall)
                                      Container(
                                        margin: const EdgeInsets.only(
                                          bottom: 10,
                                        ),
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 10,
                                          vertical: 6,
                                        ),
                                        decoration: BoxDecoration(
                                          color: JetLagColors.tentaclesPurple
                                              .withValues(alpha: 0.14),
                                          borderRadius: BorderRadius.circular(
                                            JetLagRadii.tileRadius,
                                          ),
                                        ),
                                        child: Text(
                                          'Tentacles are disabled in Small games (switch to M or L to enable).',
                                          style: GoogleFonts.plusJakartaSans(
                                            fontSize: 11,
                                            fontWeight: FontWeight.w700,
                                            color: JetLagColors.midnightNavy,
                                          ),
                                        ),
                                      ),
                                    GridView.builder(
                                      shrinkWrap: true,
                                      physics:
                                          const NeverScrollableScrollPhysics(),
                                      gridDelegate:
                                          SliverGridDelegateWithFixedCrossAxisCount(
                                            crossAxisCount: cols,
                                            crossAxisSpacing: 8,
                                            mainAxisSpacing: 8,
                                            childAspectRatio:
                                                cat == QuestionCategory.radar
                                                ? 1.0
                                                : (cols == 5 ? 0.72 : 0.78),
                                          ),
                                      itemCount: catQuestions.length,
                                      itemBuilder: (context, qIndex) {
                                        final q = catQuestions[qIndex];
                                        return _QuestionSquareTile(
                                          question: q,
                                          scale: scale,
                                          units: units,
                                          showLabel:
                                              cat != QuestionCategory.radar,
                                          isSelected:
                                              _selectedQuestion?.id == q.id,
                                          onTap: () =>
                                              _handleTileTap(q, scale, units),
                                        );
                                      },
                                    ),
                                  ],
                                ),
                              );
                            },
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),
              _TapToPreviewBar(
                question: _selectedQuestion,
                scale: scale,
                units: units,
                onOpenDetails: _selectedQuestion == null
                    ? null
                    : () => _showQuestionDetailModal(
                        context,
                        _selectedQuestion!,
                        scale,
                        units,
                      ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _CategoryDockItem extends StatelessWidget {
  const _CategoryDockItem({
    required this.category,
    required this.shortLabel,
    required this.isActive,
    required this.onTap,
  });

  final QuestionCategory category;
  final String shortLabel;
  final bool isActive;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(JetLagRadii.tileRadius),
      child: Opacity(
        opacity: isActive ? 1.0 : 0.48,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 2),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 30,
                height: 30,
                padding: const EdgeInsets.all(5),
                decoration: BoxDecoration(
                  color: category.accentColor,
                  borderRadius: BorderRadius.circular(JetLagRadii.tileRadius),
                  border: isActive
                      ? Border.all(
                          color: JetLagColors.midnightNavy,
                          width: 2,
                        )
                      : null,
                ),
                child: SvgPicture.asset(
                  'assets/icons/questions/${category.jsonValue}.svg',
                ),
              ),
              const SizedBox(height: 3),
              Text(
                shortLabel,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.montserrat(
                  fontSize: 8,
                  fontWeight: isActive ? FontWeight.w900 : FontWeight.w700,
                  color: JetLagColors.midnightNavy,
                ),
              ),
              const SizedBox(height: 2),
              Container(
                height: 2.5,
                width: 22,
                color: isActive ? category.accentColor : Colors.transparent,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BroadcastCategoryBlock extends StatelessWidget {
  const _BroadcastCategoryBlock({
    required this.category,
    required this.questions,
    required this.columns,
    required this.scale,
    required this.units,
    required this.selectedId,
    required this.onTapQuestion,
  });

  final QuestionCategory category;
  final List<QuestionDef> questions;
  final int columns;
  final GameScale scale;
  final UnitSystem units;
  final String? selectedId;
  final ValueChanged<QuestionDef> onTapQuestion;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              width: 30,
              height: 30,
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
                      fontSize: 13,
                      fontWeight: FontWeight.w900,
                      color: JetLagColors.midnightNavy,
                    ),
                  ),
                  Text(
                    category.drawCostLabel,
                    style: GoogleFonts.montserrat(
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      color: JetLagColors.midnightNavy.withValues(alpha: 0.72),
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
            crossAxisCount: columns,
            crossAxisSpacing: 6,
            mainAxisSpacing: 6,
            childAspectRatio: 1,
          ),
          itemCount: questions.length,
          itemBuilder: (context, index) {
            final q = questions[index];
            return _QuestionSquareTile(
              question: q,
              scale: scale,
              units: units,
              isSelected: selectedId == q.id,
              onTap: () => onTapQuestion(q),
            );
          },
        ),
      ],
    );
  }
}

class _QuestionSquareTile extends StatelessWidget {
  const _QuestionSquareTile({
    required this.question,
    required this.scale,
    required this.units,
    required this.isSelected,
    required this.onTap,
    this.showLabel = false,
  });

  final QuestionDef question;
  final GameScale scale;
  final UnitSystem units;
  final bool isSelected;
  final VoidCallback onTap;
  final bool showLabel;

  @override
  Widget build(BuildContext context) {
    final available = question.isAvailableIn(scale);
    final cat = question.category;
    final dist = question.displayDistance(units);

    Widget tileBody;
    if (cat == QuestionCategory.radar) {
      final label = (dist ?? '').toLowerCase().contains('choose')
          ? '????'
          : (dist ?? '');
      tileBody = Center(
        child: Padding(
          padding: const EdgeInsets.all(4),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              label,
              style: GoogleFonts.montserrat(
                fontSize: 13,
                fontWeight: FontWeight.w900,
                color: JetLagColors.cardPureWhite,
              ),
            ),
          ),
        ),
      );
    } else if (cat == QuestionCategory.thermometer ||
        cat == QuestionCategory.tentacles) {
      tileBody = Padding(
        padding: const EdgeInsets.fromLTRB(5, 6, 5, 4),
        child: Column(
          children: [
            Expanded(child: SvgPicture.asset(question.iconAsset)),
            const SizedBox(height: 2),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                (dist ?? '').replaceAll('miles', 'mi').replaceAll('mile', 'mi'),
                style: GoogleFonts.montserrat(
                  fontSize: 9.5,
                  fontWeight: FontWeight.w800,
                  color: JetLagColors.cardPureWhite,
                ),
              ),
            ),
          ],
        ),
      );
    } else if (cat == QuestionCategory.measuring) {
      tileBody = Stack(
        fit: StackFit.expand,
        children: [
          Padding(
            padding: const EdgeInsets.all(9),
            child: SvgPicture.asset(question.iconAsset),
          ),
          const Positioned(
            right: 3,
            bottom: 3,
            child: Icon(
              Icons.location_on,
              size: 11,
              color: JetLagColors.cardPureWhite,
            ),
          ),
        ],
      );
    } else {
      tileBody = Padding(
        padding: const EdgeInsets.all(9),
        child: SvgPicture.asset(question.iconAsset),
      );
    }

    final square = Material(
      color: cat.accentColor,
      borderRadius: BorderRadius.circular(JetLagRadii.tileRadius),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(JetLagRadii.tileRadius),
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(JetLagRadii.tileRadius),
            border: isSelected
                ? Border.all(
                    color: JetLagColors.midnightNavy,
                    width: 2.5,
                  )
                : null,
          ),
          child: tileBody,
        ),
      ),
    );

    return Tooltip(
      message: question.resolvedTitle(units),
      child: Opacity(
        opacity: available ? 1.0 : 0.34,
        child: !showLabel
            ? square
            : InkWell(
                onTap: onTap,
                borderRadius: BorderRadius.circular(JetLagRadii.tileRadius),
                child: Column(
                  children: [
                    AspectRatio(aspectRatio: 1, child: square),
                    const SizedBox(height: 3),
                    Expanded(
                      child: Align(
                        alignment: Alignment.topCenter,
                        child: Text(
                          question.resolvedTitle(units),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.center,
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 9,
                            height: 1.08,
                            fontWeight: FontWeight.w700,
                            color: JetLagColors.midnightNavy,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
      ),
    );
  }
}

/// Optional scrollable, detailed Question Menu list toggled from the utility bar.
class _DetailedScrollQuestionsView extends StatelessWidget {
  const _DetailedScrollQuestionsView({
    required this.allQuestions,
    required this.filteredQuestions,
    required this.selectedCategory,
    required this.scale,
    required this.units,
    required this.onSelectCategory,
    required this.onTapQuestion,
  });

  final List<QuestionDef> allQuestions;
  final List<QuestionDef> filteredQuestions;
  final QuestionCategory? selectedCategory;
  final GameScale scale;
  final UnitSystem units;
  final ValueChanged<QuestionCategory?> onSelectCategory;
  final ValueChanged<QuestionDef> onTapQuestion;

  @override
  Widget build(BuildContext context) {
    final visible = selectedCategory == null
        ? filteredQuestions
        : filteredQuestions
              .where((q) => q.category == selectedCategory)
              .toList();

    final catsToShow = selectedCategory != null
        ? <QuestionCategory>[selectedCategory!]
        : QuestionCategory.values;

    return Column(
      children: [
        JetLagBannerHeader(
          compact: true,
          title: 'QUESTION MENU',
          subtitle:
              '${visible.length} of ${allQuestions.length} Questions • Scrollable Detailed View',
          color: JetLagColors.menuBannerRed,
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
                  label: Text('ALL (${allQuestions.length})'),
                  selected: selectedCategory == null,
                  onSelected: (_) => onSelectCategory(null),
                ),
              ),
              for (final cat in QuestionCategory.values)
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: ChoiceChip(
                    label: Text(
                      '${cat.displayName} (${allQuestions.where((q) => q.category == cat).length})',
                    ),
                    selected: selectedCategory == cat,
                    onSelected: (_) => onSelectCategory(cat),
                  ),
                ),
            ],
          ),
        ),
        const Divider(height: 1),
        Expanded(
          child: visible.isEmpty
              ? const Center(child: Text('No questions match your filter.'))
              : ListView(
                  padding: const EdgeInsets.all(14),
                  children: [
                    for (final cat in catsToShow)
                      if (visible.any((q) => q.category == cat)) ...[
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8, top: 4),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Text(
                                    cat.displayName,
                                    style: GoogleFonts.montserrat(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w900,
                                      color: JetLagColors.midnightNavy,
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    cat.drawCostLabel,
                                    style: GoogleFonts.montserrat(
                                      fontSize: 10,
                                      fontWeight: FontWeight.w700,
                                      color: JetLagColors.midnightNavy.withValues(
                                        alpha: 0.65,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 4),
                              Container(height: 2.5, color: cat.accentColor),
                            ],
                          ),
                        ),
                        for (final q in visible.where((q) => q.category == cat))
                          Card(
                            margin: const EdgeInsets.only(bottom: 8),
                            clipBehavior: Clip.antiAlias,
                            child: InkWell(
                              onTap: () => onTapQuestion(q),
                              child: Opacity(
                                opacity: q.isAvailableIn(scale) ? 1.0 : 0.48,
                                child: Padding(
                                  padding: const EdgeInsets.all(10),
                                  child: Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      SizedBox(
                                        width: 44,
                                        height: 44,
                                        child: _QuestionSquareTile(
                                          question: q,
                                          scale: scale,
                                          units: units,
                                          isSelected: false,
                                          onTap: () => onTapQuestion(q),
                                        ),
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              q.resolvedTitle(units),
                                              style: GoogleFonts.montserrat(
                                                fontSize: 13,
                                                fontWeight: FontWeight.w800,
                                                color:
                                                    JetLagColors.midnightNavy,
                                              ),
                                            ),
                                            const SizedBox(height: 2),
                                            Text(
                                              q.resolvedPrompt(scale, units),
                                              maxLines: 2,
                                              overflow: TextOverflow.ellipsis,
                                              style: Theme.of(context)
                                                  .textTheme
                                                  .bodySmall
                                                  ?.copyWith(
                                                    color: JetLagColors
                                                        .midnightNavy
                                                        .withValues(alpha: 0.8),
                                                  ),
                                            ),
                                            const SizedBox(height: 4),
                                            Text(
                                              '${q.subcategory} • ${q.timeLimitMinutes(scale)}m limit${q.isAvailableIn(scale) ? "" : " • Not in ${scale.displayName}"}',
                                              style: GoogleFonts.montserrat(
                                                fontSize: 9.5,
                                                fontWeight: FontWeight.w700,
                                                color: JetLagColors.midnightNavy
                                                    .withValues(alpha: 0.58),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                        const SizedBox(height: 8),
                      ],
                  ],
                ),
        ),
      ],
    );
  }
}

class _TapToPreviewBar extends StatelessWidget {
  const _TapToPreviewBar({
    required this.question,
    required this.scale,
    required this.units,
    required this.onOpenDetails,
  });

  final QuestionDef? question;
  final GameScale scale;
  final UnitSystem units;
  final VoidCallback? onOpenDetails;

  @override
  Widget build(BuildContext context) {
    final q = question;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: JetLagColors.cardPureWhite,
        border: Border(
          top: BorderSide(
            color: JetLagColors.midnightNavy.withValues(alpha: 0.14),
          ),
        ),
      ),
      child: q == null
          ? Row(
              children: [
                Icon(
                  Icons.touch_app_outlined,
                  size: 18,
                  color: JetLagColors.midnightNavy.withValues(alpha: 0.65),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Tap any question tile to preview • Tap again or press Details for rules',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: JetLagColors.midnightNavy.withValues(alpha: 0.72),
                    ),
                  ),
                ),
              ],
            )
          : Row(
              children: [
                Container(
                  width: 34,
                  height: 34,
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: q.category.accentColor,
                    borderRadius: BorderRadius.circular(JetLagRadii.tileRadius),
                  ),
                  child: SvgPicture.asset(q.iconAsset),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        '${q.category.displayName} — ${q.resolvedTitle(units)}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.montserrat(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          color: JetLagColors.midnightNavy,
                        ),
                      ),
                      Text(
                        q.resolvedPrompt(scale, units),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: JetLagColors.midnightNavy.withValues(
                            alpha: 0.72,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                FilledButton(
                  onPressed: onOpenDetails,
                  style: FilledButton.styleFrom(
                    backgroundColor: JetLagColors.midnightNavy,
                    foregroundColor: JetLagColors.cardPureWhite,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    minimumSize: Size.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(
                        JetLagRadii.tileRadius,
                      ),
                    ),
                  ),
                  child: Text(
                    'DETAILS',
                    style: GoogleFonts.montserrat(
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.6,
                    ),
                  ),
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
