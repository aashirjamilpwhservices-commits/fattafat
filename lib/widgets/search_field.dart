import 'package:material_ui/material_ui.dart';

import '../core/icons.dart';
import '../core/strings.dart';
import '../core/tokens.dart';

/// The Home search: its words inside ("Search shops and items"), a search
/// symbol at the left, a soft surfaceDim fill, 28 px corners and no dark
/// border until it has focus. The label stays for screen readers.
class SearchField extends StatelessWidget {
  const SearchField({super.key, required this.controller, required this.hint, required this.onChanged});
  final TextEditingController controller;
  final String hint;
  final ValueChanged<String> onChanged;

  static const _shape = BorderRadius.all(Radius.circular(Radii.search));

  @override
  Widget build(BuildContext context) => Semantics(
    label: hint,
    textField: true,
    child: TextField(
      controller: controller,
      onChanged: onChanged,
      textInputAction: TextInputAction.search,
      style: AppText.body,
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: AppText.body.copyWith(color: AppColors.textMuted),
        filled: true,
        fillColor: AppColors.surfaceDim,
        isDense: true,
        constraints: const BoxConstraints(minHeight: Sizes.field),
        contentPadding: const EdgeInsets.symmetric(vertical: Space.m),
        prefixIcon: const Icon(AppIcons.search, color: AppColors.textMuted),
        suffixIcon: ListenableBuilder(
          listenable: controller,
          builder: (context, _) => controller.text.isEmpty
              ? const SizedBox.shrink()
              : IconButton(
                  tooltip: S.clearSearch,
                  icon: const Icon(AppIcons.close),
                  onPressed: () {
                    controller.clear();
                    onChanged('');
                  },
                ),
        ),
        border: const OutlineInputBorder(borderRadius: _shape, borderSide: BorderSide.none),
        enabledBorder: const OutlineInputBorder(borderRadius: _shape, borderSide: BorderSide.none),
        focusedBorder: const OutlineInputBorder(
          borderRadius: _shape,
          borderSide: BorderSide(color: AppColors.primary, width: 2),
        ),
      ),
    ),
  );
}
