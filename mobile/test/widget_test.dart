import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/core/utils/formatters.dart';
import 'package:mobile/main.dart';

void main() {
  testWidgets('GoZaMo app renders matches and empty search state', (tester) async {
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

  testWidgets('Prediction sheet syncs Sats/XMR, enforces guardrails, and shows receipt',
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
  });

  testWidgets('Claims page shows weighted breakdown and validates XMR claim flow',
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

    // Open pending claim sheet
    await tester.tap(find.text('Stuttgart vs Leverkusen'));
    await tester.pumpAndSettle();

    expect(find.text('Claim payout'), findsOneWidget);
    await tester.tap(find.text('Claim XMR'));
    await tester.pumpAndSettle();

    // Invalid subaddress should show validation error
    await tester.enterText(find.byType(TextField), 'not_a_monero_address');
    await tester.pumpAndSettle();
    expect(
      find.text('Monero addresses must start with 8 (subaddress) or 4 (primary).'),
      findsOneWidget,
    );

    // Fill demo subaddress and claim
    await tester.tap(find.text('Use demo subaddress'));
    await tester.pumpAndSettle();
    expect(
      find.text('Valid 95-character Monero subaddress.'),
      findsOneWidget,
    );

    await tester.tap(find.textContaining('Claim 0.'));
    await tester.pump(const Duration(milliseconds: 450));
    await tester.pumpAndSettle();

    expect(find.text('Payout receipt'), findsOneWidget);
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();

    // Pending badge should now be gone and Claimed count should be 2
    expect(find.text('PENDING CLAIM'), findsNothing);
    expect(find.text('Claimed (2)'), findsOneWidget);
  });

  testWidgets('Profile Sign Up requires explicit backup checkbox and Signer syncs top bar',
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
    final continueBtn = find.widgetWithText(FilledButton, 'Continue with new key');
    expect(tester.widget<FilledButton>(continueBtn).onPressed, isNull);

    // Reveal key toggles label to Hide
    await tester.tap(find.text('Reveal'));
    await tester.pumpAndSettle();
    expect(find.text('Hide'), findsOneWidget);

    // Check explicit confirmation
    await tester.tap(find.text('I backed this up'));
    await tester.pumpAndSettle();
    expect(tester.widget<FilledButton>(continueBtn).onPressed, isNotNull);

    await tester.tap(continueBtn);
    await tester.pumpAndSettle();
    expect(find.text('Identity ready'), findsOneWidget);
  });

  testWidgets('Narrow mobile and wide desktop render all tabs without overflow',
      (tester) async {
    for (final size in const [Size(360, 800), Size(1280, 800)]) {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1.0;

      await tester.pumpWidget(const GoZaMoApp());
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      for (final tab in ['Clubs', 'Claims', 'Profile', 'Matches']) {
        await tester.tap(find.text(tab).last);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: 'Overflow on $tab at $size');
      }
    }
    addTearDown(tester.view.reset);
  });

  test('Formatter and validator unit checks', () {
    expect(formatSats(2400), '2,400 sats');
    expect(formatXmr(2900000), '1.000000 XMR');
    expect(validateMoneroAddress(kDemoMoneroSubaddress), isNull);
    expect(validateMoneroAddress('123'), isNotNull);
    expect(validateBolt11Invoice(buildMockBolt11(3144)), isNull);
    expect(validateBolt11Invoice('bad_invoice'), isNotNull);
    expect(validateSignerUri('bunker://abcdef1234567890'), isNull);
    expect(validateSignerUri('https://example.com'), isNotNull);
  });
}
