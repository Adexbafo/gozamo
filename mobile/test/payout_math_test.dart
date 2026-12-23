import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/core/models/models.dart';
import 'package:mobile/core/utils/formatters.dart';

MatchFixture payoutFixture({
  MatchStatus status = MatchStatus.upcoming,
  double maintenanceFeeRate = 0.07,
  double earlyBonusPct = 0.12,
  double weight = 1.25,
}) {
  return MatchFixture(
    id: 'test',
    league: 'Test League',
    home: 'Home',
    away: 'Away',
    homeCode: 'HOM',
    awayCode: 'AWA',
    kickoff: '2026-01-01T12:00:00Z',
    status: status,
    weight: weight,
    predictionCount: 10,
    minSats: 500,
    maxSats: 5000,
    maintenanceFeeRate: maintenanceFeeRate,
    earlyBonusPct: earlyBonusPct,
    poolTotalSats: 420000,
  );
}

void main() {
  group('prediction stake guardrails', () {
    test('minimum and maximum stake boundaries clamp consistently', () {
      final match = payoutFixture();

      expect(499.clamp(match.minSats, match.maxSats), match.minSats);
      expect(500.clamp(match.minSats, match.maxSats), match.minSats);
      expect(5000.clamp(match.minSats, match.maxSats), match.maxSats);
      expect(5001.clamp(match.minSats, match.maxSats), match.maxSats);
    });

    test('negative and unusually large stakes clamp to boundaries', () {
      final match = payoutFixture();

      expect((-1000).clamp(match.minSats, match.maxSats), match.minSats);
      expect((100000).clamp(match.minSats, match.maxSats), match.maxSats);
    });
  });

  group('XMR and sats conversion', () {
    test('round trip conversions preserve representative sat amounts', () {
      for (final sats in [500, 2400, 2900000, 5000000]) {
        expect(xmrToSats(satsToXmr(sats)), sats);
      }
    });

    test('sub-sat XMR rounding uses nearest sat', () {
      expect(xmrToSats(1 / kSatsPerXmr), 1);
      expect(xmrToSats(0.0000005), 1);
      expect(xmrToSats(0), 0);
    });
  });

  group('fee and effective weight math', () {
    test('maintenance fee stays within display guardrails', () {
      for (final feeRate in [0.05, 0.07, 0.10]) {
        expect(feeRate, greaterThanOrEqualTo(kMinFeeRate));
        expect(feeRate, lessThanOrEqualTo(kMaxFeeRate));
      }
      expect(kMinFeeRate, 0.05);
      expect(kMaxFeeRate, 0.10);
    });

    test('fee and net contribution are bounded for min and max stakes', () {
      final match = payoutFixture();

      for (final stake in [match.minSats, match.maxSats]) {
        final estimate = match.estimatePayout(
          stakeSats: stake,
          side: PredictionSide.home,
        );
        expect(estimate.feeSats, (stake * match.maintenanceFeeRate).round());
        expect(estimate.netContributionSats, stake - estimate.feeSats);
        expect(estimate.feeSats, greaterThanOrEqualTo(0));
        expect(estimate.feeSats, lessThan(stake));
      }
    });

    test('effective weight combines match, team, and early bonus', () {
      final match = payoutFixture(earlyBonusPct: 0.12, weight: 1.25);

      final weight = match.effectiveWeightFor(PredictionSide.home);
      expect(weight, closeTo(1.25 * 1.04 * 1.12, 0.000001));
    });

    test('live matches have no early-join bonus', () {
      final live = payoutFixture(status: MatchStatus.live, earlyBonusPct: 0.20);

      expect(live.effectiveEarlyBonusPct, 0.0);
      expect(live.effectiveWeightFor(PredictionSide.draw), 1.25 * 1.18);
    });

    test('upcoming matches retain the early-join bonus', () {
      final upcoming = payoutFixture(
        status: MatchStatus.upcoming,
        earlyBonusPct: 0.20,
      );

      expect(upcoming.effectiveEarlyBonusPct, 0.20);
      expect(
        upcoming.effectiveWeightFor(PredictionSide.draw),
        closeTo(1.25 * 1.18 * 1.20, 0.000001),
      );
    });
  });
}
