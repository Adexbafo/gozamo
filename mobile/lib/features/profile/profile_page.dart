import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';

class ProfilePage extends StatefulWidget {
  const ProfilePage({super.key});

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  String signer = 'Local';
  bool tor = true;
  bool relays = true;
  bool notifications = true;

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 800;
    return CustomScrollView(
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
          sliver: SliverList.list(
            children: [
              const Text(
                'Profile & Signer',
                style: TextStyle(fontSize: 28, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 14),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    children: [
                      const CircleAvatar(
                        radius: 27,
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
                            const Text(
                              'npub1gz...7x2k',
                              style: TextStyle(
                                fontWeight: FontWeight.w900,
                                fontFeatures: [FontFeature.tabularFigures()],
                              ),
                            ),
                            const SizedBox(height: 3),
                            const Text(
                              'you@gozamo.social',
                              style: TextStyle(color: AppTheme.muted),
                            ),
                            const SizedBox(height: 8),
                            Row(
                              children: [
                                _PrivacyBadge(
                                  icon: Icons.shield,
                                  text: '$signer signer',
                                ),
                                const SizedBox(width: 6),
                                _PrivacyBadge(
                                  icon: Icons.visibility_off,
                                  text: 'Tor ${tor ? 'on' : 'off'}',
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        onPressed: () {},
                        icon: const Icon(Icons.copy_outlined),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
            ],
          ),
        ),
        SliverPadding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          sliver: SliverList.list(
            children: [
              const Text(
                'SIGNER',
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
                    Expanded(
                      child: _SignerCard(
                        title: 'Local key',
                        detail: 'On this device',
                        icon: Icons.key,
                        active: signer == 'Local',
                        onTap: () => setState(() => signer = 'Local'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _SignerCard(
                        title: 'Amber',
                        detail: 'NIP-55 intent',
                        icon: Icons.android,
                        active: signer == 'Amber',
                        onTap: () => setState(() => signer = 'Amber'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _SignerCard(
                        title: 'nbunker',
                        detail: 'NIP-46 remote',
                        icon: Icons.hub_outlined,
                        active: signer == 'nbunker',
                        onTap: () => setState(() => signer = 'nbunker'),
                      ),
                    ),
                  ],
                )
              else
                Column(
                  children: [
                    _SignerCard(
                      title: 'Local key',
                      detail: 'On this device',
                      icon: Icons.key,
                      active: signer == 'Local',
                      onTap: () => setState(() => signer = 'Local'),
                    ),
                    _SignerCard(
                      title: 'Amber',
                      detail: 'NIP-55 intent',
                      icon: Icons.android,
                      active: signer == 'Amber',
                      onTap: () => setState(() => signer = 'Amber'),
                    ),
                    _SignerCard(
                      title: 'nbunker',
                      detail: 'NIP-46 remote',
                      icon: Icons.hub_outlined,
                      active: signer == 'nbunker',
                      onTap: () => setState(() => signer = 'nbunker'),
                    ),
                  ],
                ),
              const SizedBox(height: 14),
              Card(
                child: Column(
                  children: [
                    SwitchListTile(
                      title: const Text('Tor relay routing'),
                      subtitle: Text(
                        tor ? 'Protected · 3 hops' : 'Disabled',
                        style: const TextStyle(color: AppTheme.muted),
                      ),
                      value: tor,
                      onChanged: (v) => setState(() => tor = v),
                      secondary: const Icon(Icons.security),
                    ),
                    const Divider(height: 1),
                    SwitchListTile(
                      title: const Text('Private relays'),
                      subtitle: Text(
                        relays ? '2 relays connected' : 'No relay connected',
                        style: const TextStyle(color: AppTheme.muted),
                      ),
                      value: relays,
                      onChanged: (v) => setState(() => relays = v),
                      secondary: const Icon(Icons.cell_tower),
                    ),
                    const Divider(height: 1),
                    SwitchListTile(
                      title: const Text('Match notifications'),
                      value: notifications,
                      onChanged: (v) => setState(() => notifications = v),
                      secondary: const Icon(Icons.notifications_outlined),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              Card(
                child: Column(
                  children: [
                    ListTile(
                      leading: const Icon(Icons.backup_outlined),
                      title: const Text('Backup nsec'),
                      subtitle: const Text(
                        'Copy, confirm, and store offline',
                        style: TextStyle(color: AppTheme.muted),
                      ),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => _backup(context),
                    ),
                    const Divider(height: 1),
                    ListTile(
                      leading: const Icon(Icons.login),
                      title: const Text('Import or remote sign in'),
                      subtitle: const Text(
                        'nsec, Amber, or nbunker URI',
                        style: TextStyle(color: AppTheme.muted),
                      ),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => _signIn(context),
                    ),
                    const Divider(height: 1),
                    ListTile(
                      leading: const Icon(Icons.lock_outline),
                      title: const Text('Lock app'),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () {},
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),
            ],
          ),
        ),
      ],
    );
  }

  void _backup(BuildContext context) {
    showModalBottomSheet(
      context: context,
      backgroundColor: AppTheme.slate,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Row(
              children: [
                Icon(Icons.warning_amber_rounded, color: AppTheme.amber),
                SizedBox(width: 8),
                Text(
                  'Back up your Nostr key',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
                ),
              ],
            ),
            const SizedBox(height: 12),
            const Text(
              'Anyone with this key controls your identity and predictions. Never share it or upload a screenshot.',
              style: TextStyle(color: AppTheme.muted),
            ),
            const SizedBox(height: 14),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFF0D151A),
                borderRadius: BorderRadius.circular(10),
              ),
              child: const SelectableText(
                'nsec1gz...prototype...x7q2',
                style: TextStyle(
                  fontFamily: 'monospace',
                  fontFeatures: [FontFeature.tabularFigures()],
                ),
              ),
            ),
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: () {
                  Navigator.pop(context);
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text(
                        'Key copied — confirm you stored it safely',
                      ),
                    ),
                  );
                },
                icon: const Icon(Icons.copy),
                label: const Text('Copy and confirm'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _signIn(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppTheme.slate,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          16,
          20,
          MediaQuery.viewInsetsOf(context).bottom + 20,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Sign in',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 14),
            const TextField(
              obscureText: true,
              decoration: InputDecoration(
                labelText: 'Local nsec',
                hintText: 'nsec1...',
              ),
            ),
            const SizedBox(height: 12),
            const TextField(
              decoration: InputDecoration(
                labelText: 'Remote signer URI',
                hintText: 'bunker:// or nostrconnect://',
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => setState(() => signer = 'Amber'),
                    icon: const Icon(Icons.android),
                    label: const Text('Open Amber'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('Import key'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _PrivacyBadge extends StatelessWidget {
  const _PrivacyBadge({required this.icon, required this.text});
  final IconData icon;
  final String text;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 5),
    decoration: BoxDecoration(
      color: const Color(0xFF173125),
      borderRadius: BorderRadius.circular(20),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 13, color: AppTheme.emerald),
        const SizedBox(width: 4),
        Text(
          text,
          style: const TextStyle(
            fontSize: 11,
            color: AppTheme.emerald,
            fontWeight: FontWeight.w800,
          ),
        ),
      ],
    ),
  );
}

class _SignerCard extends StatelessWidget {
  const _SignerCard({
    required this.title,
    required this.detail,
    required this.icon,
    required this.active,
    required this.onTap,
  });
  final String title, detail;
  final IconData icon;
  final bool active;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Card(
    color: active ? const Color(0xFF173125) : AppTheme.surface,
    child: InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          children: [
            Icon(icon, color: active ? AppTheme.emerald : AppTheme.muted),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                  Text(
                    detail,
                    style: const TextStyle(fontSize: 12, color: AppTheme.muted),
                  ),
                ],
              ),
            ),
            if (active)
              const Icon(Icons.check_circle, color: AppTheme.emerald, size: 18),
          ],
        ),
      ),
    ),
  );
}
