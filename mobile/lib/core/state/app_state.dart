import 'package:flutter/material.dart';

import '../models/models.dart';
import '../repositories/mock_repository.dart';

/// App-wide prototype state coordinating Signer mode, privacy/Tor settings,
/// identity backup status, and live in-memory claims updates.
class AppState extends ChangeNotifier {
  AppState({MatchRepository? repository})
      : _repository = repository ?? MockMatchRepository();

  final MatchRepository _repository;

  SignerMode _signerMode = SignerMode.local;
  bool _torEnabled = true;
  bool _privateRelaysEnabled = true;
  bool _notificationsEnabled = true;
  bool _hasBackedUpKey = false;
  bool _isLocked = false;
  String _npub = 'npub1gz7x2k9v0q3l8m5r4w6t2y9u8i7o6p5a4s3d2f1g0h';
  String _nip05 = 'you@gozamo.social';
  int _tabIndex = 0;

  List<PredictionClaim> _claims = [];
  bool _claimsLoaded = false;
  bool _claimsLoading = false;

  SignerMode get signerMode => _signerMode;
  bool get torEnabled => _torEnabled;
  bool get privateRelaysEnabled => _privateRelaysEnabled;
  bool get notificationsEnabled => _notificationsEnabled;
  bool get hasBackedUpKey => _hasBackedUpKey;
  bool get isLocked => _isLocked;
  String get npub => _npub;
  String get nip05 => _nip05;
  int get tabIndex => _tabIndex;
  List<PredictionClaim> get claims => List.unmodifiable(_claims);
  bool get claimsLoaded => _claimsLoaded;
  bool get claimsLoading => _claimsLoading;

  int get pendingClaimsCount =>
      _claims.where((c) => c.status == ClaimStatus.pending).length;

  Future<void> ensureClaimsLoaded() async {
    if (_claimsLoaded || _claimsLoading) return;
    _claimsLoading = true;
    try {
      final fetched = await _repository.getClaims();
      _claims = List<PredictionClaim>.from(fetched);
      _claimsLoaded = true;
    } finally {
      _claimsLoading = false;
      notifyListeners();
    }
  }

  void setTabIndex(int index) {
    if (_tabIndex == index) return;
    _tabIndex = index;
    notifyListeners();
  }

  void setSignerMode(SignerMode mode) {
    if (_signerMode == mode) return;
    _signerMode = mode;
    notifyListeners();
  }

  void setTorEnabled(bool value) {
    if (_torEnabled == value) return;
    _torEnabled = value;
    notifyListeners();
  }

  void setPrivateRelaysEnabled(bool value) {
    if (_privateRelaysEnabled == value) return;
    _privateRelaysEnabled = value;
    notifyListeners();
  }

  void setNotificationsEnabled(bool value) {
    if (_notificationsEnabled == value) return;
    _notificationsEnabled = value;
    notifyListeners();
  }

  void setLocked(bool value) {
    if (_isLocked == value) return;
    _isLocked = value;
    notifyListeners();
  }

  void markKeyBackedUp() {
    _hasBackedUpKey = true;
    notifyListeners();
  }

  void completeSignUp({required String newNpub, SignerMode mode = SignerMode.local}) {
    _npub = newNpub;
    _nip05 = 'anon@gozamo.social';
    _signerMode = mode;
    _hasBackedUpKey = true;
    notifyListeners();
  }

  void importIdentity({
    required String newNpub,
    required SignerMode mode,
    String? nip05,
  }) {
    _npub = newNpub;
    _signerMode = mode;
    if (nip05 != null && nip05.isNotEmpty) {
      _nip05 = nip05;
    }
    notifyListeners();
  }

  void addPredictionClaim(PredictionClaim claim) {
    _claims = [claim, ..._claims];
    _claimsLoaded = true;
    notifyListeners();
  }

  void markClaimClaimed({
    required String claimId,
    required PayoutRail rail,
    required String ref,
    required String destination,
    required DateTime paidAt,
  }) {
    _claims = _claims.map((claim) {
      if (claim.id != claimId) return claim;
      return claim.copyWith(
        status: ClaimStatus.claimed,
        paidRail: rail,
        paidRef: ref,
        destination: destination,
        paidAt: paidAt,
      );
    }).toList();
    notifyListeners();
  }

  void markAllPendingClaimed({
    required PayoutRail rail,
    required String ref,
    required String destination,
    required DateTime paidAt,
  }) {
    _claims = _claims.map((claim) {
      if (!claim.status.isPendingClaim) return claim;
      return claim.copyWith(
        status: ClaimStatus.claimed,
        paidRail: rail,
        paidRef: ref,
        destination: destination,
        paidAt: paidAt,
      );
    }).toList();
    notifyListeners();
  }
}

class AppStateScope extends InheritedNotifier<AppState> {
  const AppStateScope({
    super.key,
    required AppState state,
    required super.child,
  }) : super(notifier: state);

  static AppState of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<AppStateScope>();
    assert(scope != null, 'No AppStateScope found in widget tree.');
    return scope!.notifier!;
  }

  static AppState? maybeOf(BuildContext context) {
    return context.dependOnInheritedWidgetOfExactType<AppStateScope>()?.notifier;
  }
}
