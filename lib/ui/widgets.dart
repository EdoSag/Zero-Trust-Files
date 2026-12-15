import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../common/sorting.dart';
import '../l10n/l10n.dart';

/// One folder or file in a list.
class EntryTile extends StatelessWidget {
  const EntryTile({
    super.key,
    required this.icon,
    required this.name,
    this.subtitle,
    this.folder = false,
    required this.onTap,
    this.onMore,
  });

  final IconData icon;
  final String name;
  final String? subtitle;
  final bool folder;
  final VoidCallback onTap;
  final VoidCallback? onMore;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ListTile(
      leading: Icon(icon, color: folder ? scheme.primary : null),
      title: Text(name, maxLines: 2, overflow: TextOverflow.ellipsis),
      subtitle: subtitle == null
          ? null
          : Text(subtitle!, maxLines: 1, overflow: TextOverflow.ellipsis),
      onTap: onTap,
      onLongPress: onMore,
      trailing: onMore == null
          ? null
          : IconButton(
              tooltip: context.l10n.more,
              icon: const Icon(Icons.more_vert),
              onPressed: onMore,
            ),
    );
  }
}

/// The way down to the open folder, each step a button.
class Breadcrumbs extends StatelessWidget {
  const Breadcrumbs({super.key, required this.steps});

  /// From the top to the open folder.
  final List<({String label, VoidCallback onTap})> steps;

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme.labelLarge;
    return SizedBox(
      height: 40,
      // Short paths sit at the start; a long one scrolls, opened at its
      // end, since the open folder is the part to keep in view.
      child: Align(
        alignment: AlignmentDirectional.centerStart,
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          reverse: true,
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final (i, step) in steps.indexed) ...[
                if (i > 0)
                  Icon(
                    // Drawn mirrored in right-to-left languages.
                    Icons.chevron_right,
                    size: 18,
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                TextButton(
                  onPressed: i == steps.length - 1 ? null : step.onTap,
                  child: Text(
                    step.label,
                    style: i == steps.length - 1
                        ? style?.copyWith(fontWeight: FontWeight.w600)
                        : style,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// What a list shows when it has nothing to show.
class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.icon,
    required this.title,
    this.body,
    this.action,
  });

  final IconData icon;
  final String title;
  final String? body;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 56, color: theme.colorScheme.outline),
            const SizedBox(height: 16),
            Text(
              title,
              style: theme.textTheme.titleMedium,
              textAlign: TextAlign.center,
            ),
            if (body != null) ...[
              const SizedBox(height: 8),
              Text(
                body!,
                style: theme.textTheme.bodyMedium,
                textAlign: TextAlign.center,
              ),
            ],
            if (action != null) ...[const SizedBox(height: 20), action!],
          ],
        ),
      ),
    );
  }
}

/// The "Sort by" button in a top bar.
class SortButton extends StatelessWidget {
  const SortButton({super.key, required this.value, required this.onChanged});

  final SortBy value;
  final ValueChanged<SortBy> onChanged;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return PopupMenuButton<SortBy>(
      tooltip: l.sortBy,
      icon: const Icon(Icons.sort),
      initialValue: value,
      onSelected: onChanged,
      itemBuilder: (_) => [
        PopupMenuItem(value: SortBy.name, child: Text(l.sortName)),
        PopupMenuItem(value: SortBy.newest, child: Text(l.sortNewest)),
        PopupMenuItem(value: SortBy.largest, child: Text(l.sortLargest)),
      ],
    );
  }
}

/// A day as lists show it, in the app's language.
String formatDay(BuildContext context, DateTime date) => DateFormat.yMMMd(
  Localizations.localeOf(context).toLanguageTag(),
).format(date);

/// One row of an item's bottom sheet.
typedef SheetAction = ({IconData icon, String label, VoidCallback onTap});

/// The actions for one file or folder, under its name.
Future<void> showActionSheet(
  BuildContext context, {
  required String title,
  required List<SheetAction> actions,
}) => showModalBottomSheet<void>(
  context: context,
  showDragHandle: true,
  isScrollControlled: true,
  builder: (sheet) => SafeArea(
    child: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            title: Text(
              title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(sheet).textTheme.titleMedium,
            ),
          ),
          for (final a in actions)
            ListTile(
              leading: Icon(a.icon),
              title: Text(a.label),
              onTap: () {
                Navigator.of(sheet).pop();
                a.onTap();
              },
            ),
        ],
      ),
    ),
  ),
);
