import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';

import '../core/session.dart';
import 'theme.dart';

/// ₹1,23,456.78 style amount, no locale package needed.
String money(num value) {
  final negative = value < 0;
  final s = value.abs().toStringAsFixed(2);
  final dot = s.indexOf('.');
  final whole = s.substring(0, dot);
  final decimals = s.substring(dot);
  final buf = StringBuffer();
  for (var i = 0; i < whole.length; i++) {
    final left = whole.length - i;
    buf.write(whole[i]);
    if (left > 1 && left % 2 == 0 && i < whole.length - 1 && left > 3) buf.write(',');
  }
  return '${negative ? '-' : ''}₹$buf$decimals';
}

/// j M Y for ISO dates coming from the API.
String shortDate(String? iso) {
  if (iso == null || iso.isEmpty) return '—';
  final d = DateTime.tryParse(iso);
  if (d == null) return iso;
  const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
  return '${d.day} ${months[d.month - 1]} ${d.year}';
}

class StatusBadge extends StatelessWidget {
  final String status;

  const StatusBadge(this.status, {super.key});
  static const _colors = <String, Color>{
    'draft': Color(0xFF6B7280),
    'sent': Color(0xFF2563EB),
    'partial': Color(0xFFB45309),
    'paid': Color(0xFF15803D),
    'overdue': Color(0xFFB91C1C),
    'cancelled': Color(0xFF6B7280),
    'todo': Color(0xFF6B7280),
    'in_progress': Color(0xFF2563EB),
    'review': Color(0xFFB45309),
    'done': Color(0xFF15803D),
    'active': Color(0xFF15803D),
    'inactive': Color(0xFF6B7280),
    'new': Color(0xFF2563EB),
    'contacted': Color(0xFF2563EB),
    'qualified': Color(0xFF7C3AED),
    'proposal': Color(0xFFB45309),
    'won': Color(0xFF15803D),
    'lost': Color(0xFFB91C1C),
    'accepted': Color(0xFF15803D),
    'declined': Color(0xFFB91C1C),
    'expired': Color(0xFFB91C1C),
    'open': Color(0xFF2563EB),
    'applied': Color(0xFF15803D),
    'pending': Color(0xFFB45309),
    'approved': Color(0xFF15803D),
    'rejected': Color(0xFFB91C1C),
  };

  @override
  Widget build(BuildContext context) {
    final color = _colors[status] ?? const Color(0xFF6B7280);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(color: color.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(999)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Container(width: 6, height: 6, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
        const SizedBox(width: 5),
        Text(
          status.replaceAll('_', ' '),
          style: TextStyle(color: color, fontSize: 11.5, fontWeight: FontWeight.w600, letterSpacing: 0.2),
        ),
      ]),
    );
  }
}

class EmptyState extends StatelessWidget {
  final String message;
  final IconData icon;

  const EmptyState({super.key, required this.message, this.icon = Icons.inbox_outlined});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 42, color: scheme.outline),
          const SizedBox(height: 10),
          Text(message, textAlign: TextAlign.center, style: TextStyle(color: scheme.onSurfaceVariant)),
        ]),
      ),
    );
  }
}

class ErrorBanner extends StatelessWidget {
  final String message;
  final VoidCallback? onRetry;

  const ErrorBanner({super.key, required this.message, this.onRetry});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      margin: const EdgeInsets.all(16),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: scheme.errorContainer, borderRadius: BorderRadius.circular(12)),
      child: Row(children: [
        Icon(Icons.error_outline, color: scheme.onErrorContainer),
        const SizedBox(width: 10),
        Expanded(child: Text(message, style: TextStyle(color: scheme.onErrorContainer))),
        if (onRetry != null) TextButton(onPressed: onRetry, style: TextButton.styleFrom(foregroundColor: scheme.onErrorContainer), child: const Text('Retry')),
      ]),
    );
  }
}

class LoadingList extends StatelessWidget {
  const LoadingList({super.key});

  @override
  Widget build(BuildContext context) {
    final block = Theme.of(context).colorScheme.surfaceContainerHighest.withValues(alpha: 0.55);
    Widget bar(double w, double h) => Container(
          width: w,
          height: h,
          decoration: BoxDecoration(color: block, borderRadius: BorderRadius.circular(6)),
        );
    return ListView(
      padding: const EdgeInsets.all(16),
      physics: const NeverScrollableScrollPhysics(),
      shrinkWrap: true,
      children: [
        for (var i = 0; i < 6; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 18),
            child: Row(children: [
              Container(width: 44, height: 44, decoration: BoxDecoration(color: block, borderRadius: BorderRadius.circular(12))),
              const SizedBox(width: 14),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  bar(150 - i * 8.0, 13),
                  const SizedBox(height: 8),
                  bar(210 - i * 12.0, 11),
                ]),
              ),
            ]),
          ),
      ],
    );
  }
}

/// Circle with a person's initials, tinted deterministically by name so the
/// same client always gets the same colour.
class InitialAvatar extends StatelessWidget {
  final String name;
  final double radius;

  const InitialAvatar({super.key, required this.name, this.radius = 20});

  static const _palette = [
    Color(0xFF3D5AFE),
    Color(0xFF7C3AED),
    Color(0xFF0D9488),
    Color(0xFF15803D),
    Color(0xFFB45309),
    Color(0xFFDB2777),
    Color(0xFF2563EB),
    Color(0xFFDC2626),
  ];

  String get _initials {
    final parts = name.trim().split(RegExp(r'\s+'));
    final first = parts.isNotEmpty && parts.first.isNotEmpty ? parts.first[0] : '?';
    final second = parts.length > 1 && parts[1].isNotEmpty ? parts[1][0] : '';
    return (first + second).toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final hash = name.trim().toLowerCase().codeUnits.fold<int>(0, (a, b) => a + b);
    final color = _palette[hash % _palette.length];
    return CircleAvatar(
      radius: radius,
      backgroundColor: color.withValues(alpha: 0.14),
      child: Text(_initials, style: TextStyle(color: color, fontSize: radius * 0.72, fontWeight: FontWeight.w700)),
    );
  }
}

/// Leading icon for list tiles: glyph in a soft tinted rounded square.
class TileIcon extends StatelessWidget {
  final IconData icon;
  final Color? color;

  const TileIcon({super.key, required this.icon, this.color});

  @override
  Widget build(BuildContext context) {
    final tint = color ?? Theme.of(context).colorScheme.primary;
    return Container(
      width: 40,
      height: 40,
      decoration: BoxDecoration(color: tint.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(12)),
      child: Icon(icon, size: 20, color: tint),
    );
  }
}

/// Small caps section heading used above grouped content.
class SectionHeader extends StatelessWidget {
  final String title;

  const SectionHeader(this.title, {super.key});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 6),
      child: Text(
        title.toUpperCase(),
        style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, letterSpacing: 0.8, color: Theme.of(context).colorScheme.onSurfaceVariant),
      ),
    );
  }
}

/// Small label + value pair used on detail sheets.
class DetailRow extends StatelessWidget {
  final String label;
  final String value;
  final Widget? trailing;

  const DetailRow({super.key, required this.label, required this.value, this.trailing});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SizedBox(width: 110, child: Text(label, style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 13))),
        Expanded(child: Text(value, style: const TextStyle(fontWeight: FontWeight.w500))),
        if (trailing != null) trailing!,
      ]),
    );
  }
}

/// Shared page padding + surface for tab content.
class SurfaceCard extends StatelessWidget {
  final Widget child;
  final EdgeInsets padding;

  const SurfaceCard({super.key, required this.child, this.padding = const EdgeInsets.all(16)});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      child: Material(
        color: scheme.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: scheme.outlineVariant.withValues(alpha: 0.55)),
        ),
        clipBehavior: Clip.antiAlias,
        child: Padding(padding: padding, child: child),
      ),
    );
  }
}

/// Reusable error text for [CoreError] results: the server's message is
/// already human-friendly, so only empty cases need a fallback.
String coreErrorMessage(CoreError? e) {
  if (e == null) return 'Something went wrong.';
  return e.message;
}

/// Dialog for a client-facing link (proposal signing, public invoice):
/// selectable URL plus Copy (clipboard) and Share (sheet) actions.
Future<void> showCopyLinkDialog(BuildContext context, {required String title, required String message, required String link}) async {
  await showDialog<void>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: Text(title),
      content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(message, style: TextStyle(color: Theme.of(dialogContext).colorScheme.onSurfaceVariant)),
        const SizedBox(height: 12),
        Container(
          width: double.maxFinite,
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(color: Theme.of(dialogContext).colorScheme.surfaceContainerHighest, borderRadius: BorderRadius.circular(8)),
          child: SelectableText(link, style: const TextStyle(fontSize: 13)),
        ),
      ]),
      actions: [
        TextButton(onPressed: () => Navigator.of(dialogContext).pop(), child: const Text('Close')),
        OutlinedButton(
          onPressed: () {
            Navigator.of(dialogContext).pop();
            // Fire-and-forget: some hosts (tests, restricted desktops) never
            // answer the clipboard channel; the link stays selectable above.
            Clipboard.setData(ClipboardData(text: link)).catchError((Object _) {});
            ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Link copied.')));
          },
          child: const Text('Copy'),
        ),
        FilledButton(
          onPressed: () async {
            try {
              await Share.share(link, subject: title);
            } catch (_) {
              try {
                await Clipboard.setData(ClipboardData(text: link));
              } catch (_) {}
            }
            if (!dialogContext.mounted) return;
            Navigator.of(dialogContext).pop();
          },
          child: const Text('Share'),
        ),
      ],
    ),
  );
}

/// Shared confirm dialog for destructive record deletes.
Future<bool> confirmDelete(BuildContext context) async {
  final result = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: const Text('Delete this record?'),
      content: const Text('This removes it from your CRM. On the server it is kept in Trash, where a manager can restore it.'),
      actions: [
        TextButton(onPressed: () => Navigator.of(dialogContext).pop(false), child: const Text('Cancel')),
        FilledButton(
          onPressed: () => Navigator.of(dialogContext).pop(true),
          style: FilledButton.styleFrom(backgroundColor: Theme.of(dialogContext).colorScheme.error),
          child: const Text('Delete'),
        ),
      ],
    ),
  );
  return result == true;
}

/// Amber strip shown when content comes from the offline cache.
class StaleBanner extends StatelessWidget {
  const StaleBanner({super.key});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(color: scheme.secondaryContainer, borderRadius: BorderRadius.circular(12)),
      child: Row(children: [
        Icon(Icons.cloud_off_outlined, size: 18, color: scheme.onSecondaryContainer),
        const SizedBox(width: 8),
        Expanded(child: Text("You're offline — showing saved data. Pull to retry.", style: TextStyle(color: scheme.onSecondaryContainer, fontSize: 13))),
      ]),
    );
  }
}

/// Branded heading used by the login gate and splash.
class BrandMark extends StatelessWidget {
  const BrandMark({super.key});

  @override
  Widget build(BuildContext context) {
    return Row(mainAxisSize: MainAxisSize.min, children: [
      Container(
        width: 48,
        height: 48,
        decoration: BoxDecoration(gradient: brandGradient, borderRadius: BorderRadius.circular(14)),
        child: const Icon(Icons.insights_rounded, color: Colors.white, size: 26),
      ),
      const SizedBox(width: 12),
      const Text('CRM', style: TextStyle(fontSize: 27, fontWeight: FontWeight.w800, letterSpacing: -0.6)),
    ]);
  }
}
