import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../core/icons.dart';
import '../core/strings.dart';
import '../core/tokens.dart';
import 'app_button.dart';

/// Where the visitor is: "Home › Garments › PWH Garments". Shared by the
/// customer pages and admin. Every part but the last is a link; the last is
/// the current page in the stronger text colour. Always one line: a long part
/// is shortened with "…". Below [Breakpoints.medium] only the page one level
/// up shows, with a back symbol, and it goes to that page (not browser back).
class Breadcrumbs extends StatelessWidget {
  const Breadcrumbs({super.key, required this.parts});

  /// (label, address); the last one is the current page and has no address.
  final List<(String, String?)> parts;

  @override
  Widget build(BuildContext context) {
    final touch = isTouchPlatform(context);
    final height = touch ? Sizes.touch : Sizes.breadcrumb;
    final phone = MediaQuery.sizeOf(context).width < Breakpoints.medium;
    // The nearest part above this page that is a link ("Track order" is not).
    final up = parts.length > 1
        ? parts.sublist(0, parts.length - 1).lastWhere((p) => p.$2 != null, orElse: () => ('', null))
        : null;

    if (phone) {
      if (up == null || up.$2 == null) return const SizedBox.shrink();
      return Semantics(
        container: true,
        label: S.breadcrumbs,
        child: Align(
          alignment: Alignment.centerLeft,
          child: _Link(label: up.$1, to: up.$2!, height: height, icon: AppIcons.back),
        ),
      );
    }

    final children = <Widget>[];
    for (var i = 0; i < parts.length; i++) {
      final (label, to) = parts[i];
      final last = i == parts.length - 1;
      if (i > 0) {
        children.add(
          const ExcludeSemantics(
            child: Icon(AppIcons.chevronRight, size: Sizes.iconSmall, color: AppColors.textMuted),
          ),
        );
      }
      final part = to == null || last
          ? Padding(
              padding: const EdgeInsets.symmetric(horizontal: Space.xs),
              child: Text(
                label,
                style: AppText.bodySmall.copyWith(color: AppColors.text),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            )
          : _Link(label: label, to: to, height: height);
      // The first parts keep their size; the last ones give way with "…".
      children.add(i == 0 ? part : Flexible(child: part));
    }
    return Semantics(
      container: true,
      label: S.breadcrumbs,
      child: SizedBox(
        height: height,
        child: Row(mainAxisSize: MainAxisSize.min, children: children),
      ),
    );
  }
}

class _Link extends StatelessWidget {
  const _Link({required this.label, required this.to, required this.height, this.icon});
  final String label;
  final String to;
  final double height;
  final IconData? icon;

  @override
  Widget build(BuildContext context) => Semantics(
    link: true,
    child: TextButton(
      style: TextButton.styleFrom(
        minimumSize: Size(0, height),
        maximumSize: Size(double.infinity, height),
        padding: const EdgeInsets.symmetric(horizontal: Space.xs),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        foregroundColor: AppColors.primary,
        textStyle: AppText.bodySmall,
        shape: const RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(Space.xs))),
      ),
      onPressed: () => context.go(to),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[Icon(icon, size: Sizes.iconSmall), const SizedBox(width: Space.xs)],
          Flexible(child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis)),
        ],
      ),
    ),
  );
}
