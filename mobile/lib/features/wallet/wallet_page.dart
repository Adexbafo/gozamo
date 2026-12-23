import 'package:flutter/material.dart';

import '../../core/models/models.dart';
import '../../core/state/app_state.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/shared_widgets.dart';

class WalletPage extends StatelessWidget {
  const WalletPage({super.key});

  @override
  Widget build(BuildContext context) {
    final state = AppStateScope.of(context);
    final wide = MediaQuery.sizeOf(context).width >= 820;

    return AnimatedBuilder(
      animation: state,
      builder: (context, _) {
        return CustomScrollView(
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
              sliver: SliverList.list(
                children: [
                  const Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Wallet',
                          style: TextStyle(
                            fontSize: 28,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      PrivacyStatusPill(),
                    ],
                  ),
                  const SizedBox(height: 14),
                  ConstrainedBox(
                    constraints: BoxConstraints(
                      maxWidth: wide ? 720 : double.infinity,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _NwcCard(state: state),
                        const SizedBox(height: 12),
                        _PayoutRailCard(state: state),
                        const SizedBox(height: 12),
                        const _ZeroCustodyNotice(),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}

class _NwcCard extends StatelessWidget {
  const _NwcCard({required this.state});

  final AppState state;

  @override
  Widget build(BuildContext context) {
    final connected = state.hasNwcConnection;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.bolt, color: AppTheme.amber),
                const SizedBox(width: 8),
                const Expanded(
                  child: Text(
                    'Lightning (NWC) Connection',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                  ),
                ),
                StatusBadge(
                  label: connected ? 'CONNECTED' : 'DISCONNECTED',
                  color: connected ? AppTheme.emerald : AppTheme.muted,
                  icon: connected
                      ? Icons.check_circle_outline
                      : Icons.link_off_rounded,
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (connected) ...[
              Text(
                state.nwcRelayHost == null
                    ? 'Relay: not provided'
                    : 'Relay: ${state.nwcRelayHost}',
                style: const TextStyle(
                  color: AppTheme.muted,
                  fontFeatures: AppTheme.tabularFigures,
                ),
              ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: state.disconnectNwc,
                icon: const Icon(Icons.link_off_rounded),
                label: const Text('Disconnect'),
              ),
            ] else ...[
              const Text(
                'Connect a local Nostr Wallet Connect URI for Lightning payouts.',
                style: TextStyle(color: AppTheme.muted),
              ),
              const SizedBox(height: 12),
              FilledButton.icon(
                onPressed: () => _showNwcSheet(context, state),
                icon: const Icon(Icons.link_rounded),
                label: const Text('Connect NWC'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

Future<void> _showNwcSheet(BuildContext context, AppState state) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: AppTheme.slate,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (sheetContext) => _NwcConnectionSheet(state: state),
  );
}

class _NwcConnectionSheet extends StatefulWidget {
  const _NwcConnectionSheet({required this.state});

  final AppState state;

  @override
  State<_NwcConnectionSheet> createState() => _NwcConnectionSheetState();
}

class _NwcConnectionSheetState extends State<_NwcConnectionSheet> {
  final _controller = TextEditingController();
  bool _obscure = true;
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _connect() {
    final uri = _controller.text.trim();
    if (!widget.state.connectNwcUri(uri)) {
      setState(() {
        _error =
            'Enter a valid nostr+walletconnect:// URI with a wallet pubkey.';
      });
      return;
    }
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 12,
        bottom: 24 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SheetHandle(),
            const SizedBox(height: 16),
            const Text(
              'Connect NWC',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 6),
            const Text(
              'Paste the URI generated by your wallet. It stays only in local app memory.',
              style: TextStyle(color: AppTheme.muted),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _controller,
              obscureText: _obscure,
              autocorrect: false,
              enableSuggestions: false,
              onChanged: (_) {
                if (_error != null) setState(() => _error = null);
              },
              decoration: InputDecoration(
                labelText: 'NWC URI',
                hintText: 'nostr+walletconnect://...',
                errorText: _error,
                suffixIcon: IconButton(
                  tooltip: _obscure ? 'Reveal URI' : 'Mask URI',
                  onPressed: () => setState(() => _obscure = !_obscure),
                  icon: Icon(
                    _obscure
                        ? Icons.visibility_outlined
                        : Icons.visibility_off_outlined,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: _connect,
                child: const Text('Connect'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PayoutRailCard extends StatelessWidget {
  const _PayoutRailCard({required this.state});

  final AppState state;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Default Payout Rail',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 12),
            SegmentedButton<PayoutRail>(
              segments: const [
                ButtonSegment(
                  value: PayoutRail.lightning,
                  icon: Icon(Icons.bolt, size: 17),
                  label: Text('Lightning (NWC)'),
                ),
                ButtonSegment(
                  value: PayoutRail.monero,
                  icon: Icon(Icons.currency_exchange, size: 16),
                  label: Text('Monero (XMR)'),
                ),
              ],
              selected: {state.defaultPayoutRail},
              onSelectionChanged: (value) =>
                  state.setDefaultPayoutRail(value.first),
              showSelectedIcon: false,
            ),
            if (state.defaultPayoutRail == PayoutRail.monero) ...[
              const SizedBox(height: 14),
              TextFormField(
                key: const Key('monero-subaddress'),
                initialValue: state.moneroSubaddress,
                onChanged: state.setMoneroSubaddress,
                decoration: const InputDecoration(
                  labelText: 'Default Monero subaddress (optional)',
                  hintText: '8...',
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _ZeroCustodyNotice extends StatelessWidget {
  const _ZeroCustodyNotice();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppTheme.activeTint,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppTheme.activeBorder),
      ),
      child: const Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.shield_outlined, color: AppTheme.emerald, size: 20),
          SizedBox(width: 10),
          Expanded(
            child: Text(
              'Zero-custody: GoZaMo never stores seed phrases, nsec keys, or NWC URIs on the server. Wallet connection data remains in this app only.',
              style: TextStyle(color: AppTheme.muted, height: 1.35),
            ),
          ),
        ],
      ),
    );
  }
}
