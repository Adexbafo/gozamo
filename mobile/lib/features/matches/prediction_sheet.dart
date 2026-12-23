import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/models/models.dart';
import '../../core/state/app_state.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/shared_widgets.dart';

class MatchPredictionSheet extends StatefulWidget {
  const MatchPredictionSheet({super.key, required this.match});
  final MatchFixture match;

  @override
  State<MatchPredictionSheet> createState() => _MatchPredictionSheetState();
}

class _MatchPredictionSheetState extends State<MatchPredictionSheet> {
  PredictionSide _side = PredictionSide.home;
  bool _xmrMode = false;
  late int _stakeSats;
  late final TextEditingController _amountController;
  bool _isUpdatingText = false;
  String? _guardrailError;
  bool _submitting = false;
  bool _nwcPromptDismissed = false;

  // Receipt state after confirmation
  bool _confirmed = false;
  String? _receiptRef;
  DateTime? _receiptTime;
  PayoutRail? _receiptRail;
  double? _receiptWeight;
  int? _receiptNetSats;

  MatchFixture get m => widget.match;

  int _presetSats(double fraction) {
    final raw = m.minSats + ((m.maxSats - m.minSats) * fraction);
    final rounded = ((raw / 100).round() * 100).clamp(m.minSats, m.maxSats);
    return rounded;
  }

  @override
  void initState() {
    super.initState();
    _stakeSats = _presetSats(0.25);
    _amountController = TextEditingController(text: _stakeSats.toString());
  }

  @override
  void dispose() {
    _amountController.dispose();
    super.dispose();
  }

  void _syncControllerToStake({bool force = true}) {
    if (!force) return;
    _isUpdatingText = true;
    final formatted = _xmrMode
        ? formatXmrExactInput(_stakeSats)
        : _stakeSats.toString();
    _amountController.value = TextEditingValue(
      text: formatted,
      selection: TextSelection.collapsed(offset: formatted.length),
    );
    _isUpdatingText = false;
  }

  void _setCurrencyMode(bool toXmr) {
    if (_xmrMode == toXmr) return;
    setState(() {
      _xmrMode = toXmr;
      _guardrailError = null;
      _syncControllerToStake();
    });
  }

  void _selectPreset(int targetSats) {
    setState(() {
      _stakeSats = targetSats.clamp(m.minSats, m.maxSats);
      _guardrailError = null;
      _syncControllerToStake();
    });
  }

  void _onSliderChanged(double value) {
    final rounded = ((value / 50).round() * 50).clamp(m.minSats, m.maxSats);
    setState(() {
      _stakeSats = rounded;
      _guardrailError = null;
      _syncControllerToStake();
    });
  }

  void _onAmountTextChanged(String raw) {
    if (_isUpdatingText) return;
    final cleaned = raw.replaceAll(',', '').trim();
    if (cleaned.isEmpty) {
      setState(() {
        _guardrailError = _xmrMode
            ? 'Enter an amount between ${formatXmr(m.minSats)} and ${formatXmr(m.maxSats)}.'
            : 'Enter an amount between ${formatSats(m.minSats)} and ${formatSats(m.maxSats)}.';
      });
      return;
    }

    int? parsedSats;
    if (_xmrMode) {
      final parsedXmr = double.tryParse(cleaned);
      if (parsedXmr == null || parsedXmr.isNaN || parsedXmr.isInfinite) {
        setState(() {
          _guardrailError = 'Enter a valid XMR decimal amount.';
        });
        return;
      }
      parsedSats = xmrToSats(parsedXmr);
    } else {
      final parsedInt = int.tryParse(cleaned);
      if (parsedInt == null) {
        setState(() {
          _guardrailError = 'Enter a whole number of sats.';
        });
        return;
      }
      parsedSats = parsedInt;
    }

    setState(() {
      if (parsedSats! < m.minSats) {
        _stakeSats = parsedSats;
        _guardrailError = _xmrMode
            ? 'Below minimum (${formatXmr(m.minSats)} · ${formatSats(m.minSats)}).'
            : 'Below minimum guardrail of ${formatSats(m.minSats)}.';
      } else if (parsedSats > m.maxSats) {
        _stakeSats = parsedSats;
        _guardrailError = _xmrMode
            ? 'Above maximum (${formatXmr(m.maxSats)} · ${formatSats(m.maxSats)}).'
            : 'Above maximum guardrail of ${formatSats(m.maxSats)}.';
      } else {
        _stakeSats = parsedSats;
        _guardrailError = null;
      }
    });
  }

  Future<void> _confirmPrediction() async {
    if (_guardrailError != null || _submitting) return;
    final state = AppStateScope.of(context);
    setState(() => _submitting = true);

    final estimate = m.estimatePayout(stakeSats: _stakeSats, side: _side);
    final rail = _xmrMode ? PayoutRail.monero : PayoutRail.lightning;
    final now = DateTime.now();
    String ref;
    try {
      final receipt = await state.repository.createPrediction(
        fixtureId: m.id,
        side: _side,
        rail: rail,
        stakeSats: _stakeSats,
      );
      ref = receipt.paymentRequest;
    } catch (error) {
      if (!mounted) return;
      setState(() => _submitting = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(error.toString()),
          action: SnackBarAction(label: 'Retry', onPressed: _confirmPrediction),
        ),
      );
      return;
    }
    if (!mounted) return;

    state.addPredictionClaim(
      PredictionClaim(
        id: 'p_${now.millisecondsSinceEpoch}',
        matchId: m.id,
        match: '${m.home} vs ${m.away}',
        pick: _side.label,
        status: ClaimStatus.active,
        stakeSats: _stakeSats,
        weight: estimate.effectiveWeight,
        payoutSats: 0,
        matchWeight: m.weight,
        teamWeight: m.teamWeightFor(_side),
        earlyBonusPct: m.effectiveEarlyBonusPct,
        maintenanceFeeRate: m.maintenanceFeeRate,
        netPoolSats:
            ((m.poolTotalSats + _stakeSats) * (1 - m.maintenanceFeeRate))
                .round(),
        score: m.score,
        paidRef: ref,
        paidRail: rail,
        submittedAt: now,
      ),
    );

    setState(() {
      _submitting = false;
      _confirmed = true;
      _receiptRef = ref;
      _receiptTime = now;
      _receiptRail = rail;
      _receiptWeight = estimate.effectiveWeight;
      _receiptNetSats = estimate.netContributionSats;
    });
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    return DraggableScrollableSheet(
      initialChildSize: m.status == MatchStatus.settled ? 0.62 : 0.92,
      minChildSize: 0.45,
      maxChildSize: 0.96,
      expand: false,
      builder: (_, controller) => SingleChildScrollView(
        controller: controller,
        padding: EdgeInsets.fromLTRB(20, 10, 20, bottomInset + 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SheetHandle(),
            const SizedBox(height: 16),
            _MatchHeader(match: m),
            const SizedBox(height: 16),
            if (m.status == MatchStatus.settled)
              _SettledSummary(match: m)
            else if (_confirmed)
              _buildReceipt(context)
            else
              _buildPredictionForm(context),
          ],
        ),
      ),
    );
  }

  Widget _buildPredictionForm(BuildContext context) {
    final clampedStake = _stakeSats.clamp(m.minSats, m.maxSats);
    final estimate = m.estimatePayout(stakeSats: clampedStake, side: _side);
    final feePctLabel = formatPercent(m.maintenanceFeeRate);
    final earlyPct = m.effectiveEarlyBonusPct;
    final earlyMultiplier = 1.0 + earlyPct;

    final presets = <(String, int)>[
      ('Min', m.minSats),
      ('25%', _presetSats(0.25)),
      ('50%', _presetSats(0.50)),
      ('Max', m.maxSats),
    ];

    final sliderDivisions = ((m.maxSats - m.minSats) ~/ 50).clamp(1, 200);
    final outOfRangeBelow = _stakeSats < m.minSats;
    final outOfRangeAbove = _stakeSats > m.maxSats;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _PoolDistributionBar(match: m, selectedSide: _side),
        if (!AppStateScope.of(context).hasNwcConnection &&
            !_nwcPromptDismissed) ...[
          const SizedBox(height: 12),
          NwcPrompt(
            onConnect: () {
              Navigator.pop(context);
              AppStateScope.of(context).setTabIndex(3);
            },
            onManual: () => setState(() => _nwcPromptDismissed = true),
          ),
        ],
        const SizedBox(height: 20),
        const Text(
          'Your prediction',
          style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            for (var i = 0; i < PredictionSide.values.length; i++) ...[
              Expanded(
                child: _SideChoiceCard(
                  side: PredictionSide.values[i],
                  teamCode: switch (PredictionSide.values[i]) {
                    PredictionSide.home => m.homeCode,
                    PredictionSide.draw => 'DRW',
                    PredictionSide.away => m.awayCode,
                  },
                  teamWeight: m.teamWeightFor(PredictionSide.values[i]),
                  sharePct: m.poolShareFor(PredictionSide.values[i]),
                  selected: _side == PredictionSide.values[i],
                  onTap: () => setState(() => _side = PredictionSide.values[i]),
                ),
              ),
              if (i < PredictionSide.values.length - 1)
                const SizedBox(width: 8),
            ],
          ],
        ),
        const SizedBox(height: 22),
        Row(
          children: [
            const Expanded(
              child: Text(
                'Stake amount',
                style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
              ),
            ),
            SegmentedButton<bool>(
              segments: const [
                ButtonSegment(
                  value: false,
                  label: Text('Sats'),
                  icon: Icon(Icons.bolt, size: 15),
                ),
                ButtonSegment(
                  value: true,
                  label: Text('XMR'),
                  icon: Icon(Icons.currency_exchange, size: 14),
                ),
              ],
              selected: {_xmrMode},
              onSelectionChanged: (v) => _setCurrencyMode(v.first),
              showSelectedIcon: false,
              style: const ButtonStyle(
                visualDensity: VisualDensity.compact,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _amountController,
          onChanged: _onAmountTextChanged,
          keyboardType: TextInputType.numberWithOptions(decimal: _xmrMode),
          inputFormatters: [
            FilteringTextInputFormatter.allow(
              _xmrMode ? RegExp(r'[0-9.]') : RegExp(r'[0-9,]'),
            ),
          ],
          style: const TextStyle(
            fontSize: 26,
            fontWeight: FontWeight.w900,
            fontFeatures: AppTheme.tabularFigures,
          ),
          decoration: InputDecoration(
            suffixText: _xmrMode ? 'XMR' : 'sats',
            suffixStyle: const TextStyle(
              color: AppTheme.muted,
              fontWeight: FontWeight.w800,
              fontSize: 15,
            ),
            helperText: _guardrailError == null
                ? (_xmrMode
                      ? '≈ ${formatSats(_stakeSats)}  ·  1 XMR ≈ ${formatInt(kSatsPerXmr)} sats (mock)'
                      : '≈ ${formatXmr(_stakeSats)}  ·  1 XMR ≈ ${formatInt(kSatsPerXmr)} sats (mock)')
                : null,
            helperStyle: const TextStyle(
              color: AppTheme.muted,
              fontFeatures: AppTheme.tabularFigures,
            ),
            errorText: null,
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(
                color: _guardrailError != null
                    ? AppTheme.amber
                    : AppTheme.border,
              ),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(
                color: _guardrailError != null
                    ? AppTheme.amber
                    : AppTheme.emerald,
                width: 1.5,
              ),
            ),
          ),
        ),
        if (_guardrailError != null) ...[
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
            decoration: BoxDecoration(
              color: AppTheme.amber.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: AppTheme.amber.withValues(alpha: 0.45)),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.info_outline_rounded,
                  size: 16,
                  color: AppTheme.amber,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    _guardrailError!,
                    style: const TextStyle(
                      color: AppTheme.amber,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      fontFeatures: AppTheme.tabularFigures,
                    ),
                  ),
                ),
                if (outOfRangeBelow || outOfRangeAbove)
                  TextButton(
                    onPressed: () =>
                        _selectPreset(outOfRangeBelow ? m.minSats : m.maxSats),
                    style: TextButton.styleFrom(
                      foregroundColor: AppTheme.amber,
                      visualDensity: VisualDensity.compact,
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                    ),
                    child: Text(outOfRangeBelow ? 'Use min' : 'Use max'),
                  ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: presets.map((preset) {
            final label = preset.$1;
            final target = preset.$2;
            final isSelected = _guardrailError == null && _stakeSats == target;
            final subValue = _xmrMode
                ? formatXmr(target, includeUnit: false)
                : formatInt(target);
            return ChoiceChip(
              selected: isSelected,
              onSelected: (_) => _selectPreset(target),
              showCheckmark: false,
              selectedColor: AppTheme.emerald,
              backgroundColor: AppTheme.surfaceDeep,
              side: BorderSide(
                color: isSelected ? AppTheme.emerald : AppTheme.border,
              ),
              label: Text(
                '$label · $subValue',
                style: TextStyle(
                  fontSize: 12,
                  color: isSelected
                      ? AppTheme.obsidian
                      : const Color(0xFFDCE5E1),
                  fontWeight: FontWeight.w800,
                  fontFeatures: AppTheme.tabularFigures,
                ),
              ),
            );
          }).toList(),
        ),
        const SizedBox(height: 6),
        Slider(
          value: clampedStake.toDouble(),
          min: m.minSats.toDouble(),
          max: m.maxSats.toDouble(),
          divisions: sliderDivisions,
          onChanged: _onSliderChanged,
        ),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              _xmrMode
                  ? 'Min ${formatXmr(m.minSats)}'
                  : 'Min ${formatSats(m.minSats)}',
              style: const TextStyle(
                color: AppTheme.muted,
                fontSize: 12,
                fontFeatures: AppTheme.tabularFigures,
              ),
            ),
            Text(
              _xmrMode
                  ? 'Max ${formatXmr(m.maxSats)}'
                  : 'Max ${formatSats(m.maxSats)}',
              style: const TextStyle(
                color: AppTheme.muted,
                fontSize: 12,
                fontFeatures: AppTheme.tabularFigures,
              ),
            ),
          ],
        ),
        const SizedBox(height: 18),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: AppTheme.surfaceDeep,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppTheme.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'PAYOUT & FEE BREAKDOWN',
                      style: TextStyle(
                        fontSize: 11,
                        letterSpacing: 0.9,
                        color: AppTheme.muted,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                  StatusBadge(
                    label: '$feePctLabel FEE (5%–10%)',
                    color: AppTheme.amber,
                  ),
                ],
              ),
              const SizedBox(height: 12),
              _BreakdownRow(
                label: 'Stake',
                value: _xmrMode
                    ? formatXmr(clampedStake)
                    : formatSats(clampedStake),
                subValue: _xmrMode
                    ? '≈ ${formatSats(clampedStake)}'
                    : '≈ ${formatXmr(clampedStake)}',
              ),
              _BreakdownRow(
                label: 'Maintenance fee ($feePctLabel)',
                value: _xmrMode
                    ? '-${formatXmr(estimate.feeSats)}'
                    : '-${formatSats(estimate.feeSats)}',
                valueColor: AppTheme.amber,
              ),
              _BreakdownRow(
                label: 'Net pool contribution',
                value: _xmrMode
                    ? formatXmr(estimate.netContributionSats)
                    : formatSats(estimate.netContributionSats),
              ),
              const Divider(height: 20),
              _BreakdownRow(
                label: 'Match × team weight (${_side.label})',
                value:
                    '${formatMultiplier(m.weight)} × ${formatMultiplier(m.teamWeightFor(_side))}',
              ),
              _BreakdownRow(
                label: 'Early-join bonus',
                value: earlyPct > 0
                    ? '${formatMultiplier(earlyMultiplier)} (${formatPercent(earlyPct, signed: true)})'
                    : '1.00× (live match)',
                valueColor: earlyPct > 0 ? AppTheme.emerald : AppTheme.muted,
              ),
              _BreakdownRow(
                label: 'Effective entry weight',
                value: formatMultiplier(estimate.effectiveWeight),
                valueColor: AppTheme.emerald,
              ),
              const Divider(height: 20),
              Container(
                padding: const EdgeInsets.all(11),
                decoration: BoxDecoration(
                  color: AppTheme.activeTint,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: AppTheme.activeBorder),
                ),
                child: Row(
                  children: [
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Est. potential payout',
                            style: TextStyle(
                              fontSize: 12,
                              color: AppTheme.emerald,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          SizedBox(height: 2),
                          Text(
                            'Parimutuel range if pick wins',
                            style: TextStyle(
                              fontSize: 11,
                              color: AppTheme.muted,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          _xmrMode
                              ? '${formatXmr(estimate.minPayoutSats, includeUnit: false)} – ${formatXmr(estimate.maxPayoutSats)}'
                              : '${formatInt(estimate.minPayoutSats)} – ${formatSats(estimate.maxPayoutSats)}',
                          style: const TextStyle(
                            fontSize: 14,
                            color: AppTheme.emerald,
                            fontWeight: FontWeight.w900,
                            fontFeatures: AppTheme.tabularFigures,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          _xmrMode
                              ? '≈ ${formatInt(estimate.minPayoutSats)} – ${formatSats(estimate.maxPayoutSats)}'
                              : '≈ ${formatXmr(estimate.minPayoutSats, includeUnit: false)} – ${formatXmr(estimate.maxPayoutSats)}',
                          style: const TextStyle(
                            fontSize: 11,
                            color: AppTheme.muted,
                            fontFeatures: AppTheme.tabularFigures,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        SizedBox(
          width: double.infinity,
          child: FilledButton.icon(
            onPressed: _guardrailError != null || _submitting
                ? null
                : _confirmPrediction,
            icon: _submitting
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: AppTheme.obsidian,
                    ),
                  )
                : Icon(_xmrMode ? Icons.currency_exchange : Icons.bolt),
            style: FilledButton.styleFrom(
              padding: const EdgeInsets.symmetric(vertical: 16),
            ),
            label: Text(
              _submitting
                  ? 'Signing prediction…'
                  : 'Confirm ${_xmrMode ? formatXmr(clampedStake) : formatSats(clampedStake)}',
              style: const TextStyle(
                fontWeight: FontWeight.w800,
                fontFeatures: AppTheme.tabularFigures,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildReceipt(BuildContext context) {
    final state = AppStateScope.of(context);
    final ref = _receiptRef ?? 'zap_mock';
    final timestamp = formatTimestamp(_receiptTime ?? DateTime.now());
    final rail = _receiptRail ?? PayoutRail.lightning;
    final weight = _receiptWeight ?? 1.0;
    final netSats = _receiptNetSats ?? _stakeSats;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xFF173125), Color(0xFF102019)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppTheme.activeBorder),
          ),
          child: Column(
            children: [
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  color: AppTheme.emerald.withValues(alpha: 0.18),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.check_rounded,
                  color: AppTheme.emerald,
                  size: 30,
                ),
              ),
              const SizedBox(height: 12),
              const Text(
                'Prediction confirmed',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900),
              ),
              const SizedBox(height: 4),
              Text(
                '${_side.label} pick locked via ${rail.label}',
                style: const TextStyle(color: AppTheme.muted, fontSize: 13),
              ),
              const SizedBox(height: 10),
              Text(
                _xmrMode ? formatXmr(_stakeSats) : formatSats(_stakeSats),
                style: const TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.w900,
                  color: AppTheme.emerald,
                  fontFeatures: AppTheme.tabularFigures,
                ),
              ),
              Text(
                _xmrMode
                    ? '≈ ${formatSats(_stakeSats)}'
                    : '≈ ${formatXmr(_stakeSats)}',
                style: const TextStyle(
                  color: AppTheme.muted,
                  fontFeatures: AppTheme.tabularFigures,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: AppTheme.surfaceDeep,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppTheme.border),
          ),
          child: Column(
            children: [
              _BreakdownRow(label: 'Pick', value: _side.label),
              _BreakdownRow(
                label: 'Net pool contribution',
                value: _xmrMode ? formatXmr(netSats) : formatSats(netSats),
              ),
              _BreakdownRow(
                label: 'Effective entry weight',
                value: formatMultiplier(weight),
                valueColor: AppTheme.emerald,
              ),
              _BreakdownRow(
                label: 'Signer & routing',
                value:
                    '${state.signerMode.shortLabel} · Tor ${state.torEnabled ? 'on' : 'off'}',
              ),
              _BreakdownRow(label: 'Timestamp', value: timestamp),
              const Divider(height: 20),
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _xmrMode ? 'MOCK XMR TIP REF' : 'MOCK ZAP REFERENCE',
                          style: const TextStyle(
                            fontSize: 10,
                            letterSpacing: 0.7,
                            color: AppTheme.muted,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        const SizedBox(height: 3),
                        SelectableText(
                          ref,
                          style: const TextStyle(
                            fontFamily: 'monospace',
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            fontFeatures: AppTheme.tabularFigures,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton.filledTonal(
                    tooltip: 'Copy reference',
                    onPressed: () => copyWithFeedback(
                      context,
                      ref,
                      message: 'Reference copied',
                    ),
                    icon: const Icon(Icons.copy_outlined, size: 18),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: OutlinedButton(
                onPressed: () => Navigator.pop(context),
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                ),
                child: const Text('Done'),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: FilledButton.icon(
                onPressed: () {
                  Navigator.pop(context);
                  state.setTabIndex(2); // Switch to Claims tab
                },
                icon: const Icon(
                  Icons.account_balance_wallet_outlined,
                  size: 18,
                ),
                style: FilledButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                ),
                label: const Text('View in Claims'),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _MatchHeader extends StatelessWidget {
  const _MatchHeader({required this.match});
  final MatchFixture match;

  @override
  Widget build(BuildContext context) {
    final live = match.status == MatchStatus.live;
    final settled = match.status == MatchStatus.settled;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                match.league.toUpperCase(),
                style: const TextStyle(
                  fontSize: 11,
                  letterSpacing: 0.9,
                  color: AppTheme.muted,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            StatusBadge(
              label: live
                  ? (match.liveMinute == null
                        ? 'LIVE'
                        : "LIVE · ${match.liveMinute}'")
                  : settled
                  ? 'FINAL · ${match.score ?? 'FT'}'
                  : (match.countdown != null
                        ? 'STARTS IN ${match.countdown}'
                        : match.kickoff.toUpperCase()),
              color: live
                  ? AppTheme.amber
                  : settled
                  ? AppTheme.muted
                  : AppTheme.emerald,
            ),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          '${match.home} vs ${match.away}',
          style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 6,
          children: [
            MetricPill(
              icon: Icons.trending_up,
              text: '${formatMultiplier(match.weight)} match weight',
            ),
            if (match.effectiveEarlyBonusPct > 0)
              MetricPill(
                icon: Icons.bolt,
                text:
                    '${formatPercent(match.effectiveEarlyBonusPct, signed: true)} early bird',
                color: AppTheme.emerald,
                background: AppTheme.activeTint,
              ),
            MetricPill(
              icon: Icons.savings_outlined,
              text: '${formatSats(match.poolTotalSats)} pool',
            ),
            MetricPill(
              icon: Icons.people_outline,
              text: '${formatInt(match.predictionCount)} picks',
            ),
          ],
        ),
      ],
    );
  }
}

class _PoolDistributionBar extends StatelessWidget {
  const _PoolDistributionBar({required this.match, required this.selectedSide});
  final MatchFixture match;
  final PredictionSide selectedSide;

  @override
  Widget build(BuildContext context) {
    final homeFlex = (match.homePoolShare * 100).round().clamp(1, 98);
    final drawFlex = (match.drawPoolShare * 100).round().clamp(1, 98);
    final awayFlex = (match.awayPoolShare * 100).round().clamp(1, 98);

    Color barColor(PredictionSide side) {
      if (side == selectedSide) return AppTheme.emerald;
      return switch (side) {
        PredictionSide.home => const Color(0xFF3E6375),
        PredictionSide.draw => const Color(0xFF2B3F4A),
        PredictionSide.away => const Color(0xFF4F5D6B),
      };
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'POOL SENTIMENT',
          style: TextStyle(
            fontSize: 10,
            letterSpacing: 0.8,
            color: AppTheme.muted,
            fontWeight: FontWeight.w900,
          ),
        ),
        const SizedBox(height: 6),
        ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: SizedBox(
            height: 8,
            child: Row(
              children: [
                Expanded(
                  flex: homeFlex,
                  child: Container(color: barColor(PredictionSide.home)),
                ),
                const SizedBox(width: 2),
                Expanded(
                  flex: drawFlex,
                  child: Container(color: barColor(PredictionSide.draw)),
                ),
                const SizedBox(width: 2),
                Expanded(
                  flex: awayFlex,
                  child: Container(color: barColor(PredictionSide.away)),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 6),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              '${match.homeCode} ${formatPercent(match.homePoolShare)}',
              style: TextStyle(
                fontSize: 11,
                color: selectedSide == PredictionSide.home
                    ? AppTheme.emerald
                    : AppTheme.muted,
                fontWeight: FontWeight.w700,
                fontFeatures: AppTheme.tabularFigures,
              ),
            ),
            Text(
              'Draw ${formatPercent(match.drawPoolShare)}',
              style: TextStyle(
                fontSize: 11,
                color: selectedSide == PredictionSide.draw
                    ? AppTheme.emerald
                    : AppTheme.muted,
                fontWeight: FontWeight.w700,
                fontFeatures: AppTheme.tabularFigures,
              ),
            ),
            Text(
              '${match.awayCode} ${formatPercent(match.awayPoolShare)}',
              style: TextStyle(
                fontSize: 11,
                color: selectedSide == PredictionSide.away
                    ? AppTheme.emerald
                    : AppTheme.muted,
                fontWeight: FontWeight.w700,
                fontFeatures: AppTheme.tabularFigures,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _SideChoiceCard extends StatelessWidget {
  const _SideChoiceCard({
    required this.side,
    required this.teamCode,
    required this.teamWeight,
    required this.sharePct,
    required this.selected,
    required this.onTap,
  });

  final PredictionSide side;
  final String teamCode;
  final double teamWeight;
  final double sharePct;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? AppTheme.activeTint : AppTheme.surfaceDeep,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: selected ? AppTheme.emerald : AppTheme.border,
              width: selected ? 1.5 : 1,
            ),
          ),
          child: Column(
            children: [
              Text(
                side.label,
                style: TextStyle(
                  color: selected ? AppTheme.emerald : const Color(0xFFDCE5E1),
                  fontWeight: FontWeight.w800,
                  fontSize: 14,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                '$teamCode · ${formatPercent(sharePct)}',
                style: const TextStyle(
                  color: AppTheme.muted,
                  fontSize: 11,
                  fontFeatures: AppTheme.tabularFigures,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                formatMultiplier(teamWeight),
                style: TextStyle(
                  color: selected ? AppTheme.emerald : AppTheme.amber,
                  fontSize: 12,
                  fontWeight: FontWeight.w900,
                  fontFeatures: AppTheme.tabularFigures,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SettledSummary extends StatelessWidget {
  const _SettledSummary({required this.match});
  final MatchFixture match;

  @override
  Widget build(BuildContext context) {
    final feeSats = (match.poolTotalSats * match.maintenanceFeeRate).round();
    final netPool = match.poolTotalSats - feeSats;
    final winnerLabel = match.winningSide?.label ?? 'Winner';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: AppTheme.surfaceDeep,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppTheme.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'SETTLEMENT & WEIGHT FORMULA',
                style: TextStyle(
                  fontSize: 11,
                  letterSpacing: 0.8,
                  color: AppTheme.emerald,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                '$winnerLabel picks split the net pool (${formatSats(netPool)}) '
                'after the ${formatPercent(match.maintenanceFeeRate)} maintenance fee. '
                'Each winner\'s share equals their base match weight '
                '(${formatMultiplier(match.weight)}) plus early-entry bonus '
                '(up to ${formatPercent(match.earlyBonusPct, signed: true)}).',
                style: const TextStyle(
                  color: Color(0xFFDCE5E1),
                  height: 1.45,
                  fontFeatures: AppTheme.tabularFigures,
                ),
              ),
              const Divider(height: 22),
              _BreakdownRow(
                label: 'Gross pool',
                value: formatSats(match.poolTotalSats),
              ),
              _BreakdownRow(
                label:
                    'Maintenance fee (${formatPercent(match.maintenanceFeeRate)})',
                value: '-${formatSats(feeSats)}',
                valueColor: AppTheme.amber,
              ),
              _BreakdownRow(
                label: 'Net winner pool',
                value: formatSats(netPool),
                valueColor: AppTheme.emerald,
              ),
              _BreakdownRow(
                label: 'Base match weight',
                value: formatMultiplier(match.weight),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        SizedBox(
          width: double.infinity,
          child: FilledButton.icon(
            onPressed: () {
              final state = AppStateScope.of(context);
              Navigator.pop(context);
              state.setTabIndex(2);
            },
            icon: const Icon(Icons.account_balance_wallet_outlined),
            label: const Text('Check payouts in Claims'),
            style: FilledButton.styleFrom(
              padding: const EdgeInsets.symmetric(vertical: 14),
            ),
          ),
        ),
      ],
    );
  }
}

class _BreakdownRow extends StatelessWidget {
  const _BreakdownRow({
    required this.label,
    required this.value,
    this.subValue,
    this.valueColor,
  });

  final String label;
  final String value;
  final String? subValue;
  final Color? valueColor;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Text(
              label,
              style: const TextStyle(color: AppTheme.muted, fontSize: 13),
            ),
          ),
          const SizedBox(width: 12),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                value,
                style: TextStyle(
                  fontSize: 13,
                  color: valueColor ?? const Color(0xFFF2F7F5),
                  fontWeight: FontWeight.w800,
                  fontFeatures: AppTheme.tabularFigures,
                ),
              ),
              if (subValue != null)
                Text(
                  subValue!,
                  style: const TextStyle(
                    fontSize: 11,
                    color: AppTheme.muted,
                    fontFeatures: AppTheme.tabularFigures,
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
