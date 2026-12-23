import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../core/config/api_config.dart';
import '../../core/services/app_info_service.dart';
import '../../core/state/app_state.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/shared_widgets.dart';

class HelpAboutPage extends StatefulWidget {
  const HelpAboutPage({
    super.key,
    this.appInfoService = const PackageAppInfoService(),
    this.updateService,
    this.showBackButton = false,
  });

  final AppInfoService appInfoService;
  final UpdateService? updateService;
  final bool showBackButton;

  @override
  State<HelpAboutPage> createState() => _HelpAboutPageState();
}

class _HelpAboutPageState extends State<HelpAboutPage> {
  late final UpdateService _updateService;
  AppInfo? _appInfo;
  UpdateCheckResult _updateResult = const UpdateCheckResult.idle(
    kFallbackVersion,
  );
  UpdateCheckScenario _mockScenario = UpdateCheckScenario.upToDate;
  bool _showTemplate = false;
  bool _showLicense = false;

  @override
  void initState() {
    super.initState();
    _updateService = widget.updateService ?? MockUpdateService();
    _loadAppInfo();
  }

  Future<void> _loadAppInfo() async {
    try {
      final info = await widget.appInfoService.getAppInfo();
      if (!mounted) return;
      setState(() {
        _appInfo = info;
        if (_updateResult.status == UpdateStatus.idle) {
          _updateResult = UpdateCheckResult.idle(info.version);
        }
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _appInfo = const AppInfo(
          appName: 'GoZaMo',
          version: kFallbackVersion,
          buildNumber: kFallbackBuildNumber,
          packageName: 'mobile',
          fromPlatform: false,
        );
      });
    }
  }

  Future<void> _checkForUpdate({UpdateCheckScenario? scenario}) async {
    final current = _appInfo?.version ?? kFallbackVersion;
    final selectedScenario = scenario ?? _mockScenario;
    setState(() {
      _mockScenario = selectedScenario;
      _updateResult = UpdateCheckResult(
        status: UpdateStatus.loading,
        currentVersion: current,
      );
    });

    try {
      final result = await _updateService.checkForUpdate(
        currentVersion: current,
        scenarioOverride: selectedScenario,
      );
      if (!mounted) return;
      setState(() => _updateResult = result);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _updateResult = UpdateCheckResult(
          status: UpdateStatus.error,
          currentVersion: current,
          errorMessage: 'Unable to check releases: $e',
          checkedAt: DateTime.now(),
        );
      });
    }
  }

  void _navigateToTab(BuildContext context, int tabIndex) {
    final state = AppStateScope.of(context);
    if (widget.showBackButton && Navigator.canPop(context)) {
      Navigator.pop(context);
    }
    state.setTabIndex(tabIndex);
  }

  @override
  Widget build(BuildContext context) {
    final state = AppStateScope.of(context);
    final info =
        _appInfo ??
        const AppInfo(
          appName: 'GoZaMo',
          version: kFallbackVersion,
          buildNumber: kFallbackBuildNumber,
          packageName: 'mobile',
          fromPlatform: false,
        );
    final wide = MediaQuery.sizeOf(context).width >= 820;
    final platform = defaultTargetPlatform.name;
    final template = buildFeedbackTemplate(
      info: info,
      signerMode: state.signerMode,
      torEnabled: state.torEnabled,
      platform: platform,
    );

    final content = Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 960),
        child: CustomScrollView(
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
              sliver: SliverList.list(
                children: [
                  Row(
                    children: [
                      if (widget.showBackButton) ...[
                        IconButton(
                          tooltip: 'Back',
                          onPressed: () => Navigator.maybePop(context),
                          icon: const Icon(Icons.arrow_back),
                          visualDensity: VisualDensity.compact,
                        ),
                        const SizedBox(width: 4),
                      ],
                      const Expanded(
                        child: Text(
                          'Help & About',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 28,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      const PrivacyStatusPill(compact: true),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 7,
                      ),
                      decoration: BoxDecoration(
                        color: ApiConfig.useMockApi
                            ? AppTheme.amber.withValues(alpha: 0.10)
                            : AppTheme.emerald.withValues(alpha: 0.10),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: ApiConfig.useMockApi
                              ? AppTheme.amber.withValues(alpha: 0.45)
                              : AppTheme.emerald.withValues(alpha: 0.45),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            ApiConfig.useMockApi
                                ? Icons.science_outlined
                                : Icons.cloud_outlined,
                            size: 14,
                            color: ApiConfig.useMockApi
                                ? AppTheme.amber
                                : AppTheme.emerald,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            ApiConfig.useMockApi
                                ? 'MOCK API'
                                : 'LIVE API · ${ApiConfig.baseUrl}',
                            style: TextStyle(
                              fontSize: 11,
                              color: ApiConfig.useMockApi
                                  ? AppTheme.amber
                                  : AppTheme.emerald,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  _AppIdentityCard(
                    info: info,
                    onCopyVersion: () => copyWithFeedback(
                      context,
                      'GoZaMo ${info.fullVersion}',
                      message: 'Version ${info.fullVersion} copied',
                    ),
                  ),
                  const SizedBox(height: 16),
                  _UpdateCheckCard(
                    result: _updateResult,
                    selectedScenario: _mockScenario,
                    onCheck: () => _checkForUpdate(),
                    onSelectScenario: (scenario) =>
                        _checkForUpdate(scenario: scenario),
                    onCopyReleaseUrl: (url) => copyWithFeedback(
                      context,
                      url,
                      message: 'Release URL copied',
                    ),
                  ),
                  const SizedBox(height: 16),
                  const _SectionLabel('HOW PAYOUTS & FEES WORK'),
                  const SizedBox(height: 8),
                  _PayoutRulesCard(
                    onOpenFormulaSheet: () => _showPayoutFormulaSheet(context),
                    onOpenMatches: () => _navigateToTab(context, 0),
                    onOpenClaims: () => _navigateToTab(context, 2),
                    onOpenProfile: () => _navigateToTab(context, 3),
                  ),
                  const SizedBox(height: 16),
                  if (wide)
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const _SectionLabel('FEEDBACK & ISSUES'),
                              const SizedBox(height: 8),
                              _FeedbackCard(
                                template: template,
                                expanded: _showTemplate,
                                onToggleTemplate: () => setState(
                                  () => _showTemplate = !_showTemplate,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const _SectionLabel('CONTRIBUTORS'),
                              const SizedBox(height: 8),
                              const _ContributorsCard(),
                              const SizedBox(height: 16),
                              const _SectionLabel('SOURCE & LICENSE'),
                              const SizedBox(height: 8),
                              _SourceLicenseCard(
                                expanded: _showLicense,
                                onToggleLicense: () => setState(
                                  () => _showLicense = !_showLicense,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    )
                  else ...[
                    const _SectionLabel('FEEDBACK & ISSUES'),
                    const SizedBox(height: 8),
                    _FeedbackCard(
                      template: template,
                      expanded: _showTemplate,
                      onToggleTemplate: () =>
                          setState(() => _showTemplate = !_showTemplate),
                    ),
                    const SizedBox(height: 16),
                    const _SectionLabel('CONTRIBUTORS'),
                    const SizedBox(height: 8),
                    const _ContributorsCard(),
                    const SizedBox(height: 16),
                    const _SectionLabel('SOURCE & LICENSE'),
                    const SizedBox(height: 8),
                    _SourceLicenseCard(
                      expanded: _showLicense,
                      onToggleLicense: () =>
                          setState(() => _showLicense = !_showLicense),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );

    if (widget.showBackButton) {
      return Scaffold(body: SafeArea(child: content));
    }
    return content;
  }

  void _showPayoutFormulaSheet(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: AppTheme.slate,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SheetHandle(),
            const SizedBox(height: 16),
            const Text(
              'Payouts & Fee Rules',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900),
            ),
            const SizedBox(height: 6),
            const Text(
              'Plain-language breakdown of how GoZaMo parimutuel pools settle.',
              style: TextStyle(color: AppTheme.muted, fontSize: 13),
            ),
            const SizedBox(height: 14),
            _RuleFormulaBox(
              title: '1. MAINTENANCE FEE (5%–10%)',
              body: 'Each fixture applies a 5%–10% maintenance fee before settlement. Net pool = gross pool − fee.',
            ),
            const SizedBox(height: 10),
            _RuleFormulaBox(
              title: '2. WEIGHTED ENTRY SHARE',
              body: 'Effective weight = base match weight × team/side weight × (1 + early-entry bonus). Earlier picks before kickoff earn a larger multiplier.',
            ),
            const SizedBox(height: 10),
            _RuleFormulaBox(
              title: '3. WINNER PAYOUT RANGE',
              body: 'After the final whistle, winning picks split the net pool proportionally by effective weight. Pre-match payout figures are estimates until settlement.',
            ),
            const SizedBox(height: 10),
            _RuleFormulaBox(
              title: '4. CLAIM RAILS & GUARDRAILS',
              body: 'Stakes stay within per-match min/max guardrails. Winners withdraw via Lightning (BOLT11 invoice / LNURL-withdraw) or Monero subaddress (95 base58 chars).',
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: () => Navigator.pop(context),
                style: FilledButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                ),
                child: const Text('Got it'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: const TextStyle(
        fontSize: 11,
        letterSpacing: 1,
        color: AppTheme.muted,
        fontWeight: FontWeight.w900,
      ),
    );
  }
}

class _AppIdentityCard extends StatelessWidget {
  const _AppIdentityCard({required this.info, required this.onCopyVersion});

  final AppInfo info;
  final VoidCallback onCopyVersion;

  @override
  Widget build(BuildContext context) {
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onCopyVersion,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              const CircleAvatar(
                radius: 26,
                backgroundColor: AppTheme.emerald,
                child: Text(
                  'GZ',
                  style: TextStyle(
                    color: AppTheme.obsidian,
                    fontWeight: FontWeight.w900,
                    fontSize: 17,
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'GoZaMo (Goal Zap Monero)',
                      style: TextStyle(
                        fontSize: 16.5,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 3),
                    const Text(
                      'Nostr-native football predictions with Lightning & Monero.',
                      style: TextStyle(color: AppTheme.muted, fontSize: 12.5),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        StatusBadge(
                          label: 'VERSION ${info.version}',
                          color: AppTheme.emerald,
                          icon: Icons.tag,
                        ),
                        StatusBadge(
                          label: 'BUILD ${info.buildNumber}',
                          color: AppTheme.muted,
                        ),
                        if (!info.fromPlatform)
                          const StatusBadge(
                            label: 'FALLBACK INFO',
                            color: AppTheme.amber,
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Copy version & build',
                onPressed: onCopyVersion,
                icon: const Icon(Icons.copy_outlined, size: 19),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _UpdateCheckCard extends StatelessWidget {
  const _UpdateCheckCard({
    required this.result,
    required this.selectedScenario,
    required this.onCheck,
    required this.onSelectScenario,
    required this.onCopyReleaseUrl,
  });

  final UpdateCheckResult result;
  final UpdateCheckScenario selectedScenario;
  final VoidCallback onCheck;
  final ValueChanged<UpdateCheckScenario> onSelectScenario;
  final ValueChanged<String> onCopyReleaseUrl;

  @override
  Widget build(BuildContext context) {
    final isLoading = result.status == UpdateStatus.loading;
    final badge = switch (result.status) {
      UpdateStatus.idle => null,
      UpdateStatus.loading => const StatusBadge(
        label: 'CHECKING',
        color: AppTheme.muted,
        icon: Icons.sync,
      ),
      UpdateStatus.upToDate => StatusBadge(
        label:
            'UP TO DATE · ${result.latestTag ?? 'v${result.currentVersion}'}',
        color: AppTheme.emerald,
        icon: Icons.check_circle_outline,
      ),
      UpdateStatus.updateAvailable => StatusBadge(
        label: 'UPDATE · ${result.latestTag ?? 'NEW'}',
        color: AppTheme.amber,
        icon: Icons.system_update_alt_rounded,
      ),
      UpdateStatus.error => const StatusBadge(
        label: 'OFFLINE / ERROR',
        color: AppTheme.danger,
        icon: Icons.cloud_off_rounded,
      ),
    };

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(
                  child: Wrap(
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.system_update_outlined,
                            color: AppTheme.emerald,
                            size: 20,
                          ),
                          SizedBox(width: 8),
                          Text(
                            'Updates',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ],
                      ),
                      ?badge,
                    ],
                  ),
                ),
                PopupMenuButton<UpdateCheckScenario>(
                  tooltip: 'Simulate update check state',
                  initialValue: selectedScenario,
                  onSelected: onSelectScenario,
                  icon: const Icon(
                    Icons.more_horiz,
                    size: 20,
                    color: AppTheme.muted,
                  ),
                  itemBuilder: (_) => UpdateCheckScenario.values
                      .map(
                        (scenario) => PopupMenuItem(
                          value: scenario,
                          child: Text('Mock: ${scenario.label}'),
                        ),
                      )
                      .toList(),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              'Checks latest release tag from github.com/$kRepoOwner/$kRepoName (mocked service).',
              style: const TextStyle(color: AppTheme.muted, fontSize: 12.5),
            ),
            const SizedBox(height: 12),
            if (isLoading)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 8),
                child: Row(
                  children: [
                    SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                    SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Checking GitHub releases…',
                        style: TextStyle(
                          color: AppTheme.muted,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              )
            else if (result.status == UpdateStatus.upToDate)
              _UpdateStatusBanner(
                color: AppTheme.emerald,
                icon: Icons.check_circle_outline,
                title: 'GoZaMo v${result.currentVersion} is up to date',
                subtitle: result.checkedAt != null
                    ? 'Checked ${formatTimestamp(result.checkedAt!)}'
                    : 'No newer release found.',
              )
            else if (result.status == UpdateStatus.updateAvailable)
              _UpdateStatusBanner(
                color: AppTheme.amber,
                icon: Icons.new_releases_outlined,
                title:
                    'Release ${result.latestTag} available (current v${result.currentVersion})',
                subtitle: result.releaseNotes ?? 'A newer release is ready.',
                trailing: OutlinedButton.icon(
                  onPressed: () => onCopyReleaseUrl(result.releaseUrl),
                  icon: const Icon(Icons.copy_outlined, size: 15),
                  label: const Text('Copy link'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppTheme.amber,
                    side: BorderSide(
                      color: AppTheme.amber.withValues(alpha: 0.45),
                    ),
                    visualDensity: VisualDensity.compact,
                  ),
                ),
              )
            else if (result.status == UpdateStatus.error)
              _UpdateStatusBanner(
                color: AppTheme.danger,
                icon: Icons.wifi_off_rounded,
                title: 'Update check failed',
                subtitle:
                    result.errorMessage ?? 'Check your connection and retry.',
              ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 10,
              runSpacing: 8,
              children: [
                FilledButton.icon(
                  onPressed: isLoading ? null : onCheck,
                  icon: Icon(
                    result.status == UpdateStatus.error
                        ? Icons.refresh
                        : Icons.download_done_outlined,
                    size: 17,
                  ),
                  label: Text(
                    result.status == UpdateStatus.error
                        ? 'Retry check'
                        : 'Check for update',
                  ),
                ),
                OutlinedButton.icon(
                  onPressed: () => onCopyReleaseUrl(kReleasesUrl),
                  icon: const Icon(Icons.open_in_new_rounded, size: 16),
                  label: const Text('Copy releases URL'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _UpdateStatusBanner extends StatelessWidget {
  const _UpdateStatusBanner({
    required this.color,
    required this.icon,
    required this.title,
    required this.subtitle,
    this.trailing,
  });

  final Color color;
  final IconData icon;
  final String title;
  final String subtitle;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, size: 18, color: color),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        color: color,
                        fontWeight: FontWeight.w800,
                        fontSize: 13,
                        fontFeatures: AppTheme.tabularFigures,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      subtitle,
                      style: const TextStyle(
                        color: Color(0xFFDCE5E1),
                        fontSize: 12,
                        height: 1.35,
                        fontFeatures: AppTheme.tabularFigures,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (trailing != null) ...[
            const SizedBox(height: 10),
            Align(alignment: Alignment.centerRight, child: trailing!),
          ],
        ],
      ),
    );
  }
}

class _PayoutRulesCard extends StatelessWidget {
  const _PayoutRulesCard({
    required this.onOpenFormulaSheet,
    required this.onOpenMatches,
    required this.onOpenClaims,
    required this.onOpenProfile,
  });

  final VoidCallback onOpenFormulaSheet;
  final VoidCallback onOpenMatches;
  final VoidCallback onOpenClaims;
  final VoidCallback onOpenProfile;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Column(
        children: [
          ListTile(
            leading: const Icon(
              Icons.calculate_outlined,
              color: AppTheme.emerald,
            ),
            title: const Text('Weighted pool formula'),
            subtitle: const Text(
              '5%–10% fee deducted · base weight + early bonus → net pool share',
              style: TextStyle(
                color: AppTheme.muted,
                fontFeatures: AppTheme.tabularFigures,
              ),
            ),
            trailing: const Icon(Icons.chevron_right),
            onTap: onOpenFormulaSheet,
          ),
          const Divider(height: 1),
          ListTile(
            leading: const Icon(Icons.sports_soccer_outlined),
            title: const Text('Stake guardrails & presets'),
            subtitle: const Text(
              'Per-match min/max limits with synchronized Sats & XMR input',
              style: TextStyle(color: AppTheme.muted),
            ),
            trailing: const Icon(Icons.arrow_forward, size: 17),
            onTap: onOpenMatches,
          ),
          const Divider(height: 1),
          ListTile(
            leading: const Icon(Icons.account_balance_wallet_outlined),
            title: const Text('Claiming sats & XMR'),
            subtitle: const Text(
              'Lightning (BOLT11 / LNURL-withdraw) or Monero subaddress',
              style: TextStyle(color: AppTheme.muted),
            ),
            trailing: const Icon(Icons.arrow_forward, size: 17),
            onTap: onOpenClaims,
          ),
          const Divider(height: 1),
          ListTile(
            leading: const Icon(Icons.shield_outlined),
            title: const Text('Signers & Tor routing'),
            subtitle: const Text(
              'Local key, Amber NIP-55, or nbunker NIP-46 over Tor',
              style: TextStyle(color: AppTheme.muted),
            ),
            trailing: const Icon(Icons.arrow_forward, size: 17),
            onTap: onOpenProfile,
          ),
        ],
      ),
    );
  }
}

class _FeedbackCard extends StatelessWidget {
  const _FeedbackCard({
    required this.template,
    required this.expanded,
    required this.onToggleTemplate,
  });

  final String template;
  final bool expanded;
  final VoidCallback onToggleTemplate;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Row(
              children: [
                Icon(
                  Icons.bug_report_outlined,
                  color: AppTheme.amber,
                  size: 20,
                ),
                SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'GitHub Issues',
                    style: TextStyle(
                      fontSize: 15.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            const Text(
              'Report bugs or suggest features at Adexbafo/gozamo. No external browser is launched in this prototype — copy the link or pre-filled template below.',
              style: TextStyle(
                color: AppTheme.muted,
                fontSize: 12.5,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: AppTheme.surfaceDeep,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: AppTheme.border),
              ),
              child: SelectableText(
                kIssuesUrl,
                style: const TextStyle(
                  fontFamily: 'monospace',
                  fontSize: 12,
                  color: AppTheme.emerald,
                ),
              ),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                FilledButton.icon(
                  onPressed: () => copyWithFeedback(
                    context,
                    kIssuesUrl,
                    message: 'GitHub Issues URL copied',
                  ),
                  icon: const Icon(Icons.open_in_new_rounded, size: 16),
                  label: const Text('Copy Issues URL'),
                ),
                OutlinedButton.icon(
                  onPressed: () => copyWithFeedback(
                    context,
                    template,
                    message: 'Feedback template copied',
                  ),
                  icon: const Icon(Icons.copy_outlined, size: 16),
                  label: const Text('Copy template'),
                ),
              ],
            ),
            const SizedBox(height: 6),
            TextButton.icon(
              onPressed: onToggleTemplate,
              icon: Icon(
                expanded ? Icons.expand_less : Icons.expand_more,
                size: 18,
              ),
              label: Text(
                expanded ? 'Hide template preview' : 'Preview issue template',
              ),
              style: TextButton.styleFrom(
                visualDensity: VisualDensity.compact,
                padding: EdgeInsets.zero,
              ),
            ),
            if (expanded) ...[
              const SizedBox(height: 6),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AppTheme.surfaceDeep,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: AppTheme.border),
                ),
                child: SelectableText(
                  template,
                  style: const TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 11.5,
                    color: Color(0xFFDCE5E1),
                    height: 1.4,
                    fontFeatures: AppTheme.tabularFigures,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _ContributorsCard extends StatelessWidget {
  const _ContributorsCard();

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Column(
        children: [
          for (var i = 0; i < kDefaultContributors.length; i++) ...[
            ListTile(
              leading: CircleAvatar(
                radius: 19,
                backgroundColor: Color(kDefaultContributors[i].accent),
                child: Text(
                  kDefaultContributors[i].initials,
                  style: const TextStyle(
                    color: AppTheme.obsidian,
                    fontWeight: FontWeight.w900,
                    fontSize: 12,
                  ),
                ),
              ),
              title: Text(
                kDefaultContributors[i].handle,
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
              subtitle: Text(
                kDefaultContributors[i].role,
                style: const TextStyle(color: AppTheme.muted, fontSize: 12),
              ),
            ),
            if (i < kDefaultContributors.length - 1) const Divider(height: 1),
          ],
          const Divider(height: 1),
          ListTile(
            leading: const Icon(Icons.groups_outlined, color: AppTheme.emerald),
            title: const Text('All GitHub contributors'),
            subtitle: const Text(
              kContributorsUrl,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: AppTheme.muted, fontSize: 12),
            ),
            trailing: IconButton(
              tooltip: 'Copy contributors URL',
              onPressed: () => copyWithFeedback(
                context,
                kContributorsUrl,
                message: 'Contributors URL copied',
              ),
              icon: const Icon(Icons.copy_outlined, size: 18),
            ),
            onTap: () => copyWithFeedback(
              context,
              kContributorsUrl,
              message: 'Contributors URL copied',
            ),
          ),
        ],
      ),
    );
  }
}

class _SourceLicenseCard extends StatelessWidget {
  const _SourceLicenseCard({
    required this.expanded,
    required this.onToggleLicense,
  });

  final bool expanded;
  final VoidCallback onToggleLicense;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(
                  Icons.code_rounded,
                  color: AppTheme.emerald,
                  size: 20,
                ),
                const SizedBox(width: 8),
                const Expanded(
                  child: Text(
                    'Source code',
                    style: TextStyle(
                      fontSize: 15.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                const StatusBadge(
                  label: 'MIT LICENSE',
                  color: AppTheme.emerald,
                ),
              ],
            ),
            const SizedBox(height: 8),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: AppTheme.surfaceDeep,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: AppTheme.border),
              ),
              child: const SelectableText(
                kRepoUrl,
                style: TextStyle(
                  fontFamily: 'monospace',
                  fontSize: 12,
                  color: AppTheme.emerald,
                ),
              ),
            ),
            const SizedBox(height: 10),
            const Text(
              'Open-source software licensed under the MIT License. Free to inspect, modify, and redistribute with attribution.',
              style: TextStyle(
                color: AppTheme.muted,
                fontSize: 12.5,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                OutlinedButton.icon(
                  onPressed: () => copyWithFeedback(
                    context,
                    kRepoUrl,
                    message: 'Repository URL copied',
                  ),
                  icon: const Icon(Icons.copy_outlined, size: 16),
                  label: const Text('Copy repo URL'),
                ),
                TextButton.icon(
                  onPressed: onToggleLicense,
                  icon: Icon(
                    expanded ? Icons.expand_less : Icons.expand_more,
                    size: 18,
                  ),
                  label: Text(expanded ? 'Hide MIT summary' : 'MIT summary'),
                ),
              ],
            ),
            if (expanded) ...[
              const SizedBox(height: 8),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AppTheme.surfaceDeep,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: AppTheme.border),
                ),
                child: const Text(
                  'MIT License · Permission is hereby granted, free of charge, to use, copy, modify, merge, publish, distribute, sublicense, and/or sell copies of the software, provided the copyright and permission notice are included. Software is provided "as is", without warranty of any kind.',
                  style: TextStyle(
                    fontSize: 11.5,
                    color: Color(0xFFDCE5E1),
                    height: 1.4,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _RuleFormulaBox extends StatelessWidget {
  const _RuleFormulaBox({required this.title, required this.body});
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppTheme.surfaceDeep,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppTheme.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              fontSize: 10.5,
              letterSpacing: 0.7,
              color: AppTheme.emerald,
              fontWeight: FontWeight.w900,
              fontFeatures: AppTheme.tabularFigures,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            body,
            style: const TextStyle(
              fontSize: 12.5,
              color: Color(0xFFDCE5E1),
              height: 1.4,
              fontFeatures: AppTheme.tabularFigures,
            ),
          ),
        ],
      ),
    );
  }
}
