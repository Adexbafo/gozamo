import '../models/models.dart';
import '../network/api_client.dart';
import 'gozamo_repository.dart';

class RemoteGozamoRepository implements GozamoRepository {
  RemoteGozamoRepository(this.client);

  final ApiClient client;

  @override
  Future<AuthChallenge> createAuthChallenge() async {
    final json = await client.post('/auth/challenge');
    return AuthChallenge(
      nonce: json['nonce'] as String,
      expiresAt: json['expires_at'] as String,
    );
  }

  @override
  Future<String> verifyAuth({
    required String pubkey,
    required String sig,
    required int createdAt,
    required int kind,
    required List<List<dynamic>> tags,
    required String content,
    String? npub,
  }) async {
    final body = <String, dynamic>{
      'pubkey': pubkey,
      'sig': sig,
      'created_at': createdAt,
      'kind': kind,
      'tags': tags,
      'content': content,
    };
    if (npub != null) {
      body['npub'] = npub;
    }
    final json = await client.post('/auth/verify', body: body);
    final token = json['token'] as String;
    client.setBearerToken(token);
    return token;
  }

  @override
  Future<Map<String, dynamic>> getMe() async =>
      Map<String, dynamic>.from((await client.get('/me'))['user'] as Map);

  @override
  Future<Map<String, dynamic>> updateProfile({
    String? displayName,
    String? name,
    String? about,
    String? avatar,
    String? nip05,
    String? lud16,
  }) async {
    final body = <String, dynamic>{
      'display_name': ?displayName,
      'name': ?name,
      'about': ?about,
      'avatar': ?avatar,
      'nip05': ?nip05,
      'lud16': ?lud16,
    };
    final json = await client.patch('/me', body: body);
    return Map<String, dynamic>.from(json['user'] as Map);
  }

  @override
  Future<Nip05VerificationResult> verifyNip05(String nip05) async {
    final json = await client.post('/me/nip05/verify', body: {'nip05': nip05});
    final rawStatus = json['status']?.toString() ?? 'failed';
    final status = rawStatus == 'verified'
        ? Nip05Status.verified
        : rawStatus == 'unverified'
        ? Nip05Status.unverified
        : Nip05Status.failed;
    return Nip05VerificationResult(
      verified: json['verified'] == true,
      status: status,
      nip05: json['nip05']?.toString() ?? nip05,
      error: json['error']?.toString(),
    );
  }

  @override
  Future<PayoutRoutePreview> resolvePayoutRoute({
    String? lud16,
    String? nip05,
  }) async {
    final json = await client.get(
      '/claims/payout-route',
      query: {
        if (lud16 != null && lud16.isNotEmpty) 'lud16': lud16,
        if (nip05 != null && nip05.isNotEmpty) 'nip05': nip05,
      },
    );
    final route = Map<String, dynamic>.from(json['payout_route'] as Map);
    final kind = switch (route['route']?.toString()) {
      'lud16' => PayoutRouteKind.lud16,
      'nip05_lnurlp' => PayoutRouteKind.nip05Lnurlp,
      _ => PayoutRouteKind.manualFallback,
    };
    return PayoutRoutePreview(
      kind: kind,
      source: route['source']?.toString() ?? 'Manual destination required',
      destination: route['destination']?.toString(),
      callback: route['callback']?.toString(),
      isPayable: route['is_payable'] == true,
      message: route['message']?.toString() ?? '',
      fallbackOptions:
          (route['fallback_options'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          const ['lud16', 'bolt11', 'xmr'],
    );
  }

  @override
  Future<List<MatchFixture>> getMatches({
    String? status,
    String? search,
  }) async {
    final query = <String, dynamic>{};
    if (status != null) {
      query['status'] = status;
    }
    if (search != null && search.isNotEmpty) {
      query['search'] = search;
    }
    final json = await client.get('/fixtures', query: query);
    final fixtures = json['fixtures'] as List<dynamic>;
    return fixtures
        .map((item) => _mapFixture(Map<String, dynamic>.from(item as Map)))
        .toList();
  }

  @override
  Future<MatchFixture> getMatch(String id) async {
    final json = await client.get('/fixtures/$id');
    return _mapFixture(Map<String, dynamic>.from(json['fixture'] as Map));
  }

  MatchFixture _mapFixture(Map<String, dynamic> json) {
    final status = MatchStatus.values.byName(json['status'] as String);
    final feeBps = (json['fee_bps'] as num?)?.toInt() ?? 700;
    final homeScore = json['home_score']?.toString();
    final awayScore = json['away_score']?.toString();
    final score = homeScore == null || awayScore == null
        ? null
        : '$homeScore - $awayScore';
    final kickoff = DateTime.tryParse(json['kickoff_at']?.toString() ?? '');
    String kickoffLabel;
    if (status == MatchStatus.live) {
      kickoffLabel = 'Live';
    } else if (status == MatchStatus.settled) {
      kickoffLabel = 'Settled';
    } else if (kickoff != null) {
      kickoffLabel =
          '${kickoff.month.toString().padLeft(2, '0')}/${kickoff.day.toString().padLeft(2, '0')} · ${kickoff.hour.toString().padLeft(2, '0')}:${kickoff.minute.toString().padLeft(2, '0')}';
    } else {
      kickoffLabel = 'Upcoming';
    }

    final result = json['result_side']?.toString();
    final liveMinute =
        (json['live_minute'] as num?)?.toInt() ??
        (json['liveMinute'] as num?)?.toInt();
    return MatchFixture(
      id: json['id'].toString(),
      league: json['league'] as String? ?? 'Football',
      home: json['home_team'] as String? ?? 'Home',
      away: json['away_team'] as String? ?? 'Away',
      homeCode: json['home_code'] as String? ?? 'HOM',
      awayCode: json['away_code'] as String? ?? 'AWA',
      homeLogoUrl: json['home_logo_url']?.toString(),
      awayLogoUrl: json['away_logo_url']?.toString(),
      kickoff: kickoffLabel,
      status: status,
      weight: (json['base_weight'] as num?)?.toDouble() ?? 1.0,
      predictionCount:
          (json['predictions_count'] as num?)?.toInt() ??
          (json['pool_sats'] as num?)?.toInt() ??
          0,
      minSats: (json['min_sats'] as num?)?.toInt() ?? 500,
      maxSats: (json['max_sats'] as num?)?.toInt() ?? 5000,
      maintenanceFeeRate: feeBps / 10000,
      earlyBonusPct:
          ((json['early_bonus_pct'] as num?)?.toDouble() ?? 12) / 100,
      poolTotalSats: (json['pool_sats'] as num?)?.toInt() ?? 0,
      score: score,
      liveMinute: liveMinute,
      winningSide: result == null ? null : PredictionSide.values.byName(result),
    );
  }

  @override
  Future<PredictionReceipt> createPrediction({
    required String fixtureId,
    required PredictionSide side,
    required PayoutRail rail,
    required int stakeSats,
  }) async {
    final json = await client.post(
      '/fixtures/$fixtureId/predictions',
      body: {
        'side': side.name,
        'rail': rail == PayoutRail.monero ? 'xmr' : 'sats',
        'stake_sats': stakeSats,
      },
    );
    final breakdown = Map<String, dynamic>.from(json['breakdown'] as Map);
    return PredictionReceipt(
      predictionId: json['prediction_id'].toString(),
      paymentRail: json['payment_rail'] as String,
      paymentRequest: json['payment_request'] as String,
      expiresAt: json['expires_at'] as String,
      breakdown: breakdown,
    );
  }

  @override
  Future<Map<String, dynamic>> getPrediction(String id) async =>
      Map<String, dynamic>.from(
        (await client.get('/predictions/$id'))['prediction'] as Map,
      );

  @override
  Future<List<PredictionClaim>> getClaims() async {
    final json = await client.get('/claims');
    final claims = json['claims'] as List<dynamic>;
    return claims.map((item) {
      final map = Map<String, dynamic>.from(item as Map);
      final fixture = map['fixture'] is Map
          ? Map<String, dynamic>.from(map['fixture'] as Map)
          : const <String, dynamic>{};
      final paymentStatus = map['payment_status']?.toString();
      final claimStatus = map['claim_status']?.toString();
      final status = claimStatus == 'pending_claim'
          ? ClaimStatus.pending
          : claimStatus == 'claimed'
          ? ClaimStatus.claimed
          : paymentStatus == 'lost'
          ? ClaimStatus.lost
          : ClaimStatus.active;
      final side = map['side']?.toString();
      final feeBps = (map['fee_bps'] as num?)?.toInt() ?? 700;
      final matchWeight = (map['match_weight'] as num?)?.toDouble() ?? 1.0;
      final effectiveWeight =
          (map['effective_weight'] as num?)?.toDouble() ?? matchWeight;
      final metadata = map['settlement_metadata'] is Map
          ? Map<String, dynamic>.from(map['settlement_metadata'] as Map)
          : const <String, dynamic>{};
      final score =
          fixture['home_score'] == null || fixture['away_score'] == null
          ? null
          : '${fixture['home_score']} - ${fixture['away_score']}';
      final rail = map['rail']?.toString();
      final paidAt = DateTime.tryParse(map['claimed_at']?.toString() ?? '');
      return PredictionClaim(
        id: map['id'].toString(),
        matchId: map['fixture_id'].toString(),
        match:
            '${fixture['home_team'] ?? 'Home'} vs ${fixture['away_team'] ?? 'Away'}',
        pick: side == null
            ? 'Unknown'
            : PredictionSide.values.byName(side).label,
        status: status,
        stakeSats: (map['stake_sats'] as num?)?.toInt() ?? 0,
        weight: effectiveWeight,
        payoutSats: (map['payout_sats'] as num?)?.toInt() ?? 0,
        matchWeight: matchWeight,
        earlyBonusPct:
            ((map['early_bonus_pct'] as num?)?.toDouble() ?? 0) / 100,
        maintenanceFeeRate: feeBps / 10000,
        netPoolSats: (map['net_pool_sats'] as num?)?.toInt() ?? 0,
        score: score,
        paidRail: rail == 'xmr' ? PayoutRail.monero : PayoutRail.lightning,
        paidRef: map['payout_reference']?.toString(),
        paidAt: paidAt,
        destination: map['payout_destination']?.toString(),
        settledSummary: metadata['message']?.toString(),
        submittedAt: DateTime.tryParse(map['created_at']?.toString() ?? ''),
      );
    }).toList();
  }

  @override
  Future<WithdrawalReceipt> withdrawClaim({
    required String predictionId,
    required PayoutRail rail,
    required String destination,
  }) async {
    final json = await client.post(
      '/claims/$predictionId/withdraw',
      body: {
        'rail': rail == PayoutRail.monero ? 'xmr' : 'sats',
        'destination': destination,
      },
    );
    final payout = Map<String, dynamic>.from(json['payout'] as Map);
    return WithdrawalReceipt(
      predictionId: json['prediction_id'].toString(),
      claimStatus: json['claim_status'] as String,
      reference: payout['reference'] as String,
    );
  }

  @override
  Future<List<Club>> getClubs({String? search}) async {
    final json = await client.get(
      '/clubs',
      query: {if (search != null && search.isNotEmpty) 'search': search},
    );
    final clubs = json['clubs'] as List<dynamic>;
    return clubs.map((item) {
      final map = Map<String, dynamic>.from(item as Map);
      final name = map['name'] as String? ?? 'Supporters Club';
      final shortName =
          map['short_name'] as String? ?? name.substring(0, 2).toUpperCase();
      return Club(
        id: map['id'].toString(),
        name: name,
        shortName: shortName,
        teamTag: shortName,
        logoUrl: map['logo_url']?.toString(),
        members: (map['members_count'] as num?)?.toInt() ?? 0,
        accent: (map['accent_color'] as num?)?.toInt() ?? 0xFF35D07F,
        isJoined: map['is_joined'] == true,
      );
    }).toList();
  }

  @override
  Future<void> joinClub(String id) async {
    await client.post('/clubs/$id/join');
  }

  @override
  Future<void> leaveClub(String id) async {
    await client.delete('/clubs/$id/leave');
  }

  @override
  Future<List<ClubMessage>> getClubMessages(String id) async {
    final json = await client.get('/clubs/$id/messages');
    final messages = json['messages'] as List<dynamic>;
    return messages.map((item) {
      final map = Map<String, dynamic>.from(item as Map);
      final user = map['user'] is Map
          ? Map<String, dynamic>.from(map['user'] as Map)
          : const <String, dynamic>{};
      final createdAt = DateTime.tryParse(map['created_at']?.toString() ?? '');
      final pubkey =
          user['npub']?.toString() ??
          user['pubkey']?.toString() ??
          'Nostr member';
      return ClubMessage(
        sender: pubkey.length > 12 ? '${pubkey.substring(0, 12)}…' : pubkey,
        time: createdAt == null
            ? 'Now'
            : '${createdAt.hour.toString().padLeft(2, '0')}:${createdAt.minute.toString().padLeft(2, '0')}',
        text: map['body'] as String? ?? '',
        mine: false,
      );
    }).toList();
  }

  @override
  Future<ClubMessage> postClubMessage(String id, String body) async {
    final json = await client.post('/clubs/$id/messages', body: {'body': body});
    final map = Map<String, dynamic>.from(json['message'] as Map);
    return ClubMessage(
      sender: 'You',
      time: 'Now',
      text: map['body'] as String? ?? body,
      mine: true,
    );
  }
}
