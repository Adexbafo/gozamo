import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../utils/formatters.dart';

/// Reusable team/club crest widget with deterministic fallback order:
///  1. Bundled asset crest (`assetPath`)
///  2. Bounded-memory HTTPS network image (`networkUrl`, strictly validated)
///  3. Crisp monogram circle fallback (`code` / initials)
class TeamLogo extends StatelessWidget {
  const TeamLogo({
    super.key,
    required this.code,
    this.size = 36,
    this.assetPath,
    this.networkUrl,
    this.backgroundColor = AppTheme.border,
    this.foregroundColor = const Color(0xFFF2F7F5),
    this.fontSize = 10,
  });

  final String code;
  final double size;
  final String? assetPath;
  final String? networkUrl;
  final Color backgroundColor;
  final Color foregroundColor;
  final double fontSize;

  static const Map<String, String> bundledCrests = {};

  static bool isSafeHttpsImageUrl(String? raw) {
    if (raw == null || raw.trim().isEmpty) return false;
    return validateHttpsUrl(raw) == null;
  }

  @override
  Widget build(BuildContext context) {
    final normalizedCode = code.trim().toUpperCase();
    final shortCode = normalizedCode.length > 3
        ? normalizedCode.substring(0, 3)
        : normalizedCode;
    final resolvedAsset = assetPath ?? bundledCrests[normalizedCode];
    final dpr = MediaQuery.maybeDevicePixelRatioOf(context) ?? 2.0;
    final cachePx = (size * dpr).round().clamp(32, 256);

    Widget monogram() => Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: backgroundColor,
        shape: BoxShape.circle,
        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
      ),
      child: Text(
        shortCode.isEmpty ? '?' : shortCode,
        maxLines: 1,
        overflow: TextOverflow.clip,
        style: TextStyle(
          fontSize: fontSize,
          fontWeight: FontWeight.w900,
          color: foregroundColor,
          fontFeatures: AppTheme.tabularFigures,
        ),
      ),
    );

    if (resolvedAsset != null && resolvedAsset.isNotEmpty) {
      return ClipOval(
        child: Image.asset(
          resolvedAsset,
          width: size,
          height: size,
          fit: BoxFit.cover,
          cacheWidth: cachePx,
          cacheHeight: cachePx,
          errorBuilder: (_, _, _) => _buildNetworkOrMonogram(cachePx, monogram),
        ),
      );
    }

    return _buildNetworkOrMonogram(cachePx, monogram);
  }

  Widget _buildNetworkOrMonogram(int cachePx, Widget Function() monogram) {
    if (!isSafeHttpsImageUrl(networkUrl)) {
      return monogram();
    }

    return ClipOval(
      child: Image.network(
        networkUrl!.trim(),
        width: size,
        height: size,
        fit: BoxFit.cover,
        cacheWidth: cachePx,
        cacheHeight: cachePx,
        errorBuilder: (_, _, _) => monogram(),
        loadingBuilder: (context, child, progress) {
          if (progress == null) return child;
          return monogram();
        },
      ),
    );
  }
}
