import 'package:flutter/material.dart';

import '../../core/models/models.dart';
import '../../core/state/app_state.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/shared_widgets.dart';
import 'claim_payout_sheet.dart';

class ClaimsPage extends StatefulWidget {
  const ClaimsPage({super.key});

  @override
  State<ClaimsPage> createState() => _ClaimsPageState();
}

class _ClaimsPageState extends State<ClaimsPage> {
  String _filter = 'All';

  @override
  Widget build(BuildContext context) {
    final state = AppStateScope.of(context);
    final wide = MediaQuery.sizeOf(context).width >= 820;

    if (!state.claimsLoaded) {
      if (state.lastError != null) {
        if (state.lastErrorStatusCode == 401) {
          return EmptyStateView(
            icon: Icons.lock_outline_rounded,
            title: 'Sign in with Nostr to view your claims',
            subtitle: 'Claims are private to your Nostr identity. Connect a signer to continue.',
            actionLabel: 'Go to Profile & Signer',
            onAction: () => state.setTabIndex(3),
          );
        }
        return EmptyStateView(
          icon: Icons.error_outline,
          title: 'Unable to load claims',
          subtitle: state.lastError!,
          actionLabel: 'Retry',
          onAction: state.retryClaims,
        );
      }
      return const Center(child: CircularProgressIndicator());
    }

    final claims = state.claims;
    final pending = claims.where((c) => c.status.isPendingClaim).toList();
    final claimed = claims.where((c) => c.status.isClaimed).toList();
    final active = claims.where((c) => c.status.isActive).toList();
    final lost = claims.where((c) => c.status.isLost).toList();

    final filtered = switch (_filter) {
      'Pending' => pending,
      'Claimed' => claimed,
      'Active' => active,
      'Lost' => lost,
      _ => claims,
    };

    int countFor(String tab) => switch (tab) {
      'Pending' => pending.length,
      'Claimed' => claimed.length,
      'Active' => active.length,
      'Lost' => lost.length,
      _ => claims.length,
    };

    return RefreshIndicator(
      onRefresh: state.retryClaims,
      child: CustomScrollView(
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
            sliver: SliverList.list(
              children: [
                Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'Claims & Wallet',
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
                _WalletCard(
                  pending: pending,
                  claimed: claimed,
                  active: active,
                  onClaimAll: pending.isEmpty
                      ? null
                      : () => showClaimPayoutSheet(
                          context,
                          pendingClaims: pending,
                        ),
                ),
                const SizedBox(height: 16),
                SizedBox(
                  height: 38,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    children: ['All', 'Pending', 'Claimed', 'Active', 'Lost']
                        .map((label) {
                          final selected = _filter == label;
                          final count = countFor(label);
                          return Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: ChoiceChip(
                              showCheckmark: false,
                              selected: selected,
                              onSelected: (_) =>
                                  setState(() => _filter = label),
                              selectedColor: AppTheme.emerald,
                              label: Text('$label ($count)'),
                              labelStyle: TextStyle(
                                color: selected
                                    ? AppTheme.obsidian
                                    : AppTheme.muted,
                                fontWeight: FontWeight.w800,
                                fontFeatures: AppTheme.tabularFigures,
                              ),
                              side: BorderSide(
                                color: selected
                                    ? AppTheme.emerald
                                    : AppTheme.border,
                              ),
                            ),
                          );
                        })
                        .toList(),
                  ),
                ),
              ],
            ),
          ),
          if (filtered.isEmpty)
            SliverFillRemaining(
              hasScrollBody: false,
              child: EmptyStateView(
                icon: switch (_filter) {
                  'Pending' => Icons.hourglass_empty_rounded,
                  'Claimed' => Icons.verified_outlined,
                  'Active' => Icons.sports_soccer_outlined,
                  'Lost' => Icons.sentiment_neutral_outlined,
                  _ => Icons.account_balance_wallet_outlined,
                },
                title: switch (_filter) {
                  'Pending' => 'No pending claims',
                  'Claimed' => 'No claimed payouts yet',
                  'Active' => 'No active predictions',
                  'Lost' => 'No settled losses',
                  _ => 'No predictions yet',
                },
                subtitle: switch (_filter) {
                  'Pending' =>
                    'Winning predictions appear here once a match settles.',
                  'Claimed' => 'Completed Lightning and Monero payouts show up here with receipts.',
                  'Active' => 'Pick an upcoming or live fixture to place a weighted prediction.',
                  _ => 'Your prediction history will show here.',
                },
                actionLabel: _filter == 'Active'
                    ? 'Browse matches'
                    : 'Show all claims',
                onAction: () {
                  if (_filter == 'Active') {
                    state.setTabIndex(0);
                  } else {
                    setState(() => _filter = 'All');
                  }
                },
              ),
            )
          else
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
              sliver: wide
                  ? SliverGrid(
                      gridDelegate:
                          const SliverGridDelegateWithMaxCrossAxisExtent(
                            maxCrossAxisExtent: 560,
                            mainAxisExtent: 264,
                            crossAxisSpacing: 12,
                            mainAxisSpacing: 12,
                          ),
                      delegate: SliverChildBuilderDelegate(
                        (_, i) => _ClaimCard(
                          claim: filtered[i],
                          onTap: filtered[i].status.isWon
                              ? () => showClaimPayoutSheet(
                                  context,
                                  claim: filtered[i],
                                  pendingClaims: pending,
                                )
                              : null,
                        ),
                        childCount: filtered.length,
                      ),
                    )
                  : SliverList.separated(
                      itemCount: filtered.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 12),
                      itemBuilder: (_, i) => _ClaimCard(
                        claim: filtered[i],
                        onTap: filtered[i].status.isWon
                            ? () => showClaimPayoutSheet(
                                context,
                                claim: filtered[i],
                                pendingClaims: pending,
                              )
                            : null,
                      ),
                    ),
            ),
        ],
      ),
    );
  }
}

class _WalletCard extends StatelessWidget {
  const _WalletCard({
    required this.pending,
    required this.claimed,
    required this.active,
    required this.onClaimAll,
  });

  final List<PredictionClaim> pending;
  final List<PredictionClaim> claimed;
  final List<PredictionClaim> active;
  final VoidCallback? onClaimAll;

  @override
  Widget build(BuildContext context) {
    final claimableSats = pending.fold<int>(0, (sum, c) => sum + c.payoutSats);
    final activeStake = active.fold<int>(0, (sum, c) => sum + c.stakeSats);

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF173125), Color(0xFF102019)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppTheme.activeBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: double.infinity,
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              runSpacing: 12,
              spacing: 16,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'CLAIMABLE BALANCE',
                      style: TextStyle(
                        fontSize: 11,
                        letterSpacing: 1,
                        color: AppTheme.emerald,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      formatSats(claimableSats),
                      style: const TextStyle(
                        fontSize: 28,
                        fontWeight: FontWeight.w900,
                        fontFeatures: AppTheme.tabularFigures,
                      ),
                    ),
                    Text(
                      '≈ ${formatXmr(claimableSats)}',
                      style: const TextStyle(
                        color: AppTheme.muted,
                        fontSize: 13,
                        fontFeatures: AppTheme.tabularFigures,
                      ),
                    ),
                  ],
                ),
                FilledButton.icon(
                  onPressed: onClaimAll,
                  icon: const Icon(Icons.bolt, size: 18),
                  label: Text(
                    pending.isEmpty
                        ? 'All claimed'
                        : 'Claim all (${pending.length})',
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontFeatures: AppTheme.tabularFigures,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          const Divider(height: 1, color: AppTheme.activeBorder),
          const SizedBox(height: 12),
          Wrap(
            spacing: 16,
            runSpacing: 8,
            children: [
              _MiniStat(label: 'Active stake', value: formatSats(activeStake)),
              _MiniStat(
                label: 'Pending',
                value: '${pending.length}',
                color: pending.isNotEmpty ? AppTheme.amber : AppTheme.muted,
              ),
              _MiniStat(
                label: 'Claimed',
                value: '${claimed.length}',
                color: AppTheme.emerald,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _MiniStat extends StatelessWidget {
  const _MiniStat({required this.label, required this.value, this.color});

  final String label;
  final String value;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return Text.rich(
      TextSpan(
        children: [
          TextSpan(
            text: '$label: ',
            style: const TextStyle(fontSize: 12, color: AppTheme.muted),
          ),
          TextSpan(
            text: value,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w800,
              color: color ?? const Color(0xFFF2F7F5),
              fontFeatures: AppTheme.tabularFigures,
            ),
          ),
        ],
      ),
    );
  }
}

class _ClaimCard extends StatelessWidget {
  const _ClaimCard({required this.claim, required this.onTap});
  final PredictionClaim claim;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final pending = claim.status.isPendingClaim;
    final claimed = claim.status.isClaimed;
    final active = claim.status.isActive;
    final won = claim.status.isWon;

    final badgeColor = claimed
        ? AppTheme.emerald
        : pending
        ? AppTheme.amber
        : active
        ? const Color(0xFF65AFFF)
        : AppTheme.danger;

    final badgeLabel = switch (claim.status) {
      ClaimStatus.pending => 'PENDING CLAIM',
      ClaimStatus.claimed => 'CLAIMED',
      ClaimStatus.active => 'ACTIVE',
      ClaimStatus.lost => 'LOST',
    };

    final badgeIcon = switch (claim.status) {
      ClaimStatus.pending => Icons.schedule,
      ClaimStatus.claimed => Icons.check_circle_outline,
      ClaimStatus.active => Icons.bolt,
      ClaimStatus.lost => Icons.close_rounded,
    };

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: double.infinity,
                child: Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    StatusBadge(
                      label: badgeLabel,
                      color: badgeColor,
                      icon: badgeIcon,
                    ),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (claim.score != null) ...[
                          Text(
                            claim.score!,
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                              color: AppTheme.muted,
                              fontFeatures: AppTheme.tabularFigures,
                            ),
                          ),
                          const SizedBox(width: 8),
                        ],
                        Text(
                          '${formatMultiplier(claim.weight)} wt',
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppTheme.muted,
                            fontWeight: FontWeight.w700,
                            fontFeatures: AppTheme.tabularFigures,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              Text(
                claim.match,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 15.5,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                '${claim.pick} · ${formatSats(claim.stakeSats)} stake '
                '(≈ ${formatXmr(claim.stakeSats)})',
                style: const TextStyle(
                  color: AppTheme.muted,
                  fontSize: 12.5,
                  fontFeatures: AppTheme.tabularFigures,
                ),
              ),
              const SizedBox(height: 10),
              // Plain-language weighted payout breakdown box
              if (won)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: AppTheme.surfaceDeep,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: AppTheme.border),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        children: [
                          _FormulaChip(
                            'Match ${formatMultiplier(claim.matchWeight)}',
                          ),
                          _FormulaChip(
                            'Early ${claim.earlyBonusPct > 0 ? formatPercent(claim.earlyBonusPct, signed: true) : '+0%'}',
                            highlight: claim.earlyBonusPct > 0,
                          ),
                          _FormulaChip(
                            'Fee -${formatPercent(claim.maintenanceFeeRate)}',
                          ),
                          if (claim.poolSharePct > 0)
                            _FormulaChip(
                              'Share ${(claim.poolSharePct * 100).toStringAsFixed(2)}%',
                            ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        claim.settledSummary ??
                            'Base match weight (${formatMultiplier(claim.matchWeight)}) '
                                '+ early bonus (${formatPercent(claim.earlyBonusPct, signed: true)}) '
                                'applied to your share of the net pool after '
                                'the ${formatPercent(claim.maintenanceFeeRate)} fee.',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 11.5,
                          color: Color(0xFFC6D4DC),
                          height: 1.35,
                          fontFeatures: AppTheme.tabularFigures,
                        ),
                      ),
                    ],
                  ),
                )
              else if (claim.status.isLost)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: AppTheme.surfaceDeep,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: AppTheme.border),
                  ),
                  child: Text(
                    claim.settledSummary ??
                        'Winning picks split the net pool after the ${formatPercent(claim.maintenanceFeeRate)} fee.',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 11.5,
                      color: AppTheme.muted,
                      height: 1.35,
                    ),
                  ),
                ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      won
                          ? '${formatSats(claim.payoutSats, signed: true)}  ·  ${formatXmr(claim.payoutSats)}'
                          : active
                          ? 'Settles after final whistle'
                          : 'No payout',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: won ? AppTheme.emerald : AppTheme.muted,
                        fontWeight: FontWeight.w800,
                        fontSize: 13,
                        fontFeatures: AppTheme.tabularFigures,
                      ),
                    ),
                  ),
                  if (pending)
                    const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'Claim',
                          style: TextStyle(
                            color: AppTheme.emerald,
                            fontWeight: FontWeight.w800,
                            fontSize: 12.5,
                          ),
                        ),
                        SizedBox(width: 4),
                        Icon(
                          Icons.arrow_forward,
                          size: 16,
                          color: AppTheme.emerald,
                        ),
                      ],
                    )
                  else if (claimed)
                    const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'Receipt',
                          style: TextStyle(
                            color: AppTheme.muted,
                            fontWeight: FontWeight.w700,
                            fontSize: 12.5,
                          ),
                        ),
                        SizedBox(width: 4),
                        Icon(
                          Icons.receipt_long_outlined,
                          size: 15,
                          color: AppTheme.muted,
                        ),
                      ],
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

class _FormulaChip extends StatelessWidget {
  const _FormulaChip(this.label, {this.highlight = false});
  final String label;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
      decoration: BoxDecoration(
        color: highlight ? AppTheme.activeTint : AppTheme.surface,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(
          color: highlight ? AppTheme.activeBorder : AppTheme.border,
        ),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 10.5,
          fontWeight: FontWeight.w800,
          color: highlight ? AppTheme.emerald : const Color(0xFFDCE5E1),
          fontFeatures: AppTheme.tabularFigures,
        ),
      ),
    );
  }
}
