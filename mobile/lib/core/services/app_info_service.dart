import '../models/models.dart';
import '../utils/formatters.dart';

import 'package:package_info_plus/package_info_plus.dart';

/// Repository links for GoZaMo.
const String kRepoOwner = 'Adexbafo';
const String kRepoName = 'gozamo';
const String kRepoUrl = 'https://github.com/$kRepoOwner/$kRepoName';
const String kIssuesUrl = '$kRepoUrl/issues';
const String kContributorsUrl = '$kRepoUrl/graphs/contributors';
const String kReleasesUrl = '$kRepoUrl/releases';
const String kLatestReleaseApiUrl =
    'https://api.github.com/repos/$kRepoOwner/$kRepoName/releases/latest';

/// Fallback values kept in sync with `pubspec.yaml` (`version: 1.0.0+1`).
const String kFallbackVersion = '1.0.0';
const String kFallbackBuildNumber = '1';

class AppInfo {
  const AppInfo({
    required this.appName,
    required this.version,
    required this.buildNumber,
    required this.packageName,
    this.fromPlatform = false,
  });

  final String appName;
  final String version;
  final String buildNumber;
  final String packageName;
  final bool fromPlatform;

  String get fullVersion => '$version+$buildNumber';
  String get tag => 'v$version';
}

abstract class AppInfoService {
  Future<AppInfo> getAppInfo();
}

/// Graceful fallback implementation used when platform metadata is unavailable.
class FallbackAppInfoService implements AppInfoService {
  const FallbackAppInfoService({
    this.fallback = const AppInfo(
      appName: 'GoZaMo',
      version: kFallbackVersion,
      buildNumber: kFallbackBuildNumber,
      packageName: 'mobile',
      fromPlatform: false,
    ),
  });

  final AppInfo fallback;

  @override
  Future<AppInfo> getAppInfo() async => fallback;
}

/// Reads real platform metadata, falling back safely if it cannot be loaded.
class PackageAppInfoService implements AppInfoService {
  const PackageAppInfoService({this.fallback = const FallbackAppInfoService()});

  final FallbackAppInfoService fallback;

  @override
  Future<AppInfo> getAppInfo() async {
    try {
      final info = await PackageInfo.fromPlatform();
      return AppInfo(
        appName: info.appName,
        version: info.version,
        buildNumber: info.buildNumber,
        packageName: info.packageName,
        fromPlatform: true,
      );
    } catch (_) {
      return fallback.getAppInfo();
    }
  }
}

enum UpdateStatus { idle, loading, upToDate, updateAvailable, error }

enum UpdateCheckScenario {
  upToDate('Up to date'),
  updateAvailable('Update available'),
  offlineError('Offline / error');

  const UpdateCheckScenario(this.label);
  final String label;
}

class UpdateCheckResult {
  const UpdateCheckResult({
    required this.status,
    required this.currentVersion,
    this.latestTag,
    this.releaseUrl = kReleasesUrl,
    this.releaseNotes,
    this.checkedAt,
    this.errorMessage,
  });

  final UpdateStatus status;
  final String currentVersion;
  final String? latestTag;
  final String releaseUrl;
  final String? releaseNotes;
  final DateTime? checkedAt;
  final String? errorMessage;

  const UpdateCheckResult.idle(String currentVersion)
    : this(status: UpdateStatus.idle, currentVersion: currentVersion);
}

abstract class UpdateService {
  Future<UpdateCheckResult> checkForUpdate({
    required String currentVersion,
    UpdateCheckScenario? scenarioOverride,
  });
}

/// Mockable GitHub release checker simulating `GET /releases/latest`.
/// Replace with an HTTP client call over Tor/direct when wiring APIs.
class MockUpdateService implements UpdateService {
  MockUpdateService({
    this.defaultScenario = UpdateCheckScenario.upToDate,
    this.delay = const Duration(milliseconds: 350),
  });

  final UpdateCheckScenario defaultScenario;
  final Duration delay;

  @override
  Future<UpdateCheckResult> checkForUpdate({
    required String currentVersion,
    UpdateCheckScenario? scenarioOverride,
  }) async {
    await Future<void>.delayed(delay);
    final scenario = scenarioOverride ?? defaultScenario;
    final now = DateTime.now();

    return switch (scenario) {
      UpdateCheckScenario.upToDate => UpdateCheckResult(
        status: UpdateStatus.upToDate,
        currentVersion: currentVersion,
        latestTag: 'v$currentVersion',
        releaseUrl: '$kReleasesUrl/tag/v$currentVersion',
        releaseNotes: 'You are running the latest published release.',
        checkedAt: now,
      ),
      UpdateCheckScenario.updateAvailable => UpdateCheckResult(
        status: UpdateStatus.updateAvailable,
        currentVersion: currentVersion,
        latestTag: 'v1.1.0',
        releaseUrl: '$kReleasesUrl/tag/v1.1.0',
        releaseNotes: 'Improved LNURL-withdraw retry handling, faster Tor relay bootstrap, and settled match formula polish.',
        checkedAt: now,
      ),
      UpdateCheckScenario.offlineError => UpdateCheckResult(
        status: UpdateStatus.error,
        currentVersion: currentVersion,
        errorMessage:
            'Could not reach GitHub releases (offline or Tor circuit timeout).',
        checkedAt: now,
      ),
    };
  }
}

class Contributor {
  const Contributor({
    required this.handle,
    required this.role,
    required this.initials,
    required this.accent,
  });

  final String handle;
  final String role;
  final String initials;
  final int accent;
}

const List<Contributor> kDefaultContributors = [
  Contributor(
    handle: '@Adexbafo',
    role: 'Creator & maintainer',
    initials: 'AB',
    accent: 0xFF35D07F,
  ),
  Contributor(
    handle: 'Community contributors',
    role: 'UI, Nostr & protocol reviews',
    initials: 'GZ',
    accent: 0xFFFFB547,
  ),
];

String buildFeedbackTemplate({
  required AppInfo info,
  required SignerMode signerMode,
  required bool torEnabled,
  required String platform,
}) {
  final timestamp = formatTimestamp(DateTime.now());
  return '''
### Summary
<!-- Describe the bug or feature idea concisely -->

### Steps to reproduce
1. 
2. 
3. 

### Expected vs actual behavior
- Expected: 
- Actual: 

### Environment
- App: ${info.appName} ${info.fullVersion} (${info.fromPlatform ? 'platform' : 'fallback'})
- Platform: $platform
- Signer mode: ${signerMode.title} (${signerMode.protocol})
- Tor routing: ${torEnabled ? 'on' : 'off'}
- Reported at: $timestamp
''';
}
