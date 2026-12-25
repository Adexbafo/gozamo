import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../models/models.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';

/// Copies [text] to the clipboard and surfaces a subtle confirmation snackbar.
Future<void> copyWithFeedback(
  BuildContext context,
  String text, {
  String message = 'Copied to clipboard',
}) async {
  await Clipboard.setData(ClipboardData(text: text));
  if (!context.mounted) return;
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        duration: const Duration(seconds: 2),
        content: Row(
          children: [
            const Icon(Icons.check_circle, size: 18, color: AppTheme.emerald),
            const SizedBox(width: 8),
            Expanded(child: Text(message)),
          ],
        ),
      ),
    );
}

/// Top-bar pill showing live Signer Mode + Tor privacy status.
/// Tapping opens the shared Signer & Privacy control sheet.
class PrivacyStatusPill extends StatelessWidget {
  const PrivacyStatusPill({super.key, this.compact = false});

  final bool compact;

  @override
  Widget build(BuildContext context) {
    final state = AppStateScope.of(context);
    final protected = state.torEnabled;
    final accent = protected ? AppTheme.emerald : AppTheme.amber;
    final bg = protected ? const Color(0xFF13251D) : const Color(0xFF282012);
    final border = protected ? AppTheme.activeBorder : const Color(0xFF5D4622);
    final label = compact
        ? (protected ? 'Tor on' : 'Direct')
        : '${state.signerMode.shortLabel} · ${protected ? 'Tor' : 'Direct'}';

    return Material(
      color: bg,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: () => showSignerPrivacySheet(context),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: border),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                protected ? Icons.shield_outlined : Icons.shield_moon_outlined,
                size: 15,
                color: accent,
              ),
              const SizedBox(width: 6),
              Text(
                label,
                style: TextStyle(
                  fontSize: 12,
                  color: accent,
                  fontWeight: FontWeight.w800,
                  fontFeatures: AppTheme.tabularFigures,
                ),
              ),
              const SizedBox(width: 3),
              Icon(Icons.expand_more, size: 14, color: accent),
            ],
          ),
        ),
      ),
    );
  }
}

/// Shared bottom sheet for switching Signer Mode and Tor/relay privacy settings
/// from anywhere in the app.
Future<void> showSignerPrivacySheet(BuildContext context) {
  final state = AppStateScope.of(context);
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: AppTheme.slate,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (_) => AnimatedBuilder(
      animation: state,
      builder: (sheetContext, _) {
        return SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SheetHandle(),
              const SizedBox(height: 16),
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Signer & Privacy',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  StatusBadge(
                    label: state.torEnabled ? 'TOR PROTECTED' : 'DIRECT MODE',
                    color: state.torEnabled ? AppTheme.emerald : AppTheme.amber,
                    icon: state.torEnabled
                        ? Icons.verified_user_outlined
                        : Icons.warning_amber_rounded,
                  ),
                ],
              ),
              const SizedBox(height: 6),
              const Text(
                'Switch how events are signed and how relays route traffic.',
                style: TextStyle(color: AppTheme.muted, fontSize: 13),
              ),
              const SizedBox(height: 18),
              const Text(
                'ACTIVE SIGNER MODE',
                style: TextStyle(
                  fontSize: 11,
                  letterSpacing: 1,
                  color: AppTheme.muted,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 8),
              for (final mode in SignerMode.values) ...[
                SignerModeTile(
                  mode: mode,
                  active: state.signerMode == mode,
                  onTap: () => state.setSignerMode(mode),
                ),
                const SizedBox(height: 8),
              ],
              const SizedBox(height: 8),
              const Text(
                'PRIVACY ROUTING',
                style: TextStyle(
                  fontSize: 11,
                  letterSpacing: 1,
                  color: AppTheme.muted,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 8),
              Card(
                child: Column(
                  children: [
                    SwitchListTile(
                      value: state.torEnabled,
                      onChanged: state.setTorEnabled,
                      secondary: Icon(
                        Icons.security,
                        color: state.torEnabled
                            ? AppTheme.emerald
                            : AppTheme.amber,
                      ),
                      title: const Text('Tor relay routing'),
                      subtitle: Text(
                        state.torEnabled
                            ? 'Protected · 3 hops active (mock)'
                            : 'Direct IP exposed to relays',
                        style: const TextStyle(
                          color: AppTheme.muted,
                          fontFeatures: AppTheme.tabularFigures,
                        ),
                      ),
                    ),
                    const Divider(height: 1),
                    SwitchListTile(
                      value: state.privateRelaysEnabled,
                      onChanged: state.setPrivateRelaysEnabled,
                      secondary: Icon(
                        Icons.cell_tower,
                        color: state.privateRelaysEnabled
                            ? AppTheme.emerald
                            : AppTheme.muted,
                      ),
                      title: const Text('Private relays'),
                      subtitle: Text(
                        state.privateRelaysEnabled
                            ? '2 encrypted relays connected'
                            : 'Using public fallback only',
                        style: const TextStyle(
                          color: AppTheme.muted,
                          fontFeatures: AppTheme.tabularFigures,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: () => Navigator.pop(sheetContext),
                  style: FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                  child: const Text('Done'),
                ),
              ),
            ],
          ),
        );
      },
    ),
  );
}

class SignerModeTile extends StatelessWidget {
  const SignerModeTile({
    super.key,
    required this.mode,
    required this.active,
    required this.onTap,
  });

  final SignerMode mode;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final amberSupported =
        mode != SignerMode.amber ||
        defaultTargetPlatform == TargetPlatform.android;
    final detail = !amberSupported
        ? 'External signer · Android only · use Local key or nbunker'
        : mode.detail;
    return Card(
      color: active ? AppTheme.activeTint : AppTheme.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(
          color: active ? AppTheme.emerald : AppTheme.border,
          width: active ? 1.4 : 1,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: amberSupported ? onTap : null,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: active
                      ? AppTheme.emerald.withValues(alpha: 0.16)
                      : AppTheme.surfaceDeep,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  mode.icon,
                  size: 20,
                  color: active ? AppTheme.emerald : AppTheme.muted,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          mode.title,
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 15,
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: AppTheme.surfaceDeep,
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(color: AppTheme.border),
                          ),
                          child: Text(
                            mode.protocol,
                            style: const TextStyle(
                              fontSize: 10,
                              color: AppTheme.muted,
                              fontWeight: FontWeight.w700,
                              fontFeatures: AppTheme.tabularFigures,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      detail,
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppTheme.muted,
                      ),
                    ),
                  ],
                ),
              ),
              if (active)
                const Icon(
                  Icons.check_circle,
                  color: AppTheme.emerald,
                  size: 20,
                )
              else
                const Icon(
                  Icons.radio_button_unchecked,
                  color: AppTheme.border,
                  size: 20,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class NwcPrompt extends StatelessWidget {
  const NwcPrompt({super.key, required this.onConnect, required this.onManual});

  final VoidCallback onConnect;
  final VoidCallback onManual;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppTheme.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.bolt_outlined, size: 18, color: AppTheme.amber),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Connect NWC for Lightning payouts',
                  style: TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          const Text(
            'No wallet connection is configured yet.',
            style: TextStyle(color: AppTheme.muted, fontSize: 12),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              FilledButton.tonal(
                onPressed: onConnect,
                child: const Text('Connect NWC'),
              ),
              TextButton(
                onPressed: onManual,
                child: const Text('Continue with manual / mock'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class StatusBadge extends StatelessWidget {
  const StatusBadge({
    super.key,
    required this.label,
    required this.color,
    this.icon,
  });

  final String label;
  final Color color;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 12, color: color),
            const SizedBox(width: 4),
          ],
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 10,
                letterSpacing: 0.4,
                color: color,
                fontWeight: FontWeight.w900,
                fontFeatures: AppTheme.tabularFigures,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class EmptyStateView extends StatelessWidget {
  const EmptyStateView({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    this.actionLabel,
    this.onAction,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 32),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 360),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 60,
                height: 60,
                decoration: BoxDecoration(
                  color: AppTheme.surface,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: AppTheme.border),
                ),
                child: Icon(icon, size: 28, color: AppTheme.muted),
              ),
              const SizedBox(height: 14),
              Text(
                title,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                subtitle,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 13,
                  color: AppTheme.muted,
                  height: 1.4,
                ),
              ),
              if (actionLabel != null && onAction != null) ...[
                const SizedBox(height: 14),
                OutlinedButton(onPressed: onAction, child: Text(actionLabel!)),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class SheetHandle extends StatelessWidget {
  const SheetHandle({super.key});

  @override
  Widget build(BuildContext context) => Center(
    child: Container(
      width: 42,
      height: 4,
      decoration: BoxDecoration(
        color: AppTheme.muted.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(2),
      ),
    ),
  );
}

class MetricPill extends StatelessWidget {
  const MetricPill({
    super.key,
    required this.icon,
    required this.text,
    this.color = AppTheme.muted,
    this.background = AppTheme.surfaceDeep,
  });

  final IconData icon;
  final String text;
  final Color color;
  final Color background;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
    decoration: BoxDecoration(
      color: background,
      borderRadius: BorderRadius.circular(8),
      border: Border.all(color: AppTheme.border),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 13, color: color),
        const SizedBox(width: 4),
        Text(
          text,
          style: TextStyle(
            fontSize: 11,
            color: color,
            fontWeight: FontWeight.w700,
            fontFeatures: AppTheme.tabularFigures,
          ),
        ),
      ],
    ),
  );
}
