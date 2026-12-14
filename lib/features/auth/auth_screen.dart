import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../app/design_tokens.dart';
import '../../app/platform_guards.dart';
import '../../core/widgets/jetlag_hud/hide_seek_wordmark.dart';
import '../../core/widgets/jetlag_hud/version_badge.dart';
import 'auth_provider.dart';

/// Mandatory authentication screen styled after the Jet Lag broadcast system.
class AuthScreen extends ConsumerWidget {
  const AuthScreen({
    super.key,
    this.showAppleSignInOverride,
    this.overrideIsWeb,
  });

  /// Allows widget tests to verify Apple Sign-In UI deterministically on any host.
  final bool? showAppleSignInOverride;

  /// Allows widget tests to verify Web Curator vs. Mobile copy deterministically.
  final bool? overrideIsWeb;

  bool get _supportsAppleSignIn =>
      showAppleSignInOverride ??
      (defaultTargetPlatform == TargetPlatform.iOS ||
          defaultTargetPlatform == TargetPlatform.macOS);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final authState = ref.watch(authControllerProvider);
    final controller = ref.read(authControllerProvider.notifier);
    final isWeb = PlatformGuards.isWebCurator(overrideIsWeb: overrideIsWeb);

    return Scaffold(
      backgroundColor: JetLagColors.trayOffWhite,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(
                    padding: const EdgeInsets.all(24),
                    decoration: BoxDecoration(
                      color: JetLagColors.midnightNavy,
                      borderRadius: const BorderRadius.vertical(
                        top: Radius.circular(JetLagRadii.hudCardRadius),
                      ),
                      image: const DecorationImage(
                        image: AssetImage(JetLagAssets.printGrain),
                        repeat: ImageRepeat.repeat,
                        opacity: 0.16,
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const HideSeekWordmark(
                          fontSize: 28,
                          showSubtitle: true,
                        ),
                        const SizedBox(height: 16),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            _HeaderPill(
                              label: isWeb
                                  ? 'CURATOR STUDIO ACCESS'
                                  : 'TRANSIT MULTIPLAYER',
                              color: JetLagColors.signalRed,
                            ),
                            if (authState.usingEmulator)
                              const _HeaderPill(
                                label: 'EMULATOR MODE',
                                color: JetLagColors.warmMarigold,
                                textColor: JetLagColors.midnightNavy,
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.all(24),
                    decoration: BoxDecoration(
                      color: JetLagColors.cardPureWhite,
                      borderRadius: const BorderRadius.vertical(
                        bottom: Radius.circular(JetLagRadii.hudCardRadius),
                      ),
                      border: Border.all(
                        color: JetLagColors.midnightNavy.withValues(alpha: 0.12),
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: JetLagColors.midnightNavy.withValues(
                            alpha: 0.08,
                          ),
                          blurRadius: 16,
                          offset: const Offset(0, 8),
                        ),
                      ],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          'PLAYER SIGN-IN REQUIRED',
                          style: GoogleFonts.montserrat(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.7,
                            color: JetLagColors.midnightNavy,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          isWeb
                              ? 'Sign in to curate Metro Vancouver Area Packs, edit digital Card Packs, and inspect match replays.'
                              : 'Sign in to join live Metro Vancouver rounds, share role-based locations, and save your career stats.',
                          style: Theme.of(context).textTheme.bodyMedium
                              ?.copyWith(
                                color: JetLagColors.midnightNavy.withValues(
                                  alpha: 0.78,
                                ),
                                height: 1.4,
                              ),
                        ),
                        const SizedBox(height: 20),
                        if (authState.errorMessage != null) ...[
                          Container(
                            padding: const EdgeInsets.all(12),
                            margin: const EdgeInsets.only(bottom: 16),
                            decoration: BoxDecoration(
                              color: JetLagColors.signalRed.withValues(
                                alpha: 0.1,
                              ),
                              borderRadius: BorderRadius.circular(
                                JetLagRadii.tileRadius,
                              ),
                              border: Border.all(
                                color: JetLagColors.signalRed.withValues(
                                  alpha: 0.45,
                                ),
                              ),
                            ),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Icon(
                                  Icons.error_outline,
                                  color: JetLagColors.signalRed,
                                  size: 20,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    authState.errorMessage!,
                                    style: GoogleFonts.plusJakartaSans(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600,
                                      color: JetLagColors.midnightNavy,
                                    ),
                                  ),
                                ),
                                IconButton(
                                  onPressed: controller.clearError,
                                  icon: const Icon(Icons.close, size: 18),
                                  tooltip: 'Dismiss',
                                  padding: EdgeInsets.zero,
                                  constraints: const BoxConstraints(),
                                ),
                              ],
                            ),
                          ),
                        ],
                        if (authState.isLoading) ...[
                          const Padding(
                            padding: EdgeInsets.symmetric(vertical: 20),
                            child: Center(
                              child: CircularProgressIndicator(),
                            ),
                          ),
                        ] else ...[
                          FilledButton.icon(
                            onPressed: authState.isBusy
                                ? null
                                : controller.signInWithGoogle,
                            style: FilledButton.styleFrom(
                              backgroundColor: JetLagColors.midnightNavy,
                              foregroundColor: JetLagColors.cardPureWhite,
                              padding: const EdgeInsets.symmetric(
                                vertical: 14,
                                horizontal: 16,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(
                                  JetLagRadii.tileRadius,
                                ),
                              ),
                            ),
                            icon: authState.isBusy
                                ? const SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: JetLagColors.cardPureWhite,
                                    ),
                                  )
                                : const Icon(Icons.account_circle_outlined),
                            label: Text(
                              'CONTINUE WITH GOOGLE',
                              style: GoogleFonts.montserrat(
                                fontWeight: FontWeight.w800,
                                letterSpacing: 0.6,
                              ),
                            ),
                          ),
                          if (_supportsAppleSignIn) ...[
                            const SizedBox(height: 12),
                            OutlinedButton.icon(
                              onPressed: authState.isBusy
                                  ? null
                                  : controller.signInWithApple,
                              style: OutlinedButton.styleFrom(
                                foregroundColor: JetLagColors.midnightNavy,
                                side: const BorderSide(
                                  color: JetLagColors.midnightNavy,
                                  width: 1.5,
                                ),
                                padding: const EdgeInsets.symmetric(
                                  vertical: 14,
                                  horizontal: 16,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(
                                    JetLagRadii.tileRadius,
                                  ),
                                ),
                              ),
                              icon: const Icon(Icons.apple),
                              label: Text(
                                'CONTINUE WITH APPLE',
                                style: GoogleFonts.montserrat(
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 0.6,
                                ),
                              ),
                            ),
                          ],
                        ],
                        const SizedBox(height: 20),
                        const Divider(height: 1),
                        const SizedBox(height: 14),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              'FIREBASE AUTH',
                              style: GoogleFonts.montserrat(
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 1.0,
                                color: JetLagColors.midnightNavy.withValues(
                                  alpha: 0.6,
                                ),
                              ),
                            ),
                            const VersionBadge(compact: true),
                          ],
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
    );
  }
}

class _HeaderPill extends StatelessWidget {
  const _HeaderPill({
    required this.label,
    required this.color,
    this.textColor = JetLagColors.cardPureWhite,
  });

  final String label;
  final Color color;
  final Color textColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(JetLagRadii.tileRadius),
      ),
      child: Text(
        label,
        style: GoogleFonts.montserrat(
          fontSize: 10,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.9,
          color: textColor,
        ),
      ),
    );
  }
}
