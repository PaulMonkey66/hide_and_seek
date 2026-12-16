import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

import '../../../app/design_tokens.dart';
import '../../../core/models/game_session.dart' as session_models;
import '../../../core/models/question_def.dart';
import '../../../core/models/round_question.dart';
import '../../../core/models/round_state.dart';
import '../../../core/models/transit_data.dart';
import '../../../core/widgets/jetlag_hud/placeholder_card.dart';
import '../../reference/reference_repository.dart';
import '../state/round_state_provider.dart';
import 'ask_question_sheet.dart';
import 'hider_answer_sheet.dart';
import 'photo_vault_sheet.dart';
import 'question_repository.dart';

/// Launches the live Step 14 Investigation Book (Question Menu + Asked Log + Photo Vault).
Future<void> openInvestigationBookScreen(
  BuildContext context, {
  required session_models.GameSession session,
  required RoundState round,
  required session_models.PlayerRole effectiveRole,
  required bool isDevHost,
  LatLng? liveSeekerLatLng,
  List<TransitHub> remainingStations = const <TransitHub>[],
  int initialTabIndex = 0,
}) {
  return Navigator.of(context).push<void>(
    MaterialPageRoute<void>(
      builder: (_) => InvestigationBookScreen(
        session: session,
        round: round,
        effectiveRole: effectiveRole,
        isDevHost: isDevHost,
        liveSeekerLatLng: liveSeekerLatLng,
        remainingStations: remainingStations,
        initialTabIndex: initialTabIndex,
      ),
    ),
  );
}

/// Live Q&A Investigation Book styled after `Reference Images/Question Overview.png`.
class InvestigationBookScreen extends ConsumerStatefulWidget {
  const InvestigationBookScreen({
    super.key,
    required this.session,
    required this.round,
    required this.effectiveRole,
    required this.isDevHost,
    this.liveSeekerLatLng,
    this.remainingStations = const <TransitHub>[],
    this.initialTabIndex = 0,
  });

  final session_models.GameSession session;
  final RoundState round;
  final session_models.PlayerRole effectiveRole;
  final bool isDevHost;
  final LatLng? liveSeekerLatLng;
  final List<TransitHub> remainingStations;
  final int initialTabIndex;

  @override
  ConsumerState<InvestigationBookScreen> createState() =>
      _InvestigationBookScreenState();
}

class _InvestigationBookScreenState
    extends ConsumerState<InvestigationBookScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  late final PageController _pageController;
  int _activeCategoryIndex = 0;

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
    _tabController = TabController(
      length: 2,
      vsync: this,
      initialIndex: widget.initialTabIndex.clamp(0, 1),
    );
    _pageController = PageController(initialPage: 0);
  }

  @override
  void dispose() {
    _tabController.dispose();
    _pageController.dispose();
    super.dispose();
  }

  void _selectCategory(int index) {
    setState(() => _activeCategoryIndex = index);
    if (_pageController.hasClients) {
      _pageController.animateToPage(
        index,
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final roundId = widget.session.effectiveRoundId;
    final catalogAsync = ref.watch(gameCatalogProvider);
    final questionsAsync = ref.watch(
      roundQuestionsProvider((gameId: widget.session.gameId, roundId: roundId)),
    );
    final liveRound =
        ref
            .watch(
              roundStateProvider((
                gameId: widget.session.gameId,
                roundId: roundId,
              )),
            )
            .valueOrNull ??
        widget.round;

    final questions = questionsAsync.valueOrNull ?? const <RoundQuestion>[];
    final isRoundLiveForQuestions =
        widget.session.status != session_models.GameStatus.abandoned &&
        widget.session.status != session_models.GameStatus.completed &&
        (liveRound.phase == RoundPhase.seeking ||
            liveRound.phase == RoundPhase.endgame);
    RoundQuestion? activePending;
    if (isRoundLiveForQuestions) {
      for (final q in questions) {
        if (q.isPending) {
          activePending = q;
          break;
        }
      }
    }

    final askCounts = <String, int>{};
    for (final q in questions) {
      if (q.status != RoundQuestionStatus.vetoed &&
          q.status != RoundQuestionStatus.cancelled) {
        askCounts[q.questionDefId] = (askCounts[q.questionDefId] ?? 0) + 1;
      }
    }

    final isHider = widget.effectiveRole == session_models.PlayerRole.hider;
    final canAsk =
        liveRound.phase == RoundPhase.seeking &&
        !liveRound.isPaused &&
        activePending == null &&
        (!isHider || widget.isDevHost);

    final catalogScale = toCatalogScale(widget.session.scale);
    final catalogUnits = toCatalogUnits(widget.session.unitSystem);

    final serverOffsetMs =
        ref.watch(serverClockOffsetProvider).valueOrNull ?? 0;
    final localNowMs =
        ref.watch(clockTickEpochMsProvider).valueOrNull ??
        DateTime.now().millisecondsSinceEpoch;
    final serverNowMs = localNowMs + serverOffsetMs;

    return Scaffold(
      backgroundColor: JetLagColors.trayOffWhite,
      appBar: AppBar(
        title: Text('Investigation Book • ${widget.session.roomCode}'),
        actions: [
          if (isHider || widget.isDevHost)
            IconButton(
              tooltip: 'Pre-Taken Photo Vault',
              onPressed: () => showPhotoVaultSheet(
                context,
                gameId: widget.session.gameId,
                roundId: roundId,
              ),
              icon: const Icon(Icons.collections_bookmark_outlined),
            ),
        ],
        bottom: TabBar(
          controller: _tabController,
          indicatorColor: JetLagColors.warmMarigold,
          labelColor: JetLagColors.cardPureWhite,
          unselectedLabelColor: JetLagColors.cardPureWhite.withValues(
            alpha: 0.7,
          ),
          labelStyle: GoogleFonts.montserrat(
            fontSize: 11,
            fontWeight: FontWeight.w800,
            letterSpacing: 0.6,
          ),
          tabs: [
            const Tab(text: 'QUESTION MENU'),
            Tab(text: 'ASKED LOG (${questions.length})'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          catalogAsync.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (err, _) => Center(child: Text('Error loading book: $err')),
            data: (catalog) {
              return Column(
                children: [
                  JetLagBannerHeader(
                    compact: true,
                    title: 'QUESTION MENU',
                    subtitle:
                        '${catalogScale.displayName} • ${catalogUnits.displayName} • ${widget.session.answeringPolicy.defaultMode.label}',
                    color: JetLagColors.menuBannerRed,
                  ),
                  if (activePending != null)
                    Container(
                      margin: const EdgeInsets.fromLTRB(12, 8, 12, 0),
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: activePending.isOverdue(serverNowMs)
                            ? JetLagColors.signalRed.withValues(alpha: 0.14)
                            : JetLagColors.warmMarigold.withValues(alpha: 0.24),
                        borderRadius: BorderRadius.circular(
                          JetLagRadii.tileRadius,
                        ),
                        border: Border.all(
                          color: activePending.isOverdue(serverNowMs)
                              ? JetLagColors.signalRed
                              : JetLagColors.warmMarigold,
                        ),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.lock_clock,
                            size: 18,
                            color: JetLagColors.midnightNavy,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              '1 QUESTION AT A TIME: ${activePending.title} (${activePending.isOverdue(serverNowMs) ? "OVERDUE" : activePending.formattedRemaining(serverNowMs)})',
                              style: const TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                          if (isHider || widget.isDevHost)
                            FilledButton(
                              onPressed: () => showHiderAnswerSheet(
                                context,
                                gameId: widget.session.gameId,
                                question: activePending!,
                              ),
                              style: FilledButton.styleFrom(
                                visualDensity: VisualDensity.compact,
                                backgroundColor: JetLagColors.midnightNavy,
                              ),
                              child: const Text('Answer'),
                            ),
                        ],
                      ),
                    )
                  else if (liveRound.phase != RoundPhase.seeking)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
                      child: Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: JetLagColors.cardPureWhite,
                          borderRadius: BorderRadius.circular(
                            JetLagRadii.tileRadius,
                          ),
                        ),
                        child: Text(
                          'Current Phase: ${liveRound.phase.label}. Questions can be asked once Seeking starts.',
                          style: const TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  const SizedBox(height: 8),
                  // Category icon dock
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    child: Row(
                      children: [
                        for (
                          var i = 0;
                          i < QuestionCategory.values.length;
                          i++
                        ) ...[
                          Expanded(
                            child: InkWell(
                              onTap: () => _selectCategory(i),
                              borderRadius: BorderRadius.circular(
                                JetLagRadii.tileRadius,
                              ),
                              child: Container(
                                padding: const EdgeInsets.symmetric(vertical: 7),
                                decoration: BoxDecoration(
                                  color: _activeCategoryIndex == i
                                      ? QuestionCategory.values[i].accentColor
                                      : JetLagColors.cardPureWhite,
                                  borderRadius: BorderRadius.circular(
                                    JetLagRadii.tileRadius,
                                  ),
                                  border: Border.all(
                                    color: QuestionCategory
                                        .values[i]
                                        .accentColor
                                        .withValues(alpha: 0.45),
                                  ),
                                ),
                                child: Text(
                                  _dockShortLabels[QuestionCategory.values[i]]!,
                                  textAlign: TextAlign.center,
                                  style: GoogleFonts.montserrat(
                                    fontSize: 9,
                                    fontWeight: FontWeight.w800,
                                    color: _activeCategoryIndex == i
                                        ? (QuestionCategory.values[i] ==
                                                  QuestionCategory.thermometer
                                              ? JetLagColors.midnightNavy
                                              : JetLagColors.cardPureWhite)
                                        : JetLagColors.midnightNavy,
                                  ),
                                ),
                              ),
                            ),
                          ),
                          if (i < QuestionCategory.values.length - 1)
                            const SizedBox(width: 4),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),
                  Expanded(
                    child: PageView.builder(
                      controller: _pageController,
                      onPageChanged: (idx) =>
                          setState(() => _activeCategoryIndex = idx),
                      itemCount: QuestionCategory.values.length,
                      itemBuilder: (context, catIdx) {
                        final cat = QuestionCategory.values[catIdx];
                        final catQuestions = catalog.questionsForCategory(cat);
                        return Column(
                          children: [
                            Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                              ),
                              child: Row(
                                children: [
                                  Text(
                                    cat.displayName,
                                    style: GoogleFonts.montserrat(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w800,
                                      color: JetLagColors.midnightNavy,
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    cat.drawCostLabel,
                                    style: GoogleFonts.montserrat(
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w700,
                                      color: JetLagColors.midnightNavy.withValues(
                                        alpha: 0.65,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 8),
                            Expanded(
                              child: GridView.builder(
                                padding: const EdgeInsets.fromLTRB(
                                  12,
                                  0,
                                  12,
                                  16,
                                ),
                                gridDelegate:
                                    const SliverGridDelegateWithMaxCrossAxisExtent(
                                      maxCrossAxisExtent: 108,
                                      crossAxisSpacing: 8,
                                      mainAxisSpacing: 8,
                                      childAspectRatio: 0.78,
                                    ),
                                itemCount: catQuestions.length,
                                itemBuilder: (context, idx) {
                                  final qDef = catQuestions[idx];
                                  final available = qDef.isAvailableIn(
                                    catalogScale,
                                  );
                                  final askedCount = askCounts[qDef.id] ?? 0;
                                  return _LiveQuestionTile(
                                    def: qDef,
                                    units: catalogUnits,
                                    availableInScale: available,
                                    askedCount: askedCount,
                                    onTap: !available
                                        ? null
                                        : () async {
                                            final asked =
                                                await showAskQuestionSheet(
                                                  context,
                                                  session: widget.session,
                                                  roundId: roundId,
                                                  def: qDef,
                                                  askCountForDef: askedCount,
                                                  canAsk: canAsk,
                                                  isDevMode: widget.isDevHost,
                                                  liveSeekerLatLng:
                                                      widget.liveSeekerLatLng,
                                                  remainingStations:
                                                      widget.remainingStations,
                                                );
                                            if (asked == true &&
                                                context.mounted) {
                                              Navigator.of(context).pop();
                                            }
                                          },
                                  );
                                },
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
          ),
          questions.isEmpty
              ? const Center(
                  child: Text(
                    'No questions asked yet in this round.',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                  ),
                )
              : ListView.separated(
                  padding: const EdgeInsets.all(12),
                  itemCount: questions.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                  itemBuilder: (context, index) {
                    final item = questions[index];
                    return Card(
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 7,
                                    vertical: 3,
                                  ),
                                  decoration: BoxDecoration(
                                    color: item.category.accentColor,
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                  child: Text(
                                    '${item.category.displayName} • ${item.askCountForDef}×',
                                    style: GoogleFonts.montserrat(
                                      fontSize: 9.5,
                                      fontWeight: FontWeight.w800,
                                      color:
                                          item.category ==
                                              QuestionCategory.thermometer
                                          ? JetLagColors.midnightNavy
                                          : JetLagColors.cardPureWhite,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 6,
                                    vertical: 3,
                                  ),
                                  decoration: BoxDecoration(
                                    color: item.isLate
                                        ? JetLagColors.signalRed
                                        : JetLagColors.trayOffWhite,
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                  child: Text(
                                    item.isLate
                                        ? 'LATE (0 CARDS)'
                                        : item.status.badgeLabel,
                                    style: GoogleFonts.montserrat(
                                      fontSize: 9,
                                      fontWeight: FontWeight.w800,
                                      color: item.isLate
                                          ? JetLagColors.cardPureWhite
                                          : JetLagColors.midnightNavy,
                                    ),
                                  ),
                                ),
                                const Spacer(),
                                if (isRoundLiveForQuestions &&
                                    item.isPending &&
                                    (isHider || widget.isDevHost))
                                  TextButton(
                                    onPressed: () => showHiderAnswerSheet(
                                      context,
                                      gameId: widget.session.gameId,
                                      question: item,
                                    ),
                                    child: const Text('Answer'),
                                  ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Text(
                              item.title,
                              style: const TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              item.promptText,
                              style: const TextStyle(fontSize: 12),
                            ),
                            if (item.answerValue != null) ...[
                              const SizedBox(height: 6),
                              Text(
                                'Answer: ${item.answerValue}',
                                style: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w800,
                                  color: JetLagColors.measuringGreen,
                                ),
                              ),
                            ],
                            if (item.answerNote != null &&
                                item.answerNote!.isNotEmpty)
                              Text(
                                'Note: ${item.answerNote}',
                                style: const TextStyle(fontSize: 11.5),
                              ),
                            if (item.photoUrl != null) ...[
                              const SizedBox(height: 8),
                              GestureDetector(
                                onTap: () => showDialog<void>(
                                  context: context,
                                  builder: (dCtx) => Dialog(
                                    child: InteractiveViewer(
                                      child: Image.network(
                                        item.photoUrl!,
                                        errorBuilder: (_, _, _) => const Padding(
                                          padding: EdgeInsets.all(24),
                                          child: Text('Unable to load photo.'),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(6),
                                  child: SizedBox(
                                    height: 140,
                                    width: double.infinity,
                                    child: Image.network(
                                      item.photoUrl!,
                                      fit: BoxFit.cover,
                                      errorBuilder: (_, _, _) => Container(
                                        color: JetLagColors.trayOffWhite,
                                        alignment: Alignment.center,
                                        child: const Text('Photo attached'),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ],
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

class _LiveQuestionTile extends StatelessWidget {
  const _LiveQuestionTile({
    required this.def,
    required this.units,
    required this.availableInScale,
    required this.askedCount,
    this.onTap,
  });

  final QuestionDef def;
  final UnitSystem units;
  final bool availableInScale;
  final int askedCount;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final color = def.category.accentColor;
    final fg = def.category == QuestionCategory.thermometer
        ? JetLagColors.midnightNavy
        : JetLagColors.cardPureWhite;

    return Opacity(
      opacity: availableInScale ? 1.0 : 0.36,
      child: Material(
        color: color,
        borderRadius: BorderRadius.circular(JetLagRadii.tileRadius),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(JetLagRadii.tileRadius),
          child: Stack(
            children: [
              LayoutBuilder(
                builder: (context, constraints) {
                  final iconSize = (constraints.maxWidth * 0.36).clamp(
                    24.0,
                    34.0,
                  );
                  final labelSize = (constraints.maxWidth * 0.095).clamp(
                    8.5,
                    10.5,
                  );
                  return Padding(
                    padding: const EdgeInsets.all(6),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Expanded(
                          child: Center(
                            child: SvgPicture.asset(
                              def.iconAsset,
                              width: iconSize,
                              height: iconSize,
                              colorFilter: ColorFilter.mode(fg, BlendMode.srcIn),
                              placeholderBuilder: (_) => Icon(
                                Icons.help_outline,
                                color: fg,
                                size: (iconSize - 2).clamp(22.0, 32.0),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          def.resolvedTitle(units),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.center,
                          style: GoogleFonts.montserrat(
                            fontSize: labelSize,
                            height: 1.1,
                            fontWeight: FontWeight.w800,
                            color: fg,
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
              if (askedCount > 0)
                Positioned(
                  top: 4,
                  right: 4,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 4,
                      vertical: 1.5,
                    ),
                    decoration: BoxDecoration(
                      color: JetLagColors.midnightNavy,
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Text(
                      '$askedCount×',
                      style: GoogleFonts.montserrat(
                        fontSize: 8,
                        fontWeight: FontWeight.w800,
                        color: JetLagColors.cardPureWhite,
                      ),
                    ),
                  ),
                ),
              if (!availableInScale)
                Positioned(
                  top: 4,
                  left: 4,
                  child: Icon(Icons.lock_outline, size: 12, color: fg),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
