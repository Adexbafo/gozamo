import 'package:flutter/material.dart';

import '../../core/models/models.dart';
import '../../core/state/app_state.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/shared_widgets.dart';
import '../../core/widgets/team_logo.dart';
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
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              TeamLogo(
                                code: state.displayName.isNotEmpty
                                    ? state.displayName
                                    : state.name,
                                networkUrl: state.avatarUrl,
                                size: 52,
                                backgroundColor: AppTheme.emerald,
                                foregroundColor: AppTheme.obsidian,
                                fontSize: 16,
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
                                    if (state.displayName.isNotEmpty) ...[
                                      const SizedBox(height: 2),
                                      Text(
                                        state.displayName,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                    ],
                                    const SizedBox(height: 2),
                                    Row(
                                      children: [
                                        Flexible(
                                          child: Text(
                                            state.nip05.isEmpty
                                                ? 'No NIP-05 set'
                                                : state.nip05,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              color: AppTheme.muted,
                                              fontSize: 13,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 6),
                                        Icon(
                                          switch (state.nip05Status) {
                                            Nip05Status.verified =>
                                              Icons.verified_rounded,
                                            Nip05Status.unverified =>
                                              Icons.help_outline_rounded,
                                            Nip05Status.failed =>
                                              Icons.error_outline_rounded,
                                          },
                                          size: 15,
                                          color: switch (state.nip05Status) {
                                            Nip05Status.verified =>
                                              AppTheme.emerald,
                                            Nip05Status.unverified =>
                                              AppTheme.amber,
                                            Nip05Status.failed =>
                                              AppTheme.danger,
                                          },
                                        ),
                                      ],
                                    ),
                                    if (state.lud16.isNotEmpty) ...[
                                      const SizedBox(height: 2),
                                      Text(
                                        'lud16: ${state.lud16}',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          color: AppTheme.emerald,
                                          fontSize: 12,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ],
                                    if (state.nip05Status ==
                                            Nip05Status.failed &&
                                        state.nip05Error != null) ...[
                                      const SizedBox(height: 3),
                                      Text(
                                        state.nip05Error!,
                                        style: const TextStyle(
                                          color: AppTheme.danger,
                                          fontSize: 11.5,
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                              Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  IconButton(
                                    tooltip: 'Edit profile',
                                    onPressed: () =>
                                        _showEditProfileSheet(context, state),
                                    icon: const Icon(Icons.edit_outlined),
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
                            ],
                          ),
                          const SizedBox(height: 12),
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: [
                              StatusBadge(
                                label: 'NIP-05 ${state.nip05Status.label}',
                                color: switch (state.nip05Status) {
                                  Nip05Status.verified => AppTheme.emerald,
                                  Nip05Status.unverified => AppTheme.amber,
                                  Nip05Status.failed => AppTheme.danger,
                                },
                                icon: switch (state.nip05Status) {
                                  Nip05Status.verified =>
                                    Icons.verified_outlined,
                                  Nip05Status.unverified => Icons.schedule,
                                  Nip05Status.failed => Icons.error_outline,
                                },
                              ),
                              StatusBadge(
                                label:
                                    '${state.signerMode.shortLabel.toUpperCase()} SIGNER',
                                color: AppTheme.emerald,
                                icon: Icons.shield_outlined,
                              ),
                              StatusBadge(
                                label: state.torEnabled ? 'TOR ON' : 'TOR OFF',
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
                                ? 'Tor routing requested · health unverified (simulated)'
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
                          leading: Icon(
                            Icons.verified_outlined,
                            color: state.nip05Status == Nip05Status.verified
                                ? AppTheme.emerald
                                : AppTheme.amber,
                          ),
                          title: const Text('NIP-05 & Lightning Address'),
                          subtitle: Text(
                            state.nip05Verifying
                                ? 'Verifying /.well-known/nostr.json…'
                                : 'Verify ${state.nip05.isEmpty ? 'NIP-05' : state.nip05} or set payout lud16',
                            style: const TextStyle(color: AppTheme.muted),
                          ),
                          trailing: const Icon(Icons.chevron_right),
                          onTap: () => _showNip05Sheet(context, state),
                        ),
                        const Divider(height: 1),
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

  void _showEditProfileSheet(BuildContext context, AppState state) {
    final displayNameController = TextEditingController(
      text: state.displayName,
    );
    final nameController = TextEditingController(text: state.name);
    final aboutController = TextEditingController(text: state.about);
    final avatarController = TextEditingController(text: state.avatarUrl);
    final nip05Controller = TextEditingController(text: state.nip05);
    final lud16Controller = TextEditingController(text: state.lud16);
    String? validationError;

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: AppTheme.slate,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) => StatefulBuilder(
        builder: (sheetContext, setModalState) => Padding(
          padding: EdgeInsets.fromLTRB(
            20,
            12,
            20,
            MediaQuery.viewInsetsOf(sheetContext).bottom + 24,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SheetHandle(),
                const SizedBox(height: 16),
                const Text(
                  'Edit profile',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: displayNameController,
                  decoration: const InputDecoration(
                    labelText: 'Display name',
                    hintText: 'Your display_name',
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: nameController,
                  decoration: const InputDecoration(
                    labelText: 'Name',
                    hintText: 'A short name',
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: aboutController,
                  minLines: 2,
                  maxLines: 4,
                  decoration: const InputDecoration(labelText: 'About'),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: avatarController,
                  autocorrect: false,
                  keyboardType: TextInputType.url,
                  decoration: InputDecoration(
                    labelText: 'Avatar URL',
                    hintText: 'https://example.com/avatar.jpg',
                    errorText: validationError,
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: nip05Controller,
                  autocorrect: false,
                  decoration: const InputDecoration(
                    labelText: 'NIP-05',
                    hintText: 'you@domain.com',
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: lud16Controller,
                  autocorrect: false,
                  decoration: const InputDecoration(
                    labelText: 'Lightning address / lud16',
                    hintText: 'pay@domain.com',
                  ),
                ),
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: () async {
                      final avatar = avatarController.text.trim();
                      final nip05 = nip05Controller.text.trim();
                      final lud16 = lud16Controller.text.trim();
                      final avatarError = avatar.isEmpty
                          ? null
                          : validateHttpsUrl(avatar);
                      final nip05Error = nip05.isEmpty
                          ? null
                          : validateLightningAddress(nip05);
                      final lud16Error = lud16.isEmpty
                          ? null
                          : validateLightningAddress(lud16);
                      final error = avatarError ?? nip05Error ?? lud16Error;
                      if (error != null) {
                        setModalState(() => validationError = error);
                        return;
                      }
                      try {
                        await state.updateProfile(
                          displayName: displayNameController.text,
                          name: nameController.text,
                          about: aboutController.text,
                          avatar: avatar,
                          nip05: nip05,
                          lud16: lud16,
                        );
                        if (!sheetContext.mounted) return;
                        Navigator.pop(sheetContext);
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('Profile updated')),
                        );
                      } catch (error) {
                        if (!sheetContext.mounted) return;
                        setModalState(() => validationError = error.toString());
                      }
                    },
                    child: const Text('Save profile'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ).whenComplete(() {
      displayNameController.dispose();
      nameController.dispose();
      aboutController.dispose();
      avatarController.dispose();
      nip05Controller.dispose();
      lud16Controller.dispose();
    });
  }

  void _showNip05Sheet(BuildContext context, AppState state) {
    final nip05Controller = TextEditingController(text: state.nip05);
    final lud16Controller = TextEditingController(text: state.lud16);
    String? validationError;

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: AppTheme.slate,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) => StatefulBuilder(
        builder: (sheetContext, setModalState) => Padding(
          padding: EdgeInsets.fromLTRB(
            20,
            12,
            20,
            MediaQuery.viewInsetsOf(sheetContext).bottom + 24,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SheetHandle(),
                const SizedBox(height: 16),
                const Text(
                  'NIP-05 & Lightning Address',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 6),
                const Text(
                  'Verification checks https://<domain>/.well-known/nostr.json against your Nostr pubkey. Claims route to lud16 first, then NIP-05 LNURL-pay if available.',
                  style: TextStyle(color: AppTheme.muted, fontSize: 12.5),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: nip05Controller,
                  autocorrect: false,
                  decoration: InputDecoration(
                    labelText: 'NIP-05 identifier',
                    hintText: 'user@domain.com',
                    errorText: validationError,
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: lud16Controller,
                  autocorrect: false,
                  decoration: const InputDecoration(
                    labelText: 'Lightning Address / lud16 (optional)',
                    hintText: 'pay@wallet.com',
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () async {
                          final nip05 = nip05Controller.text.trim();
                          final lud16 = lud16Controller.text.trim();
                          if (lud16.isNotEmpty) {
                            final err = validateLightningAddress(lud16);
                            if (err != null) {
                              setModalState(() => validationError = err);
                              return;
                            }
                          }
                          try {
                            await state.updateProfile(
                              displayName: state.displayName,
                              name: state.name,
                              about: state.about,
                              avatar: state.avatarUrl,
                              nip05: nip05,
                              lud16: lud16,
                            );
                            if (!sheetContext.mounted) return;
                            Navigator.pop(sheetContext);
                          } catch (error) {
                            if (!sheetContext.mounted) return;
                            setModalState(
                              () => validationError = error.toString(),
                            );
                          }
                        },
                        child: const Text('Save'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: () async {
                          final nip05 = nip05Controller.text.trim();
                          final err = validateLightningAddress(nip05);
                          if (err != null) {
                            setModalState(() => validationError = err);
                            return;
                          }
                          final lud16 = lud16Controller.text.trim();
                          if (lud16.isNotEmpty &&
                              validateLightningAddress(lud16) != null) {
                            setModalState(
                              () => validationError = validateLightningAddress(
                                lud16,
                              ),
                            );
                            return;
                          }
                          try {
                            await state.updateProfile(
                              displayName: state.displayName,
                              name: state.name,
                              about: state.about,
                              avatar: state.avatarUrl,
                              nip05: nip05,
                              lud16: lud16,
                            );
                            if (!sheetContext.mounted) return;
                            Navigator.pop(sheetContext);
                            await state.verifyNip05(nip05: nip05);
                          } catch (error) {
                            if (!sheetContext.mounted) return;
                            setModalState(
                              () => validationError = error.toString(),
                            );
                          }
                        },
                        icon: const Icon(Icons.verified_outlined, size: 17),
                        label: const Text('Verify NIP-05'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    ).whenComplete(() {
      nip05Controller.dispose();
      lud16Controller.dispose();
    });
  }
}
