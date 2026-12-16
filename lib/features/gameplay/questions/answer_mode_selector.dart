import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../app/design_tokens.dart';
import '../../../core/models/game_session.dart';
import '../../../core/models/question_def.dart';

/// Per-question Answering Mode Selector showing policy default + category override,
/// locking Photos permanently to Manual framing/upload.
class AnswerModeSelector extends StatelessWidget {
  const AnswerModeSelector({
    super.key,
    required this.category,
    required this.policy,
    required this.selectedMode,
    required this.onChanged,
  });

  final QuestionCategory category;
  final AnsweringPolicy policy;
  final AnsweringMode selectedMode;
  final ValueChanged<AnsweringMode> onChanged;

  @override
  Widget build(BuildContext context) {
    if (category == QuestionCategory.photos) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: JetLagColors.cardPureWhite,
          borderRadius: BorderRadius.circular(JetLagRadii.tileRadius),
          border: Border.all(
            color: JetLagColors.photosSkyBlue.withValues(alpha: 0.45),
          ),
        ),
        child: Row(
          children: [
            const Icon(
              Icons.camera_alt_outlined,
              size: 16,
              color: JetLagColors.photosSkyBlue,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'Photos are always Manual (live camera or Pre-Taken Vault).',
                style: GoogleFonts.inter(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: JetLagColors.midnightNavy,
                ),
              ),
            ),
          ],
        ),
      );
    }

    final policyResolved = policy.modeForCategory(category.jsonValue);
    final hasCategoryOverride =
        policy.categoryOverrides.containsKey(category.jsonValue);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: JetLagColors.cardPureWhite,
        borderRadius: BorderRadius.circular(JetLagRadii.tileRadius),
        border: Border.all(
          color: JetLagColors.midnightNavy.withValues(alpha: 0.16),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.auto_awesome_outlined,
                size: 15,
                color: JetLagColors.midnightNavy,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  hasCategoryOverride
                      ? 'ANSWER MODE (${category.displayName} OVERRIDE: ${policyResolved.label})'
                      : 'ANSWER MODE (GAME POLICY: ${policyResolved.label})',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.montserrat(
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.5,
                    color: JetLagColors.midnightNavy,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final mode in AnsweringMode.values)
                ChoiceChip(
                  label: Text(
                    switch (mode) {
                      AnsweringMode.autoSend =>
                        'Auto-Send (${policy.autoSendGraceSec}s)',
                      AnsweringMode.autoSuggest => 'Auto-Suggest',
                      AnsweringMode.manual => 'Manual',
                      AnsweringMode.askEach => 'Ask Each Time',
                    },
                    style: const TextStyle(fontSize: 11.5),
                  ),
                  selected: selectedMode == mode,
                  onSelected: (_) => onChanged(mode),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
