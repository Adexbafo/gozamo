import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';

import '../models/models.dart';
import '../config/api_config.dart';
import '../network/api_client.dart';
import '../repositories/gozamo_repository.dart';
import '../repositories/mock_repository.dart';
import '../repositories/remote_gozamo_repository.dart';

/// App-wide prototype state coordinating Signer mode, privacy/Tor settings,
/// identity backup status, and live in-memory claims updates.
class AppState extends ChangeNotifier {
  AppState({GozamoRepository? repository})
    : _claimsRepository =
          repository ??
          (ApiConfig.useMockApi
              ? MockGozamoRepository()
              : RemoteGozamoRepository(ApiClient(baseUrl: ApiConfig.baseUrl)));

  AppState.withRepository(GozamoRepository repository)
    : _claimsRepository = repository;

  final GozamoRepository _claimsRepository;
  String? _lastError;
  int? _lastErrorStatusCode;
  bool get isRemote => ApiConfig.useMockApi == false;
  String? get lastError => _lastError;
  int? get lastErrorStatusCode => _lastErrorStatusCode;
  GozamoRepository get repository => _claimsRepository;

  SignerMode _signerMode = SignerMode.local;
  bool _torEnabled = true;
  bool _privateRelaysEnabled = true;
  bool _notificationsEnabled = true;
  bool _hasBackedUpKey = false;
  bool _isLocked = false;
  String? _nwcUri;
  PayoutRail _defaultPayoutRail = PayoutRail.lightning;
  String _moneroSubaddress = '';
  String _npub = 'npub1gz7x2k9v0q3l8m5r4w6t2y9u8i7o6p5a4s3d2f1g0h';
  String _nip05 = 'you@gozamo.social';
  Nip05Status _nip05Status = Nip05Status.unverified;
  String? _nip05Error;
  bool _nip05Verifying = false;
  String _lud16 = '';
  String _displayName = 'GoZaMo';
  String _name = 'gozamo';
  String _about = '';
  String _avatarUrl = '';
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
  Nip05Status get nip05Status => _nip05Status;
  String? get nip05Error => _nip05Error;
  bool get nip05Verifying => _nip05Verifying;
  String get lud16 => _lud16;
  String get displayName => _displayName;
  String get name => _name;
  String get about => _about;
  String get avatarUrl => _avatarUrl;
  int get tabIndex => _tabIndex;
  String? get nwcUri => _nwcUri;
  bool get hasNwcConnection => _nwcUri != null && _nwcUri!.isNotEmpty;
  PayoutRail get defaultPayoutRail => _defaultPayoutRail;
  String get moneroSubaddress => _moneroSubaddress;
  String? get nwcRelayHost {
    final uri = _nwcUri;
    if (uri == null) return null;
    try {
      final parsed = Uri.parse(uri);
      final relay = parsed.queryParameters['relay'];
      if (relay == null || relay.isEmpty) return null;
      final relayUri = Uri.parse(relay);
      return relayUri.host.isEmpty ? null : relayUri.host;
    } catch (_) {
      return null;
    }
  }

  List<PredictionClaim> get claims => List.unmodifiable(_claims);
  bool get claimsLoaded => _claimsLoaded;
  bool get claimsLoading => _claimsLoading;

  int get pendingClaimsCount =>
      _claims.where((c) => c.status == ClaimStatus.pending).length;

  Future<void> ensureClaimsLoaded() async {
    if (_claimsLoaded || _claimsLoading) return;
    _claimsLoading = true;
    _lastError = null;
    _lastErrorStatusCode = null;
    notifyListeners();
    try {
      final fetched = await _claimsRepository.getClaims();
      _claims = List<PredictionClaim>.from(fetched);
      _claimsLoaded = true;
    } catch (error) {
      _lastError = error.toString();
      _lastErrorStatusCode = error is ApiException ? error.statusCode : null;
      _claims = [];
      _claimsLoaded = false;
    } finally {
      _claimsLoading = false;
      notifyListeners();
    }
  }

  Future<void> retryClaims() async {
    _claimsLoaded = false;
    await ensureClaimsLoaded();
  }

  Future<void> authenticateNostr({
    required String pubkey,
    required String sig,
    String? npub,
  }) async {
    final challenge = await _claimsRepository.createAuthChallenge();
    await _claimsRepository.verifyAuth(
      pubkey: pubkey,
      sig: sig,
      createdAt: DateTime.now().millisecondsSinceEpoch ~/ 1000,
      kind: 27235,
      tags: [
        ['challenge', challenge.nonce],
      ],
      content: challenge.nonce,
      npub: npub,
    );
  }

  void setTabIndex(int index) {
    if (_tabIndex == index) return;
    _tabIndex = index;
    notifyListeners();
  }

  void setSignerMode(SignerMode mode) {
    if (mode == SignerMode.amber &&
        defaultTargetPlatform != TargetPlatform.android) {
      return;
    }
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
    if (value) {
      _nwcUri = null;
      _moneroSubaddress = '';
      _lud16 = '';
      _claims = [];
      _claimsLoaded = false;
    }
    _isLocked = value;
    notifyListeners();
  }

  bool connectNwcUri(String uri) {
    final trimmed = uri.trim();
    if (!trimmed.startsWith('nostr+walletconnect://')) return false;
    final parsed = Uri.tryParse(trimmed);
    if (parsed == null || parsed.host.isEmpty) return false;
    _nwcUri = trimmed;
    notifyListeners();
    return true;
  }

  void disconnectNwc() {
    if (_nwcUri == null) return;
    _nwcUri = null;
    notifyListeners();
  }

  void setDefaultPayoutRail(PayoutRail rail) {
    if (_defaultPayoutRail == rail) return;
    _defaultPayoutRail = rail;
    notifyListeners();
  }

  void setMoneroSubaddress(String value) {
    if (_moneroSubaddress == value) return;
    _moneroSubaddress = value;
    notifyListeners();
  }

  void setNip05(String value) {
    final normalized = value.trim().toLowerCase();
    if (_nip05 == normalized) return;
    _nip05 = normalized;
    _nip05Status = Nip05Status.unverified;
    _nip05Error = null;
    notifyListeners();
  }

  void setNip05Status(Nip05Status status, {String? error}) {
    _nip05Status = status;
    _nip05Error = error;
    notifyListeners();
  }

  void setLud16(String value) {
    final normalized = value.trim().toLowerCase();
    if (_lud16 == normalized) return;
    _lud16 = normalized;
    notifyListeners();
  }

  Future<void> updateProfile({
    required String displayName,
    required String name,
    required String about,
    required String avatar,
    required String nip05,
    required String lud16,
  }) async {
    final result = await _claimsRepository.updateProfile(
      displayName: displayName,
      name: name,
      about: about,
      avatar: avatar,
      nip05: nip05,
      lud16: lud16,
    );
    _displayName = result['display_name']?.toString() ?? displayName.trim();
    _name = result['name']?.toString() ?? name.trim();
    _about = result['about']?.toString() ?? about.trim();
    _avatarUrl = result['avatar']?.toString() ?? avatar.trim();
    _nip05 =
        result['nip05']?.toString().trim().toLowerCase() ??
        nip05.trim().toLowerCase();
    _lud16 =
        result['lud16']?.toString().trim().toLowerCase() ??
        lud16.trim().toLowerCase();
    _nip05Status = Nip05Status.unverified;
    _nip05Error = null;
    notifyListeners();
  }

  Future<void> verifyNip05({String? nip05}) async {
    final target = (nip05 ?? _nip05).trim().toLowerCase();
    if (target.isEmpty) {
      _nip05Status = Nip05Status.failed;
      _nip05Error = 'Enter a NIP-05 identifier (name@domain).';
      notifyListeners();
      return;
    }
    _nip05 = target;
    _nip05Verifying = true;
    _nip05Error = null;
    notifyListeners();
    try {
      final result = await _claimsRepository.verifyNip05(target);
      _nip05Status = result.status;
      _nip05Error = result.error;
    } catch (error) {
      _nip05Status = Nip05Status.failed;
      _nip05Error = error.toString();
    } finally {
      _nip05Verifying = false;
      notifyListeners();
    }
  }

  Future<PayoutRoutePreview> resolvePayoutRoute({
    String? lud16,
    String? nip05,
  }) {
    return _claimsRepository.resolvePayoutRoute(
      lud16: lud16 ?? _lud16,
      nip05: nip05 ?? _nip05,
    );
  }

  void markKeyBackedUp() {
    _hasBackedUpKey = true;
    notifyListeners();
  }

  void completeSignUp({
    required String newNpub,
    SignerMode mode = SignerMode.local,
  }) {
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
    return context
        .dependOnInheritedWidgetOfExactType<AppStateScope>()
        ?.notifier;
  }
}
