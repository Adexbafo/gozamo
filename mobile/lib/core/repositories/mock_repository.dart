import '../models/models.dart';
import 'gozamo_repository.dart';

abstract class MatchRepository {
  Future<List<MatchFixture>> getMatches();
  Future<List<Club>> getClubs();
  Future<List<PredictionClaim>> getClaims();
}

class MockMatchRepository implements MatchRepository {
  @override
  Future<List<MatchFixture>> getMatches() async {
    await Future<void>.delayed(const Duration(milliseconds: 180));
    return const [
      MatchFixture(
        id: 'm1',
        league: 'Premier League',
        home: 'Manchester City',
        away: 'Arsenal',
        homeCode: 'MCI',
        awayCode: 'ARS',
        kickoff: 'Today · 20:00',
        countdown: '04:46:12',
        status: MatchStatus.upcoming,
        weight: 1.12,
        predictionCount: 2847,
        minSats: 500,
        maxSats: 8000,
        maintenanceFeeRate: 0.07,
        earlyBonusPct: 0.12,
        poolTotalSats: 842000,
        homePoolShare: 0.46,
        drawPoolShare: 0.22,
        awayPoolShare: 0.32,
      ),
      MatchFixture(
        id: 'm2',
        league: 'La Liga',
        home: 'Athletic Club',
        away: 'Real Sociedad',
        homeCode: 'ATH',
        awayCode: 'RSO',
        kickoff: 'Today · 21:30',
        countdown: '06:16:12',
        status: MatchStatus.upcoming,
        weight: 0.96,
        predictionCount: 1152,
        minSats: 500,
        maxSats: 5000,
        maintenanceFeeRate: 0.06,
        earlyBonusPct: 0.15,
        poolTotalSats: 318000,
        homePoolShare: 0.43,
        drawPoolShare: 0.28,
        awayPoolShare: 0.29,
      ),
      MatchFixture(
        id: 'm3',
        league: 'Serie A',
        home: 'Napoli',
        away: 'Udinese',
        homeCode: 'NAP',
        awayCode: 'UDI',
        kickoff: "Live · 67'",
        status: MatchStatus.live,
        weight: 1.04,
        predictionCount: 1934,
        minSats: 1000,
        maxSats: 6000,
        maintenanceFeeRate: 0.08,
        poolTotalSats: 526400,
        homePoolShare: 0.62,
        drawPoolShare: 0.21,
        awayPoolShare: 0.17,
        score: '2 - 1',
        liveMinute: 67,
      ),
      MatchFixture(
        id: 'm4',
        league: 'Bundesliga',
        home: 'Stuttgart',
        away: 'Leverkusen',
        homeCode: 'VFB',
        awayCode: 'LEV',
        kickoff: 'FT · 18 Dec',
        status: MatchStatus.settled,
        weight: 1.08,
        predictionCount: 2261,
        minSats: 1000,
        maxSats: 7000,
        maintenanceFeeRate: 0.07,
        poolTotalSats: 694500,
        score: '1 - 3',
        winningSide: PredictionSide.away,
      ),
      MatchFixture(
        id: 'm5',
        league: 'Premier League',
        home: 'Brighton',
        away: 'Brentford',
        homeCode: 'BHA',
        awayCode: 'BRE',
        kickoff: 'Sat · 15:00',
        countdown: '1d 23:46',
        status: MatchStatus.upcoming,
        weight: 0.88,
        predictionCount: 684,
        minSats: 500,
        maxSats: 4000,
        maintenanceFeeRate: 0.05,
        earlyBonusPct: 0.20,
        poolTotalSats: 162000,
        homePoolShare: 0.44,
        drawPoolShare: 0.27,
        awayPoolShare: 0.29,
      ),
      MatchFixture(
        id: 'm6',
        league: 'Champions League',
        home: 'Inter Milan',
        away: 'Dortmund',
        homeCode: 'INT',
        awayCode: 'BVB',
        kickoff: 'FT · 17 Dec',
        status: MatchStatus.settled,
        weight: 1.15,
        predictionCount: 3104,
        minSats: 500,
        maxSats: 10000,
        maintenanceFeeRate: 0.09,
        poolTotalSats: 1120000,
        score: '2 - 0',
        winningSide: PredictionSide.home,
      ),
    ];
  }

  @override
  Future<List<Club>> getClubs() async => const [
    Club(
      id: 'c1',
      name: 'Manchester Blue',
      shortName: 'MB',
      teamTag: 'MCI',
      members: 1248,
      accent: 0xFF65AFFF,
      isJoined: true,
      pinnedFixture: 'Manchester City vs Arsenal',
      pinnedSummary: 'Club vote: Home 58% · Early boost active (+12%)',
    ),
    Club(
      id: 'c2',
      name: 'North London',
      shortName: 'NL',
      teamTag: 'ARS',
      members: 986,
      accent: 0xFFF5F5F5,
      isJoined: false,
      pinnedFixture: 'Manchester City vs Arsenal',
      pinnedSummary: 'Club vote: Away 61% · 412 picks locked',
    ),
    Club(
      id: 'c3',
      name: 'Napoli Curva',
      shortName: 'NC',
      teamTag: 'NAP',
      members: 743,
      accent: 0xFF79B9FF,
      isJoined: true,
      pinnedFixture: "Napoli vs Udinese · Live 67'",
      pinnedSummary: 'Live consensus: Home 72% · Score 2 - 1',
    ),
    Club(
      id: 'c4',
      name: 'Brighton Seagulls',
      shortName: 'BS',
      teamTag: 'BHA',
      members: 311,
      accent: 0xFF3DDC84,
      isJoined: false,
      pinnedFixture: 'Brighton vs Brentford',
      pinnedSummary: 'Club vote: Draw 41% · 5% fee pool',
    ),
  ];

  @override
  Future<List<PredictionClaim>> getClaims() async => [
    PredictionClaim(
      id: 'p1',
      matchId: 'm4',
      match: 'Stuttgart vs Leverkusen',
      pick: 'Away',
      status: ClaimStatus.pending,
      stakeSats: 2400,
      weight: 1.31,
      payoutSats: 3144,
      matchWeight: 1.08,
      earlyBonusPct: 0.21,
      maintenanceFeeRate: 0.07,
      netPoolSats: 645885,
      poolSharePct: 0.00487,
      score: '1 - 3',
      settledSummary: 'Leverkusen won 1–3. Your weighted share came from the net pool after the 7% fee.',
      submittedAt: DateTime(2026, 12, 18, 12, 14),
    ),
    PredictionClaim(
      id: 'p5',
      matchId: 'm6',
      match: 'Inter Milan vs Dortmund',
      pick: 'Home',
      status: ClaimStatus.claimed,
      stakeSats: 1500,
      weight: 1.31,
      payoutSats: 2295,
      matchWeight: 1.15,
      earlyBonusPct: 0.14,
      maintenanceFeeRate: 0.09,
      netPoolSats: 1019200,
      poolSharePct: 0.00225,
      score: '2 - 0',
      paidRail: PayoutRail.lightning,
      paidRef: 'ln_wd_6a91f4c08b2e',
      paidAt: DateTime(2026, 12, 17, 23, 8, 44),
      destination: 'lnurl1dp68gurn8ghj7m…p5q9',
      submittedAt: DateTime(2026, 12, 17, 9, 42),
    ),
    PredictionClaim(
      id: 'p2',
      matchId: 'm3',
      match: 'Napoli vs Udinese',
      pick: 'Home',
      status: ClaimStatus.active,
      stakeSats: 1800,
      weight: 1.18,
      payoutSats: 0,
      matchWeight: 1.04,
      teamWeight: 0.95,
      maintenanceFeeRate: 0.08,
      netPoolSats: 484288,
      score: '2 - 1',
      submittedAt: DateTime(2026, 12, 22, 14, 10),
    ),
    PredictionClaim(
      id: 'p3',
      matchId: 'm5',
      match: 'Brighton vs Brentford',
      pick: 'Draw',
      status: ClaimStatus.active,
      stakeSats: 1200,
      weight: 1.06,
      payoutSats: 0,
      matchWeight: 0.88,
      teamWeight: 1.15,
      maintenanceFeeRate: 0.05,
      netPoolSats: 153900,
      submittedAt: DateTime(2026, 12, 22, 11, 28),
    ),
    PredictionClaim(
      id: 'p4',
      matchId: 'm9',
      match: 'Roma vs Lazio',
      pick: 'Home',
      status: ClaimStatus.lost,
      stakeSats: 800,
      weight: 0.94,
      payoutSats: 0,
      matchWeight: 0.94,
      maintenanceFeeRate: 0.06,
      score: '0 - 2',
      settledSummary:
          'Lazio won 0–2. Only winning Away picks shared the net pool.',
      submittedAt: DateTime(2026, 12, 16, 17, 50),
    ),
  ];
}

class MockGozamoRepository implements GozamoRepository {
  MockGozamoRepository() : _match = MockMatchRepository();
  final MockMatchRepository _match;

  @override
  Future<AuthChallenge> createAuthChallenge() async => AuthChallenge(
    nonce: 'mock-challenge',
    expiresAt: DateTime.now().add(const Duration(minutes: 5)).toIso8601String(),
  );

  @override
  Future<String> verifyAuth({
    required String pubkey,
    required String sig,
    required int createdAt,
    required int kind,
    required List<List<dynamic>> tags,
    required String content,
    String? npub,
  }) async => 'mock-sanctum-token';

  @override
  Future<Map<String, dynamic>> getMe() async => {
    'pubkey': 'a' * 64,
    'npub': 'npub1gz7x2k9v0q3l8m5r4w6t2y9u8i7o6p5a4s3d2f1',
    'nip05': 'you@gozamo.social',
    'nip05_status': 'unverified',
    'lud16': null,
    'stats': {
      'predictions': 5,
      'active': 2,
      'won': 1,
      'lost': 1,
      'claimable_sats': 3144,
    },
  };

  @override
  Future<Map<String, dynamic>> updateProfile({
    String? displayName,
    String? name,
    String? about,
    String? avatar,
    String? nip05,
    String? lud16,
  }) async => {
    'display_name': displayName,
    'name': name,
    'about': about,
    'avatar': avatar,
    'nip05': nip05,
    'lud16': lud16,
  };

  @override
  Future<Nip05VerificationResult> verifyNip05(String nip05) async {
    await Future<void>.delayed(const Duration(milliseconds: 220));
    final trimmed = nip05.trim().toLowerCase();
    if (!trimmed.contains('@') ||
        trimmed.endsWith('.invalid') ||
        trimmed.startsWith('fail@')) {
      return Nip05VerificationResult(
        verified: false,
        status: Nip05Status.failed,
        nip05: trimmed,
        error: 'Pubkey mismatch or /.well-known/nostr.json unreachable.',
      );
    }
    return Nip05VerificationResult(
      verified: true,
      status: Nip05Status.verified,
      nip05: trimmed,
    );
  }

  @override
  Future<PayoutRoutePreview> resolvePayoutRoute({
    String? lud16,
    String? nip05,
  }) async {
    final cleanLud16 = (lud16 ?? '').trim().toLowerCase();
    if (cleanLud16.contains('@') && !cleanLud16.endsWith('.invalid')) {
      return PayoutRoutePreview(
        kind: PayoutRouteKind.lud16,
        source: 'Explicit Lightning Address (lud16)',
        destination: cleanLud16,
        isPayable: true,
        callback:
            'https://${cleanLud16.split('@').last}/lnurlp/${cleanLud16.split('@').first}/callback',
        message:
            'Payout will route to your explicit Lightning Address (lud16).',
      );
    }

    final cleanNip05 = (nip05 ?? '').trim().toLowerCase();
    if (cleanNip05.contains('@') &&
        !cleanNip05.endsWith('.invalid') &&
        !cleanNip05.startsWith('noln@')) {
      return PayoutRoutePreview(
        kind: PayoutRouteKind.nip05Lnurlp,
        source: 'NIP-05 LNURL-pay endpoint',
        destination: cleanNip05,
        isPayable: true,
        callback:
            'https://${cleanNip05.split('@').last}/lnurlp/${cleanNip05.split('@').first}/callback',
        message: 'No lud16 set; resolved a valid LNURL-pay endpoint from your NIP-05 identifier.',
      );
    }

    return const PayoutRoutePreview(
      kind: PayoutRouteKind.manualFallback,
      source: 'Manual destination required',
      isPayable: false,
      message: 'No payable Lightning Address or NIP-05 LNURL-pay endpoint found. Enter a Lightning Address (lud16), BOLT11 invoice, or optional Monero subaddress.',
    );
  }

  @override
  Future<List<MatchFixture>> getMatches({
    String? status,
    String? search,
  }) async {
    var matches = await _match.getMatches();
    if (status != null) {
      matches = matches
          .where((item) => item.status == MatchStatus.values.byName(status))
          .toList();
    }
    if (search != null && search.trim().isNotEmpty) {
      final query = search.toLowerCase();
      matches = matches
          .where(
            (item) => '${item.home} ${item.away} ${item.league}'
                .toLowerCase()
                .contains(query),
          )
          .toList();
    }
    return matches;
  }

  @override
  Future<MatchFixture> getMatch(String id) async =>
      (await _match.getMatches()).firstWhere((item) => item.id == id);

  @override
  Future<PredictionReceipt> createPrediction({
    required String fixtureId,
    required PredictionSide side,
    required PayoutRail rail,
    required int stakeSats,
  }) async {
    final match = await getMatch(fixtureId);
    final estimate = match.estimatePayout(stakeSats: stakeSats, side: side);
    return PredictionReceipt(
      predictionId: 'mock_${DateTime.now().millisecondsSinceEpoch}',
      paymentRail: rail == PayoutRail.monero ? 'xmr' : 'sats',
      paymentRequest: rail == PayoutRail.monero
          ? '4Mock${'x' * 92}'
          : 'lnbc${stakeSats * 1000}n1mock',
      expiresAt: DateTime.now()
          .add(const Duration(minutes: 30))
          .toIso8601String(),
      breakdown: {
        'stake_sats': stakeSats,
        'fee_bps': (match.maintenanceFeeRate * 10000).round(),
        'fee_sats': estimate.feeSats,
        'net_pool_sats': estimate.netContributionSats,
        'match_weight': match.weight,
        'early_bonus_pct': (match.earlyBonusPct * 100).round(),
        'effective_weight': estimate.effectiveWeight,
      },
    );
  }

  @override
  Future<Map<String, dynamic>> getPrediction(String id) async => {
    'id': id,
    'payment_status': 'active',
    'claim_status': 'none',
  };

  @override
  Future<List<PredictionClaim>> getClaims() => _match.getClaims();

  @override
  Future<WithdrawalReceipt> withdrawClaim({
    required String predictionId,
    required PayoutRail rail,
    required String destination,
  }) async => WithdrawalReceipt(
    predictionId: predictionId,
    claimStatus: 'claimed',
    reference: 'mock_${rail.name}_${DateTime.now().millisecondsSinceEpoch}',
  );

  @override
  Future<List<Club>> getClubs({String? search}) => _match.getClubs();

  @override
  Future<void> joinClub(String id) async {}

  @override
  Future<void> leaveClub(String id) async {}

  @override
  Future<List<ClubMessage>> getClubMessages(String id) async {
    final club = (await _match.getClubs()).firstWhere((item) => item.id == id);
    return [
      ClubMessage(
        sender: 'npub1…a81f',
        time: '18:42',
        text:
            '${club.pinnedFixture.split('·').first.trim()} looks great for early weight.',
        mine: false,
      ),
      const ClubMessage(
        sender: 'You',
        time: '18:45',
        text: 'Joined Home · 1,800 sats',
        mine: true,
      ),
    ];
  }

  @override
  Future<ClubMessage> postClubMessage(String id, String body) async =>
      ClubMessage(sender: 'You', time: 'Now', text: body, mine: true);
}
