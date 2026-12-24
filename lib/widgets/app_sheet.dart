// GymFi - nutrition and training tracker.
// Copyright (C) 2026 AsWorks. Licensed under GPL-3.0-only.
// See LICENSE and NOTICE for details.

import 'package:material_ui/material_ui.dart';

import '../theme/app_colors.dart';
import '../theme/app_text.dart';
import 'common.dart';

/// Opens one of the app's modal sheets with the same slide-up behaviour as the
/// web app's `AnimatePresence` spring sheets.
Future<R?> showAppSheet<R>({
  required BuildContext context,
  required WidgetBuilder builder,
}) {
  final AppColors p = context.palette;
  return showModalBottomSheet<R>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    barrierColor: p.overlay,
    builder: (BuildContext sheetContext) {
      return ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(sheetContext).height * 0.95,
        ),
        child: Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.viewInsetsOf(sheetContext).bottom,
          ),
          child: Center(
            heightFactor: 1,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 576),
              child: builder(sheetContext),
            ),
          ),
        ),
      );
    },
  );
}

/// Standard sheet chrome: drag handle, header with close button, scrollable
/// body and an optional sticky footer.
class SheetFrame extends StatelessWidget {
  const SheetFrame({
    super.key,
    required this.title,
    required this.onClose,
    required this.child,
    this.subtitle,
    this.footer,
    this.leading,
    this.bodyPadding = const EdgeInsets.fromLTRB(20, 20, 20, 24),
    this.headerPadding = const EdgeInsets.fromLTRB(20, 4, 20, 16),
    this.maxHeightFactor,
    this.scrollBody = true,
  });

  final String title;
  final String? subtitle;
  final VoidCallback onClose;
  final Widget child;
  final Widget? footer;
  final Widget? leading;
  final EdgeInsetsGeometry bodyPadding;
  final EdgeInsetsGeometry headerPadding;
  final double? maxHeightFactor;

  /// False for sheets that bring their own scroll view, such as a long list.
  final bool scrollBody;

  @override
  Widget build(BuildContext context) {
    final AppColors p = context.palette;
    return Container(
      decoration: BoxDecoration(
        color: p.sheet,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(40)),
        border: Border(top: BorderSide(color: p.border)),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          const SizedBox(height: 10),
          Container(
            width: 48,
            height: 6,
            decoration: BoxDecoration(
              color: p.foreground.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(999),
            ),
          ),
          Padding(
            padding: headerPadding,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: <Widget>[
                if (leading != null) ...<Widget>[
                  leading!,
                  const SizedBox(width: 14),
                ],
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        title.toUpperCase(),
                        style: T.title(18, p.foreground),
                      ),
                      if (subtitle != null) ...<Widget>[
                        const SizedBox(height: 5),
                        Text(
                          subtitle!.toUpperCase(),
                          style: T.label(9, p.slateMuted, spacing: 1.5),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                RoundIconButton(
                  icon: Icons.close_rounded,
                  onTap: onClose,
                  background: p.subCard,
                  color: p.slateSecondary,
                  size: 36,
                  iconSize: 18,
                  radius: 12,
                  border: false,
                ),
              ],
            ),
          ),
          Divider(height: 1, color: p.hairline),
          Flexible(
            child: scrollBody
                ? SingleChildScrollView(
                    padding: bodyPadding,
                    keyboardDismissBehavior:
                        ScrollViewKeyboardDismissBehavior.onDrag,
                    child: child,
                  )
                : Padding(padding: bodyPadding, child: child),
          ),
          if (footer != null) ...<Widget>[
            Divider(height: 1, color: p.hairline),
            Padding(
              padding: EdgeInsets.fromLTRB(
                20,
                16,
                20,
                16 + MediaQuery.paddingOf(context).bottom,
              ),
              child: footer,
            ),
          ] else
            SizedBox(height: MediaQuery.paddingOf(context).bottom),
        ],
      ),
    );
  }
}
