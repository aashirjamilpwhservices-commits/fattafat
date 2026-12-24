import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../core/formatters.dart';
import '../core/strings.dart';
import '../core/tokens.dart';
import '../data/admin_repo.dart';
import '../data/cart.dart' show prefs;
import 'order_watch.dart';
import '../data/catalog_repo.dart';
import '../data/models.dart';
import '../widgets/app_button.dart';
import '../widgets/app_text_field.dart';
import '../widgets/async_view.dart';
import '../widgets/layout.dart';
import '../widgets/states.dart';
import '../widgets/store_banner.dart';
import 'admin_widgets.dart';

class SettingsPage extends ConsumerWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(adminSettingsProvider);
    return AdminPage(
      title: S.settingsTitle,
      children: [
        AsyncView(
          value: async,
          onRetry: () => ref.invalidate(adminSettingsProvider),
          loading: const FormWidth(child: AppCard(child: SkeletonLines(lines: 6))),
          data: (s) => _SettingsForm(key: ValueKey(s.hashCode), settings: s),
        ),
      ],
    );
  }
}

class _SettingsForm extends ConsumerStatefulWidget {
  const _SettingsForm({super.key, required this.settings});
  final StoreStatus settings;

  @override
  ConsumerState<_SettingsForm> createState() => _SettingsFormState();
}

class _SettingsFormState extends ConsumerState<_SettingsForm> {
  late StoreStatus s = widget.settings;
  late final _min = TextEditingController(text: _plain(s.minOrder));
  late final _contact = TextEditingController(text: s.contactNumber);
  late final _closed = TextEditingController(text: s.closedMessage);
  late final _maxQty = TextEditingController(text: '${s.maxQuantity}');
  late String _opens = s.opensAt.substring(0, 5);
  late String _closes = s.closesAt.substring(0, 5);
  String? _minErr, _contactErr, _closedErr, _maxQtyErr;
  bool _busy = false;

  static String _plain(num n) => n == n.roundToDouble() ? '${n.round()}' : '$n';

  @override
  void dispose() {
    _min.dispose();
    _contact.dispose();
    _closed.dispose();
    _maxQty.dispose();
    super.dispose();
  }

  Future<void> _setOpen(bool v) async {
    final ok = await runSave(context, () => ref.read(adminRepoProvider).updateSettings({'is_open': v}));
    if (ok && v) ref.read(orderWatchProvider.notifier).storeTurnedOn();
    ref.invalidate(adminSettingsProvider);
    ref.invalidate(storeStatusProvider);
  }

  Future<void> _save() async {
    final min = num.tryParse(_min.text);
    setState(() {
      _minErr = min == null || min < 0 ? S.enterNumber : null;
      _contactErr = isValidPhone(_contact.text) ? null : S.badContact;
      _closedErr = _closed.text.trim().isEmpty ? S.required : null;
      final q = int.tryParse(_maxQty.text.trim());
      _maxQtyErr = q == null || q < 1 || q > 999 ? S.enterQuantity : null;
    });
    if (_minErr != null || _contactErr != null || _closedErr != null || _maxQtyErr != null) return;
    setState(() => _busy = true);
    final repo = ref.read(adminRepoProvider);
    final now = await repo.settings().then<StoreStatus?>((v) => v, onError: (_) => null);
    if (!mounted) return;
    if (!await okToSaveOver(context, s.settingsFields, now?.settingsFields)) {
      setState(() => _busy = false);
      return;
    }
    if (!mounted) return;
    final ok = await runSave(
      context,
      () => ref.read(adminRepoProvider).updateSettings({
        'opens_at': _opens,
        'closes_at': _closes,
        'min_order': min,
        'contact_number': normalizePhone(_contact.text),
        'closed_message': _closed.text.trim(),
        // Only once the v1.2 database update has added the setting.
        if (s.hasMaxQuantity) 'max_quantity': int.parse(_maxQty.text.trim()),
      }),
    );
    if (!mounted) return;
    setState(() => _busy = false);
    if (ok) {
      s = await repo.settings().catchError((_) => s);
      ref.invalidate(adminSettingsProvider);
      ref.invalidate(storeStatusProvider);
    }
  }

  @override
  Widget build(BuildContext context) {
    return FormWidth(
      child: Spaced(
        gap: 0,
        children: [
          const SectionHeader(title: S.preview),
          StoreBanner(status: s),
          const SizedBox(height: Space.betweenSections),
          AppCard(
            child: SwitchRow(
              label: S.storeSwitch,
              helper: s.isOpen ? S.storeOpenHelp : S.storeClosedHelp,
              value: s.isOpen,
              onChanged: _setOpen,
            ),
          ),
          const SizedBox(height: Space.betweenSections),
          const SectionHeader(title: S.remindTitle, subtitle: S.remindHelp),
          Align(
            alignment: Alignment.centerLeft,
            child: SegmentedButton<int>(
              showSelectedIcon: false,
              segments: [
                const ButtonSegment(value: 0, label: Text(S.remindOff)),
                for (final m in const [2, 5]) ButtonSegment(value: m, label: Text(S.remindAfter(m))),
              ],
              selected: {prefs.getInt(OrderWatch.remindKey) ?? 0},
              onSelectionChanged: (v) => setState(() => prefs.setInt(OrderWatch.remindKey, v.first)),
            ),
          ),
          const SizedBox(height: Space.betweenSections),
          const SectionHeader(title: S.hoursTitle, subtitle: S.sameTime24h),
          Row(
            children: [
              Expanded(
                child: TimeField(label: S.opensAt, value: _opens, onChanged: (v) => setState(() => _opens = v)),
              ),
              const SizedBox(width: Space.l),
              Expanded(
                child: TimeField(label: S.closesAt, value: _closes, onChanged: (v) => setState(() => _closes = v)),
              ),
            ],
          ),
          const SizedBox(height: Space.fieldToField),
          AppTextField(
            label: S.minOrder,
            controller: _min,
            error: _minErr,
            prefixText: 'Rs ',
            keyboardType: TextInputType.number,
            inputFormatters: decimalOnly,
          ),
          const SizedBox(height: Space.fieldToField),
          AppTextField(
            label: S.maxQuantity,
            controller: _maxQty,
            error: _maxQtyErr,
            helper: S.maxQuantityHelp,
            enabled: s.hasMaxQuantity,
            keyboardType: TextInputType.number,
            inputFormatters: digitsOnly,
          ),
          const SizedBox(height: Space.fieldToField),
          AppTextField(
            label: S.contactNumber,
            controller: _contact,
            error: _contactErr,
            helper: S.contactHelp,
            hint: S.phoneHint,
            keyboardType: TextInputType.phone,
          ),
          const SizedBox(height: Space.fieldToField),
          AppTextField(
            label: S.closedMessage,
            controller: _closed,
            error: _closedErr,
            helper: S.closedMessageHelp,
            maxLines: 3,
            minLines: 2,
            maxLength: 200,
          ),
          const SizedBox(height: Space.xl),
          Align(
            alignment: Alignment.centerLeft,
            child: AppButton(label: S.save, loading: _busy, onPressed: _save),
          ),
        ],
      ),
    );
  }
}
