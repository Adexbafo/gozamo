import 'package:flutter/material.dart';

enum MatchStatus { upcoming, live, settled }

enum PredictionSide {
  home('Home'),
  draw('Draw'),
  away('Away');

  const PredictionSide(this.label);
  final String label;
}

enum ClaimStatus {
  active('Active'),
  pending('Pending Claim'),
  claimed('Claimed'),
  lost('Lost');

  const ClaimStatus(this.label);
  final String label;

  bool get isWon => this == ClaimStatus.pending || this == ClaimStatus.claimed;
  bool get isPendingClaim => this == ClaimStatus.pending;
  bool get isClaimed => this == ClaimStatus.claimed;
  bool get isActive => this == ClaimStatus.active;
  bool get isLost => this == ClaimStatus.lost;
}

enum PayoutRail {
  lightning('Lightning (Sats)'),
  monero('Monero (XMR)');

  const PayoutRail(this.label);
  final String label;
}

enum Nip05Status {
  unverified('UNVERIFIED'),
  verified('VERIFIED'),
  failed('FAILED');

  const Nip05Status(this.label);
  final String label;
}

enum TorStatus {
  disabled('Off', 'Direct connection — Tor routing disabled'),
  unverified('Unverified', 'Simulated toggle — no live SOCKS5 health check'),
  connected('Connected', 'Verified SOCKS5 Tor circuit active'),
  offline('Offline', 'Tor proxy unreachable');

  const TorStatus(this.shortLabel, this.description);
  final String shortLabel;
  final String description;
}

enum PayoutRouteKind {
  lud16,
  nip05Lnurlp,
  manualFallback,
}

class PayoutRoutePreview {
  const PayoutRoutePreview({
    required this.kind,
    required this.source,
    required this.message,
    required this.isPayable,
    this.destination,
    this.callback,
    this.fallbackOptions = const ['lud16', 'bolt11', 'xmr'],
  });

  final PayoutRouteKind kind;
  final String source;
  final String message;
  final bool isPayable;
  final String? destination;
  final String? callback;
  final List<String> fallbackOptions;

  String get badgeLabel => switch (kind) {
    PayoutRouteKind.lud16 => 'LUD16 ADDRESS',
    PayoutRouteKind.nip05Lnurlp => 'NIP-05 LNURL-PAY',
    PayoutRouteKind.manualFallback => 'MANUAL FALLBACK',
  };
}

enum SignerMode {
  local(
    title: 'Local key',
    shortLabel: 'Local',
    protocol: 'Device keystore',
    detail: 'Encrypted on this device',
    icon: Icons.key_rounded,
  ),
  amber(
    title: 'Amber',
    shortLabel: 'Amber',
    protocol: 'NIP-55 intent',
    detail: 'External signer · Android only',
    icon: Icons.android_rounded,
  ),
  nbunker(
    title: 'nbunker',
    shortLabel: 'nbunker',
    protocol: 'NIP-46 remote',
    detail: 'Remote signing bunker URI',
    icon: Icons.hub_outlined,
  );

  const SignerMode({
    required this.title,
    required this.shortLabel,
    required this.protocol,
    required this.detail,
    required this.icon,
  });

  final String title;
  final String shortLabel;
  final String protocol;
  final String detail;
  final IconData icon;
}

class MatchFixture {
  const MatchFixture({
    required this.id,
    required this.league,
    required this.home,
    required this.away,
    required this.homeCode,
    required this.awayCode,
    required this.kickoff,
    required this.status,
    required this.weight,
    required this.predictionCount,
    required this.minSats,
    required this.maxSats,
    this.maintenanceFeeRate = 0.07,
    this.earlyBonusPct = 0.12,
    this.poolTotalSats = 420000,
    this.homePoolShare = 0.48,
    this.drawPoolShare = 0.22,
    this.awayPoolShare = 0.30,
    this.homeTeamWeight = 1.04,
    this.drawTeamWeight = 1.18,
    this.awayTeamWeight = 1.09,
    this.homeLogoUrl,
    this.awayLogoUrl,
    this.score,
    this.liveMinute,
    this.countdown,
    this.winningSide,
  });

  final String id;
  final String league;
  final String home;
  final String away;
  final String homeCode;
  final String awayCode;
  final String? homeLogoUrl;
  final String? awayLogoUrl;
  final String kickoff;
  final MatchStatus status;
  final double weight;
  final int predictionCount;
  final int minSats;
  final int maxSats;
  final double maintenanceFeeRate;
  final double earlyBonusPct;
  final int poolTotalSats;
  final double homePoolShare;
  final double drawPoolShare;
  final double awayPoolShare;
  final double homeTeamWeight;
  final double drawTeamWeight;
  final double awayTeamWeight;
  final String? score;
  final int? liveMinute;
  final String? countdown;
  final PredictionSide? winningSide;

  double teamWeightFor(PredictionSide side) {
    switch (side) {
      case PredictionSide.home:
        return homeTeamWeight;
      case PredictionSide.draw:
        return drawTeamWeight;
      case PredictionSide.away:
        return awayTeamWeight;
    }
  }

  double poolShareFor(PredictionSide side) {
    switch (side) {
      case PredictionSide.home:
        return homePoolShare;
      case PredictionSide.draw:
        return drawPoolShare;
      case PredictionSide.away:
        return awayPoolShare;
    }
  }

  double get effectiveEarlyBonusPct =>
      status == MatchStatus.upcoming ? earlyBonusPct : 0.0;

  double effectiveWeightFor(PredictionSide side) {
    final teamWeight = teamWeightFor(side);
    final earlyMultiplier = 1.0 + effectiveEarlyBonusPct;
    return weight * teamWeight * earlyMultiplier;
  }

  /// Computes a realistic mock potential payout range for a given stake & side.
  ({
    int feeSats,
    int netContributionSats,
    double effectiveWeight,
    int minPayoutSats,
    int maxPayoutSats,
  })
  estimatePayout({required int stakeSats, required PredictionSide side}) {
    final feeSats = (stakeSats * maintenanceFeeRate).round();
    final netContributionSats = stakeSats - feeSats;
    final effectiveWeight = effectiveWeightFor(side);

    final netPoolAfterStake =
        ((poolTotalSats + stakeSats) * (1 - maintenanceFeeRate)).round();
    final currentSideShare = poolShareFor(side).clamp(0.10, 0.85);
    final sidePool =
        (netPoolAfterStake * currentSideShare) + netContributionSats;
    final baseShareRatio = sidePool > 0 ? netContributionSats / sidePool : 0.0;

    // Weight-adjusted estimated payout with a realistic ±12% pool-shift band
    final centralPayout = (netPoolAfterStake * baseShareRatio * effectiveWeight)
        .round()
        .clamp(netContributionSats, stakeSats * 8);
    final low = (centralPayout * 0.88).round().clamp(
      netContributionSats,
      centralPayout,
    );
    final high = (centralPayout * 1.15).round();

    return (
      feeSats: feeSats,
      netContributionSats: netContributionSats,
      effectiveWeight: effectiveWeight,
      minPayoutSats: low,
      maxPayoutSats: high,
    );
  }
}

class Club {
  const Club({
    required this.id,
    required this.name,
    required this.shortName,
    required this.teamTag,
    required this.members,
    required this.accent,
    required this.isJoined,
    this.logoUrl,
    this.pinnedFixture = 'Manchester City vs Arsenal',
    this.pinnedSummary = 'Club vote: Home 58% · Draw 19% · Away 23%',
  });

  final String id;
  final String name;
  final String shortName;
  final String teamTag;
  final int members;
  final int accent;
  final bool isJoined;
  final String? logoUrl;
  final String pinnedFixture;
  final String pinnedSummary;

  Club copyWith({bool? isJoined, int? members}) {
    return Club(
      id: id,
      name: name,
      shortName: shortName,
      teamTag: teamTag,
      members: members ?? this.members,
      accent: accent,
      isJoined: isJoined ?? this.isJoined,
      logoUrl: logoUrl,
      pinnedFixture: pinnedFixture,
      pinnedSummary: pinnedSummary,
    );
  }
}

class ClubMessage {
  const ClubMessage({
    required this.sender,
    required this.time,
    required this.text,
    required this.mine,
  });

  final String sender;
  final String time;
  final String text;
  final bool mine;
}

class PredictionClaim {
  const PredictionClaim({
    required this.id,
    required this.matchId,
    required this.match,
    required this.pick,
    required this.status,
    required this.stakeSats,
    required this.weight,
    required this.payoutSats,
    this.matchWeight = 1.0,
    this.teamWeight = 1.0,
    this.earlyBonusPct = 0.0,
    this.maintenanceFeeRate = 0.07,
    this.netPoolSats = 0,
    this.poolSharePct = 0.0,
    this.score,
    this.paidRef,
    this.paidAt,
    this.paidRail,
    this.destination,
    this.settledSummary,
    this.submittedAt,
  });

  final String id;
  final String matchId;
  final String match;
  final String pick;
  final ClaimStatus status;
  final int stakeSats;
  final double weight;
  final int payoutSats;
  final double matchWeight;
  final double teamWeight;
  final double earlyBonusPct;
  final double maintenanceFeeRate;
  final int netPoolSats;
  final double poolSharePct;
  final String? score;
  final String? paidRef;
  final DateTime? paidAt;
  final PayoutRail? paidRail;
  final String? destination;
  final String? settledSummary;
  final DateTime? submittedAt;

  int get feeSats => (stakeSats * maintenanceFeeRate).round();
  int get netContributionSats => stakeSats - feeSats;

  PredictionClaim copyWith({
    ClaimStatus? status,
    String? paidRef,
    DateTime? paidAt,
    PayoutRail? paidRail,
    String? destination,
  }) {
    return PredictionClaim(
      id: id,
      matchId: matchId,
      match: match,
      pick: pick,
      status: status ?? this.status,
      stakeSats: stakeSats,
      weight: weight,
      payoutSats: payoutSats,
      matchWeight: matchWeight,
      teamWeight: teamWeight,
      earlyBonusPct: earlyBonusPct,
      maintenanceFeeRate: maintenanceFeeRate,
      netPoolSats: netPoolSats,
      poolSharePct: poolSharePct,
      score: score,
      paidRef: paidRef ?? this.paidRef,
      paidAt: paidAt ?? this.paidAt,
      paidRail: paidRail ?? this.paidRail,
      destination: destination ?? this.destination,
      settledSummary: settledSummary,
      submittedAt: submittedAt,
    );
  }
}
