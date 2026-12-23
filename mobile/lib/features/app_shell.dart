import 'package:flutter/material.dart';

import '../core/state/app_state.dart';
import '../core/theme/app_theme.dart';
import 'about/help_about_page.dart';
import 'claims/claims_page.dart';
import 'clubs/clubs_page.dart';
import 'matches/matches_page.dart';
import 'profile/profile_page.dart';
import 'wallet/wallet_page.dart';

class AppShell extends StatelessWidget {
  const AppShell({super.key});

  static const int helpTabIndex = 5;

  static const _pages = [
    MatchesPage(),
    ClubsPage(),
    ClaimsPage(),
    WalletPage(),
    ProfilePage(),
    HelpAboutPage(),
  ];

  @override
  Widget build(BuildContext context) {
    final state = AppStateScope.of(context);
    final wide = MediaQuery.sizeOf(context).width >= 900;
    final pendingCount = state.pendingClaimsCount;
    final helpSelected = wide && state.tabIndex == helpTabIndex;
    final effectivePageIndex = wide
        ? state.tabIndex
        : state.tabIndex.clamp(0, 5);

    if (state.isLocked) {
      return Scaffold(
        body: SafeArea(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 360),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 68,
                      height: 68,
                      decoration: BoxDecoration(
                        color: AppTheme.activeTint,
                        shape: BoxShape.circle,
                        border: Border.all(color: AppTheme.activeBorder),
                      ),
                      child: const Icon(
                        Icons.lock_outline_rounded,
                        size: 32,
                        color: AppTheme.emerald,
                      ),
                    ),
                    const SizedBox(height: 18),
                    const Text(
                      'GoZaMo Locked',
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'Unlock with your local session to continue.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: AppTheme.muted),
                    ),
                    const SizedBox(height: 22),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        onPressed: () => state.setLocked(false),
                        icon: const Icon(Icons.lock_open_rounded),
                        label: const Text('Unlock app'),
                        style: FilledButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 14),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    }

    Widget claimsIcon(bool selected) {
      final icon = Icon(
        selected
            ? Icons.account_balance_wallet
            : Icons.account_balance_wallet_outlined,
      );
      if (pendingCount == 0) return icon;
      return Badge.count(
        count: pendingCount,
        backgroundColor: AppTheme.emerald,
        textColor: AppTheme.obsidian,
        child: icon,
      );
    }

    final items = [
      const NavigationDestination(
        icon: Icon(Icons.sports_soccer_outlined),
        selectedIcon: Icon(Icons.sports_soccer),
        label: 'Matches',
      ),
      const NavigationDestination(
        icon: Icon(Icons.groups_outlined),
        selectedIcon: Icon(Icons.groups),
        label: 'Clubs',
      ),
      NavigationDestination(
        icon: claimsIcon(false),
        selectedIcon: claimsIcon(true),
        label: 'Claims',
      ),
      const NavigationDestination(
        icon: Icon(Icons.account_balance_wallet_outlined),
        selectedIcon: Icon(Icons.account_balance_wallet),
        label: 'Wallet',
      ),
      const NavigationDestination(
        icon: Icon(Icons.person_outline),
        selectedIcon: Icon(Icons.person),
        label: 'Profile',
      ),
    ];

    return Scaffold(
      body: SafeArea(
        child: Row(
          children: [
            if (wide) ...[
              NavigationRail(
                backgroundColor: AppTheme.obsidian,
                selectedIndex: helpSelected ? null : state.tabIndex.clamp(0, 4),
                onDestinationSelected: state.setTabIndex,
                labelType: NavigationRailLabelType.all,
                indicatorColor: AppTheme.activeTint,
                selectedIconTheme: const IconThemeData(color: AppTheme.emerald),
                unselectedIconTheme: const IconThemeData(color: AppTheme.muted),
                selectedLabelTextStyle: const TextStyle(
                  color: AppTheme.emerald,
                  fontWeight: FontWeight.w800,
                  fontSize: 12,
                ),
                unselectedLabelTextStyle: const TextStyle(
                  color: AppTheme.muted,
                  fontWeight: FontWeight.w600,
                  fontSize: 12,
                ),
                leading: Padding(
                  padding: EdgeInsets.only(top: 12, bottom: 24),
                  child: Column(
                    children: [
                      CircleAvatar(
                        radius: 20,
                        backgroundColor: AppTheme.emerald,
                        child: Padding(
                          padding: const EdgeInsets.all(3),
                          child: Image.asset(
                            'assets/branding/gozamo_logo.png',
                            fit: BoxFit.contain,
                          ),
                        ),
                      ),
                      SizedBox(height: 6),
                      Text(
                        'GoZaMo',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          color: AppTheme.muted,
                        ),
                      ),
                    ],
                  ),
                ),
                trailing: Expanded(
                  child: Align(
                    alignment: Alignment.bottomCenter,
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: 16),
                      child: _HelpAboutRailItem(
                        selected: helpSelected,
                        onTap: () => state.setTabIndex(helpTabIndex),
                      ),
                    ),
                  ),
                ),
                destinations: items
                    .map(
                      (e) => NavigationRailDestination(
                        icon: e.icon,
                        selectedIcon: e.selectedIcon,
                        label: Text(e.label),
                      ),
                    )
                    .toList(),
              ),
              const VerticalDivider(width: 1, thickness: 1),
            ],
            Expanded(
              child: IndexedStack(index: effectivePageIndex, children: _pages),
            ),
          ],
        ),
      ),
      bottomNavigationBar: wide
          ? null
          : NavigationBar(
              selectedIndex: state.tabIndex.clamp(0, 4),
              onDestinationSelected: state.setTabIndex,
              destinations: items,
            ),
    );
  }
}

class _HelpAboutRailItem extends StatelessWidget {
  const _HelpAboutRailItem({required this.selected, required this.onTap});

  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final fg = selected ? AppTheme.emerald : AppTheme.muted;
    return Semantics(
      button: true,
      selected: selected,
      label: 'Help & About',
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 56,
                height: 32,
                decoration: BoxDecoration(
                  color: selected ? AppTheme.activeTint : Colors.transparent,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Icon(
                  selected ? Icons.help_rounded : Icons.help_outline_rounded,
                  color: fg,
                  size: 22,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Help & About',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 11,
                  color: fg,
                  fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
