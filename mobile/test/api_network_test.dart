import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mobile/core/models/models.dart';
import 'package:mobile/core/network/api_client.dart';
import 'package:mobile/core/repositories/remote_gozamo_repository.dart';

void main() {
  test('ApiClient attaches bearer token and decodes JSON', () async {
    final client = ApiClient(
      baseUrl: 'http://localhost/api/v1',
      client: MockClient((request) async {
        expect(request.headers['authorization'], 'Bearer secret');
        return http.Response(
          jsonEncode({'ok': true}),
          200,
          headers: {'content-type': 'application/json'},
        );
      }),
    );
    client.setBearerToken('secret');

    final result = await client.get('/fixtures');

    expect(result['ok'], isTrue);
  });

  test('ApiClient surfaces API and network typed exceptions', () async {
    final apiClient = ApiClient(
      baseUrl: 'http://localhost/api/v1',
      client: MockClient(
        (_) async => http.Response(
          jsonEncode({'message': 'Invalid stake'}),
          422,
          headers: {'content-type': 'application/json'},
        ),
      ),
    );

    await expectLater(
      apiClient.post('/fixtures/1/predictions'),
      throwsA(
        isA<ApiException>().having(
          (error) => error.statusCode,
          'statusCode',
          422,
        ),
      ),
    );
  });

  test('Remote repository maps fixture JSON', () async {
    final apiClient = ApiClient(
      baseUrl: 'http://localhost/api/v1',
      client: MockClient((request) async {
        expect(request.url.path, '/api/v1/fixtures');
        return http.Response(
          jsonEncode({
            'fixtures': [
              {
                'id': 12,
                'league': 'Premier League',
                'home_team': 'Manchester City',
                'away_team': 'Arsenal',
                'home_code': 'MCI',
                'away_code': 'ARS',
                'kickoff_at': '2026-12-22T20:00:00+00:00',
                'status': 'upcoming',
                'home_score': null,
                'away_score': null,
                'result_side': null,
                'min_sats': 500,
                'max_sats': 8000,
                'fee_bps': 700,
                'base_weight': 1.12,
                'early_bonus_pct': 12,
                'pool_sats': 842000,
              },
            ],
          }),
          200,
          headers: {'content-type': 'application/json'},
        );
      }),
    );
    final repository = RemoteGozamoRepository(apiClient);

    final fixtures = await repository.getMatches();

    expect(fixtures, hasLength(1));
    expect(fixtures.first.id, '12');
    expect(fixtures.first.home, 'Manchester City');
    expect(fixtures.first.status, MatchStatus.upcoming);
    expect(fixtures.first.maintenanceFeeRate, 0.07);
  });

  test('Remote repository maps prediction and clubs JSON', () async {
    final apiClient = ApiClient(
      baseUrl: 'http://localhost/api/v1',
      client: MockClient((request) async {
        if (request.url.path.endsWith('/predictions')) {
          return http.Response(
            jsonEncode({
              'prediction_id': 42,
              'payment_rail': 'sats',
              'payment_request': 'lnbc2400n1mock',
              'expires_at': '2026-12-22T21:00:00+00:00',
              'breakdown': {
                'stake_sats': 2400,
                'fee_bps': 700,
                'fee_sats': 168,
                'net_pool_sats': 2232,
                'match_weight': 1.12,
                'early_bonus_pct': 12,
                'effective_weight': 1.2544,
              },
            }),
            201,
            headers: {'content-type': 'application/json'},
          );
        }
        return http.Response(
          jsonEncode({
            'clubs': [
              {
                'id': 3,
                'name': 'Napoli Curva',
                'short_name': 'NC',
                'members_count': 743,
                'accent_color': 0xFF79B9FF,
                'is_joined': true,
              },
            ],
          }),
          200,
          headers: {'content-type': 'application/json'},
        );
      }),
    );
    final repository = RemoteGozamoRepository(apiClient);

    final receipt = await repository.createPrediction(
      fixtureId: '12',
      side: PredictionSide.home,
      rail: PayoutRail.lightning,
      stakeSats: 2400,
    );
    final clubs = await repository.getClubs();

    expect(receipt.predictionId, '42');
    expect(receipt.paymentRequest, 'lnbc2400n1mock');
    expect(receipt.breakdown['fee_sats'], 168);
    expect(clubs.first.name, 'Napoli Curva');
    expect(clubs.first.isJoined, isTrue);
  });
}
