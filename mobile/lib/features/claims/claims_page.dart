import 'package:flutter/material.dart';

import '../../core/models/models.dart';
import '../../core/repositories/mock_repository.dart';
import '../../core/theme/app_theme.dart';

class ClaimsPage extends StatefulWidget {
  const ClaimsPage({super.key});

  @override
  State<ClaimsPage> createState() => _ClaimsPageState();
}

class _ClaimsPageState extends State<ClaimsPage> {
  final repo = MockMatchRepository();

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 800;
    return FutureBuilder<List<PredictionClaim>>(
      future: repo.getClaims(),
      builder: (context, snapshot) {
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final claims = snapshot.data!;
        final won = claims.where((c) => c.status == 'Won').toList();
        final active = claims.where((c) => c.status == 'Active').toList();
        final lost = claims.where((c) => c.status == 'Lost').toList();
        return CustomScrollView(
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
              sliver: SliverList.list(
                children: [
                  const Text(
                    'Claims & Wallet',
                    style: TextStyle(fontSize: 28, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 14),
                  _WalletCard(won: won),
                  const SizedBox(height: 18),
                ],
              ),
            ),
            SliverPadding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              sliver: SliverGrid(
                gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
                  maxCrossAxisExtent: wide ? 520 : 700,
                  mainAxisExtent: 150,
                  crossAxisSpacing: 12,
                  mainAxisSpacing: 12,
                ),
                delegate: SliverChildBuilderDelegate(
                  (_, i) => _ClaimCard(
                    claim: claims[i],
                    onClaim: () => _claim(context, claims[i]),
                  ),
                  childCount: claims.length,
                ),
              ),
            ),
            SliverPadding(
              padding: const EdgeInsets.all(20),
              sliver: SliverList.list(
                children: [
                  const SizedBox(height: 8),
                  Text(
                    'Summary',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '${active.length} active  ·  ${won.length} won  ·  ${lost.length} lost',
                    style: const TextStyle(color: AppTheme.muted),
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }

  void _claim(BuildContext context, PredictionClaim claim) {
    showModalBottomSheet(
      context: context,
      backgroundColor: AppTheme.slate,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 42,
                height: 4,
                decoration: BoxDecoration(
                  color: AppTheme.muted,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 16),
            const Text(
              'Claim payout',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 8),
            Text(claim.match, style: const TextStyle(color: AppTheme.muted)),
            const SizedBox(height: 16),
            const _Breakdown(label: 'Base stake', value: '2,400 sats'),
            const _Breakdown(label: 'Match + team weight', value: '×1.08'),
            const _Breakdown(label: 'Early join bonus', value: '+21%'),
            const _Breakdown(label: 'Maintenance fee', value: '-7%'),
            const Divider(height: 24),
            const _Breakdown(
              label: 'Claimable payout',
              value: '3,144 sats',
              highlight: true,
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () {},
                    icon: const Icon(Icons.bolt),
                    label: const Text('Lightning'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () {},
                    icon: const Icon(Icons.currency_exchange),
                    label: const Text('Monero'),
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

class _WalletCard extends StatelessWidget {
  const _WalletCard({required this.won});
  final List<PredictionClaim> won;
  @override
  Widget build(BuildContext context) {
    final total = won.fold<int>(0, (sum, c) => sum + c.payoutSats);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF173125), Color(0xFF112019)],
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFF315744)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'CLAIMABLE',
                  style: TextStyle(
                    fontSize: 11,
                    letterSpacing: 1,
                    color: AppTheme.emerald,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  '$total sats',
                  style: const TextStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.w900,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                ),
                const Text(
                  '≈ 0.000012 XMR',
                  style: TextStyle(color: AppTheme.muted),
                ),
              ],
            ),
          ),
          FilledButton.icon(
            onPressed: () {},
            icon: const Icon(Icons.bolt),
            label: const Text('Claim all'),
          ),
        ],
      ),
    );
  }
}

class _ClaimCard extends StatelessWidget {
  const _ClaimCard({required this.claim, required this.onClaim});
  final PredictionClaim claim;
  final VoidCallback onClaim;
  @override
  Widget build(BuildContext context) {
    final won = claim.status == 'Won';
    final active = claim.status == 'Active';
    final statusColor = won
        ? AppTheme.emerald
        : active
        ? AppTheme.amber
        : const Color(0xFFFF6B6B);
    return Card(
      child: InkWell(
        onTap: won ? onClaim : null,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: statusColor.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      claim.status.toUpperCase(),
                      style: TextStyle(
                        fontSize: 10,
                        color: statusColor,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                  const Spacer(),
                  Text(
                    '${claim.weight.toStringAsFixed(2)}× weight',
                    style: const TextStyle(fontSize: 12, color: AppTheme.muted),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                claim.match,
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 5),
              Text(
                '${claim.pick} · ${claim.stakeSats} sats stake',
                style: const TextStyle(color: AppTheme.muted),
              ),
              const Spacer(),
              Row(
                children: [
                  Text(
                    won
                        ? '+${claim.payoutSats} sats'
                        : active
                        ? 'Settles after match'
                        : 'No payout',
                    style: TextStyle(
                      color: won ? AppTheme.emerald : AppTheme.muted,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  if (won) const Spacer(),
                  if (won)
                    const Icon(
                      Icons.arrow_forward,
                      size: 16,
                      color: AppTheme.emerald,
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Breakdown extends StatelessWidget {
  const _Breakdown({
    required this.label,
    required this.value,
    this.highlight = false,
  });
  final String label, value;
  final bool highlight;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 5),
    child: Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: TextStyle(
              color: highlight ? AppTheme.emerald : AppTheme.muted,
              fontWeight: highlight ? FontWeight.w800 : null,
            ),
          ),
        ),
        Text(
          value,
          style: TextStyle(
            fontSize: highlight ? 18 : 14,
            fontWeight: FontWeight.w800,
            color: highlight ? AppTheme.emerald : null,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ],
    ),
  );
}
