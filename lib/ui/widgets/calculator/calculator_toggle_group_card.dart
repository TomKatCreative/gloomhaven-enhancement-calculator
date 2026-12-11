import 'package:auto_size_text/auto_size_text.dart';
import 'package:material_ui/material_ui.dart';
import 'package:gloomhaven_enhancement_calc/data/constants.dart';
import 'package:gloomhaven_enhancement_calc/ui/dialogs/info_dialog.dart';
import 'package:gloomhaven_enhancement_calc/ui/widgets/calculator/info_button_config.dart';
import 'package:gloomhaven_enhancement_calc/ui/widgets/ghc_divider.dart';

/// Configuration for a single toggle item in a [CalculatorToggleGroupCard].
class ToggleGroupItem {
  /// Optional info button configuration.
  final InfoButtonConfig? infoConfig;

  /// Text title for the toggle. Either [title] or [titleWidget] must be provided.
  final String? title;

  /// Custom widget for the title (e.g., for icon-based titles).
  final Widget? titleWidget;

  /// Optional subtitle displayed below the title.
  final String? subtitle;

  /// Current toggle value.
  final bool value;

  /// Whether the toggle is enabled.
  final bool enabled;

  /// Callback when toggle changes.
  final ValueChanged<bool>? onChanged;

  /// Optional trailing widget (e.g., for Building 44's open_in_new icon).
  final Widget? trailingWidget;

  /// Optional tap handler for the entire row (e.g., for Building 44's dialog).
  final VoidCallback? onTap;

  const ToggleGroupItem({
    this.infoConfig,
    this.title,
    this.titleWidget,
    this.subtitle,
    required this.value,
    this.enabled = true,
    this.onChanged,
    this.trailingWidget,
    this.onTap,
  }) : assert(
         title != null || titleWidget != null,
         'Either title or titleWidget must be provided',
       );
}

/// A toggle row with optional info button, title/subtitle, and switch.
///
/// Renders a single [ToggleGroupItem] as a row. Used directly for standalone
/// toggles, or composed by [CalculatorToggleGroupCard] for grouped toggles.
class ToggleGroupRow extends StatelessWidget {
  final ToggleGroupItem item;

  const ToggleGroupRow({super.key, required this.item});

  void _handleToggle() {
    if (item.enabled && item.onChanged != null) {
      item.onChanged!(!item.value);
    }
  }

  void _handleTap() {
    if (item.onTap != null) {
      item.onTap!();
    } else {
      _handleToggle();
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: largePadding),
      child: Row(
        children: [
          // Info button
          if (item.infoConfig != null) _buildInfoButton(context),
          // Tappable area: title/subtitle
          Expanded(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: _handleTap,
              child: Padding(
                padding: EdgeInsets.only(
                  left: item.infoConfig != null ? largePadding : 0,
                  top: smallPadding,
                  bottom: smallPadding,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    item.titleWidget ??
                        AutoSizeText(
                          item.title!,
                          maxLines: 1,
                          style: theme.textTheme.bodyLarge,
                        ),
                    if (item.subtitle != null)
                      Text(
                        item.subtitle!,
                        style: theme.textTheme.titleSmall?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
          // Trailing widget (if any) or switch
          if (item.trailingWidget != null)
            GestureDetector(onTap: _handleTap, child: item.trailingWidget)
          else
            GestureDetector(
              onTap: _handleToggle,
              child: Switch(
                value: item.value,
                onChanged: item.enabled ? item.onChanged : null,
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildInfoButton(BuildContext context) {
    final config = item.infoConfig!;
    return IconButton(
      icon: const Icon(Icons.info_outline_rounded),
      onPressed: config.enabled
          ? () => showDialog<void>(
              context: context,
              builder: (_) {
                if (config.category != null) {
                  return InfoDialog(category: config.category);
                }
                return InfoDialog(title: config.title, message: config.message);
              },
            )
          : null,
    );
  }
}

/// Multiple toggle items stacked vertically with dividers.
///
/// Used to group related toggles (e.g., discount settings).
class CalculatorToggleGroupCard extends StatelessWidget {
  /// The list of toggle items to display.
  final List<ToggleGroupItem> items;

  const CalculatorToggleGroupCard({super.key, required this.items});

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: _buildItemsWithDividers(),
    );
  }

  List<Widget> _buildItemsWithDividers() {
    final widgets = <Widget>[];

    for (int i = 0; i < items.length; i++) {
      widgets.add(ToggleGroupRow(item: items[i]));

      // Add thin divider between items (not after the last one)
      if (i < items.length - 1) {
        widgets.add(const GHCDivider(indent: true));
      }
    }

    return widgets;
  }
}
