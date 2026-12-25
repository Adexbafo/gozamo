import 'dart:math';

import 'package:flutter/material.dart';

/// Shared mock conversion rate used across the prototype.
/// Replace with live ticker / backend quote when wiring APIs.
const int kSatsPerXmr = 2900000;

/// Maintenance fee guardrail bounds (5%–10%).
const double kMinFeeRate = 0.05;
const double kMaxFeeRate = 0.10;

/// Convenience text style helper ensuring tabular numerals everywhere.
TextStyle tabularStyle(TextStyle base) =>
    base.copyWith(fontFeatures: const [FontFeature.tabularFigures()]);

String formatInt(int value) {
  final negative = value < 0;
  final digits = value.abs().toString();
  final buffer = StringBuffer();
  for (var i = 0; i < digits.length; i++) {
    final posFromRight = digits.length - i;
    buffer.write(digits[i]);
    if (posFromRight > 1 && posFromRight % 3 == 1) {
      buffer.write(',');
    }
  }
  return negative ? '-$buffer' : buffer.toString();
}

String formatSats(int sats, {bool includeUnit = true, bool signed = false}) {
  final prefix = signed && sats > 0 ? '+' : '';
  final body = '$prefix${formatInt(sats)}';
  return includeUnit ? '$body sats' : body;
}

double satsToXmr(int sats) => sats / kSatsPerXmr;

int xmrToSats(double xmr) => (xmr * kSatsPerXmr).round();

String formatXmr(
  int sats, {
  int decimals = 6,
  bool includeUnit = true,
  bool signed = false,
}) {
  final prefix = signed && sats > 0 ? '+' : '';
  final value = satsToXmr(sats).toStringAsFixed(decimals);
  return includeUnit ? '$prefix$value XMR' : '$prefix$value';
}

String formatXmrExactInput(int sats) {
  return satsToXmr(sats).toStringAsFixed(6);
}

String formatMultiplier(double value) => '${value.toStringAsFixed(2)}×';

String formatPercent(double ratio, {int decimals = 0, bool signed = false}) {
  final pct = (ratio * 100).toStringAsFixed(decimals);
  final prefix = signed && ratio > 0 ? '+' : '';
  return '$prefix$pct%';
}

String formatTimestamp(DateTime dt) {
  String two(int n) => n.toString().padLeft(2, '0');
  return '${dt.year}-${two(dt.month)}-${two(dt.day)} '
      '${two(dt.hour)}:${two(dt.minute)}:${two(dt.second)}';
}

String formatShortTime(DateTime dt) {
  String two(int n) => n.toString().padLeft(2, '0');
  return '${two(dt.hour)}:${two(dt.minute)}';
}

/// Validates a mock/standard Monero address or subaddress (starts with 4 or 8,
/// 95 base58 chars).
String? validateMoneroAddress(String raw) {
  final value = raw.trim();
  if (value.isEmpty) {
    return 'Enter a Monero subaddress (starts with 8 or 4).';
  }
  if (!value.startsWith('8') && !value.startsWith('4')) {
    return 'Monero addresses must start with 8 (subaddress) or 4 (primary).';
  }
  if (value.length != 95) {
    return 'Expected 95 characters (${value.length}/95 entered).';
  }
  final base58 = RegExp(r'^[1-9A-HJ-NP-Za-km-z]+$');
  if (!base58.hasMatch(value)) {
    return 'Address contains invalid characters (base58 only).';
  }
  return null;
}

/// Validates a BOLT11 Lightning invoice string.
String? validateBolt11Invoice(String raw) {
  final value = raw.trim().toLowerCase();
  if (value.isEmpty) {
    return 'Paste a BOLT11 invoice starting with lnbc.';
  }
  if (value.startsWith('nostr+walletconnect://') || value.startsWith('nsec1')) {
    return 'Never enter an NWC URI or nsec key here.';
  }
  if (!value.startsWith('lnbc') && !value.startsWith('lntb')) {
    return 'Invoice must start with lnbc (mainnet) or lntb (testnet).';
  }
  if (value.length < 24) {
    return 'Invoice looks too short to be valid.';
  }
  return null;
}

/// Validates a Lightning Address (`lud16`) or NIP-05 identifier (`name@domain`).
String? validateLightningAddress(String raw) {
  final value = raw.trim().toLowerCase();
  if (value.isEmpty) {
    return 'Enter a Lightning Address like name@domain.com.';
  }
  if (value.contains('nostr+walletconnect://') || value.contains('nsec1')) {
    return 'Never enter an NWC URI or nsec key here.';
  }
  final pattern = RegExp(
    r'^[a-z0-9._-]{1,64}@(?:[a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?\.)+[a-z]{2,63}$',
  );
  if (!pattern.hasMatch(value)) {
    return 'Must be formatted as name@domain.com.';
  }
  return null;
}

/// Validates an avatar/crest/profile URL: strictly HTTPS, no control chars,
/// rejects javascript:, data:, file:, http://, userinfo, and local hosts.
String? validateHttpsUrl(String raw) {
  final value = raw.trim();
  if (value.isEmpty) return null; // Optional field
  if (RegExp(r'[\x00-\x1F\x7F]').hasMatch(value)) {
    return 'URL contains invalid control characters.';
  }
  if (value.length > 2048) {
    return 'URL exceeds maximum length (2048 characters).';
  }
  final lower = value.toLowerCase();
  if (lower.startsWith('javascript:') ||
      lower.startsWith('data:') ||
      lower.startsWith('file:')) {
    return 'Only https:// URLs are allowed.';
  }
  final uri = Uri.tryParse(value);
  if (uri == null || uri.scheme.toLowerCase() != 'https') {
    return 'Only https:// URLs are allowed.';
  }
  if (uri.userInfo.isNotEmpty) {
    return 'URL credentials are not allowed.';
  }
  if (uri.hasPort && uri.port != 443) {
    return 'Only standard HTTPS port 443 is allowed.';
  }
  final host = uri.host.toLowerCase();
  if (host.isEmpty) {
    return 'URL is missing a host.';
  }
  if (host == 'localhost' ||
      host.endsWith('.local') ||
      host.endsWith('.internal') ||
      host.endsWith('.localhost') ||
      RegExp(r'^\d{1,3}(\.\d{1,3}){3}$').hasMatch(host) ||
      host.contains(':')) {
    return 'Local or direct IP hosts are not allowed.';
  }
  if (!host.contains('.')) {
    return 'Enter a valid domain hostname.';
  }
  return null;
}

/// Validates a remote NIP-46 signer URI.
String? validateSignerUri(String raw) {
  final value = raw.trim();
  if (value.isEmpty) return 'Enter a bunker:// or nostrconnect:// URI.';
  if (!value.startsWith('bunker://') && !value.startsWith('nostrconnect://')) {
    return 'URI must start with bunker:// or nostrconnect://.';
  }
  if (value.length < 18) return 'Signer URI looks incomplete.';
  return null;
}

/// Validates a local Nostr nsec string.
String? validateNsec(String raw) {
  final value = raw.trim();
  if (value.isEmpty) return 'Enter your nsec1... key.';
  if (!value.startsWith('nsec1')) return 'Secret key must start with nsec1.';
  if (value.length < 20) return 'Secret key looks too short.';
  return null;
}

/// Masks a sensitive Nostr key while keeping prefix and suffix recognizable.
String maskNsec(String nsec) {
  if (nsec.length <= 14) return 'nsec1••••••••';
  final head = nsec.substring(0, 9);
  final tail = nsec.substring(nsec.length - 4);
  return '$head••••••••••••••••••••$tail';
}

String shortenKey(String key) {
  if (key.length <= 16) return key;
  return '${key.substring(0, 9)}…${key.substring(key.length - 4)}';
}

const _bech32Chars = 'qpzry9x8gf2tvdw0s3jn54khce6mua7l';
final _rng = Random();

String generateMockBech32(String hrp, {int bodyLength = 58}) {
  final buf = StringBuffer(hrp)..write('1');
  for (var i = 0; i < bodyLength; i++) {
    buf.write(_bech32Chars[_rng.nextInt(_bech32Chars.length)]);
  }
  return buf.toString();
}

String generateMockRef(String prefix) {
  const hex = '0123456789abcdef';
  final buf = StringBuffer('${prefix}_');
  for (var i = 0; i < 12; i++) {
    buf.write(hex[_rng.nextInt(hex.length)]);
  }
  return buf.toString();
}

const String kDemoMoneroSubaddress =
    '888tNkZrPN6JsEgekjMnABU4TBzc2Dt29EPAvkRxbANsAnjyPbb3iQ1YBRk1UXcdRsiKc9dhwMVgN5S9cQUiyoogDavup3H';

String buildMockBolt11(int sats) {
  final amount = (sats * 10).toString();
  final suffix = generateMockBech32('z', bodyLength: 42).substring(2);
  return 'lnbc${amount}n1p$suffix';
}

String buildMockLnurlWithdraw(int sats, String claimId) {
  final suffix = generateMockBech32('q', bodyLength: 36).substring(2);
  return 'lnurl1dp68gurn8ghj7mrww4excttpv9ek2envda6x2$claimId$suffix';
}
