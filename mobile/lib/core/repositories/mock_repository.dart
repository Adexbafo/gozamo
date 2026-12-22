import '../models/models.dart';

abstract class MatchRepository {
  Future<List<MatchFixture>> getMatches();
  Future<List<Club>> getClubs();
  Future<List<PredictionClaim>> getClaims();
}

class MockMatchRepository implements MatchRepository {
  @override
  Future<List<MatchFixture>> getMatches() async {
    await Future<void>.delayed(const Duration(milliseconds: 220));
    return const [
      MatchFixture(
        id: 'm1',
        league: 'Premier League',
        home: 'Manchester City',
        away: 'Arsenal',
        homeCode: 'MCI',
        awayCode: 'ARS',
        kickoff: 'Today · 20:00',
        status: MatchStatus.upcoming,
        weight: 1.12,
        predictionCount: 2847,
        minSats: 500,
        maxSats: 8000,
      ),
      MatchFixture(
        id: 'm2',
        league: 'La Liga',
        home: 'Athletic Club',
        away: 'Real Sociedad',
        homeCode: 'ATH',
        awayCode: 'RSO',
        kickoff: 'Today · 21:30',
        status: MatchStatus.upcoming,
        weight: 0.96,
        predictionCount: 1152,
        minSats: 500,
        maxSats: 5000,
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
        score: '1 - 3',
      ),
      MatchFixture(
        id: 'm5',
        league: 'Premier League',
        home: 'Brighton',
        away: 'Brentford',
        homeCode: 'BHA',
        awayCode: 'BRE',
        kickoff: 'Sat · 15:00',
        status: MatchStatus.upcoming,
        weight: 0.82,
        predictionCount: 684,
        minSats: 500,
        maxSats: 4000,
      ),
    ];
  }

  @override
  Future<List<Club>> getClubs() async => const [
    Club(
      id: 'c1',
      name: 'Manchester Blue',
      shortName: 'MB',
      members: 1248,
      accent: 0xFF65AFFF,
      isJoined: true,
    ),
    Club(
      id: 'c2',
      name: 'North London',
      shortName: 'NL',
      members: 986,
      accent: 0xFFF5F5F5,
      isJoined: false,
    ),
    Club(
      id: 'c3',
      name: 'Napoli Curva',
      shortName: 'NC',
      members: 743,
      accent: 0xFF79B9FF,
      isJoined: true,
    ),
    Club(
      id: 'c4',
      name: 'Brighton Seagulls',
      shortName: 'BS',
      members: 311,
      accent: 0xFF3DDC84,
      isJoined: false,
    ),
  ];

  @override
  Future<List<PredictionClaim>> getClaims() async => const [
    PredictionClaim(
      id: 'p1',
      match: 'Stuttgart vs Leverkusen',
      pick: 'Away',
      status: 'Won',
      stakeSats: 2400,
      weight: 1.31,
      payoutSats: 3144,
    ),
    PredictionClaim(
      id: 'p2',
      match: 'Napoli vs Udinese',
      pick: 'Home',
      status: 'Active',
      stakeSats: 1800,
      weight: 1.18,
      payoutSats: 0,
    ),
    PredictionClaim(
      id: 'p3',
      match: 'Brighton vs Brentford',
      pick: 'Draw',
      status: 'Active',
      stakeSats: 1200,
      weight: 1.06,
      payoutSats: 0,
    ),
    PredictionClaim(
      id: 'p4',
      match: 'Athletic vs Sociedad',
      pick: 'Home',
      status: 'Lost',
      stakeSats: 800,
      weight: 0.94,
      payoutSats: 0,
    ),
  ];
}
