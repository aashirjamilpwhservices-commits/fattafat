import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../core/admin_path.dart';
import '../core/csv_read.dart';
import '../core/file_io.dart';
import '../core/formatters.dart';
import '../core/icons.dart';
import '../core/strings.dart';
import '../core/tokens.dart';
import '../data/admin_repo.dart';
import '../data/models.dart';
import '../widgets/app_button.dart';
import '../widgets/feedback.dart';
import '../widgets/layout.dart';

/// Items from a file (v2.0 section 9), loaded only when opened: sample, upload, the preview from
/// import_items without saving, then save, with new items as drafts.
Future<void> showImportItems(
  BuildContext context, {
  required String shopId,
  required String shopName,
  required List<Category> categories,
}) {
  final phone = MediaQuery.sizeOf(context).width < Breakpoints.medium;
  final body = _ImportItems(shopId: shopId, shopName: shopName, categories: categories);
  return showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (context) => phone
        ? Dialog.fullscreen(child: SafeArea(child: body))
        : Dialog(
            insetPadding: const EdgeInsets.all(Space.xl),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: Sizes.importDialogWidth),
              child: body,
            ),
          ),
  );
}

enum _Stage { start, working, preview, saving, done }

enum _Filter { all, added, priced, same, mistakes }

class _ImportItems extends ConsumerStatefulWidget {
  const _ImportItems({required this.shopId, required this.shopName, required this.categories});
  final String shopId, shopName;
  final List<Category> categories;

  @override
  ConsumerState<_ImportItems> createState() => _ImportItemsState();
}

class _ImportItemsState extends ConsumerState<_ImportItems> {
  _Stage _stage = _Stage.start;
  _Filter _filter = _Filter.all;
  String? _problem;
  bool _excel = false;
  bool _publishing = false;
  List<CsvRow> _rows = const [];
  ImportResult? _check;
  ImportResult? _saved;

  late final _knownCategories = {for (final c in widget.categories) c.name.trim().toLowerCase()};

  void _sample() => downloadText('fattafat-items-sample.csv', csvSample());

  Future<void> _choose() async {
    final PickedFile? file;
    try {
      file = await pickFile(accept: '.csv,text/csv,.txt,.xlsx,.xls', maxBytes: csvMaxBytes);
    } catch (_) {
      return setState(() => _problem = S.fileNotText);
    }
    if (file == null || !mounted) return;
    setState(() {
      _problem = null;
      _excel = false;
      _stage = _Stage.working;
    });
    try {
      final lower = file.name.toLowerCase();
      if (lower.endsWith('.xlsx') || lower.endsWith('.xls')) throw const CsvReadException(CsvProblem.excel);
      if (file.bytes == null) throw const CsvReadException(CsvProblem.tooBig);
      _rows = readItemsCsv(file.bytes!, fileName: file.name);
    } on CsvReadException catch (e) {
      return setState(() {
        _stage = _Stage.start;
        _excel = e.problem == CsvProblem.excel;
        _problem = switch (e.problem) {
          CsvProblem.empty => S.fileEmpty,
          CsvProblem.tooBig => S.fileTooBig,
          CsvProblem.tooManyRows => S.fileTooManyRows,
          CsvProblem.excel => S.saveAsCsvFirst,
          CsvProblem.missingHeading => S.fileMissingHeading(e.heading ?? ''),
          CsvProblem.notText => S.fileNotText,
        };
      });
    }
    await _runCheck();
  }

  Future<void> _runCheck() async {
    setState(() {
      _stage = _Stage.working;
      _problem = null;
    });
    try {
      final res = await ref.read(adminRepoProvider).importItems(widget.shopId, [
        for (final r in _rows) r.values,
      ], apply: false);
      if (!mounted) return;
      setState(() {
        _check = res;
        _filter = _Filter.all;
        _stage = _Stage.preview;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _stage = _Stage.start;
        _problem = S.somethingWrong;
      });
    }
  }

  Future<void> _apply() async {
    setState(() {
      _stage = _Stage.saving;
      _problem = null;
    });
    try {
      final res = await ref.read(adminRepoProvider).importItems(widget.shopId, [
        for (final r in _rows) r.values,
      ], apply: true);
      if (!mounted) return;
      ref.invalidate(adminAllItemsProvider);
      setState(() {
        _saved = res;
        _stage = _Stage.done;
      });
    } catch (_) {
      if (!mounted) return;
      // What was read stays, so Try again needs no new file.
      setState(() {
        _stage = _Stage.preview;
        _problem = S.somethingWrong;
      });
    }
  }

  Future<void> _publishAll() async {
    final ids = _saved?.newIds ?? const <String>[];
    setState(() => _publishing = true);
    try {
      final n = await ref.read(adminRepoProvider).publishItems(ids);
      if (!mounted) return;
      ref.invalidate(adminAllItemsProvider);
      AppSnackbar.show(context, S.itemsPublished(n));
      Navigator.of(context).pop();
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _publishing = false;
        _problem = S.somethingWrong;
      });
    }
  }

  void _checkFirst() {
    final router = GoRouter.of(context);
    Navigator.of(context).pop();
    router.go(Uri(path: '$adminRoot/items', queryParameters: {'shop': widget.shopId, 'avail': 'draft'}).toString());
  }

  /// The wrong rows as they were in the file, with the reason, to fix and upload again.
  void _downloadMistakes() {
    final check = _check;
    if (check == null) return;
    final out = <List<String>>[
      [...csvRequired, ...csvOptional, S.mistakeHeading],
    ];
    for (final r in check.rows) {
      if (!r.isError || r.index < 1 || r.index > _rows.length) continue;
      final v = _rows[r.index - 1].values;
      out.add([
        for (final h in [...csvRequired, ...csvOptional]) v[h] ?? '',
        S.importErr(r.error ?? ''),
      ]);
    }
    downloadText('fattafat-items-mistakes.csv', writeCsv(out));
  }

  bool _newCategory(ImportRow r) => !_knownCategories.contains(r.category.trim().toLowerCase());

  @override
  Widget build(BuildContext context) {
    final busy = _stage == _Stage.working || _stage == _Stage.saving;
    final header = Padding(
      padding: const EdgeInsets.fromLTRB(Space.xl, Space.l, Space.s, Space.s),
      child: Row(
        children: [
          Expanded(
            child: Semantics(header: true, child: Text(S.addFromFileFor(widget.shopName), style: AppText.title)),
          ),
          if (_stage == _Stage.preview || _stage == _Stage.saving) ...[
            AppButton(
              label: S.importButton(_check?.added ?? 0, _check?.priced ?? 0),
              loading: _stage == _Stage.saving,
              onPressed: (_check?.added ?? 0) + (_check?.priced ?? 0) == 0 ? null : _apply,
            ),
            const SizedBox(width: Space.s),
          ],
          AppIconButton(
            icon: AppIcons.close,
            label: S.close,
            onPressed: busy || _publishing ? null : () => Navigator.of(context).pop(),
          ),
        ],
      ),
    );
    final body = switch (_stage) {
      _Stage.start => _start(),
      _Stage.working => _working(_rows.isEmpty ? S.readingFile : S.checkingFile),
      _Stage.preview || _Stage.saving => _preview(),
      _Stage.done => _done(),
    };
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        header,
        const Divider(),
        Flexible(child: body),
      ],
    );
  }

  Widget _working(String text) => Padding(
    padding: const EdgeInsets.all(Space.xxl),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const CircularProgressIndicator(),
        const SizedBox(height: Space.l),
        Text(text, style: AppText.body),
      ],
    ),
  );

  Widget _problemBanner() => _excel
      ? InfoBanner.warning(text: '${S.saveAsCsvFirst}\n${S.saveAsCsvSteps}', icon: AppIcons.info)
      : InfoBanner.error(text: _problem!, icon: AppIcons.error);

  Widget _start() => SingleChildScrollView(
    padding: const EdgeInsets.all(Space.xl),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(S.fileHelp, style: AppText.body),
        const SizedBox(height: Space.l),
        Wrap(
          spacing: Space.m,
          runSpacing: Space.m,
          children: [
            AppButton(
              label: _problem == null ? S.chooseCsv : S.chooseAnotherFile,
              icon: AppIcons.upload,
              onPressed: _choose,
            ),
            AppButton.outlined(label: S.downloadSample, icon: AppIcons.download, onPressed: _sample),
          ],
        ),
        if (_problem != null) ...[const SizedBox(height: Space.l), _problemBanner()],
      ],
    ),
  );

  Widget _preview() {
    final check = _check!;
    bool keep(ImportRow r) => switch (_filter) {
      _Filter.all => true,
      _Filter.added => r.action == 'new',
      _Filter.priced => r.action == 'price',
      _Filter.same => r.action == 'same',
      _Filter.mistakes => r.isError,
    };
    final rows = check.rows.where(keep).toList();
    final wide = MediaQuery.sizeOf(context).width >= Breakpoints.medium;
    Widget chip(_Filter f, String label) => ChoiceChip(
      label: Text(label),
      selected: _filter == f,
      showCheckmark: false,
      onSelected: (_) => setState(() => _filter = f),
    );
    return CustomScrollView(
      shrinkWrap: true,
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(Space.xl, Space.l, Space.xl, Space.s),
          sliver: SliverToBoxAdapter(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (_problem != null) ...[_problemBanner(), const SizedBox(height: Space.m)],
                Wrap(
                  spacing: Space.s,
                  runSpacing: Space.s,
                  children: [
                    chip(_Filter.all, S.importAll(check.rows.length)),
                    chip(_Filter.added, S.importNew(check.added)),
                    chip(_Filter.priced, S.importNewPrice(check.priced)),
                    chip(_Filter.same, S.importSame(check.same)),
                    chip(_Filter.mistakes, S.importMistakes(check.errors)),
                  ],
                ),
                if (check.errors > 0) ...[
                  const SizedBox(height: Space.m),
                  Wrap(
                    spacing: Space.m,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(S.mistakesSkipped(check.errors), style: AppText.bodySmall),
                      AppButton.text(
                        label: S.downloadMistakes,
                        icon: AppIcons.download,
                        size: AppButtonSize.small,
                        onPressed: _downloadMistakes,
                      ),
                    ],
                  ),
                ],
                const SizedBox(height: Space.m),
                if (wide) _HeadRow(),
              ],
            ),
          ),
        ),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(Space.xl, 0, Space.xl, Space.xl),
          sliver: SliverList.separated(
            itemCount: rows.length,
            separatorBuilder: (_, _) => const Divider(height: 1),
            itemBuilder: (context, i) {
              final r = rows[i];
              final line = r.index >= 1 && r.index <= _rows.length ? _rows[r.index - 1].row : r.index + 1;
              return _ResultRow(row: r, line: line, wide: wide, newCategory: _newCategory(r));
            },
          ),
        ),
      ],
    );
  }

  Widget _done() {
    final saved = _saved!;
    return SingleChildScrollView(
      padding: const EdgeInsets.all(Space.xl),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Icon(AppIcons.checkCircle, color: AppColors.deliveredFg),
              const SizedBox(width: Space.m),
              Expanded(
                child: Text(saved.added > 0 ? S.savedAsDrafts(saved.added) : S.importNothingNew, style: AppText.title),
              ),
            ],
          ),
          if (saved.priced > 0) ...[const SizedBox(height: Space.s), Text(S.pricesChanged(saved.priced))],
          if (saved.errors > 0) ...[
            const SizedBox(height: Space.s),
            Text(S.mistakesSkipped(saved.errors), style: AppText.bodySmall),
          ],
          if (_problem != null) ...[const SizedBox(height: Space.l), _problemBanner()],
          const SizedBox(height: Space.xl),
          Wrap(
            spacing: Space.m,
            runSpacing: Space.m,
            children: [
              if (saved.newIds.isNotEmpty) ...[
                AppButton(label: S.publishAll, loading: _publishing, onPressed: _publishAll),
                AppButton.outlined(label: S.checkThemFirst, onPressed: _publishing ? null : _checkFirst),
              ] else
                AppButton(label: S.done, onPressed: () => Navigator.of(context).pop()),
            ],
          ),
        ],
      ),
    );
  }
}

const _rowFlex = [1, 3, 4, 3, 5];

class _HeadRow extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    const heads = [S.colRow, S.colCategory, S.colItem, S.colPrice, S.colWhatHappens];
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: Space.m, vertical: Space.s),
      child: Row(
        children: [
          for (var i = 0; i < heads.length; i++)
            Expanded(
              flex: _rowFlex[i],
              child: Text(heads[i], style: AppText.bodySmall),
            ),
        ],
      ),
    );
  }
}

/// One row of the preview: wrong rows are red, each with its own sentence.
class _ResultRow extends StatelessWidget {
  const _ResultRow({required this.row, required this.line, required this.wide, required this.newCategory});
  final ImportRow row;
  final int line;
  final bool wide;
  final bool newCategory;

  @override
  Widget build(BuildContext context) {
    final r = row;
    final price = r.price == null
        ? const SizedBox.shrink()
        : Text.rich(
            TextSpan(
              children: [
                TextSpan(text: formatPrice(r.price!)),
                if (r.action == 'price' && r.oldPrice != null) ...[
                  const TextSpan(text: ' '),
                  TextSpan(
                    text: formatPrice(r.oldPrice!),
                    style: AppText.bodySmall.copyWith(decoration: TextDecoration.lineThrough),
                  ),
                ],
              ],
            ),
            style: AppText.tabular(AppText.body),
          );
    final what = switch (r.action) {
      'price' => const _Tag(S.actNewPrice, AppColors.confirmedBg, AppColors.confirmedFg),
      'new' when newCategory => const _Tag(S.actNewCategory, AppColors.deliveredBg, AppColors.deliveredFg),
      'new' => const _Tag(S.actNewDraft, AppColors.deliveredBg, AppColors.deliveredFg),
      'same' => const Text(S.actSame, style: AppText.body),
      _ => Text(S.importErr(r.error ?? ''), style: AppText.body.copyWith(color: AppColors.primary)),
    };
    final cells = <Widget>[
      Text('$line', style: AppText.tabular(AppText.body)),
      Text(r.category, style: AppText.body),
      Text(r.name, style: AppText.body),
      price,
      Align(alignment: Alignment.centerLeft, child: what),
    ];
    return Container(
      color: r.isError ? AppColors.primaryContainer : null,
      padding: const EdgeInsets.symmetric(horizontal: Space.m, vertical: Space.m),
      child: wide
          ? Row(
              children: [for (var i = 0; i < cells.length; i++) Expanded(flex: _rowFlex[i], child: cells[i])],
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  [S.rowNumber(line), r.category, r.name].where((s) => s.isNotEmpty).join(' · '),
                  style: AppText.label,
                ),
                const SizedBox(height: Space.xs),
                price,
                const SizedBox(height: Space.xs),
                what,
              ],
            ),
    );
  }
}

class _Tag extends StatelessWidget {
  const _Tag(this.text, this.bg, this.fg);
  final String text;
  final Color bg, fg;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: Space.m, vertical: Space.xs),
    decoration: BoxDecoration(color: bg, borderRadius: Radii.pillAll),
    child: Text(text, style: AppText.label.copyWith(color: fg)),
  );
}
