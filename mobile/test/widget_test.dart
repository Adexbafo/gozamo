import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/core/models/models.dart';
import 'package:mobile/core/services/app_info_service.dart';
import 'package:mobile/core/network/api_client.dart';
import 'package:mobile/core/repositories/mock_repository.dart';
import 'package:mobile/core/state/app_state.dart';
import 'package:mobile/core/theme/app_theme.dart';
import 'package:mobile/core/utils/formatters.dart';
import 'package:mobile/core/widgets/shared_widgets.dart';
import 'package:mobile/core/widgets/team_logo.dart';
import 'package:mobile/features/about/help_about_page.dart';
import 'package:mobile/main.dart';

class UnauthorizedClaimsRepository extends MockGozamoRepository {
  @override
  Future<List<PredictionClaim>> getClaims() async {
    throw const ApiException('Unauthenticated', statusCode: 401);
  }
}

void main() {
  testWidgets('Edit profile sheet validates avatar URLs', (tester) async {
    await tester.pumpWidget(const GoZaMoApp());
    await tester.pumpAndSettle();

    await tester.tap(find.text('Profile'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Edit profile'));
    await tester.pumpAndSettle();

    expect(find.text('Edit profile'), findsOneWidget);
    await tester.enterText(
      find.widgetWithText(TextField, 'Avatar URL'),
      'javascript:alert(1)',
    );
    await tester.tap(find.text('Save profile'));
    await tester.pumpAndSettle();
    expect(find.text('Only https:// URLs are allowed.'), findsOneWidget);
  });

  testWidgets('Tor status is honestly labelled as simulated', (tester) async {
    await tester.pumpWidget(const GoZaMoApp());
    await tester.pumpAndSettle();

    await tester.tap(find.text('Profile'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Tor relay routing'),
      300,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.pumpAndSettle();

    expect(
      find.text('Tor routing requested · health unverified (simulated)'),
      findsOneWidget,
    );
    expect(find.textContaining('3 hops active'), findsNothing);
  });

  testWidgets('TeamLogo falls back to a monogram for invalid URLs', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark,
        home: const Scaffold(
          body: TeamLogo(
            code: 'MC',
            networkUrl: 'javascript:alert(1)',
            size: 44,
          ),
        ),
      ),
    );
    await tester.pump();

    expect(find.text('MC'), findsOneWidget);
  });

  testWidgets('Amber signer tile is labelled and disabled off Android', (
    tester,
  ) async {
    addTearDown(() => debugDefaultTargetPlatformOverride = null);

    for (final platform in [
      TargetPlatform.linux,
      TargetPlatform.macOS,
      TargetPlatform.windows,
      TargetPlatform.iOS,
    ]) {
      debugDefaultTargetPlatformOverride = platform;
      var tapped = false;
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.dark,
          home: Scaffold(
            body: SignerModeTile(
              mode: SignerMode.amber,
              active: false,
              onTap: () => tapped = true,
            ),
          ),
        ),
      );

      expect(
        find.text('External signer · Android only · use Local key or nbunker'),
        findsOneWidget,
      );
      await tester.tap(find.byType(InkWell));
      await tester.pump();
      expect(tapped, isFalse);
    }
    debugDefaultTargetPlatformOverride = null;
  });

  testWidgets(
    'Sign In sheet opens from Profile without inherited scope errors',
    (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.linux;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(const GoZaMoApp());
      await tester.pumpAndSettle();

      await tester.tap(find.text('Profile'));
      await tester.pumpAndSettle();

      final signInTile = find.text('Import or remote sign in');
      await tester.scrollUntilVisible(
        signInTile,
        300,
        scrollable: find.byType(Scrollable).last,
      );
      await tester.pumpAndSettle();
      await tester.tap(signInTile);
      await tester.pumpAndSettle();

      expect(find.text('Sign in or connect signer'), findsOneWidget);
      expect(find.text('Local'), findsOneWidget);
      expect(find.text('Amber · Android only'), findsOneWidget);
      expect(find.text('nbunker'), findsOneWidget);
      expect(
        find.text(
          'Amber NIP-55 is Android-only. Use Local key or nbunker (NIP-46) on this platform.',
        ),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
      debugDefaultTargetPlatformOverride = null;
    },
  );

  testWidgets('Unauthorized claims show Nostr sign-in empty state', (
    tester,
  ) async {
    final state = AppState(repository: UnauthorizedClaimsRepository());
    addTearDown(state.dispose);

    await tester.pumpWidget(GoZaMoApp(state: state));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Claims'));
    await tester.pumpAndSettle();

    expect(find.text('Sign in with Nostr to view your claims'), findsOneWidget);
    expect(find.text('Go to Profile & Signer'), findsOneWidget);
    expect(find.textContaining('Unauthenticated'), findsNothing);

    await tester.tap(find.text('Go to Profile & Signer'));
    await tester.pumpAndSettle();
    expect(find.text('Profile & Signer'), findsOneWidget);
  });

  testWidgets('GoZaMo app renders matches and empty search state', (
    tester,
  ) async {
    await tester.pumpWidget(const GoZaMoApp());
    await tester.pumpAndSettle();

    expect(find.text('Matches'), findsWidgets);
    expect(find.text('Manchester City'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'NonexistentClubXYZ');
    await tester.pumpAndSettle();

    expect(find.text('No matching fixtures'), findsOneWidget);
    expect(find.text('Show all fixtures'), findsOneWidget);

    await tester.tap(find.text('Show all fixtures'));
    await tester.pumpAndSettle();
    expect(find.text('Manchester City'), findsOneWidget);
  });

  testWidgets(
    'Prediction sheet syncs Sats/XMR, enforces guardrails, and shows receipt',
    (tester) async {
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(const GoZaMoApp());
      await tester.pumpAndSettle();

      await tester.tap(find.text('Manchester City'));
      await tester.pumpAndSettle();

      expect(find.text('PAYOUT & FEE BREAKDOWN'), findsOneWidget);
      expect(find.text('Est. potential payout'), findsOneWidget);

      // Switch to Max preset
      await tester.tap(find.textContaining('Max · 8,000'));
      await tester.pumpAndSettle();
      expect(find.text('Confirm 8,000 sats'), findsOneWidget);

      // Switch to XMR and verify synchronized equivalent value
      await tester.tap(find.text('XMR'));
      await tester.pumpAndSettle();
      expect(find.text('Confirm 0.002759 XMR'), findsOneWidget);

      // Enter out-of-range amount to verify guardrail disables confirm
      final stakeField = find.byType(TextField).last;
      await tester.enterText(stakeField, '0.000010');
      await tester.pumpAndSettle();
      expect(find.textContaining('Below minimum'), findsOneWidget);

      final useMinBtn = find.text('Use min');
      expect(useMinBtn, findsOneWidget);
      await tester.tap(useMinBtn);
      await tester.pumpAndSettle();
      expect(find.textContaining('Below minimum'), findsNothing);

      // Confirm and verify receipt sheet
      final confirmBtn = find.textContaining('Confirm ');
      await tester.ensureVisible(confirmBtn);
      await tester.pumpAndSettle();
      await tester.tap(confirmBtn);
      await tester.pump(const Duration(milliseconds: 450));
      await tester.pumpAndSettle();

      expect(find.text('Prediction confirmed'), findsOneWidget);
      expect(find.text('MOCK XMR TIP REF'), findsOneWidget);
      expect(find.text('View in Claims'), findsOneWidget);
    },
  );

  testWidgets(
    'Claims page shows weighted breakdown and validates XMR claim flow',
    (tester) async {
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(const GoZaMoApp());
      await tester.pumpAndSettle();

      await tester.tap(find.text('Claims'));
      await tester.pumpAndSettle();

      expect(find.text('PENDING CLAIM'), findsOneWidget);
      expect(find.text('CLAIMED'), findsOneWidget);
      expect(find.textContaining('Leverkusen won 1–3'), findsOneWidget);

      // Open pending claim sheet (defaults to NIP-05 LNURL-pay auto preview)
      await tester.tap(find.text('Stuttgart vs Leverkusen'));
      await tester.pumpAndSettle();

      expect(find.text('Claim payout'), findsOneWidget);
      expect(find.text('NIP-05 LNURL-PAY'), findsOneWidget);

      // Switch to manual entry to pick Claim XMR
      await tester.tap(find.text('Use manual'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Claim XMR'));
      await tester.pumpAndSettle();

      // Invalid subaddress should show validation error
      await tester.enterText(find.byType(TextField), 'not_a_monero_address');
      await tester.pumpAndSettle();
      expect(
        find.text(
          'Monero addresses must start with 8 (subaddress) or 4 (primary).',
        ),
        findsOneWidget,
      );

      // Fill demo subaddress and proceed through preview + confirmation
      await tester.tap(find.text('Use demo subaddress'));
      await tester.pumpAndSettle();
      expect(
        find.text('Valid 95-character Monero subaddress.'),
        findsOneWidget,
      );

      await tester.tap(find.textContaining('Review claim (0.'));
      await tester.pumpAndSettle();
      expect(find.text('CONFIRM PAYOUT DESTINATION'), findsOneWidget);
      await tester.tap(find.text('Confirm & claim'));
      await tester.pump(const Duration(milliseconds: 450));
      await tester.pumpAndSettle();

      expect(find.text('Payout receipt'), findsOneWidget);
      await tester.tap(find.text('Done'));
      await tester.pumpAndSettle();

      // Pending badge should now be gone and Claimed count should be 2
      expect(find.text('PENDING CLAIM'), findsNothing);
      expect(find.text('Claimed (2)'), findsOneWidget);
    },
  );

  testWidgets(
    'Profile Sign Up requires explicit backup checkbox and Signer syncs top bar',
    (tester) async {
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(const GoZaMoApp());
      await tester.pumpAndSettle();

      await tester.tap(find.text('Profile'));
      await tester.pumpAndSettle();

      // Switch signer to Amber and verify top bar pill updates
      await tester.tap(find.text('Amber'));
      await tester.pumpAndSettle();
      expect(find.text('Amber · Tor'), findsOneWidget);

      // Open Sign Up flow
      await tester.tap(find.text('Sign up (generate new nsec)'));
      await tester.pumpAndSettle();

      expect(find.text('Create Nostr identity'), findsOneWidget);
      expect(find.textContaining('••••'), findsOneWidget);

      // Continue button should be disabled before checking "I backed this up"
      final continueBtn = find.widgetWithText(
        FilledButton,
        'Continue with new key',
      );
      expect(tester.widget<FilledButton>(continueBtn).onPressed, isNull);

      // Reveal key toggles label to Hide
      await tester.tap(find.text('Reveal'));
      await tester.pumpAndSettle();
      expect(find.text('Confirm secret key access'), findsOneWidget);
      await tester.tap(find.text('Reveal / copy'));
      await tester.pumpAndSettle();
      expect(find.text('Hide'), findsOneWidget);

      // Check explicit confirmation
      await tester.tap(find.text('I backed this up'));
      await tester.pumpAndSettle();
      expect(tester.widget<FilledButton>(continueBtn).onPressed, isNotNull);

      await tester.tap(continueBtn);
      await tester.pumpAndSettle();
      expect(find.text('Identity ready'), findsOneWidget);
    },
  );

  testWidgets('Navigation and Wallet connect/disconnect mock NWC URI', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const GoZaMoApp());
    await tester.pumpAndSettle();

    expect(find.byType(NavigationDestination), findsNWidgets(5));
    expect(find.text('Matches'), findsWidgets);
    expect(find.text('Clubs'), findsWidgets);
    expect(find.text('Claims'), findsWidgets);
    expect(find.text('Wallet'), findsWidgets);
    expect(find.text('Profile'), findsWidgets);

    await tester.tap(find.text('Wallet').last);
    await tester.pumpAndSettle();
    expect(find.text('DISCONNECTED'), findsOneWidget);
    expect(find.textContaining('never stores seed phrases'), findsOneWidget);

    await tester.tap(find.text('Connect NWC'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byType(TextField),
      'nostr+walletconnect://pubkey123'
      '?relay=wss%3A%2F%2Frelay.example.com&secret=topsecret',
    );
    await tester.tap(find.text('Connect').last);
    await tester.pumpAndSettle();

    expect(find.text('CONNECTED'), findsOneWidget);
    expect(find.text('Relay: relay.example.com'), findsOneWidget);
    expect(find.textContaining('topsecret'), findsNothing);

    await tester.tap(find.text('Disconnect'));
    await tester.pumpAndSettle();
    expect(find.text('DISCONNECTED'), findsOneWidget);
  });

  testWidgets(
    'Narrow mobile and wide desktop render all tabs without overflow',
    (tester) async {
      for (final size in const [Size(360, 800), Size(1280, 800)]) {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1.0;

        await tester.pumpWidget(const GoZaMoApp());
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        for (final tab in ['Clubs', 'Claims', 'Wallet', 'Profile', 'Matches']) {
          await tester.tap(find.text(tab).last);
          await tester.pumpAndSettle();
          expect(
            tester.takeException(),
            isNull,
            reason: 'Overflow on $tab at $size',
          );
        }

        if (size.width >= 900) {
          await tester.tap(find.text('Help & About').last);
          await tester.pumpAndSettle();
          expect(
            tester.takeException(),
            isNull,
            reason: 'Overflow on Help & About at $size',
          );
        } else {
          // BottomNavigationBar contains the five main destinations.
          expect(find.byType(NavigationDestination), findsNWidgets(5));
        }
      }
      addTearDown(tester.view.reset);
    },
  );

  testWidgets('Desktop NavigationRail opens Help & About with all sections', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const GoZaMoApp());
    await tester.pumpAndSettle();

    expect(find.byType(NavigationRail), findsOneWidget);
    final helpNav = find.text('Help & About');
    expect(helpNav, findsOneWidget);

    await tester.tap(helpNav);
    await tester.pumpAndSettle();

    expect(find.text('GoZaMo (Goal Zap Monero)'), findsOneWidget);
    expect(find.text('MOCK API'), findsOneWidget);
    expect(find.text('VERSION 1.0.0'), findsOneWidget);
    expect(find.text('BUILD 1'), findsOneWidget);
    expect(find.text('GitHub Issues'), findsOneWidget);
    expect(find.text('@Adexbafo'), findsOneWidget);
    expect(find.text('MIT LICENSE'), findsOneWidget);
    expect(find.text('Weighted pool formula'), findsOneWidget);

    // Open payout formula sheet
    await tester.tap(find.text('Weighted pool formula'));
    await tester.pumpAndSettle();
    expect(find.text('Payouts & Fee Rules'), findsOneWidget);
    await tester.tap(find.text('Got it'));
    await tester.pumpAndSettle();

    // Preview feedback template and MIT license summary
    await tester.ensureVisible(find.text('Preview issue template'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Preview issue template'));
    await tester.pumpAndSettle();
    expect(find.textContaining('### Environment'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Mobile Profile entry opens Help & About with back button', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const GoZaMoApp());
    await tester.pumpAndSettle();

    expect(find.byType(NavigationBar), findsOneWidget);
    expect(find.byType(NavigationDestination), findsNWidgets(5));

    await tester.tap(find.text('Profile'));
    await tester.pumpAndSettle();

    final helpEntry = find.text('Help & About');
    await tester.scrollUntilVisible(
      helpEntry,
      300,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.pumpAndSettle();
    await tester.tap(helpEntry);
    await tester.pumpAndSettle();

    expect(find.text('GoZaMo (Goal Zap Monero)'), findsOneWidget);
    expect(find.byTooltip('Back'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    expect(find.text('SUPPORT'), findsOneWidget);
    expect(find.byTooltip('Back'), findsNothing);
  });

  testWidgets(
    'Help & About update check handles loading, up-to-date, available, and error',
    (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final state = AppState();
      await tester.pumpWidget(
        AppStateScope(
          state: state,
          child: MaterialApp(
            theme: AppTheme.dark,
            home: Scaffold(
              body: SafeArea(
                child: HelpAboutPage(
                  updateService: MockUpdateService(
                    delay: const Duration(milliseconds: 120),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Default scenario -> loading -> up to date
      await tester.tap(find.text('Check for update'));
      await tester.pump();
      expect(find.text('Checking GitHub releases…'), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 150));
      await tester.pumpAndSettle();
      expect(find.text('GoZaMo v1.0.0 is up to date'), findsOneWidget);

      // Simulate update available
      await tester.tap(find.byTooltip('Simulate update check state'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Mock: Update available'));
      await tester.pump(const Duration(milliseconds: 150));
      await tester.pumpAndSettle();
      expect(find.textContaining('Release v1.1.0 available'), findsOneWidget);

      // Simulate offline / error
      await tester.tap(find.byTooltip('Simulate update check state'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Mock: Offline / error'));
      await tester.pump(const Duration(milliseconds: 150));
      await tester.pumpAndSettle();
      expect(find.text('Update check failed'), findsOneWidget);
      expect(find.text('Retry check'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Profile displays NIP-05 unverified, verified, and failed badges',
    (tester) async {
      final state = AppState();
      addTearDown(state.dispose);

      await tester.pumpWidget(GoZaMoApp(state: state));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Profile'));
      await tester.pumpAndSettle();

      expect(find.text('you@gozamo.social'), findsOneWidget);
      expect(find.text('NIP-05 UNVERIFIED'), findsOneWidget);

      state.setNip05Status(Nip05Status.verified);
      await tester.pumpAndSettle();
      expect(find.text('NIP-05 VERIFIED'), findsOneWidget);

      state.setNip05Status(
        Nip05Status.failed,
        error: 'Pubkey mismatch in nostr.json.',
      );
      await tester.pumpAndSettle();
      expect(find.text('NIP-05 FAILED'), findsOneWidget);
      expect(find.text('Pubkey mismatch in nostr.json.'), findsOneWidget);
    },
  );

  testWidgets(
    'Claim sheet previews explicit lud16 destination before confirming',
    (tester) async {
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final state = AppState();
      state.setLud16('payme@wallet.example');
      addTearDown(state.dispose);

      await tester.pumpWidget(GoZaMoApp(state: state));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Claims'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Stuttgart vs Leverkusen'));
      await tester.pumpAndSettle();

      expect(find.text('LUD16 ADDRESS'), findsOneWidget);
      expect(find.text('payme@wallet.example'), findsOneWidget);

      await tester.tap(find.textContaining('Review claim (3,144 sats)'));
      await tester.pumpAndSettle();
      expect(find.text('CONFIRM PAYOUT DESTINATION'), findsOneWidget);
      expect(find.text('Confirm & claim'), findsOneWidget);
    },
  );

  test('Formatter and validator unit checks', () {
    expect(formatSats(2400), '2,400 sats');
    expect(formatXmr(2900000), '1.000000 XMR');
    expect(validateMoneroAddress(kDemoMoneroSubaddress), isNull);
    expect(validateMoneroAddress('123'), isNotNull);
    expect(validateBolt11Invoice(buildMockBolt11(3144)), isNull);
    expect(validateBolt11Invoice('bad_invoice'), isNotNull);
    expect(validateLightningAddress('alice@example.com'), isNull);
    expect(
      validateLightningAddress('nostr+walletconnect://abc?secret=123'),
      isNotNull,
    );
    expect(validateSignerUri('bunker://abcdef1234567890'), isNull);
    expect(validateSignerUri('https://example.com'), isNotNull);
  });
}
