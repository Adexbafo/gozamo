import 'package:flutter/material.dart';

import '../../core/models/models.dart';
import '../../core/state/app_state.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/shared_widgets.dart';
import '../about/help_about_page.dart';
import '../app_shell.dart';
import 'nostr_auth_sheets.dart';

class ProfilePage extends StatelessWidget {
  const ProfilePage({super.key});

  @override
  Widget build(BuildContext context) {
    final state = AppStateScope.of(context);
    final wide = MediaQuery.sizeOf(context).width >= 820;

    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 960),
        child: CustomScrollView(
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
              sliver: SliverList.list(
                children: [
                  Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'Profile & Signer',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 28,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      const PrivacyStatusPill(),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Row(
                        children: [
                          const CircleAvatar(
                            radius: 26,
                            backgroundColor: AppTheme.emerald,
                            child: Text(
                              'Z',
                              style: TextStyle(
                                color: AppTheme.obsidian,
                                fontWeight: FontWeight.w900,
                                fontSize: 20,
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  shortenKey(state.npub),
                                  style: const TextStyle(
                                    fontFamily: 'monospace',
                                    fontWeight: FontWeight.w900,
                                    fontSize: 15,
                                    fontFeatures: AppTheme.tabularFigures,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  state.nip05,
                                  style: const TextStyle(
                                    color: AppTheme.muted,
                                    fontSize: 13,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Wrap(
                                  spacing: 6,
                                  runSpacing: 6,
                                  children: [
                                    StatusBadge(
                                      label:
                                          '${state.signerMode.shortLabel.toUpperCase()} SIGNER',
                                      color: AppTheme.emerald,
                                      icon: Icons.shield_outlined,
                                    ),
                                    StatusBadge(
                                      label: state.torEnabled
                                          ? 'TOR ON'
                                          : 'TOR OFF',
                                      color: state.torEnabled
                                          ? AppTheme.emerald
                                          : AppTheme.amber,
                                      icon: Icons.visibility_off_outlined,
                                    ),
                                    StatusBadge(
                                      label: state.hasBackedUpKey
                                          ? 'BACKED UP'
                                          : 'BACKUP NEEDED',
                                      color: state.hasBackedUpKey
                                          ? AppTheme.emerald
                                          : AppTheme.amber,
                                      icon: state.hasBackedUpKey
                                          ? Icons.check_circle_outline
                                          : Icons.warning_amber_rounded,
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            tooltip: 'Copy npub',
                            onPressed: () => copyWithFeedback(
                              context,
                              state.npub,
                              message: 'Public npub copied',
                            ),
                            icon: const Icon(Icons.copy_outlined),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  const Text(
                    'SIGNER MODE',
                    style: TextStyle(
                      fontSize: 11,
                      letterSpacing: 1,
                      color: AppTheme.muted,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(height: 8),
                  if (wide)
                    Row(
                      children: [
                        for (var i = 0; i < SignerMode.values.length; i++) ...[
                          Expanded(
                            child: SignerModeTile(
                              mode: SignerMode.values[i],
                              active: state.signerMode == SignerMode.values[i],
                              onTap: () =>
                                  state.setSignerMode(SignerMode.values[i]),
                            ),
                          ),
                          if (i < SignerMode.values.length - 1)
                            const SizedBox(width: 8),
                        ],
                      ],
                    )
                  else
                    Column(
                      children: [
                        for (var i = 0; i < SignerMode.values.length; i++) ...[
                          SignerModeTile(
                            mode: SignerMode.values[i],
                            active: state.signerMode == SignerMode.values[i],
                            onTap: () =>
                                state.setSignerMode(SignerMode.values[i]),
                          ),
                          if (i < SignerMode.values.length - 1)
                            const SizedBox(height: 8),
                        ],
                      ],
                    ),
                  const SizedBox(height: 16),
                  const Text(
                    'PRIVACY & ALERTS',
                    style: TextStyle(
                      fontSize: 11,
                      letterSpacing: 1,
                      color: AppTheme.muted,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Card(
                    child: Column(
                      children: [
                        SwitchListTile(
                          title: const Text('Tor relay routing'),
                          subtitle: Text(
                            state.torEnabled
                                ? 'Protected · 3 hops active (mock)'
                                : 'Disabled · direct IP to relays',
                            style: const TextStyle(
                              color: AppTheme.muted,
                              fontFeatures: AppTheme.tabularFigures,
                            ),
                          ),
                          value: state.torEnabled,
                          onChanged: state.setTorEnabled,
                          secondary: Icon(
                            Icons.security,
                            color: state.torEnabled
                                ? AppTheme.emerald
                                : AppTheme.amber,
                          ),
                        ),
                        const Divider(height: 1),
                        SwitchListTile(
                          title: const Text('Private relays'),
                          subtitle: Text(
                            state.privateRelaysEnabled
                                ? '2 relays connected'
                                : 'No private relay connected',
                            style: const TextStyle(
                              color: AppTheme.muted,
                              fontFeatures: AppTheme.tabularFigures,
                            ),
                          ),
                          value: state.privateRelaysEnabled,
                          onChanged: state.setPrivateRelaysEnabled,
                          secondary: Icon(
                            Icons.cell_tower,
                            color: state.privateRelaysEnabled
                                ? AppTheme.emerald
                                : AppTheme.muted,
                          ),
                        ),
                        const Divider(height: 1),
                        SwitchListTile(
                          title: const Text('Match notifications'),
                          subtitle: const Text(
                            'Kickoff, goal, and payout reminders',
                            style: TextStyle(color: AppTheme.muted),
                          ),
                          value: state.notificationsEnabled,
                          onChanged: state.setNotificationsEnabled,
                          secondary: const Icon(Icons.notifications_outlined),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'NOSTR ACCOUNT & KEYS',
                    style: TextStyle(
                      fontSize: 11,
                      letterSpacing: 1,
                      color: AppTheme.muted,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Card(
                    child: Column(
                      children: [
                        ListTile(
                          leading: const Icon(
                            Icons.person_add_alt_1_outlined,
                            color: AppTheme.emerald,
                          ),
                          title: const Text('Sign up (generate new nsec)'),
                          subtitle: const Text(
                            'Masked display with required offline backup confirmation',
                            style: TextStyle(color: AppTheme.muted),
                          ),
                          trailing: const Icon(Icons.chevron_right),
                          onTap: () => showNostrSignUpSheet(context),
                        ),
                        const Divider(height: 1),
                        ListTile(
                          leading: Icon(
                            Icons.backup_outlined,
                            color: state.hasBackedUpKey
                                ? AppTheme.emerald
                                : AppTheme.amber,
                          ),
                          title: const Text('Backup nsec'),
                          subtitle: Text(
                            state.hasBackedUpKey
                                ? 'Confirmed — view or copy masked key'
                                : 'Action needed: reveal, copy, and confirm backup',
                            style: const TextStyle(color: AppTheme.muted),
                          ),
                          trailing: const Icon(Icons.chevron_right),
                          onTap: () => showBackupNsecSheet(context),
                        ),
                        const Divider(height: 1),
                        ListTile(
                          leading: const Icon(Icons.login),
                          title: const Text('Import or remote sign in'),
                          subtitle: const Text(
                            'Local nsec, Amber (NIP-55 · Android only), or nbunker (NIP-46)',
                            style: TextStyle(color: AppTheme.muted),
                          ),
                          trailing: const Icon(Icons.chevron_right),
                          onTap: () => showSignInSheet(context),
                        ),
                        const Divider(height: 1),
                        ListTile(
                          leading: const Icon(Icons.lock_outline),
                          title: const Text('Lock app'),
                          subtitle: const Text(
                            'Require session unlock to return',
                            style: TextStyle(color: AppTheme.muted),
                          ),
                          trailing: const Icon(Icons.chevron_right),
                          onTap: () => state.setLocked(true),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'SUPPORT',
                    style: TextStyle(
                      fontSize: 11,
                      letterSpacing: 1,
                      color: AppTheme.muted,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Card(
                    child: ListTile(
                      leading: const Icon(
                        Icons.help_outline_rounded,
                        color: AppTheme.emerald,
                      ),
                      title: const Text('Help & About'),
                      subtitle: const Text(
                        'Version, updates, payout rules, feedback & MIT license',
                        style: TextStyle(color: AppTheme.muted),
                      ),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () {
                        if (MediaQuery.sizeOf(context).width >= 900) {
                          state.setTabIndex(AppShell.helpTabIndex);
                        } else {
                          Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) =>
                                  const HelpAboutPage(showBackButton: true),
                            ),
                          );
                        }
                      },
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
