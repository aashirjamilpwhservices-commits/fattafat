import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../core/formatters.dart';
import '../core/icons.dart';
import '../core/links.dart';
import '../core/strings.dart';
import '../core/tokens.dart';
import '../data/account_repo.dart';
import '../data/catalog_repo.dart';
import '../data/models.dart';
import '../widgets/layout.dart';
import '../widgets/logo.dart';
import 'sign_in_dialog.dart';

/// Dark footer on every customer page except checkout. Number and hours come
/// from settings.
class SiteFooter extends ConsumerWidget {
  const SiteFooter({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(storeStatusProvider).value ?? StoreStatus.fallback;
    final phone = s.contactNumber;
    final allDay = s.opensAt == s.closesAt;
    final showAccount = ref.watch(accountProvider.select((a) => a.showAccount));
    final hours = allDay ? S.openNow : S.dailyHours(formatTimeOfDay(s.opensAt), formatTimeOfDay(s.closesAt));

    return LayoutBuilder(
      builder: (context, c) {
        final insets = pageInsets(c.maxWidth, Sizes.customerMaxWidth, top: Space.xxl, bottom: Space.xl);
        final wide = c.maxWidth >= Breakpoints.expanded;

        final about = Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Wordmark(onDark: true),
            const SizedBox(height: Space.m),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: Sizes.footerColumn * 1.6),
              child: Text(S.footerAbout, style: AppText.bodySmall.copyWith(color: AppColors.footerLink)),
            ),
          ],
        );
        final order = _Column(
          title: S.footerOrder,
          links: [
            _Link(S.allShops, () => context.go('/?s=shops')),
            _Link(S.navOrders, () => context.go('/orders')),
            _Link(S.navCart, () => context.go('/cart')),
          ],
        );
        final help = _Column(
          title: S.footerHelp,
          links: [
            _Link(S.howItWorks, () => context.go('/?s=how')),
            _Link(S.privacyLink, () => context.go('/privacy')),
            if (showAccount)
              _Link(S.myAccount, () => context.go('/account'))
            else
              _Link(S.signIn, () async {
                if (await showSignInDialog(context) && context.mounted) context.go('/account');
              }),
          ],
        );
        final contact = _Column(
          title: S.footerContact,
          links: [
            _Link(
              displayPhone(phone),
              () => callNumber(phone),
              icon: AppIcons.call,
              semantic: '${S.call} ${displayPhone(phone)}',
            ),
            _Link(S.whatsappUs, () => whatsappNumber(phone), icon: AppIcons.whatsapp),
            _Link(hours, null, icon: AppIcons.schedule),
          ],
        );

        final columns = wide
            ? Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(flex: 3, child: about),
                  const SizedBox(width: Space.xl),
                  Expanded(flex: 2, child: order),
                  Expanded(flex: 2, child: help),
                  Expanded(flex: 3, child: contact),
                ],
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  about,
                  const SizedBox(height: Space.xl),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(child: order),
                      const SizedBox(width: Space.l),
                      Expanded(child: help),
                    ],
                  ),
                  const SizedBox(height: Space.xl),
                  contact,
                ],
              );

        return Semantics(
          container: true,
          explicitChildNodes: true,
          child: ColoredBox(
            color: AppColors.footer,
            child: Padding(
              padding: insets,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  columns,
                  const SizedBox(height: Space.xl),
                  const Divider(color: AppColors.footerDivider),
                  const SizedBox(height: Space.l),
                  Wrap(
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        S.copyright(DateTime.now().year),
                        style: AppText.caption.copyWith(color: AppColors.footerLink),
                      ),
                      _InlineLink(label: S.builtBy, onTap: () => openUrl(S.builtByUrl)),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _Link {
  const _Link(this.label, this.onTap, {this.icon, this.semantic});
  final String label;
  final VoidCallback? onTap;
  final IconData? icon;
  final String? semantic;
}

class _Column extends StatelessWidget {
  const _Column({required this.title, required this.links});
  final String title;
  final List<_Link> links;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Semantics(
        header: true,
        container: true,
        child: Text(title, style: AppText.label.copyWith(color: AppColors.onFooter)),
      ),
      const SizedBox(height: Space.xs),
      for (final l in links) _FooterLink(link: l),
    ],
  );
}

/// A footer link: 48 px tall for touch, underline and white on hover / focus.
class _FooterLink extends StatefulWidget {
  const _FooterLink({required this.link});
  final _Link link;

  @override
  State<_FooterLink> createState() => _FooterLinkState();
}

class _FooterLinkState extends State<_FooterLink> {
  bool _hot = false;

  @override
  Widget build(BuildContext context) {
    final l = widget.link;
    final color = _hot ? AppColors.onFooter : AppColors.footerLink;
    final content = ConstrainedBox(
      constraints: const BoxConstraints(minHeight: Sizes.touch),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (l.icon != null) ...[
            Icon(l.icon, size: Sizes.iconSmall - 2, color: AppColors.footerLink),
            const SizedBox(width: Space.s),
          ],
          Flexible(
            child: Text(
              l.label,
              style: AppText.bodySmall.copyWith(
                color: color,
                decoration: _hot && l.onTap != null ? TextDecoration.underline : null,
                decorationColor: color,
              ),
            ),
          ),
        ],
      ),
    );
    if (l.onTap == null) return content;
    return Semantics(
      container: true,
      link: true,
      label: l.semantic,
      // Replacing the spoken label hides the InkWell's own tap, so keep it here.
      onTap: l.semantic != null ? l.onTap : null,
      focusable: l.semantic != null ? true : null,
      excludeSemantics: l.semantic != null,
      child: InkWell(
        onTap: l.onTap,
        onHover: (h) => setState(() => _hot = h),
        onFocusChange: (h) => setState(() => _hot = h),
        borderRadius: Radii.inputAll,
        child: content,
      ),
    );
  }
}

class _InlineLink extends StatelessWidget {
  const _InlineLink({required this.label, required this.onTap});
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    link: true,
    child: InkWell(
      onTap: onTap,
      borderRadius: Radii.inputAll,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: Sizes.touch),
        child: Align(
          widthFactor: 1,
          child: Text(
            '$label.',
            style: AppText.caption.copyWith(
              color: AppColors.onFooter,
              decoration: TextDecoration.underline,
              decorationColor: AppColors.onFooter,
            ),
          ),
        ),
      ),
    ),
  );
}
