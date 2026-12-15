import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../app/design_tokens.dart';
import '../../core/models/card_pack.dart';
import '../../core/widgets/jetlag_hud/placeholder_card.dart';
import '../auth/auth_provider.dart';
import '../reference/reference_repository.dart';
import 'card_pack_repository.dart';

/// Displays the signed-in player's saved Card Packs plus starter templates.
class CardPackListScreen extends ConsumerWidget {
  const CardPackListScreen({
    super.key,
    this.showScaffoldAppBar = true,
    this.editRoute = '/play/card-packs/edit',
  });

  final bool showScaffoldAppBar;
  final String editRoute;

  Future<void> _createFromTemplate(
    BuildContext context,
    WidgetRef ref, {
    required bool includeExpansion1,
  }) async {
    final uid = ref.read(authControllerProvider).profile?.uid ?? '';
    if (uid.isEmpty) return;

    final catalog = await ref.read(gameCatalogProvider.future);
    if (!context.mounted) return;

    final starter = includeExpansion1
        ? CardPack.baseAndExpansion1(ownerUid: uid, catalog: catalog)
        : CardPack.standardBase(ownerUid: uid, catalog: catalog);

    await context.push(editRoute, extra: starter);
  }

  Future<void> _confirmDelete(
    BuildContext context,
    WidgetRef ref,
    CardPack pack,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Delete Card Pack?'),
          content: Text('Delete "${pack.name}" from Firestore permanently?'),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('CANCEL'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(true),
              style: FilledButton.styleFrom(
                backgroundColor: JetLagColors.signalRed,
              ),
              child: const Text('DELETE'),
            ),
          ],
        );
      },
    );

    if (confirmed != true || !context.mounted) return;
    try {
      await ref.read(cardPackRepositoryProvider).deletePack(pack.id);
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Deleted "${pack.name}".')));
      }
    } catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to delete pack: $error')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final packsAsync = ref.watch(userCardPacksProvider);
    final uid = ref.watch(
      authControllerProvider.select((s) => s.profile?.uid ?? ''),
    );

    final body = Column(
      children: [
        const JetLagBannerHeader(
          compact: true,
          title: 'CARD PACK BUILDER',
          subtitle:
              'Base (100) ± Expansion 1 (80) • Custom Cards • Synced via Firestore',
          color: JetLagColors.expansionPurple,
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          child: Wrap(
            spacing: 10,
            runSpacing: 8,
            children: [
              FilledButton.icon(
                onPressed: () => _createFromTemplate(
                  context,
                  ref,
                  includeExpansion1: false,
                ),
                style: FilledButton.styleFrom(
                  backgroundColor: JetLagColors.midnightNavy,
                  foregroundColor: JetLagColors.cardPureWhite,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(JetLagRadii.tileRadius),
                  ),
                ),
                icon: const Icon(Icons.add, size: 18),
                label: Text(
                  'STANDARD BASE GAME (100)',
                  style: GoogleFonts.montserrat(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              FilledButton.icon(
                onPressed: () => _createFromTemplate(
                  context,
                  ref,
                  includeExpansion1: true,
                ),
                style: FilledButton.styleFrom(
                  backgroundColor: JetLagColors.expansionPurple,
                  foregroundColor: JetLagColors.cardPureWhite,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(JetLagRadii.tileRadius),
                  ),
                ),
                icon: const Icon(Icons.auto_awesome, size: 18),
                label: Text(
                  'BASE + EXPANSION 1 (180)',
                  style: GoogleFonts.montserrat(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: packsAsync.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (err, _) =>
                Center(child: Text('Failed to load card packs: $err')),
            data: (packs) {
              if (packs.isEmpty) {
                return ListView(
                  padding: const EdgeInsets.all(16),
                  children: const [
                    StepPlaceholderCard(
                      title: 'No saved card packs yet',
                      description:
                          'Choose a starter template above ("Standard Base Game (100)" or "Base + Expansion 1 (180)") to customize cards, hide curses, edit Move/Time Trap rules, and save to Firestore.',
                      stepBadge: 'Step 4 Ready',
                      accentColor: JetLagColors.expansionPurple,
                      icon: Icons.style_outlined,
                    ),
                    StepPlaceholderCard(
                      title: 'Live Lobby Pack Attachment',
                      description:
                          'Saved Card Packs will attach directly to Metro Vancouver multiplayer game rooms in Step 10.',
                      stepBadge: 'Coming in Step 10',
                      accentColor: JetLagColors.midnightNavy,
                      icon: Icons.groups_2_outlined,
                    ),
                  ],
                );
              }

              return ListView.builder(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
                itemCount: packs.length + 1,
                itemBuilder: (context, index) {
                  if (index == packs.length) {
                    return const Padding(
                      padding: EdgeInsets.only(top: 4),
                      child: StepPlaceholderCard(
                        title: 'Live Lobby Pack Attachment',
                        description:
                            'Saved Card Packs will attach directly to Metro Vancouver multiplayer game rooms in Step 10.',
                        stepBadge: 'Coming in Step 10',
                        accentColor: JetLagColors.midnightNavy,
                        icon: Icons.groups_2_outlined,
                      ),
                    );
                  }

                  final pack = packs[index];
                  final balance = pack.balance;
                  return Card(
                    margin: const EdgeInsets.only(bottom: 12),
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  pack.name,
                                  style: GoogleFonts.montserrat(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w800,
                                    color: JetLagColors.midnightNavy,
                                  ),
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: JetLagColors.midnightNavy,
                                  borderRadius: BorderRadius.circular(
                                    JetLagRadii.tileRadius,
                                  ),
                                ),
                                child: Text(
                                  '${pack.totalCardCount} CARDS',
                                  style: GoogleFonts.montserrat(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w800,
                                    color: JetLagColors.cardPureWhite,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Wrap(
                            spacing: 6,
                            runSpacing: 4,
                            children: [
                              if (pack.includeBase)
                                const _PackMiniPill(
                                  label: 'BASE GAME',
                                  color: JetLagColors.midnightNavy,
                                ),
                              if (pack.includeExpansion1)
                                const _PackMiniPill(
                                  label: 'EXPANSION 1',
                                  color: JetLagColors.expansionPurple,
                                ),
                              if (pack.customCardCount > 0)
                                _PackMiniPill(
                                  label: '+${pack.customCardCount} CUSTOM',
                                  color: JetLagColors.measuringGreen,
                                ),
                              _PackMiniPill(
                                label:
                                    'TIME TRAP +${pack.cardRulesConfig.timeTrapPerHourMin}m/hr',
                                color: JetLagColors.sunsetOrange,
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          DeckBalanceBar(balance: balance, compact: true),
                          const SizedBox(height: 10),
                          Wrap(
                            spacing: 8,
                            runSpacing: 6,
                            children: [
                              FilledButton.icon(
                                onPressed: () =>
                                    context.push(editRoute, extra: pack),
                                style: FilledButton.styleFrom(
                                  backgroundColor: JetLagColors.midnightNavy,
                                  foregroundColor: JetLagColors.cardPureWhite,
                                  visualDensity: VisualDensity.compact,
                                ),
                                icon: const Icon(Icons.edit_outlined, size: 16),
                                label: const Text('EDIT'),
                              ),
                              OutlinedButton.icon(
                                onPressed: uid.isEmpty
                                    ? null
                                    : () async {
                                        try {
                                          await ref
                                              .read(cardPackRepositoryProvider)
                                              .duplicatePack(
                                                pack,
                                                ownerUid: uid,
                                              );
                                          if (context.mounted) {
                                            ScaffoldMessenger.of(
                                              context,
                                            ).showSnackBar(
                                              SnackBar(
                                                content: Text(
                                                  'Duplicated "${pack.name}".',
                                                ),
                                              ),
                                            );
                                          }
                                        } catch (err) {
                                          if (context.mounted) {
                                            ScaffoldMessenger.of(
                                              context,
                                            ).showSnackBar(
                                              SnackBar(
                                                content: Text(
                                                  'Duplicate failed: $err',
                                                ),
                                              ),
                                            );
                                          }
                                        }
                                      },
                                style: OutlinedButton.styleFrom(
                                  visualDensity: VisualDensity.compact,
                                ),
                                icon: const Icon(Icons.copy_outlined, size: 16),
                                label: const Text('DUPLICATE'),
                              ),
                              TextButton.icon(
                                onPressed: () =>
                                    _confirmDelete(context, ref, pack),
                                style: TextButton.styleFrom(
                                  foregroundColor: JetLagColors.signalRed,
                                  visualDensity: VisualDensity.compact,
                                ),
                                icon: const Icon(
                                  Icons.delete_outline,
                                  size: 16,
                                ),
                                label: const Text('DELETE'),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  );
                },
              );
            },
          ),
        ),
      ],
    );

    if (!showScaffoldAppBar) return body;

    return Scaffold(
      appBar: AppBar(title: const Text('CUSTOM CARD PACKS')),
      body: body,
    );
  }
}

/// Visualizes deck composition vs. the official 50% / 25% / 25% guideline.
class DeckBalanceBar extends StatelessWidget {
  const DeckBalanceBar({
    super.key,
    required this.balance,
    this.compact = false,
  });

  final DeckBalanceBreakdown balance;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final tbFlex = balance.timeBonusCount;
    final puFlex = balance.powerUpCount;
    final curseFlex = balance.curseCount;
    final hasCards = balance.totalCards > 0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(JetLagRadii.tileRadius),
          child: SizedBox(
            height: compact ? 8 : 11,
            child: !hasCards
                ? Container(color: JetLagColors.mapOutOfPlayLand)
                : Row(
                    children: [
                      if (tbFlex > 0)
                        Expanded(
                          flex: tbFlex,
                          child: Container(color: JetLagColors.warmMarigold),
                        ),
                      if (puFlex > 0)
                        Expanded(
                          flex: puFlex,
                          child: Container(color: JetLagColors.midnightNavy),
                        ),
                      if (curseFlex > 0)
                        Expanded(
                          flex: curseFlex,
                          child: Container(color: JetLagColors.expansionPurple),
                        ),
                    ],
                  ),
          ),
        ),
        const SizedBox(height: 6),
        Wrap(
          spacing: 12,
          runSpacing: 4,
          children: [
            _BalanceStat(
              color: JetLagColors.warmMarigold,
              label:
                  'TIME BONUS ${balance.timeBonusCount} (${balance.timeBonusPct.round()}% / 50%)',
            ),
            _BalanceStat(
              color: JetLagColors.midnightNavy,
              label:
                  'POWER-UP ${balance.powerUpCount} (${balance.powerUpPct.round()}% / 25%)',
            ),
            _BalanceStat(
              color: JetLagColors.expansionPurple,
              label:
                  'CURSE ${balance.curseCount} (${balance.cursePct.round()}% / 25%)',
            ),
          ],
        ),
      ],
    );
  }
}

class _BalanceStat extends StatelessWidget {
  const _BalanceStat({required this.color, required this.label});

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 9,
          height: 9,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        const SizedBox(width: 5),
        Text(
          label,
          style: GoogleFonts.montserrat(
            fontSize: 10,
            fontWeight: FontWeight.w700,
            color: JetLagColors.midnightNavy.withValues(alpha: 0.85),
          ),
        ),
      ],
    );
  }
}

class _PackMiniPill extends StatelessWidget {
  const _PackMiniPill({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(JetLagRadii.tileRadius),
      ),
      child: Text(
        label,
        style: GoogleFonts.montserrat(
          fontSize: 9.5,
          fontWeight: FontWeight.w800,
          color: color,
        ),
      ),
    );
  }
}
