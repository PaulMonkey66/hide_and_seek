import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../../../app/design_tokens.dart';

/// Displays the live `vX.Y.Z+N` app version from pubspec.yaml.
///
/// Surfaces the exact build number in-app so Pixel 9 Pro XL and TestFlight
/// (iPhone 17 Pro) builds can always be verified on screen.
class VersionBadge extends StatefulWidget {
  const VersionBadge({
    super.key,
    this.fallbackVersion = '0.16.4',
    this.fallbackBuild = '34',
    this.compact = false,
  });

  final String fallbackVersion;
  final String fallbackBuild;
  final bool compact;

  @override
  State<VersionBadge> createState() => _VersionBadgeState();
}

class _VersionBadgeState extends State<VersionBadge> {
  late String _label;

  @override
  void initState() {
    super.initState();
    _label = 'v${widget.fallbackVersion}+${widget.fallbackBuild}';
    _loadPackageVersion();
  }

  Future<void> _loadPackageVersion() async {
    try {
      final info = await PackageInfo.fromPlatform();
      if (!mounted) return;
      final version = info.version.isNotEmpty
          ? info.version
          : widget.fallbackVersion;
      final build = info.buildNumber.isNotEmpty
          ? info.buildNumber
          : widget.fallbackBuild;
      setState(() {
        _label = 'v$version+$build';
      });
    } catch (_) {
      // Widget/test environments without platform channels keep the fallback label.
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: widget.compact ? 8 : 10,
        vertical: widget.compact ? 3 : 5,
      ),
      decoration: BoxDecoration(
        color: JetLagColors.midnightNavy.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(JetLagRadii.tileRadius),
        border: Border.all(
          color: JetLagColors.midnightNavy.withValues(alpha: 0.18),
        ),
      ),
      child: Text(
        _label,
        style: GoogleFonts.montserrat(
          fontSize: widget.compact ? 10 : 11,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.5,
          fontFeatures: const [FontFeature.tabularFigures()],
          color: JetLagColors.midnightNavy,
        ),
      ),
    );
  }
}
