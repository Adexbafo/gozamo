import 'package:flutter/material.dart';

import '../../core/models/models.dart';
import '../../core/state/app_state.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/shared_widgets.dart';

/// Opens the Claim Sats / Claim XMR payout sheet for either a single claim
/// or a batch claim of all pending winning payouts.
Future<void> showClaimPayoutSheet(
  BuildContext context, {
  PredictionClaim? claim,
  required List<PredictionClaim> pendingClaims,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: AppTheme.slate,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (_) =>
        ClaimPayoutSheet(claim: claim, pendingClaims: pendingClaims),
  );
}

class ClaimPayoutSheet extends StatefulWidget {
  const ClaimPayoutSheet({super.key, this.claim, required this.pendingClaims});

  final PredictionClaim? claim;
  final List<PredictionClaim> pendingClaims;

  @override
  State<ClaimPayoutSheet> createState() => _ClaimPayoutSheetState();
}

class _ClaimPayoutSheetState extends State<ClaimPayoutSheet> {
  PayoutRail _rail = PayoutRail.lightning;
  bool _useLnurl = false;
  bool _useLud16 = false;
  bool _useManualOverride = false;
  bool _confirmingDestination = false;
  bool _submitting = false;
  bool _submitted = false;
  bool _nwcPromptDismissed = false;
  PayoutRoutePreview? _routePreview;
  bool _routeLoading = true;
  String? _receiptRef;
  DateTime? _receiptTime;
  String? _receiptDestination;

  final _bolt11Controller = TextEditingController();
  final _lud16Controller = TextEditingController();
  final _xmrController = TextEditingController();
  late final String _mockLnurl;

  bool get _isBatch => widget.claim == null;
  bool get _alreadyClaimed => widget.claim?.status.isClaimed == true;

  int get _totalSats => _isBatch
      ? widget.pendingClaims.fold<int>(0, (sum, c) => sum + c.payoutSats)
      : widget.claim!.payoutSats;

  @override
  void initState() {
    super.initState();
    _mockLnurl = buildMockLnurlWithdraw(_totalSats, widget.claim?.id ?? 'all');
    _bolt11Controller.addListener(() => setState(() {}));
    _lud16Controller.addListener(() => setState(() {}));
    _xmrController.addListener(() => setState(() {}));
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadPayoutRoute());
  }

  Future<void> _loadPayoutRoute() async {
    if (!mounted || _alreadyClaimed) {
      if (mounted) setState(() => _routeLoading = false);
      return;
    }
    final state = AppStateScope.of(context);
    if (state.moneroSubaddress.isNotEmpty && _xmrController.text.isEmpty) {
      _xmrController.text = state.moneroSubaddress;
    }
    try {
      final preview = await state.resolvePayoutRoute();
      if (!mounted) return;
      setState(() {
        _routePreview = preview;
        _routeLoading = false;
        if (!preview.isPayable) {
          _useManualOverride = true;
        }
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _routePreview = const PayoutRoutePreview(
          kind: PayoutRouteKind.manualFallback,
          source: 'Manual destination required',
          isPayable: false,
          message:
              'Could not probe a Lightning Address. Enter a lud16 address, BOLT11 invoice, or Monero subaddress.',
        );
        _routeLoading = false;
        _useManualOverride = true;
      });
    }
  }

  @override
  void dispose() {
    _bolt11Controller.dispose();
    _lud16Controller.dispose();
    _xmrController.dispose();
    super.dispose();
  }

  String? get _lightningValidationError {
    if (_useLnurl || _useLud16) return null;
    if (_bolt11Controller.text.isEmpty) return null;
    return validateBolt11Invoice(_bolt11Controller.text);
  }

  String? get _lud16ValidationError {
    if (!_useLud16) return null;
    if (_lud16Controller.text.isEmpty) return null;
    return validateLightningAddress(_lud16Controller.text);
  }

  String? get _moneroValidationError {
    if (_xmrController.text.isEmpty) return null;
    return validateMoneroAddress(_xmrController.text);
  }

  bool get _usingAutoRoute =>
      !_useManualOverride &&
      _routePreview != null &&
      _routePreview!.isPayable &&
      _routePreview!.destination != null;

  String get _resolvedDestination {
    if (_usingAutoRoute) return _routePreview!.destination!;
    if (_rail == PayoutRail.lightning) {
      if (_useLud16) return _lud16Controller.text.trim();
      if (_useLnurl) return _mockLnurl;
      return _bolt11Controller.text.trim();
    }
    return _xmrController.text.trim();
  }

  String get _resolvedRouteLabel {
    if (_usingAutoRoute) return _routePreview!.source;
    if (_rail == PayoutRail.lightning) {
      if (_useLud16) return 'Lightning Address (lud16)';
      if (_useLnurl) return 'LNURL-withdraw';
      return 'BOLT11 Invoice';
    }
    return 'Monero subaddress (XMR)';
  }

  bool get _canSubmit {
    if (_submitting || _totalSats <= 0) return false;
    if (_usingAutoRoute) return true;
    if (_rail == PayoutRail.lightning) {
      if (_useLnurl) return true;
      if (_useLud16) {
        return validateLightningAddress(_lud16Controller.text) == null;
      }
      return validateBolt11Invoice(_bolt11Controller.text) == null;
    }
    return validateMoneroAddress(_xmrController.text) == null;
  }

  Future<void> _submitClaim() async {
    if (!_canSubmit) return;
    if (!_confirmingDestination) {
      setState(() => _confirmingDestination = true);
      return;
    }
    final state = AppStateScope.of(context);
    setState(() => _submitting = true);
    final now = DateTime.now();
    final destination = _resolvedDestination;
    final submitRail = _usingAutoRoute ? PayoutRail.lightning : _rail;
    String ref = '';
    try {
      if (_isBatch) {
        for (final claim in widget.pendingClaims) {
          final receipt = await state.repository.withdrawClaim(
            predictionId: claim.id,
            rail: submitRail,
            destination: destination,
          );
          ref = receipt.reference;
        }
        ref = generateMockRef('withdraw');
        state.markAllPendingClaimed(
          rail: submitRail,
          ref: ref,
          destination: destination,
          paidAt: now,
        );
      } else {
        final receipt = await state.repository.withdrawClaim(
          predictionId: widget.claim!.id,
          rail: submitRail,
          destination: destination,
        );
        ref = receipt.reference;
        state.markClaimClaimed(
          claimId: widget.claim!.id,
          rail: submitRail,
          ref: ref,
          destination: destination,
          paidAt: now,
        );
      }
    } catch (error) {
      if (!mounted) return;
      setState(() => _submitting = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(error.toString()),
          action: SnackBarAction(label: 'Retry', onPressed: _submitClaim),
        ),
      );
      return;
    }
    if (!mounted) return;

    setState(() {
      _submitting = false;
      _submitted = true;
      _receiptRef = ref;
      _receiptTime = now;
      _receiptDestination = destination;
    });
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(20, 12, 20, bottomInset + 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SheetHandle(),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _alreadyClaimed || _submitted
                          ? 'Payout receipt'
                          : _isBatch
                          ? 'Claim all payouts'
                          : 'Claim payout',
                      style: const TextStyle(
                        fontSize: 21,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      _isBatch
                          ? '${widget.pendingClaims.length} settled winning predictions'
                          : widget.claim!.match,
                      style: const TextStyle(
                        color: AppTheme.muted,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              ),
              StatusBadge(
                label: _alreadyClaimed || _submitted ? 'CLAIMED' : 'PENDING',
                color: _alreadyClaimed || _submitted
                    ? AppTheme.emerald
                    : AppTheme.amber,
                icon: _alreadyClaimed || _submitted
                    ? Icons.check_circle_outline
                    : Icons.schedule,
              ),
            ],
          ),
          const SizedBox(height: 16),
          if (_alreadyClaimed)
            _buildReceipt(
              context,
              rail: widget.claim!.paidRail ?? PayoutRail.lightning,
              ref: widget.claim!.paidRef ?? 'mock_ref',
              destination: widget.claim!.destination ?? '—',
              paidAt: widget.claim!.paidAt ?? DateTime.now(),
            )
          else if (_submitted)
            _buildReceipt(
              context,
              rail: _rail,
              ref: _receiptRef ?? 'mock_ref',
              destination: _receiptDestination ?? '—',
              paidAt: _receiptTime ?? DateTime.now(),
            )
          else
            _buildClaimForm(context),
        ],
      ),
    );
  }

  Widget _buildClaimForm(BuildContext context) {
    final c = widget.claim;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: AppTheme.surfaceDeep,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppTheme.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (c != null) ...[
                _RowItem('Stake', formatSats(c.stakeSats)),
                _RowItem('Base match weight', formatMultiplier(c.matchWeight)),
                _RowItem(
                  'Early-entry multiplier',
                  c.earlyBonusPct > 0
                      ? '+${(c.earlyBonusPct * 100).round()}% (×${(1 + c.earlyBonusPct).toStringAsFixed(2)})'
                      : '×1.00',
                  valueColor: c.earlyBonusPct > 0 ? AppTheme.emerald : null,
                ),
                _RowItem(
                  'Effective entry weight',
                  formatMultiplier(c.weight),
                  valueColor: AppTheme.emerald,
                ),
                _RowItem(
                  'Maintenance fee',
                  '-${formatPercent(c.maintenanceFeeRate)}',
                  valueColor: AppTheme.amber,
                ),
                if (c.poolSharePct > 0)
                  _RowItem(
                    'Net pool share',
                    '${(c.poolSharePct * 100).toStringAsFixed(2)}% of ${formatSats(c.netPoolSats)}',
                  ),
                const Divider(height: 20),
              ],
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Claimable amount',
                      style: TextStyle(
                        color: AppTheme.emerald,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        formatSats(_totalSats),
                        style: const TextStyle(
                          fontSize: 20,
                          color: AppTheme.emerald,
                          fontWeight: FontWeight.w900,
                          fontFeatures: AppTheme.tabularFigures,
                        ),
                      ),
                      Text(
                        '≈ ${formatXmr(_totalSats)}',
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppTheme.muted,
                          fontFeatures: AppTheme.tabularFigures,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        if (_routeLoading)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 12),
            child: Row(
              children: [
                SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
                SizedBox(width: 10),
                Text(
                  'Checking payout route (lud16 / NIP-05)…',
                  style: TextStyle(color: AppTheme.muted, fontSize: 12.5),
                ),
              ],
            ),
          )
        else if (_routePreview != null) ...[
          _PayoutRouteBanner(
            preview: _routePreview!,
            usingAutoRoute: _usingAutoRoute,
            onToggleManual: _routePreview!.isPayable
                ? () => setState(() {
                    _useManualOverride = !_useManualOverride;
                    _confirmingDestination = false;
                  })
                : null,
          ),
          const SizedBox(height: 14),
        ],
        if (_confirmingDestination) ...[
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppTheme.activeTint,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppTheme.activeBorder),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'CONFIRM PAYOUT DESTINATION',
                  style: TextStyle(
                    fontSize: 10.5,
                    letterSpacing: 0.8,
                    color: AppTheme.emerald,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 8),
                _RowItem('Route', _resolvedRouteLabel),
                _RowItem(
                  'Amount',
                  _usingAutoRoute || _rail == PayoutRail.lightning
                      ? formatSats(_totalSats)
                      : formatXmr(_totalSats),
                  valueColor: AppTheme.emerald,
                ),
                const SizedBox(height: 6),
                SelectableText(
                  _resolvedDestination,
                  style: const TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 12,
                    color: Color(0xFFF2F7F5),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: _submitting
                      ? null
                      : () => setState(() => _confirmingDestination = false),
                  child: const Text('Edit'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: FilledButton.icon(
                  onPressed: _canSubmit ? _submitClaim : null,
                  icon: _submitting
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: AppTheme.obsidian,
                          ),
                        )
                      : const Icon(Icons.check_circle_outline, size: 18),
                  label: Text(_submitting ? 'Sending…' : 'Confirm & claim'),
                ),
              ),
            ],
          ),
        ] else ...[
          if (!_usingAutoRoute) ...[
            if (!AppStateScope.of(context).hasNwcConnection &&
                !_nwcPromptDismissed &&
                _rail == PayoutRail.lightning) ...[
              NwcPrompt(
                onConnect: () {
                  Navigator.pop(context);
                  AppStateScope.of(context).setTabIndex(3);
                },
                onManual: () => setState(() => _nwcPromptDismissed = true),
              ),
              const SizedBox(height: 16),
            ],
            const Text(
              'PAYOUT RAIL',
              style: TextStyle(
                fontSize: 11,
                letterSpacing: 0.9,
                color: AppTheme.muted,
                fontWeight: FontWeight.w900,
              ),
            ),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: SegmentedButton<PayoutRail>(
                segments: const [
                  ButtonSegment(
                    value: PayoutRail.lightning,
                    icon: Icon(Icons.bolt, size: 17),
                    label: Text('Claim Sats'),
                  ),
                  ButtonSegment(
                    value: PayoutRail.monero,
                    icon: Icon(Icons.currency_exchange, size: 16),
                    label: Text('Claim XMR'),
                  ),
                ],
                selected: {_rail},
                onSelectionChanged: (v) => setState(() => _rail = v.first),
                showSelectedIcon: false,
              ),
            ),
            const SizedBox(height: 16),
            if (_rail == PayoutRail.lightning)
              _buildLightningSection(context)
            else
              _buildMoneroSection(context),
          ],
          const SizedBox(height: 18),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: _canSubmit ? _submitClaim : null,
              icon: Icon(
                _usingAutoRoute || _rail == PayoutRail.lightning
                    ? Icons.bolt
                    : Icons.currency_exchange,
              ),
              style: FilledButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 15),
              ),
              label: Text(
                _usingAutoRoute || _rail == PayoutRail.lightning
                    ? 'Review claim (${formatSats(_totalSats)})'
                    : 'Review claim (${formatXmr(_totalSats)})',
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  fontFeatures: AppTheme.tabularFigures,
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildLightningSection(BuildContext context) {
    final invoiceValid =
        _bolt11Controller.text.isNotEmpty && _lightningValidationError == null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            ChoiceChip(
              showCheckmark: false,
              selected: !_useLnurl && !_useLud16,
              onSelected: (_) => setState(() {
                _useLnurl = false;
                _useLud16 = false;
              }),
              label: const Text('BOLT11 Invoice'),
              selectedColor: AppTheme.emerald,
              labelStyle: TextStyle(
                color: !_useLnurl && !_useLud16
                    ? AppTheme.obsidian
                    : AppTheme.muted,
                fontWeight: FontWeight.w800,
              ),
            ),
            ChoiceChip(
              showCheckmark: false,
              selected: _useLud16,
              onSelected: (_) => setState(() {
                _useLnurl = false;
                _useLud16 = true;
              }),
              label: const Text('Lightning Address (lud16)'),
              selectedColor: AppTheme.emerald,
              labelStyle: TextStyle(
                color: _useLud16 ? AppTheme.obsidian : AppTheme.muted,
                fontWeight: FontWeight.w800,
              ),
            ),
            ChoiceChip(
              showCheckmark: false,
              selected: _useLnurl,
              onSelected: (_) => setState(() {
                _useLnurl = true;
                _useLud16 = false;
              }),
              label: const Text('LNURL-withdraw'),
              selectedColor: AppTheme.emerald,
              labelStyle: TextStyle(
                color: _useLnurl ? AppTheme.obsidian : AppTheme.muted,
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        if (_useLud16) ...[
          TextField(
            controller: _lud16Controller,
            autocorrect: false,
            decoration: InputDecoration(
              labelText: 'Lightning Address (lud16)',
              hintText: 'pay@wallet.com',
              errorText: _lud16ValidationError,
              suffixIcon:
                  _lud16Controller.text.isNotEmpty &&
                      _lud16ValidationError == null
                  ? const Icon(
                      Icons.check_circle,
                      color: AppTheme.emerald,
                      size: 18,
                    )
                  : null,
            ),
          ),
        ] else if (!_useLnurl) ...[
          TextField(
            controller: _bolt11Controller,
            maxLines: 2,
            minLines: 1,
            style: const TextStyle(
              fontFamily: 'monospace',
              fontSize: 12.5,
              fontFeatures: AppTheme.tabularFigures,
            ),
            decoration: InputDecoration(
              labelText: 'Lightning invoice (BOLT11)',
              hintText: 'lnbc...',
              errorText: _lightningValidationError,
              suffixIcon: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (invoiceValid)
                    const Icon(
                      Icons.check_circle,
                      color: AppTheme.emerald,
                      size: 18,
                    ),
                  if (_bolt11Controller.text.isNotEmpty)
                    IconButton(
                      tooltip: 'Copy invoice',
                      icon: const Icon(Icons.copy_outlined, size: 18),
                      onPressed: () => copyWithFeedback(
                        context,
                        _bolt11Controller.text.trim(),
                        message: 'Invoice copied',
                      ),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              TextButton.icon(
                onPressed: () {
                  final demo = buildMockBolt11(_totalSats);
                  _bolt11Controller.text = demo;
                },
                icon: const Icon(Icons.auto_fix_high, size: 16),
                label: const Text('Fill demo invoice'),
                style: TextButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                ),
              ),
              if (_bolt11Controller.text.isNotEmpty)
                TextButton(
                  onPressed: () => _bolt11Controller.clear(),
                  style: TextButton.styleFrom(
                    foregroundColor: AppTheme.muted,
                    visualDensity: VisualDensity.compact,
                  ),
                  child: const Text('Clear'),
                ),
            ],
          ),
          if (invoiceValid)
            const _ValidationBanner(
              text: 'Valid BOLT11 invoice format detected.',
              isError: false,
            ),
        ] else ...[
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppTheme.surfaceDeep,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppTheme.activeBorder),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  children: [
                    Icon(
                      Icons.qr_code_2_rounded,
                      size: 18,
                      color: AppTheme.emerald,
                    ),
                    SizedBox(width: 6),
                    Text(
                      'READY TO WITHDRAW (LNURL)',
                      style: TextStyle(
                        fontSize: 10,
                        letterSpacing: 0.7,
                        color: AppTheme.emerald,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                SelectableText(
                  _mockLnurl,
                  style: const TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 12,
                    fontFeatures: AppTheme.tabularFigures,
                  ),
                ),
                const SizedBox(height: 10),
                Align(
                  alignment: Alignment.centerRight,
                  child: OutlinedButton.icon(
                    onPressed: () => copyWithFeedback(
                      context,
                      _mockLnurl,
                      message: 'LNURL-withdraw link copied',
                    ),
                    icon: const Icon(Icons.copy_outlined, size: 16),
                    label: const Text('Copy LNURL'),
                    style: OutlinedButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildMoneroSection(BuildContext context) {
    final text = _xmrController.text.trim();
    final valid = text.isNotEmpty && _moneroValidationError == null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TextField(
          controller: _xmrController,
          maxLines: 3,
          minLines: 2,
          style: const TextStyle(
            fontFamily: 'monospace',
            fontSize: 12,
            fontFeatures: AppTheme.tabularFigures,
          ),
          decoration: InputDecoration(
            labelText: 'Monero subaddress',
            hintText: '888tNk... (95 base58 characters)',
            helperText:
                'Use a fresh subaddress (starts with 8) for best privacy.',
            helperStyle: const TextStyle(color: AppTheme.muted, fontSize: 11.5),
            errorText: _moneroValidationError,
            suffixIcon: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (valid)
                  const Padding(
                    padding: EdgeInsets.only(bottom: 4),
                    child: Icon(
                      Icons.check_circle,
                      color: AppTheme.emerald,
                      size: 18,
                    ),
                  ),
                if (text.isNotEmpty)
                  IconButton(
                    tooltip: 'Copy subaddress',
                    icon: const Icon(Icons.copy_outlined, size: 18),
                    onPressed: () => copyWithFeedback(
                      context,
                      text,
                      message: 'Subaddress copied',
                    ),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            TextButton.icon(
              onPressed: () => _xmrController.text = kDemoMoneroSubaddress,
              icon: const Icon(Icons.auto_fix_high, size: 16),
              label: const Text('Use demo subaddress'),
              style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
            ),
            if (text.isNotEmpty)
              TextButton(
                onPressed: () => _xmrController.clear(),
                style: TextButton.styleFrom(
                  foregroundColor: AppTheme.muted,
                  visualDensity: VisualDensity.compact,
                ),
                child: const Text('Clear'),
              ),
          ],
        ),
        if (valid)
          const _ValidationBanner(
            text: 'Valid 95-character Monero subaddress.',
            isError: false,
          ),
      ],
    );
  }

  Widget _buildReceipt(
    BuildContext context, {
    required PayoutRail rail,
    required String ref,
    required String destination,
    required DateTime paidAt,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: AppTheme.activeTint,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppTheme.activeBorder),
          ),
          child: Column(
            children: [
              const Icon(
                Icons.verified_rounded,
                color: AppTheme.emerald,
                size: 38,
              ),
              const SizedBox(height: 8),
              Text(
                rail == PayoutRail.lightning
                    ? formatSats(_totalSats)
                    : formatXmr(_totalSats),
                style: const TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.w900,
                  color: AppTheme.emerald,
                  fontFeatures: AppTheme.tabularFigures,
                ),
              ),
              Text(
                rail == PayoutRail.lightning
                    ? '≈ ${formatXmr(_totalSats)} · Paid via ${rail.label}'
                    : '≈ ${formatSats(_totalSats)} · Paid via ${rail.label}',
                style: const TextStyle(
                  color: AppTheme.muted,
                  fontSize: 12,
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
              _RowItem('Rail', rail.label),
              _RowItem('Timestamp', formatTimestamp(paidAt)),
              const Divider(height: 18),
              _CopyableField(
                label: rail == PayoutRail.lightning
                    ? 'PAYMENT REFERENCE'
                    : 'MOCK TXID',
                value: ref,
              ),
              const SizedBox(height: 10),
              _CopyableField(label: 'DESTINATION', value: destination),
            ],
          ),
        ),
        const SizedBox(height: 16),
        SizedBox(
          width: double.infinity,
          child: FilledButton(
            onPressed: () => Navigator.pop(context),
            style: FilledButton.styleFrom(
              padding: const EdgeInsets.symmetric(vertical: 14),
            ),
            child: const Text('Done'),
          ),
        ),
      ],
    );
  }
}

class _RowItem extends StatelessWidget {
  const _RowItem(this.label, this.value, {this.valueColor});
  final String label;
  final String value;
  final Color? valueColor;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: const TextStyle(color: AppTheme.muted, fontSize: 13),
            ),
          ),
          const SizedBox(width: 10),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: TextStyle(
                color: valueColor ?? const Color(0xFFF2F7F5),
                fontWeight: FontWeight.w800,
                fontSize: 13,
                fontFeatures: AppTheme.tabularFigures,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CopyableField extends StatelessWidget {
  const _CopyableField({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: const TextStyle(
                  fontSize: 10,
                  letterSpacing: 0.7,
                  color: AppTheme.muted,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 2),
              SelectableText(
                value,
                maxLines: 2,
                style: const TextStyle(
                  fontFamily: 'monospace',
                  fontSize: 12,
                  fontFeatures: AppTheme.tabularFigures,
                ),
              ),
            ],
          ),
        ),
        IconButton.filledTonal(
          tooltip: 'Copy $label',
          icon: const Icon(Icons.copy_outlined, size: 17),
          onPressed: () =>
              copyWithFeedback(context, value, message: 'Copied to clipboard'),
        ),
      ],
    );
  }
}

class _PayoutRouteBanner extends StatelessWidget {
  const _PayoutRouteBanner({
    required this.preview,
    required this.usingAutoRoute,
    this.onToggleManual,
  });

  final PayoutRoutePreview preview;
  final bool usingAutoRoute;
  final VoidCallback? onToggleManual;

  @override
  Widget build(BuildContext context) {
    final color = preview.isPayable ? AppTheme.emerald : AppTheme.amber;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: StatusBadge(
                  label: preview.badgeLabel,
                  color: color,
                  icon: preview.isPayable
                      ? Icons.route_rounded
                      : Icons.edit_location_alt_outlined,
                ),
              ),
              if (onToggleManual != null)
                TextButton(
                  onPressed: onToggleManual,
                  style: TextButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                  ),
                  child: Text(usingAutoRoute ? 'Use manual' : 'Use auto'),
                ),
            ],
          ),
          const SizedBox(height: 6),
          if (preview.destination != null)
            Text(
              preview.destination!,
              style: const TextStyle(
                fontFamily: 'monospace',
                fontWeight: FontWeight.w800,
                fontSize: 13,
                color: Color(0xFFF2F7F5),
              ),
            ),
          const SizedBox(height: 3),
          Text(
            preview.message,
            style: const TextStyle(color: AppTheme.muted, fontSize: 12),
          ),
        ],
      ),
    );
  }
}

class _ValidationBanner extends StatelessWidget {
  const _ValidationBanner({required this.text, required this.isError});
  final String text;
  final bool isError;

  @override
  Widget build(BuildContext context) {
    final color = isError ? AppTheme.danger : AppTheme.emerald;
    return Container(
      margin: const EdgeInsets.only(top: 6),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Row(
        children: [
          Icon(
            isError ? Icons.error_outline : Icons.check_circle_outline,
            size: 15,
            color: color,
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                color: color,
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
