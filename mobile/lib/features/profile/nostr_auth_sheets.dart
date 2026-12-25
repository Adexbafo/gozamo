import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';

import '../../core/models/models.dart';
import '../../core/state/app_state.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/shared_widgets.dart';

Future<bool> _confirmNsecAccess(BuildContext context) async {
  final confirmed = await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (dialogContext) => AlertDialog(
      title: const Text('Confirm secret key access'),
      content: const Text(
        'Your nsec can control this Nostr identity. Confirm that you intentionally want to reveal or copy it.',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialogContext, false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(dialogContext, true),
          child: const Text('Reveal / copy'),
        ),
      ],
    ),
  );
  return confirmed == true;
}

/// Tightened Sign Up flow:
/// nsec generation -> masked display -> explicit "I backed this up" checkbox -> continue.
Future<void> showNostrSignUpSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: AppTheme.slate,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (_) => const _SignUpSheet(),
  );
}

/// Tightened Backup nsec sheet using the same masked display & backup checkbox.
Future<void> showBackupNsecSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: AppTheme.slate,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (_) => const _BackupKeySheet(),
  );
}

/// Import / Remote Sign In sheet supporting Local nsec, Amber NIP-55, and nbunker NIP-46.
Future<void> showSignInSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: AppTheme.slate,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (_) => const _SignInSheet(),
  );
}

class _SignUpSheet extends StatefulWidget {
  const _SignUpSheet();

  @override
  State<_SignUpSheet> createState() => _SignUpSheetState();
}

class _SignUpSheetState extends State<_SignUpSheet> {
  late String _nsec;
  late String _npub;
  bool _revealed = false;
  bool _copied = false;
  bool _backedUpConfirmed = false;
  bool _completed = false;

  @override
  void initState() {
    super.initState();
    _regenerate();
  }

  void _regenerate() {
    setState(() {
      _nsec = generateMockBech32('nsec');
      _npub = generateMockBech32('npub');
      _revealed = false;
      _copied = false;
      _backedUpConfirmed = false;
    });
  }

  Future<void> _copyKey() async {
    if (!await _confirmNsecAccess(context)) return;
    if (!mounted) return;
    await copyWithFeedback(
      context,
      _nsec,
      message: 'Secret key (nsec) copied — store offline',
    );
    if (!mounted) return;
    setState(() => _copied = true);
  }

  Future<void> _continue() async {
    if (!_backedUpConfirmed) return;
    final state = AppStateScope.of(context);
    try {
      await state.authenticateNostr(
        pubkey: 'a' * 64,
        sig: 'c' * 128,
        npub: _npub,
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(error.toString()),
          action: SnackBarAction(label: 'Retry', onPressed: _continue),
        ),
      );
      return;
    }
    if (!mounted) return;
    state.completeSignUp(newNpub: _npub);
    setState(() => _completed = true);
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
          if (_completed) ...[
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: AppTheme.activeTint,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppTheme.activeBorder),
              ),
              child: Column(
                children: [
                  const Icon(
                    Icons.verified_user_rounded,
                    color: AppTheme.emerald,
                    size: 40,
                  ),
                  const SizedBox(height: 10),
                  const Text(
                    'Identity ready',
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900),
                  ),
                  const SizedBox(height: 4),
                  SelectableText(
                    shortenKey(_npub),
                    style: const TextStyle(
                      fontFamily: 'monospace',
                      color: AppTheme.emerald,
                      fontWeight: FontWeight.w700,
                      fontFeatures: AppTheme.tabularFigures,
                    ),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Backup confirmed · Local key signer active.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: AppTheme.muted, fontSize: 13),
                  ),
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
                child: const Text('Start predicting'),
              ),
            ),
          ] else ...[
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Create Nostr identity',
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900),
                  ),
                ),
                TextButton.icon(
                  onPressed: _regenerate,
                  icon: const Icon(Icons.refresh, size: 16),
                  label: const Text('Regenerate'),
                  style: TextButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            const Text(
              'Step 1: Save your generated nsec offline. Anyone with it controls your identity and predictions.',
              style: TextStyle(
                color: AppTheme.muted,
                fontSize: 13,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 14),
            _StepPillRow(
              step: 1,
              label: 'Generated',
              done: true,
              nextLabel: 'Back up',
              nextDone: _backedUpConfirmed,
            ),
            const SizedBox(height: 14),
            _KeyDisplayBox(
              label: 'PUBLIC ID (NPUB)',
              value: shortenKey(_npub),
              masked: false,
              revealed: true,
              onCopy: () => copyWithFeedback(
                context,
                _npub,
                message: 'Public npub copied',
              ),
            ),
            const SizedBox(height: 10),
            _KeyDisplayBox(
              label: 'SECRET KEY (NSEC · MOCK)',
              value: _nsec,
              masked: true,
              revealed: _revealed,
              copied: _copied,
              onToggleReveal: () async {
                if (!await _confirmNsecAccess(context)) return;
                if (!mounted) return;
                setState(() => _revealed = !_revealed);
              },
              onCopy: _copyKey,
            ),
            const SizedBox(height: 12),
            Material(
              color: AppTheme.surfaceDeep,
              borderRadius: BorderRadius.circular(12),
              child: CheckboxListTile(
                value: _backedUpConfirmed,
                onChanged: (v) =>
                    setState(() => _backedUpConfirmed = v ?? false),
                controlAffinity: ListTileControlAffinity.leading,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                  side: BorderSide(
                    color: _backedUpConfirmed
                        ? AppTheme.emerald
                        : AppTheme.border,
                  ),
                ),
                title: const Text(
                  'I backed this up',
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14),
                ),
                subtitle: const Text(
                  'I stored my nsec safely offline and understand GoZaMo cannot recover it.',
                  style: TextStyle(fontSize: 12, color: AppTheme.muted),
                ),
              ),
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: _backedUpConfirmed ? _continue : null,
                style: FilledButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 15),
                ),
                child: const Text(
                  'Continue with new key',
                  style: TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _BackupKeySheet extends StatefulWidget {
  const _BackupKeySheet();

  @override
  State<_BackupKeySheet> createState() => _BackupKeySheetState();
}

class _BackupKeySheetState extends State<_BackupKeySheet> {
  static const _mockNsec =
      'nsec1gz9k4p8m2v7x3c5r0q1w6e8t9y2u4i7o5p3a1s6d8f0g2h4j6k8l9z';
  bool _revealed = false;
  bool _copied = false;
  bool _confirmed = false;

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
          const Row(
            children: [
              Icon(Icons.warning_amber_rounded, color: AppTheme.amber),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Back up your Nostr key',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          const Text(
            'Anyone with this key controls your identity and predictions. Never share it or upload a screenshot.',
            style: TextStyle(color: AppTheme.muted, fontSize: 13, height: 1.4),
          ),
          const SizedBox(height: 14),
          _KeyDisplayBox(
            label: 'SECRET KEY (NSEC · MOCK)',
            value: _mockNsec,
            masked: true,
            revealed: _revealed,
            copied: _copied,
            onToggleReveal: () async {
              if (!await _confirmNsecAccess(context)) return;
              if (!mounted) return;
              setState(() => _revealed = !_revealed);
            },
            onCopy: () async {
              final sheetContext = context;
              if (!await _confirmNsecAccess(sheetContext)) return;
              if (!sheetContext.mounted) return;
              await copyWithFeedback(
                sheetContext,
                _mockNsec,
                message: 'Secret key copied — store offline',
              );
              if (!sheetContext.mounted) return;
              setState(() => _copied = true);
            },
          ),
          const SizedBox(height: 12),
          Material(
            color: AppTheme.surfaceDeep,
            borderRadius: BorderRadius.circular(12),
            child: CheckboxListTile(
              value: _confirmed,
              onChanged: (v) => setState(() => _confirmed = v ?? false),
              controlAffinity: ListTileControlAffinity.leading,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
                side: BorderSide(
                  color: _confirmed ? AppTheme.emerald : AppTheme.border,
                ),
              ),
              title: const Text(
                'I backed this up',
                style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14),
              ),
              subtitle: const Text(
                'Saved offline in a password manager or paper backup.',
                style: TextStyle(fontSize: 12, color: AppTheme.muted),
              ),
            ),
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: _confirmed
                  ? () {
                      AppStateScope.of(context).markKeyBackedUp();
                      Navigator.pop(context);
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Key backup confirmed (prototype)'),
                        ),
                      );
                    }
                  : null,
              style: FilledButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 15),
              ),
              child: const Text('Confirm backup'),
            ),
          ),
        ],
      ),
    );
  }
}

class _SignInSheet extends StatefulWidget {
  const _SignInSheet();

  @override
  State<_SignInSheet> createState() => _SignInSheetState();
}

class _SignInSheetState extends State<_SignInSheet> {
  SignerMode _mode = SignerMode.local;
  bool _obscureNsec = true;
  bool _initialized = false;
  final _nsecController = TextEditingController();
  final _bunkerController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _nsecController.addListener(() => setState(() {}));
    _bunkerController.addListener(() => setState(() {}));
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_initialized) return;
    _initialized = true;
    final signerMode =
        AppStateScope.maybeOf(context)?.signerMode ?? SignerMode.local;
    if (_mode != signerMode) {
      setState(() {
        _mode =
            signerMode == SignerMode.amber &&
                defaultTargetPlatform != TargetPlatform.android
            ? SignerMode.local
            : signerMode;
      });
    }
  }

  @override
  void dispose() {
    _nsecController.dispose();
    _bunkerController.dispose();
    super.dispose();
  }

  String? get _errorText {
    if (_mode == SignerMode.local && _nsecController.text.isNotEmpty) {
      return validateNsec(_nsecController.text);
    }
    if (_mode == SignerMode.nbunker && _bunkerController.text.isNotEmpty) {
      return validateSignerUri(_bunkerController.text);
    }
    return null;
  }

  bool get _canSubmit {
    if (_mode == SignerMode.amber &&
        defaultTargetPlatform != TargetPlatform.android) {
      return false;
    }
    switch (_mode) {
      case SignerMode.local:
        return validateNsec(_nsecController.text) == null;
      case SignerMode.amber:
        return true;
      case SignerMode.nbunker:
        return validateSignerUri(_bunkerController.text) == null;
    }
  }

  Future<void> _submit() async {
    final state = AppStateScope.of(context);
    final newNpub = generateMockBech32('npub');
    try {
      await state.authenticateNostr(
        pubkey: 'b' * 64,
        sig: 'd' * 128,
        npub: newNpub,
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(error.toString()),
          action: SnackBarAction(label: 'Retry', onPressed: _submit),
        ),
      );
      return;
    }
    if (!mounted) return;
    state.importIdentity(
      newNpub: newNpub,
      mode: _mode,
      nip05: _mode == SignerMode.amber
          ? 'amber@signer.local'
          : _mode == SignerMode.nbunker
          ? 'remote@nbunker.local'
          : 'imported@gozamo.social',
    );
    Navigator.pop(context);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Signed in via ${_mode.title} (${_mode.protocol})'),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    final amberSupported = defaultTargetPlatform == TargetPlatform.android;
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(20, 12, 20, bottomInset + 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SheetHandle(),
          const SizedBox(height: 16),
          const Text(
            'Sign in or connect signer',
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900),
          ),
          const SizedBox(height: 6),
          const Text(
            'Import an existing key or use Android-only Amber / nbunker.',
            style: TextStyle(color: AppTheme.muted, fontSize: 13),
          ),
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            child: SegmentedButton<SignerMode>(
              segments: [
                const ButtonSegment(
                  value: SignerMode.local,
                  label: Text('Local'),
                ),
                ButtonSegment(
                  value: SignerMode.amber,
                  label: const Text('Amber · Android only'),
                  enabled: amberSupported,
                ),
                const ButtonSegment(
                  value: SignerMode.nbunker,
                  label: Text('nbunker'),
                ),
              ],
              selected: {_mode},
              onSelectionChanged: (v) {
                final next = v.first;
                if (next == SignerMode.amber && !amberSupported) return;
                setState(() => _mode = next);
              },
              showSelectedIcon: false,
            ),
          ),
          if (!amberSupported) ...[
            const SizedBox(height: 10),
            const Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  Icons.info_outline_rounded,
                  size: 17,
                  color: AppTheme.amber,
                ),
                SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Amber NIP-55 is Android-only. Use Local key or nbunker (NIP-46) on this platform.',
                    style: TextStyle(color: AppTheme.muted, fontSize: 12),
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: 16),
          if (_mode == SignerMode.local) ...[
            TextField(
              controller: _nsecController,
              obscureText: _obscureNsec,
              decoration: InputDecoration(
                labelText: 'Local nsec',
                hintText: 'nsec1...',
                errorText: _errorText,
                suffixIcon: IconButton(
                  tooltip: _obscureNsec ? 'Reveal key' : 'Hide key',
                  icon: Icon(
                    _obscureNsec
                        ? Icons.visibility_outlined
                        : Icons.visibility_off_outlined,
                    size: 19,
                  ),
                  onPressed: () async {
                    if (_obscureNsec && !await _confirmNsecAccess(context)) {
                      return;
                    }
                    if (!mounted) return;
                    setState(() => _obscureNsec = !_obscureNsec);
                  },
                ),
              ),
            ),
            const SizedBox(height: 6),
            TextButton.icon(
              onPressed: () =>
                  _nsecController.text = generateMockBech32('nsec'),
              icon: const Icon(Icons.auto_fix_high, size: 16),
              label: const Text('Fill demo nsec'),
              style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
            ),
          ] else if (_mode == SignerMode.amber) ...[
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: amberSupported
                    ? AppTheme.surfaceDeep
                    : AppTheme.amber.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: amberSupported
                      ? AppTheme.border
                      : AppTheme.amber.withValues(alpha: 0.35),
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    amberSupported
                        ? Icons.android_rounded
                        : Icons.info_outline_rounded,
                    color: amberSupported ? AppTheme.emerald : AppTheme.amber,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      amberSupported
                          ? 'NIP-55 intent launches Amber so your private key never leaves the signer app.'
                          : 'Amber NIP-55 intents are Android-only. Use a Local key or nbunker (NIP-46) on this platform.',
                      style: const TextStyle(
                        color: AppTheme.muted,
                        fontSize: 13,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ] else ...[
            TextField(
              controller: _bunkerController,
              decoration: InputDecoration(
                labelText: 'NIP-46 remote signer URI',
                hintText: 'bunker:// or nostrconnect://',
                errorText: _errorText,
              ),
            ),
            const SizedBox(height: 6),
            TextButton.icon(
              onPressed: () => _bunkerController.text =
                  'bunker://7f8a91c2e4b0?relay=wss://relay.gozamo.social',
              icon: const Icon(Icons.auto_fix_high, size: 16),
              label: const Text('Fill demo bunker URI'),
              style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
            ),
          ],
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: _canSubmit ? _submit : null,
              icon: Icon(_mode.icon, size: 18),
              style: FilledButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 15),
              ),
              label: Text(switch (_mode) {
                SignerMode.local => 'Import local key',
                SignerMode.amber => 'Amber (NIP-55 · Android only)',
                SignerMode.nbunker => 'Connect nbunker (NIP-46)',
              }),
            ),
          ),
        ],
      ),
    );
  }
}

class _KeyDisplayBox extends StatelessWidget {
  const _KeyDisplayBox({
    required this.label,
    required this.value,
    required this.masked,
    required this.revealed,
    required this.onCopy,
    this.onToggleReveal,
    this.copied = false,
  });

  final String label;
  final String value;
  final bool masked;
  final bool revealed;
  final bool copied;
  final VoidCallback onCopy;
  final VoidCallback? onToggleReveal;

  @override
  Widget build(BuildContext context) {
    final displayText = masked && !revealed ? maskNsec(value) : value;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppTheme.surfaceDeep,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: masked && revealed ? AppTheme.amber : AppTheme.border,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  label,
                  style: const TextStyle(
                    fontSize: 10,
                    letterSpacing: 0.8,
                    color: AppTheme.muted,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
              if (masked && onToggleReveal != null)
                TextButton.icon(
                  onPressed: onToggleReveal,
                  icon: Icon(
                    revealed
                        ? Icons.visibility_off_outlined
                        : Icons.visibility_outlined,
                    size: 15,
                  ),
                  label: Text(revealed ? 'Hide' : 'Reveal'),
                  style: TextButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    foregroundColor: revealed
                        ? AppTheme.amber
                        : AppTheme.emerald,
                  ),
                ),
              TextButton.icon(
                onPressed: onCopy,
                icon: Icon(
                  copied ? Icons.check : Icons.copy_outlined,
                  size: 15,
                ),
                label: Text(copied ? 'Copied' : 'Copy'),
                style: TextButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          SelectableText(
            displayText,
            style: TextStyle(
              fontFamily: 'monospace',
              fontSize: 12.5,
              color: masked && !revealed
                  ? AppTheme.muted
                  : const Color(0xFFF2F7F5),
              fontFeatures: AppTheme.tabularFigures,
            ),
          ),
        ],
      ),
    );
  }
}

class _StepPillRow extends StatelessWidget {
  const _StepPillRow({
    required this.step,
    required this.label,
    required this.done,
    required this.nextLabel,
    required this.nextDone,
  });

  final int step;
  final String label;
  final bool done;
  final String nextLabel;
  final bool nextDone;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        _StepDot(num: '$step', label: label, active: done),
        const Expanded(
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: 8),
            child: Divider(height: 1),
          ),
        ),
        _StepDot(num: '2', label: nextLabel, active: nextDone),
      ],
    );
  }
}

class _StepDot extends StatelessWidget {
  const _StepDot({
    required this.num,
    required this.label,
    required this.active,
  });

  final String num;
  final String label;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final color = active ? AppTheme.emerald : AppTheme.muted;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        CircleAvatar(
          radius: 10,
          backgroundColor: active ? AppTheme.emerald : AppTheme.border,
          child: Text(
            num,
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w900,
              color: active ? AppTheme.obsidian : AppTheme.muted,
              fontFeatures: AppTheme.tabularFigures,
            ),
          ),
        ),
        const SizedBox(width: 6),
        Text(
          label,
          style: TextStyle(
            fontSize: 12,
            color: color,
            fontWeight: FontWeight.w800,
          ),
        ),
      ],
    );
  }
}
