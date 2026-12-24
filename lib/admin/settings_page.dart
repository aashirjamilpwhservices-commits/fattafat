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
import '../widgets/phone_field.dart';
import '../widgets/app_button.dart';
import '../widgets/app_text_field.dart';
import '../widgets/async_view.dart';
import '../widgets/form_frame.dart';
import '../widgets/layout.dart';
import '../widgets/states.dart';
import '../widgets/store_banner.dart';
import 'admin_widgets.dart';

class SettingsPage extends ConsumerStatefulWidget {
  const SettingsPage({super.key});

  @override
  ConsumerState<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends ConsumerState<SettingsPage> {
  final _form = GlobalKey<_SettingsFormState>();
  final _bar = FormBarController();

  @override
  void dispose() {
    _bar.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(adminSettingsProvider);
    return AdminPage(
      title: S.settingsTitle,
      // Save stays in view at the bottom, however long the page.
      bottomBar: async.hasValue
          ? ListenableBuilder(
              listenable: _bar,
              builder: (context, _) => FormBar(
                error: _bar.error,
                buttons: [AppButton(label: S.save, loading: _bar.busy, onPressed: () => _form.currentState?._save())],
              ),
            )
          : null,
      children: [
        AsyncView(
          value: async,
          onRetry: () => ref.invalidate(adminSettingsProvider),
          loading: const FormWidth(child: AppCard(child: SkeletonLines(lines: 6))),
          // One form for the visit: a save elsewhere must not wipe what is typed here.
          data: (s) => _SettingsForm(key: _form, settings: s, bar: _bar),
        ),
      ],
    );
  }
}

class _SettingsForm extends ConsumerStatefulWidget {
  const _SettingsForm({super.key, required this.settings, required this.bar});
  final StoreStatus settings;
  final FormBarController bar;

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
  final _minFocus = FocusNode(), _maxQtyFocus = FocusNode(), _contactFocus = FocusNode(), _closedFocus = FocusNode();

  static String _plain(num n) => n == n.roundToDouble() ? '${n.round()}' : '$n';

  List<Object?> get _values => [
    _min.text.trim(),
    _contact.text.trim(),
    _closed.text.trim(),
    _maxQty.text.trim(),
    _opens,
    _closes,
  ];
  late List<Object?> _start = [..._values];

  void _changed() {
    final now = _values;
    var dirty = false;
    for (var i = 0; i < now.length; i++) {
      if (now[i] != _start[i]) dirty = true;
    }
    Unsaved.mark(this, dirty);
  }

  @override
  void initState() {
    super.initState();
    _start;
    for (final c in [_min, _contact, _closed, _maxQty]) {
      c.addListener(_changed);
    }
  }

  @override
  void didUpdateWidget(_SettingsForm old) {
    super.didUpdateWidget(old);
    // The store switch and saves elsewhere refresh the preview and the
    // switch, never the typed fields.
    if (old.settings != widget.settings) setState(() => s = widget.settings);
  }

  @override
  void dispose() {
    Unsaved.mark(this, false);
    for (final f in [_minFocus, _maxQtyFocus, _contactFocus, _closedFocus]) {
      f.dispose();
    }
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
      _contactErr = phoneError(_contact.text);
      _closedErr = _closed.text.trim().isEmpty ? S.required : null;
      final q = int.tryParse(_maxQty.text.trim());
      _maxQtyErr = q == null || q < 1 || q > 999 ? S.enterQuantity : null;
    });
    final first = [
      if (_minErr != null) _minFocus,
      if (_maxQtyErr != null) _maxQtyFocus,
      if (_contactErr != null) _contactFocus,
      if (_closedErr != null) _closedFocus,
    ].firstOrNull;
    if (first != null) {
      widget.bar.error = S.checkMarkedFields;
      return focusField(first);
    }
    widget.bar.error = null;
    if (widget.bar.busy) return;
    widget.bar.busy = true;
    final repo = ref.read(adminRepoProvider);
    final now = await repo.settings().then<StoreStatus?>((v) => v, onError: (_) => null);
    if (!mounted) return;
    if (!await okToSaveOver(context, s.settingsFields, now?.settingsFields)) {
      widget.bar.busy = false;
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
    widget.bar.busy = false;
    if (ok) {
      _start = [..._values];
      Unsaved.mark(this, false);
      s = await repo.settings().catchError((_) => s);
      if (mounted) setState(() {});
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
                child: TimeField(
                  label: S.opensAt,
                  value: _opens,
                  onChanged: (v) {
                    setState(() => _opens = v);
                    _changed();
                  },
                ),
              ),
              const SizedBox(width: Space.l),
              Expanded(
                child: TimeField(
                  label: S.closesAt,
                  value: _closes,
                  onChanged: (v) {
                    setState(() => _closes = v);
                    _changed();
                  },
                ),
              ),
            ],
          ),
          const SizedBox(height: Space.fieldToField),
          AppTextField(
            label: S.minOrder,
            controller: _min,
            focusNode: _minFocus,
            error: _minErr,
            prefixText: 'Rs ',
            keyboardType: TextInputType.number,
            inputFormatters: decimalOnly,
          ),
          const SizedBox(height: Space.fieldToField),
          AppTextField(
            label: S.maxQuantity,
            controller: _maxQty,
            focusNode: _maxQtyFocus,
            error: _maxQtyErr,
            helper: S.maxQuantityHelp,
            enabled: s.hasMaxQuantity,
            keyboardType: TextInputType.number,
            inputFormatters: digitsOnly,
          ),
          const SizedBox(height: Space.fieldToField),
          PhoneField(
            label: S.contactNumber,
            controller: _contact,
            focusNode: _contactFocus,
            error: _contactErr,
            helper: S.contactHelp,
            autofill: false,
          ),
          const SizedBox(height: Space.fieldToField),
          AppTextField(
            label: S.closedMessage,
            controller: _closed,
            focusNode: _closedFocus,
            error: _closedErr,
            helper: S.closedMessageHelp,
            maxLines: 3,
            minLines: 2,
            maxLength: 200,
          ),
        ],
      ),
    );
  }
}
