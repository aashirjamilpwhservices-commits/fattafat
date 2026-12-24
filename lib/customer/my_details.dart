import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../core/formatters.dart';
import '../core/icons.dart';
import '../core/links.dart';
import '../core/strings.dart';
import '../core/tokens.dart';
import '../data/cart.dart';
import '../data/catalog_repo.dart';
import '../data/location_repo.dart';
import '../data/order_repo.dart';
import '../widgets/app_button.dart';
import '../widgets/app_text_field.dart';
import '../widgets/feedback.dart';
import '../widgets/layout.dart';
import 'location_bar.dart';

/// Find my order: order number and phone open the order's tracking page, on
/// any phone or computer. The tracking page shows no name, phone or address.
class FindOrderCard extends ConsumerStatefulWidget {
  const FindOrderCard({super.key, this.hasOrders = false});

  /// "Can't see an order?" when the customer has orders here, else "Already ordered?".
  final bool hasOrders;

  @override
  ConsumerState<FindOrderCard> createState() => _FindOrderCardState();
}

class _FindOrderCardState extends ConsumerState<FindOrderCard> {
  final _number = TextEditingController();
  late final _phone = TextEditingController(text: SavedDetails.load().phone);
  final _numberFocus = FocusNode();
  final _phoneFocus = FocusNode();
  String? _numberError;
  String? _phoneError;
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _number.dispose();
    _phone.dispose();
    _numberFocus.dispose();
    _phoneFocus.dispose();
    super.dispose();
  }

  Future<void> _find() async {
    final number = _number.text.trim();
    final phone = _phone.text.trim();
    setState(() {
      _numberError = RegExp(r'[0-9]').hasMatch(number) ? null : S.enterOrderNumber;
      _phoneError = isValidPhone(phone) ? null : S.enterPhone;
      _error = null;
    });
    if (_numberError != null) return _numberFocus.requestFocus();
    if (_phoneError != null) return _phoneFocus.requestFocus();
    setState(() => _busy = true);
    try {
      final token = await ref.read(orderRepoProvider).findOrder(number, phone);
      if (mounted) context.go('/track/$token');
    } on FindOrderException catch (e) {
      if (!mounted) return;
      setState(() {
        switch (e.code) {
          case 'BAD_PHONE':
            _phoneError = S.enterPhone;
          case 'TOO_MANY_TRIES':
            _error = S.findOrderTooMany;
          default:
            _error = S.findOrderNotFound;
        }
      });
    } catch (_) {
      if (mounted) setState(() => _error = S.errUnknown);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// WhatsApp to the contact number, with the phone typed here or saved.
  void _forgot() {
    final typed = _phone.text.trim();
    final saved = SavedDetails.load().phone;
    final phone = isValidPhone(typed) ? typed : (isValidPhone(saved) ? saved : null);
    whatsappNumber(ref.read(contactNumberProvider), S.forgotNumberMessage(phone == null ? null : displayPhone(phone)));
  }

  @override
  Widget build(BuildContext context) => AppCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          header: true,
          child: Text(widget.hasOrders ? S.findOrderTitleMore : S.findOrderTitleNew, style: AppText.title),
        ),
        const SizedBox(height: Space.xs),
        const Text(S.findOrderHelp, style: AppText.bodySmall),
        const SizedBox(height: Space.l),
        AppTextField(
          label: S.orderNumberLabel,
          controller: _number,
          focusNode: _numberFocus,
          error: _numberError,
          hint: S.orderNumberHint,
          textCapitalization: TextCapitalization.characters,
          textInputAction: TextInputAction.next,
          maxLength: 12,
        ),
        const SizedBox(height: Space.fieldToField),
        AppTextField(
          label: S.phone,
          controller: _phone,
          focusNode: _phoneFocus,
          error: _phoneError,
          hint: S.phoneHint,
          keyboardType: TextInputType.phone,
          autofillHints: const [AutofillHints.telephoneNumber],
          inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9 +\-]'))],
          textInputAction: TextInputAction.done,
          onSubmitted: (_) => _find(),
          maxLength: 20,
        ),
        if (_error != null) ...[const SizedBox(height: Space.m), InfoBanner.error(text: _error!, icon: AppIcons.error)],
        const SizedBox(height: Space.l),
        AppButton(label: S.findOrderButton, size: AppButtonSize.main, expand: true, loading: _busy, onPressed: _find),
        const SizedBox(height: Space.s),
        Wrap(
          alignment: WrapAlignment.center,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            const Text(S.forgotNumber, style: AppText.bodySmall),
            AppButton.text(label: S.askOnWhatsapp, size: AppButtonSize.small, onPressed: _forgot),
          ],
        ),
      ],
    ),
  );
}

/// Your details: name, phone, address and location saved on this browser for
/// the next order, with Edit and Clear my details. Hidden when nothing is saved.
class YourDetailsCard extends ConsumerStatefulWidget {
  const YourDetailsCard({super.key});

  @override
  ConsumerState<YourDetailsCard> createState() => _YourDetailsCardState();
}

class _YourDetailsCardState extends ConsumerState<YourDetailsCard> {
  late SavedDetails _saved = SavedDetails.load();
  bool _editing = false;

  Future<void> _clear() async {
    final ok = await AppDialog.confirm(
      context,
      title: S.clearDetailsTitle,
      body: S.clearDetailsBody,
      confirmLabel: S.clearDetails,
      destructive: true,
    );
    if (!ok) return;
    await prefs.remove(SavedDetails.key);
    ref.read(deliveryLocationProvider.notifier).set(null);
    if (!mounted) return;
    setState(() {
      _saved = const SavedDetails();
      _editing = false;
    });
    AppSnackbar.show(context, S.detailsCleared);
  }

  @override
  Widget build(BuildContext context) {
    final loc = ref.watch(deliveryLocationProvider);
    final empty = _saved.name.isEmpty && _saved.phone.isEmpty && _saved.address.isEmpty && loc == null;
    if (empty && !_editing) return const SizedBox.shrink();

    return AppCard(
      child: _editing
          ? _DetailsForm(
              saved: _saved,
              onSaved: (d) => setState(() {
                _saved = d;
                _editing = false;
              }),
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Semantics(header: true, child: const Text(S.yourDetails, style: AppText.title)),
                    ),
                    AppButton.text(
                      label: S.editDetails,
                      size: AppButtonSize.small,
                      onPressed: () => setState(() => _editing = true),
                    ),
                  ],
                ),
                const Text(S.yourDetailsHelp, style: AppText.bodySmall),
                const SizedBox(height: Space.m),
                if (_saved.name.isNotEmpty) Text(_saved.name, style: AppText.body),
                if (_saved.phone.isNotEmpty)
                  Text(displayPhone(_saved.phone), style: AppText.tabular(AppText.bodySmall)),
                if (_saved.address.isNotEmpty) Text(_saved.address, style: AppText.bodySmall),
                if (loc != null) Text(placeName(loc), style: AppText.bodySmall),
                const SizedBox(height: Space.s),
                AppButton.text(label: S.clearDetails, size: AppButtonSize.small, onPressed: _clear),
              ],
            ),
    );
  }
}

class _DetailsForm extends StatefulWidget {
  const _DetailsForm({required this.saved, required this.onSaved});
  final SavedDetails saved;
  final ValueChanged<SavedDetails> onSaved;

  @override
  State<_DetailsForm> createState() => _DetailsFormState();
}

class _DetailsFormState extends State<_DetailsForm> {
  late final _name = TextEditingController(text: widget.saved.name);
  late final _phone = TextEditingController(text: widget.saved.phone);
  late final _address = TextEditingController(text: widget.saved.address);
  late final _landmark = TextEditingController(text: widget.saved.landmark);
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
    final d = SavedDetails(
      name: _name.text.trim(),
      phone: phone,
      areaId: widget.saved.areaId,
      address: _address.text.trim(),
      landmark: _landmark.text.trim(),
    );
    await d.save();
    if (!mounted) return;
    AppSnackbar.show(context, S.detailsSaved);
    widget.onSaved(d);
  }

  @override
  Widget build(BuildContext context) => AutofillGroup(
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
        AppTextField(label: S.landmark, optional: true, controller: _landmark, helper: S.landmarkHelp, maxLength: 150),
        Align(
          alignment: Alignment.centerLeft,
          child: AppButton(label: S.saveDetails, icon: AppIcons.check, onPressed: _save),
        ),
      ],
    ),
  );
}
