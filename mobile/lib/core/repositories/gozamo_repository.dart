import '../models/models.dart';

class AuthChallenge {
  const AuthChallenge({required this.nonce, required this.expiresAt});
  final String nonce;
  final String expiresAt;
}

class PredictionReceipt {
  const PredictionReceipt({
    required this.predictionId,
    required this.paymentRail,
    required this.paymentRequest,
    required this.expiresAt,
    required this.breakdown,
  });
  final String predictionId;
  final String paymentRail;
  final String paymentRequest;
  final String expiresAt;
  final Map<String, dynamic> breakdown;
}

class WithdrawalReceipt {
  const WithdrawalReceipt({
    required this.predictionId,
    required this.claimStatus,
    required this.reference,
  });
  final String predictionId;
  final String claimStatus;
  final String reference;
}

class Nip05VerificationResult {
  const Nip05VerificationResult({
    required this.verified,
    required this.status,
    required this.nip05,
    this.error,
  });

  final bool verified;
  final Nip05Status status;
  final String nip05;
  final String? error;
}

abstract class GozamoRepository {
  Future<AuthChallenge> createAuthChallenge();
  Future<String> verifyAuth({
    required String pubkey,
    required String sig,
    required int createdAt,
    required int kind,
    required List<List<dynamic>> tags,
    required String content,
    String? npub,
  });
  Future<Map<String, dynamic>> getMe();
  Future<Map<String, dynamic>> updateProfile({
    String? displayName,
    String? name,
    String? about,
    String? avatar,
    String? nip05,
    String? lud16,
  });
  Future<Nip05VerificationResult> verifyNip05(String nip05);
  Future<PayoutRoutePreview> resolvePayoutRoute({String? lud16, String? nip05});

  Future<List<MatchFixture>> getMatches({String? status, String? search});
  Future<MatchFixture> getMatch(String id);
  Future<PredictionReceipt> createPrediction({
    required String fixtureId,
    required PredictionSide side,
    required PayoutRail rail,
    required int stakeSats,
  });
  Future<Map<String, dynamic>> getPrediction(String id);

  Future<List<PredictionClaim>> getClaims();
  Future<WithdrawalReceipt> withdrawClaim({
    required String predictionId,
    required PayoutRail rail,
    required String destination,
  });

  Future<List<Club>> getClubs({String? search});
  Future<void> joinClub(String id);
  Future<void> leaveClub(String id);
  Future<List<ClubMessage>> getClubMessages(String id);
  Future<ClubMessage> postClubMessage(String id, String body);
}
