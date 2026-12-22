import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../core/formatters.dart';
import '../core/icons.dart';
import '../core/strings.dart';
import '../core/supa.dart';
import '../core/tokens.dart';
import '../data/account_repo.dart';
import '../data/cart.dart';
import '../data/order_repo.dart';
import '../widgets/app_button.dart';
import '../widgets/app_text_field.dart';
import '../widgets/feedback.dart';
import '../widgets/layout.dart';
import 'location_bar.dart';
import 'my_orders_page.dart';
import 'sign_in_dialog.dart';

/// My account: the email, all orders, and the details for the next order.
class AccountPage extends ConsumerWidget {
  const AccountPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final account = ref.watch(accountProvider);
    final width = MediaQuery.sizeOf(context).width;

    return PageScaffold(
      title: S.myAccount,
      maxWidth: Sizes.readingMaxWidth + Space.xxxl,
      onRefresh: () => ref.refresh(myOrdersProvider.future),
      children: [
        Spaced(
          gap: Space.betweenSections,
          children: [
            if (isAdminSession)
              AppCard(
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: AppButton.tonal(
                    label: S.openAdmin,
                    icon: AppIcons.admin,
                    onPressed: () => context.go('/admin'),
                  ),
                ),
              )
            else if (account.signedIn)
              _SignedInCard(email: account.email!)
            else
              const AddEmailCard(showSignIn: true),
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SectionHeader(title: S.yourOrders),
                OrderList(
                  empty: AppCard(child: Text(account.signedIn ? S.noOrdersForEmail : S.noOrders, style: AppText.body)),
                ),
              ],
            ),
            SizedBox(height: width < Breakpoints.medium ? 0 : Space.s),
            const _DetailsForm(),
          ],
        ),
      ],
    );
  }
}

class _SignedInCard extends ConsumerStatefulWidget {
  const _SignedInCard({required this.email});
  final String email;

  @override
  ConsumerState<_SignedInCard> createState() => _SignedInCardState();
}

class _SignedInCardState extends ConsumerState<_SignedInCard> {
  bool _busy = false;

  Future<void> _signOut() async {
    setState(() => _busy = true);
    // This card is replaced as soon as the account changes, so take what is
    // needed now rather than after the await.
    final router = GoRouter.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final container = ProviderScope.containerOf(context, listen: false);
    await container.read(accountProvider.notifier).signOut();
    container.invalidate(myOrdersProvider);
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(const SnackBar(content: Text(S.signedOut), duration: Motion.snackbar, persist: false));
    router.go('/');
  }

  @override
  Widget build(BuildContext context) => AppCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        IconText(
          icon: AppIcons.account,
          text: S.signedInAs(widget.email),
          style: AppText.itemTitle,
          color: AppColors.text,
        ),
        const SizedBox(height: Space.s),
        const Text(S.signOutHelp, style: AppText.bodySmall),
        const SizedBox(height: Space.l),
        AppButton.outlined(label: S.signOut, icon: AppIcons.logout, loading: _busy, onPressed: _signOut),
      ],
    ),
  );
}

/// "Add your email" for a guest, or where their orders are saved. Shown on
/// Order confirmed and My account.
class AddEmailCard extends ConsumerStatefulWidget {
  const AddEmailCard({super.key, this.showSignIn = false});
  final bool showSignIn;

  @override
  ConsumerState<AddEmailCard> createState() => _AddEmailCardState();
}

class _AddEmailCardState extends ConsumerState<AddEmailCard> {
  late final _email = TextEditingController(text: ref.read(accountProvider).email ?? '');
  bool _busy = false;
  String? _error;
  bool _editing = false;

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!isValidEmail(_email.text)) {
      setState(() => _error = S.enterValidEmail);
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.read(accountProvider.notifier).addEmail(_email.text);
      ref.invalidate(myOrdersProvider);
      if (mounted) setState(() => _editing = false);
    } on AccountException {
      if (mounted) setState(() => _error = S.emailNotSaved);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final account = ref.watch(accountProvider);
    final saved = account.email != null && account.withEmail && !account.emailPending && !_editing;
    final signIn = widget.showSignIn
        ? Align(
            alignment: Alignment.centerLeft,
            child: AppButton.text(
              label: S.alreadyOrderedSignIn,
              onPressed: () => showSignInDialog(context, email: account.email),
            ),
          )
        : null;

    if (saved) {
      return AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            IconText(
              icon: AppIcons.mail,
              text: S.emailSavedTo(account.email!),
              style: AppText.itemTitle,
              color: AppColors.text,
            ),
            const SizedBox(height: Space.xs),
            const Text(S.emailSavedHelp, style: AppText.bodySmall),
            ?signIn,
          ],
        ),
      );
    }
    return AppCard(
      child: AutofillGroup(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(S.addYourEmail, style: AppText.title),
            const SizedBox(height: Space.xs),
            const Text(S.addEmailHelp, style: AppText.body),
            if (account.emailPending) ...[
              const SizedBox(height: Space.m),
              const InfoBanner.warning(text: S.emailNotSaved, icon: AppIcons.warning),
            ],
            const SizedBox(height: Space.l),
            AppTextField(
              label: S.email,
              controller: _email,
              error: _error,
              hint: S.emailHint,
              keyboardType: TextInputType.emailAddress,
              autofillHints: const [AutofillHints.email],
              textInputAction: TextInputAction.done,
              maxLength: 254,
              onSubmitted: (_) => _save(),
            ),
            const SizedBox(height: Space.m),
            Align(
              alignment: Alignment.centerLeft,
              child: AppButton(label: S.addEmailButton, icon: AppIcons.mail, loading: _busy, onPressed: _save),
            ),
            ?signIn,
          ],
        ),
      ),
    );
  }
}

/// Name, phone, address and location for the next order, kept in this browser.
class _DetailsForm extends ConsumerStatefulWidget {
  const _DetailsForm();

  @override
  ConsumerState<_DetailsForm> createState() => _DetailsFormState();
}

class _DetailsFormState extends ConsumerState<_DetailsForm> {
  late SavedDetails _saved = SavedDetails.load();
  late final _name = TextEditingController(text: _saved.name);
  late final _phone = TextEditingController(text: _saved.phone);
  late final _address = TextEditingController(text: _saved.address);
  late final _landmark = TextEditingController(text: _saved.landmark);
  String? _phoneError;

  @override
  void dispose() {
    for (final c in [_name, _phone, _address, _landmark]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    final phone = _phone.text.trim();
    if (phone.isNotEmpty && !isValidPhone(phone)) {
      setState(() => _phoneError = S.enterPhone);
      return;
    }
    setState(() => _phoneError = null);
    _saved = SavedDetails(
      name: _name.text.trim(),
      phone: phone,
      areaId: _saved.areaId,
      address: _address.text.trim(),
      landmark: _landmark.text.trim(),
    );
    await _saved.save();
    if (mounted) AppSnackbar.show(context, S.detailsSaved);
  }

  @override
  Widget build(BuildContext context) {
    // Sign in on a new phone fills these from the latest order.
    ref.listen(accountProvider.select((a) => a.signedIn), (_, _) {
      final s = SavedDetails.load();
      if (_name.text.isEmpty) _name.text = s.name;
      if (_phone.text.isEmpty) _phone.text = s.phone;
      if (_address.text.isEmpty) _address.text = s.address;
      if (_landmark.text.isEmpty) _landmark.text = s.landmark;
    });
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionHeader(title: S.detailsForNext),
        AutofillGroup(
          child: Spaced(
            gap: Space.fieldToField,
            children: [
              AppTextField(
                label: S.name,
                controller: _name,
                autofillHints: const [AutofillHints.name],
                textCapitalization: TextCapitalization.words,
                textInputAction: TextInputAction.next,
                maxLength: 80,
              ),
              AppTextField(
                label: S.phone,
                controller: _phone,
                error: _phoneError,
                hint: S.phoneHint,
                keyboardType: TextInputType.phone,
                autofillHints: const [AutofillHints.telephoneNumber],
                inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9 +\-]'))],
                textInputAction: TextInputAction.next,
                maxLength: 20,
              ),
              const LocationBar(),
              AppTextField(
                label: S.address,
                controller: _address,
                hint: S.addressHint,
                autofillHints: const [AutofillHints.fullStreetAddress],
                keyboardType: TextInputType.multiline,
                maxLines: 4,
                minLines: 2,
                maxLength: 300,
              ),
              AppTextField(
                label: S.landmark,
                optional: true,
                controller: _landmark,
                helper: S.landmarkHelp,
                maxLength: 150,
              ),
              Align(
                alignment: Alignment.centerLeft,
                child: AppButton(label: S.saveDetails, icon: AppIcons.check, onPressed: _save),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
