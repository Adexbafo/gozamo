enum MatchStatus { upcoming, live, settled }

enum PredictionSide { home, draw, away }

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
    this.score,
    this.liveMinute,
  });

  final String id;
  final String league;
  final String home;
  final String away;
  final String homeCode;
  final String awayCode;
  final String kickoff;
  final MatchStatus status;
  final double weight;
  final int predictionCount;
  final int minSats;
  final int maxSats;
  final String? score;
  final int? liveMinute;
}

class Club {
  const Club({
    required this.id,
    required this.name,
    required this.shortName,
    required this.members,
    required this.accent,
    required this.isJoined,
  });

  final String id;
  final String name;
  final String shortName;
  final int members;
  final int accent;
  final bool isJoined;
}

class PredictionClaim {
  const PredictionClaim({
    required this.id,
    required this.match,
    required this.pick,
    required this.status,
    required this.stakeSats,
    required this.weight,
    required this.payoutSats,
  });

  final String id;
  final String match;
  final String pick;
  final String status;
  final int stakeSats;
  final double weight;
  final int payoutSats;
}
