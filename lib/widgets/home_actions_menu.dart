import 'package:flutter/material.dart';
import 'package:fox/theme/design_tokens.dart';

/// One app bar action, as a menu entry.
class HomeAction {
  const HomeAction({
    required this.icon,
    required this.label,
    required this.onSelected,
    this.enabled = true,
    this.iconColor,
  });

  final IconData icon;
  final String label;
  final VoidCallback onSelected;
  final bool enabled;
  final Color? iconColor;
}

/// The home page app bar actions as a single overflow menu.
///
/// The phone-sized bar cannot fit every action as a row, so a narrow screen
/// swaps the row for this menu instead of overflowing.
class HomeActionsMenu extends StatelessWidget {
  const HomeActionsMenu({
    required this.actions,
    required this.tooltip,
    super.key,
  });

  /// Built when the menu opens, not when the page builds, so search and
  /// repair entries reflect the controller's current state.
  final List<HomeAction> Function() actions;
  final String tooltip;

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<HomeAction>(
      icon: const Icon(Icons.more_vert),
      tooltip: tooltip,
      onSelected: (action) => action.onSelected(),
      itemBuilder: (context) => [
        for (final action in actions())
          PopupMenuItem<HomeAction>(
            value: action,
            enabled: action.enabled,
            child: Row(
              children: [
                Icon(action.icon, color: action.iconColor),
                const SizedBox(width: DesignTokens.spaceLg),
                Flexible(
                  child: Text(
                    action.label,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
