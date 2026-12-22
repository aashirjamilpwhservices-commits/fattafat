import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestException;

import '../core/icons.dart';
import '../core/strings.dart';
import '../core/tokens.dart';
import '../data/admin_repo.dart';
import '../data/catalog_repo.dart';
import '../data/models.dart';
import '../widgets/app_button.dart';
import '../widgets/app_text_field.dart';
import '../widgets/async_view.dart';
import '../widgets/feedback.dart';
import '../widgets/layout.dart';
import '../widgets/states.dart';
import 'admin_widgets.dart';

class ShopTypesPage extends ConsumerWidget {
  const ShopTypesPage({super.key});

  void _changed(WidgetRef ref) {
    ref.invalidate(adminStoreTypesProvider);
    ref.invalidate(restaurantsProvider);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(adminStoreTypesProvider);
    final repo = ref.read(adminRepoProvider);
    return AdminPage(
      title: S.shopTypesTitle,
      onRefresh: () => ref.refresh(adminStoreTypesProvider.future),
      actions: [AppButton(label: S.addShopType, icon: AppIcons.add, onPressed: () => _edit(context, ref, null, 0))],
      children: [
        AsyncView(
          value: async,
          onRetry: () => ref.invalidate(adminStoreTypesProvider),
          loading: const AdminListSkeleton(),
          data: (list) => list.isEmpty
              ? EmptyState(
                  icon: AppIcons.category,
                  message: S.noShopTypes,
                  actionLabel: S.addShopType,
                  actionIcon: AppIcons.add,
                  onAction: () => _edit(context, ref, null, 0),
                )
              : FormWidth(
                  maxWidth: Sizes.readingMaxWidth,
                  child: Spaced(
                    gap: Space.m,
                    children: [
                      const IconText(icon: AppIcons.info, text: S.shopTypeActiveHelp),
                      for (var i = 0; i < list.length; i++)
                        AppCard(
                          onTap: () => _edit(context, ref, list[i], list.length),
                          semanticLabel: list[i].name,
                          padding: const EdgeInsets.fromLTRB(Space.l, Space.s, Space.s, Space.s),
                          child: AdminListRow(
                            leading: _TypeIcon(icon: list[i].icon),
                            content: Text(list[i].name, style: AppText.itemTitle),
                            controls: [
                              ReorderButtons(
                                onUp: i == 0
                                    ? null
                                    : () async {
                                        final ids = list.map((a) => a.id).toList();
                                        ids.insert(i - 1, ids.removeAt(i));
                                        await runSave(context, () => repo.reorder('store_types', ids));
                                        _changed(ref);
                                      },
                                onDown: i == list.length - 1
                                    ? null
                                    : () async {
                                        final ids = list.map((a) => a.id).toList();
                                        ids.insert(i + 1, ids.removeAt(i));
                                        await runSave(context, () => repo.reorder('store_types', ids));
                                        _changed(ref);
                                      },
                              ),
                              Tooltip(
                                message: S.active,
                                child: Switch(
                                  value: list[i].isActive,
                                  onChanged: (v) async {
                                    await runSave(context, () => repo.saveStoreType(list[i].id, {'is_active': v}));
                                    _changed(ref);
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

  Future<void> _edit(BuildContext context, WidgetRef ref, StoreType? t, int count) async {
    final saved = await AppDialog.show<bool>(
      context,
      title: t == null ? S.addShopType : S.editShopType,
      builder: (_) => _TypeForm(type: t, nextSort: count),
    );
    if (saved == true) _changed(ref);
  }
}

class _TypeIcon extends StatelessWidget {
  const _TypeIcon({required this.icon});
  final String icon;

  @override
  Widget build(BuildContext context) => Container(
    width: Sizes.touch,
    height: Sizes.touch,
    decoration: const BoxDecoration(color: AppColors.primaryContainer, borderRadius: Radii.inputAll),
    child: Icon(AppIcons.shopType(icon), color: AppColors.onPrimaryContainer),
  );
}

class _TypeForm extends ConsumerStatefulWidget {
  const _TypeForm({this.type, required this.nextSort});
  final StoreType? type;
  final int nextSort;

  @override
  ConsumerState<_TypeForm> createState() => _TypeFormState();
}

class _TypeFormState extends ConsumerState<_TypeForm> {
  late final _name = TextEditingController(text: widget.type?.name ?? '');
  late String _icon = widget.type?.icon ?? 'storefront';
  late bool _active = widget.type?.isActive ?? true;
  String? _nameErr;
  bool _busy = false;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final name = _name.text.trim();
    setState(() => _nameErr = name.isEmpty ? S.required : null);
    if (_nameErr != null) return;
    setState(() => _busy = true);
    final t = widget.type;
    if (t != null) {
      final now = await ref
          .read(adminRepoProvider)
          .current('store_types', t.id, StoreType.fromJson)
          .catchError((_) => null);
      if (!mounted) return;
      if (!await okToSaveOver(context, t.editFields, now?.editFields)) {
        setState(() => _busy = false);
        return;
      }
      if (!mounted) return;
    }
    try {
      await ref.read(adminRepoProvider).saveStoreType(widget.type?.id, {
        'name': name,
        'icon': _icon,
        'is_active': _active,
        if (widget.type == null) 'sort_order': widget.nextSort,
      });
      if (mounted) Navigator.of(context).pop(true);
    } on PostgrestException catch (e) {
      if (!mounted) return;
      if (e.code == '23505') {
        setState(() => _nameErr = S.nameTaken);
      } else {
        AppSnackbar.show(context, S.somethingWrong);
      }
    } catch (_) {
      if (mounted) AppSnackbar.show(context, S.somethingWrong);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _delete() async {
    final t = widget.type!;
    final yes = await AppDialog.confirm(
      context,
      title: S.deleteShopType,
      body: S.deleteShopTypeBody(t.name),
      confirmLabel: S.delete,
      destructive: true,
    );
    if (!yes || !mounted) return;
    try {
      await ref.read(adminRepoProvider).deleteStoreType(t.id);
      if (mounted) Navigator.of(context).pop(true);
    } on PostgrestException catch (e) {
      if (mounted) AppSnackbar.show(context, e.code == '23503' ? S.shopTypeInUse : S.somethingWrong);
    } catch (_) {
      if (mounted) AppSnackbar.show(context, S.somethingWrong);
    }
  }

  @override
  Widget build(BuildContext context) => Spaced(
    gap: Space.fieldToField,
    children: [
      AppTextField(
        label: S.shopTypeName,
        hint: S.shopTypeNameHint,
        controller: _name,
        error: _nameErr,
        maxLength: 40,
        textCapitalization: TextCapitalization.words,
      ),
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const FieldLabel(label: S.icon),
          const SizedBox(height: Space.s),
          Wrap(
            spacing: Space.s,
            runSpacing: Space.s,
            children: [
              for (final e in AppIcons.shopTypes.entries)
                Semantics(
                  selected: _icon == e.key,
                  button: true,
                  label: e.key.replaceAll('_', ' '),
                  excludeSemantics: true,
                  onTap: () => setState(() => _icon = e.key),
                  child: IconButton.outlined(
                    isSelected: _icon == e.key,
                    icon: Icon(e.value),
                    style: IconButton.styleFrom(
                      minimumSize: const Size(Sizes.touch, Sizes.touch),
                      backgroundColor: _icon == e.key ? AppColors.primaryContainer : null,
                      foregroundColor: _icon == e.key ? AppColors.onPrimaryContainer : AppColors.text,
                      side: BorderSide(color: _icon == e.key ? AppColors.primary : AppColors.divider),
                    ),
                    onPressed: () => setState(() => _icon = e.key),
                  ),
                ),
            ],
          ),
        ],
      ),
      SwitchRow(
        label: S.active,
        helper: S.shopTypeActiveHelp,
        value: _active,
        onChanged: (v) => setState(() => _active = v),
      ),
      Wrap(
        alignment: WrapAlignment.spaceBetween,
        spacing: Space.s,
        runSpacing: Space.s,
        children: [
          if (widget.type != null) AppButton.text(label: S.deleteShopType, icon: AppIcons.delete, onPressed: _delete),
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
