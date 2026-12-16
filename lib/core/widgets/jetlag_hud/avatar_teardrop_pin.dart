import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

import '../../../app/design_tokens.dart';

/// Builds & caches circular white-and-sky-blue teardrop player avatar pins
/// topped with a slightly tilted Midnight Navy (`#1D2D3E`) / Signal Red (`#D94B43`)
/// uppercase ribbon label, styled after `Reference Images/Seeker Map.png`.
class AvatarTeardropPinCache {
  AvatarTeardropPinCache();

  final Map<String, BitmapDescriptor> _cache = <String, BitmapDescriptor>{};
  final Set<String> _inFlight = <String>{};

  BitmapDescriptor? getCached(String cacheKey) => _cache[cacheKey];

  /// Returns the cached pin synchronously if already built, or triggers an
  /// async build and calls [onReady] once complete.
  BitmapDescriptor resolvePin({
    required String cacheKey,
    required String initials,
    required String ribbonLabel,
    required bool isHider,
    String? photoUrl,
    required VoidCallback onReady,
  }) {
    final existing = _cache[cacheKey];
    if (existing != null) return existing;

    if (!_inFlight.contains(cacheKey)) {
      _inFlight.add(cacheKey);
      unawaited(
        buildTeardropPin(
          initials: initials,
          ribbonLabel: ribbonLabel,
          isHider: isHider,
          photoUrl: photoUrl,
        ).then((descriptor) {
          _cache[cacheKey] = descriptor;
          _inFlight.remove(cacheKey);
          onReady();
        }).catchError((_) {
          _inFlight.remove(cacheKey);
        }),
      );
    }

    return BitmapDescriptor.defaultMarkerWithHue(
      isHider ? BitmapDescriptor.hueRed : BitmapDescriptor.hueAzure,
    );
  }

  /// Renders the teardrop marker onto an offscreen canvas (`BitmapDescriptor.bytes`).
  static Future<BitmapDescriptor> buildTeardropPin({
    required String initials,
    required String ribbonLabel,
    required bool isHider,
    String? photoUrl,
  }) async {
    const double width = 128.0;
    const double height = 148.0;
    const double cx = width / 2.0;
    const double circleCy = 52.0;
    const double outerRadius = 40.0;
    const double innerRadius = 34.0;
    const double tipY = 142.0;

    ui.Image? avatarImage;
    if (photoUrl != null && photoUrl.trim().isNotEmpty) {
      avatarImage = await _loadNetworkUiImage(photoUrl.trim());
    }

    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);

    // Subtle ground drop shadow beneath tip.
    canvas.drawOval(
      Rect.fromCenter(center: const Offset(cx, tipY - 2), width: 28, height: 8),
      Paint()..color = const Color(0x40000000),
    );

    // Pale sky-blue teardrop pointer (`Seeker Map.png`: #8AB6C9).
    final pointerColor = isHider
        ? JetLagColors.signalRed
        : JetLagColors.curseBurstSkyBlue;
    final pointerPath = Path()
      ..moveTo(cx - 22, circleCy + outerRadius - 8)
      ..lineTo(cx + 22, circleCy + outerRadius - 8)
      ..lineTo(cx, tipY)
      ..close();
    canvas.drawPath(
      pointerPath,
      Paint()
        ..color = pointerColor
        ..isAntiAlias = true,
    );

    // Crisp pure white circular outer halo.
    canvas.drawCircle(
      const Offset(cx, circleCy),
      outerRadius,
      Paint()
        ..color = JetLagColors.cardPureWhite
        ..isAntiAlias = true,
    );

    // Inner avatar circle (decoded photo OR initials fallback).
    final innerRect = Rect.fromCircle(
      center: const Offset(cx, circleCy),
      radius: innerRadius,
    );
    canvas.save();
    canvas.clipPath(Path()..addOval(innerRect));

    if (avatarImage != null) {
      final srcSize = math.min(avatarImage.width, avatarImage.height).toDouble();
      final srcLeft = (avatarImage.width - srcSize) / 2.0;
      final srcTop = (avatarImage.height - srcSize) / 2.0;
      canvas.drawImageRect(
        avatarImage,
        Rect.fromLTWH(srcLeft, srcTop, srcSize, srcSize),
        innerRect,
        Paint()..filterQuality = FilterQuality.high,
      );
    } else {
      canvas.drawRect(
        innerRect,
        Paint()
          ..color = isHider
              ? JetLagColors.signalRed
              : JetLagColors.midnightNavy,
      );
      final tp = TextPainter(
        text: TextSpan(
          text: initials.toUpperCase(),
          style: const TextStyle(
            color: JetLagColors.cardPureWhite,
            fontSize: 24,
            fontWeight: FontWeight.w800,
            letterSpacing: 0.6,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(
        canvas,
        Offset(cx - tp.width / 2.0, circleCy - tp.height / 2.0),
      );
    }
    canvas.restore();

    // Crisp subtle inner ring border.
    canvas.drawCircle(
      const Offset(cx, circleCy),
      innerRadius,
      Paint()
        ..color = pointerColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5
        ..isAntiAlias = true,
    );

    // Slightly tilted dark-navy (or Signal Red for Hider) uppercase pill ribbon.
    final cleanLabel = ribbonLabel.trim().toUpperCase();
    final labelPainter = TextPainter(
      text: TextSpan(
        text: cleanLabel.length > 10
            ? '${cleanLabel.substring(0, 9)}…'
            : cleanLabel,
        style: const TextStyle(
          color: JetLagColors.cardPureWhite,
          fontSize: 13.5,
          fontWeight: FontWeight.w900,
          letterSpacing: 0.8,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();

    final pillWidth = math.max(66.0, labelPainter.width + 18.0);
    const pillHeight = 23.0;
    const ribbonCenter = Offset(cx, circleCy + outerRadius - 3.0);

    canvas.save();
    canvas.translate(ribbonCenter.dx, ribbonCenter.dy);
    canvas.rotate(-0.045); // Subtle broadcast tilt from Seeker Map.png
    final pillRect = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: Offset.zero,
        width: pillWidth,
        height: pillHeight,
      ),
      const Radius.circular(3.5),
    );
    canvas.drawRRect(
      pillRect,
      Paint()
        ..color = isHider
            ? JetLagColors.signalRed
            : JetLagColors.stationPillNavy
        ..isAntiAlias = true,
    );
    canvas.drawRRect(
      pillRect,
      Paint()
        ..color = JetLagColors.cardPureWhite.withValues(alpha: 0.85)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4
        ..isAntiAlias = true,
    );
    labelPainter.paint(
      canvas,
      Offset(-labelPainter.width / 2.0, -labelPainter.height / 2.0),
    );
    canvas.restore();

    final picture = recorder.endRecording();
    final rendered = await picture.toImage(width.toInt(), height.toInt());
    final byteData = await rendered.toByteData(format: ui.ImageByteFormat.png);
    if (byteData == null) {
      return BitmapDescriptor.defaultMarkerWithHue(
        isHider ? BitmapDescriptor.hueRed : BitmapDescriptor.hueAzure,
      );
    }
    return BitmapDescriptor.bytes(
      byteData.buffer.asUint8List(),
      width: 56,
      height: 65,
    );
  }

  static Future<ui.Image?> _loadNetworkUiImage(String url) async {
    try {
      final data = await NetworkAssetBundle(
        Uri.parse(url),
      ).load(url).timeout(const Duration(seconds: 4));
      final Uint8List bytes = data.buffer.asUint8List();
      final codec = await ui.instantiateImageCodec(
        bytes,
        targetWidth: 96,
        targetHeight: 96,
      );
      final frame = await codec.getNextFrame();
      return frame.image;
    } catch (_) {
      return null;
    }
  }
}
