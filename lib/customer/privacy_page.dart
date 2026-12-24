import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../core/icons.dart';
import '../core/links.dart';
import '../core/strings.dart';
import '../core/tokens.dart';
import '../data/catalog_repo.dart';
import '../widgets/app_button.dart';
import '../widgets/layout.dart';
import 'crumbs.dart';

/// What FattaFat saves, why, and how to have it deleted.
class PrivacyPage extends ConsumerWidget {
  const PrivacyPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final phone = ref.watch(contactNumberProvider);
    Widget section(String title, String body) => Padding(
      padding: const EdgeInsets.only(bottom: Space.xl),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(header: true, container: true, child: Text(title, style: AppText.title)),
          const SizedBox(height: Space.s),
          Text(body, style: AppText.body),
        ],
      ),
    );
    return PageScaffold(
      breadcrumbs: const [Crumbs.home, (S.privacyTitle, null)],
      maxWidth: Sizes.readingMaxWidth + Space.xxxl,
      title: S.privacyTitle,
      subtitle: S.privacyIntro,
      children: [
        section(S.privacySaveTitle, S.privacySave),
        section(S.privacyWhyTitle, S.privacyWhy),
        section(S.privacyWhoTitle, S.privacyWho),
        section(S.privacyMapTitle, S.privacyMap),
        section(S.privacyDeviceTitle, S.privacyDevice),
        section(S.privacyDeleteTitle, S.privacyDelete),
        Wrap(
          spacing: Space.m,
          runSpacing: Space.m,
          children: [
            AppButton.tonal(label: S.call, icon: AppIcons.call, onPressed: () => callNumber(phone)),
            AppButton.tonal(label: S.whatsappWord, icon: AppIcons.whatsapp, onPressed: () => whatsappNumber(phone)),
          ],
        ),
      ],
    );
  }
}
