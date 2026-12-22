import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../core/formatters.dart';
import '../core/icons.dart';
import '../core/strings.dart';
import '../core/tokens.dart';
import '../data/admin_repo.dart';
import '../data/models.dart';
import '../widgets/app_button.dart';
import '../widgets/app_text_field.dart';
import '../widgets/async_view.dart';
import '../widgets/feedback.dart';
import '../widgets/layout.dart';
import '../widgets/states.dart';
import 'admin_widgets.dart';

class AreasPage extends ConsumerWidget {
  const AreasPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(adminAreasProvider);
    final repo = ref.read(adminRepoProvider);
    return AdminPage(
      title: S.areasTitle,
      onRefresh: () => ref.refresh(adminAreasProvider.future),
      actions: [AppButton(label: S.addArea, icon: AppIcons.add, onPressed: () => _edit(context, ref, null, 0))],
      children: [
        AsyncView(
          value: async,
          onRetry: () => ref.invalidate(adminAreasProvider),
          loading: const AdminListSkeleton(),
          data: (list) => list.isEmpty
              ? EmptyState(
                  icon: AppIcons.areas,
                  message: S.noAreasAdmin,
                  actionLabel: S.addArea,
                  actionIcon: AppIcons.add,
                  onAction: () => _edit(context, ref, null, 0),
                )
              : FormWidth(
                  maxWidth: Sizes.readingMaxWidth,
                  child: Spaced(
                    gap: Space.m,
                    children: [
                      for (var i = 0; i < list.length; i++)
                        AppCard(
                          onTap: () => _edit(context, ref, list[i], list.length),
                          semanticLabel: list[i].name,
                          padding: const EdgeInsets.fromLTRB(Space.l, Space.s, Space.s, Space.s),
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(list[i].name, style: AppText.itemTitle),
                                    Text(
                                      '${S.deliveryFee}: ${formatPrice(list[i].deliveryFee)}',
                                      style: AppText.tabular(AppText.bodySmall),
                                    ),
                                  ],
                                ),
                              ),
                              ReorderButtons(
                                onUp: i == 0
                                    ? null
                                    : () async {
                                        final ids = list.map((a) => a.id).toList();
                                        ids.insert(i - 1, ids.removeAt(i));
                                        await runSave(context, () => repo.reorder('areas', ids));
                                        ref.invalidate(adminAreasProvider);
                                      },
                                onDown: i == list.length - 1
                                    ? null
                                    : () async {
                                        final ids = list.map((a) => a.id).toList();
                                        ids.insert(i + 1, ids.removeAt(i));
                                        await runSave(context, () => repo.reorder('areas', ids));
                                        ref.invalidate(adminAreasProvider);
                                      },
                              ),
                              Tooltip(
                                message: S.active,
                                child: Switch(
                                  value: list[i].isActive,
                                  onChanged: (v) async {
                                    await runSave(context, () => repo.saveArea(list[i].id, {'is_active': v}));
                                    ref.invalidate(adminAreasProvider);
                                  },
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
        ),
      ],
    );
  }

  Future<void> _edit(BuildContext context, WidgetRef ref, Area? a, int count) async {
    final saved = await AppDialog.show<bool>(
      context,
      title: a == null ? S.addArea : S.editArea,
      builder: (_) => _AreaForm(area: a, nextSort: count),
    );
    if (saved == true) ref.invalidate(adminAreasProvider);
  }
}

class _AreaForm extends ConsumerStatefulWidget {
  const _AreaForm({this.area, required this.nextSort});
  final Area? area;
  final int nextSort;

  @override
  ConsumerState<_AreaForm> createState() => _AreaFormState();
}

class _AreaFormState extends ConsumerState<_AreaForm> {
  late final _name = TextEditingController(text: widget.area?.name ?? '');
  late final _fee = TextEditingController(text: '${widget.area?.deliveryFee ?? 100}');
  late bool _active = widget.area?.isActive ?? true;
  String? _nameErr, _feeErr;
  bool _busy = false;

  @override
  void dispose() {
    _name.dispose();
    _fee.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final fee = num.tryParse(_fee.text);
    setState(() {
      _nameErr = _name.text.trim().isEmpty ? S.required : null;
      _feeErr = fee == null || fee < 0 ? S.enterNumber : null;
    });
    if (_nameErr != null || _feeErr != null) return;
    setState(() => _busy = true);
    final ok = await runSave(
      context,
      () => ref.read(adminRepoProvider).saveArea(widget.area?.id, {
        'name': _name.text.trim(),
        'delivery_fee': fee,
        'is_active': _active,
        if (widget.area == null) 'sort_order': widget.nextSort,
      }),
    );
    if (!mounted) return;
    setState(() => _busy = false);
    if (ok) Navigator.of(context).pop(true);
  }

  Future<void> _delete() async {
    final a = widget.area!;
    final yes = await AppDialog.confirm(
      context,
      title: S.deleteArea,
      body: S.deleteAreaBody(a.name),
      confirmLabel: S.delete,
      destructive: true,
    );
    if (!yes || !mounted) return;
    final ok = await runSave(context, () => ref.read(adminRepoProvider).deleteArea(a.id));
    if (ok && mounted) Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) => Spaced(
    gap: Space.fieldToField,
    children: [
      AppTextField(
        label: S.areaName,
        controller: _name,
        error: _nameErr,
        maxLength: 60,
        textCapitalization: TextCapitalization.words,
      ),
      AppTextField(
        label: S.deliveryFee,
        controller: _fee,
        error: _feeErr,
        prefixText: 'Rs ',
        keyboardType: TextInputType.number,
        inputFormatters: decimalOnly,
      ),
      SwitchRow(label: S.active, value: _active, onChanged: (v) => setState(() => _active = v)),
      Wrap(
        alignment: WrapAlignment.spaceBetween,
        spacing: Space.s,
        runSpacing: Space.s,
        children: [
          if (widget.area != null) AppButton.text(label: S.deleteArea, icon: AppIcons.delete, onPressed: _delete),
          Wrap(
            spacing: Space.s,
            children: [
              AppButton.text(label: S.cancel, onPressed: () => Navigator.of(context).pop(false)),
              AppButton(label: S.save, loading: _busy, onPressed: _save),
            ],
          ),
        ],
      ),
    ],
  );
}
