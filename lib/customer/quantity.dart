import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../core/icons.dart';
import '../core/links.dart';
import '../core/strings.dart';
import '../core/tokens.dart';
import '../data/cart.dart';
import '../data/catalog_repo.dart';
import '../widgets/app_button.dart';
import '../widgets/app_text_field.dart';
import '../widgets/feedback.dart';
import '../widgets/qty_stepper.dart';
import 'cart_view.dart' show removeWithUndo;

/// "For more than 100, please call us" with the Call button.
Future<void> showQuantityLimit(BuildContext context, WidgetRef ref) {
  final max = ref.read(cartProvider.notifier).maxQuantity;
  final phone = ref.read(contactNumberProvider);
  return AppDialog.show<void>(
    context,
    title: S.quantityLimit(max),
    builder: (context) => Wrap(
      alignment: WrapAlignment.end,
      spacing: Space.m,
      runSpacing: Space.s,
      children: [
        TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text(S.close)),
        AppButton(
          label: S.call,
          icon: AppIcons.call,
          onPressed: () {
            Navigator.of(context).pop();
            callNumber(phone);
          },
        ),
      ],
    ),
  );
}

/// A number field for the quantity of one cart line.
Future<void> editQuantity(BuildContext context, WidgetRef ref, String id, String name) async {
  final n = ref.read(cartProvider.notifier);
  final max = n.maxQuantity;
  final q = await AppDialog.show<int>(
    context,
    title: name,
    builder: (_) => _QuantityForm(current: ref.read(cartProvider).quantityOf(id), max: max),
  );
  if (q == null || !context.mounted) return;
  if (q > max) {
    n.setQuantity(id, max);
    await showQuantityLimit(context, ref);
  } else {
    n.setQuantity(id, q);
  }
}

class _QuantityForm extends StatefulWidget {
  const _QuantityForm({required this.current, required this.max});
  final int current;
  final int max;

  @override
  State<_QuantityForm> createState() => _QuantityFormState();
}

class _QuantityFormState extends State<_QuantityForm> {
  late final _c = TextEditingController(text: '${widget.current}')
    ..selection = TextSelection(baseOffset: 0, extentOffset: '${widget.current}'.length);
  String? _err;

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  void _done() {
    final q = int.tryParse(_c.text.trim());
    if (q == null || q < 1 || q > 999) {
      setState(() => _err = S.enterQuantity);
      return;
    }
    Navigator.of(context).pop(q);
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      AppTextField(
        label: S.howMany,
        controller: _c,
        error: _err,
        autofocus: true,
        keyboardType: TextInputType.number,
        textInputAction: TextInputAction.done,
        inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(3)],
        onSubmitted: (_) => _done(),
      ),
      const SizedBox(height: Space.l),
      Wrap(
        alignment: WrapAlignment.end,
        spacing: Space.m,
        children: [
          TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text(S.cancel)),
          AppButton(label: S.save, onPressed: _done),
        ],
      ),
    ],
  );
}

/// The stepper for a cart line, with the admin's limit, a number field and
/// the call message at the limit.
class CartStepper extends ConsumerWidget {
  const CartStepper({super.key, required this.id, required this.name, required this.quantity, this.enabled = true});
  final String id;
  final String name;
  final int quantity;
  final bool enabled;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(maxQuantityProvider);
    final n = ref.read(cartProvider.notifier);
    return QtyStepper(
      quantity: quantity,
      itemName: name,
      enabled: enabled,
      max: n.maxQuantity,
      onChanged: (q) => n.setQuantity(id, q),
      onRemove: () => removeWithUndo(context, ref, id),
      onEdit: () => editQuantity(context, ref, id, name),
      onLimit: () => showQuantityLimit(context, ref),
    );
  }
}
