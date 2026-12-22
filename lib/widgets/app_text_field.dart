import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../core/strings.dart';
import '../core/tokens.dart';

/// Label always visible above the field, helper or error below.
class AppTextField extends StatelessWidget {
  const AppTextField({
    super.key,
    required this.label,
    this.controller,
    this.focusNode,
    this.hint,
    this.helper,
    this.error,
    this.optional = false,
    this.keyboardType,
    this.textInputAction,
    this.autofillHints,
    this.maxLines = 1,
    this.minLines,
    this.maxLength,
    this.obscureText = false,
    this.onChanged,
    this.onSubmitted,
    this.onEditingComplete,
    this.inputFormatters,
    this.suffix,
    this.prefixText,
    this.enabled = true,
    this.autofocus = false,
    this.textCapitalization = TextCapitalization.none,
  });

  final String label;
  final TextEditingController? controller;
  final FocusNode? focusNode;
  final String? hint;
  final String? helper;
  final String? error;
  final bool optional;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final Iterable<String>? autofillHints;
  final int maxLines;
  final int? minLines;
  final int? maxLength;
  final bool obscureText;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final VoidCallback? onEditingComplete;
  final List<TextInputFormatter>? inputFormatters;
  final Widget? suffix;
  final String? prefixText;
  final bool enabled;
  final bool autofocus;
  final TextCapitalization textCapitalization;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        ExcludeSemantics(
          child: FieldLabel(label: label, optional: optional),
        ),
        const SizedBox(height: Space.s),
        // Its own node, so text next to the field isn't read as part of its label.
        Semantics(
          container: true,
          label: optional ? '$label (${S.optional})' : label,
          child: TextField(
            controller: controller,
            focusNode: focusNode,
            keyboardType: keyboardType,
            textInputAction: textInputAction,
            autofillHints: autofillHints,
            maxLines: obscureText ? 1 : maxLines,
            minLines: minLines,
            maxLength: maxLength,
            maxLengthEnforcement: MaxLengthEnforcement.enforced,
            obscureText: obscureText,
            onChanged: onChanged,
            onSubmitted: onSubmitted,
            onEditingComplete: onEditingComplete,
            inputFormatters: inputFormatters,
            enabled: enabled,
            autofocus: autofocus,
            textCapitalization: textCapitalization,
            style: AppText.body,
            scrollPadding: const EdgeInsets.all(Space.xxxl * 2),
            decoration: InputDecoration(
              hintText: hint,
              helperText: error == null ? helper : null,
              errorText: error,
              suffixIcon: suffix,
              prefixText: prefixText,
              counterText: '',
            ),
          ),
        ),
      ],
    );
  }
}

class FieldLabel extends StatelessWidget {
  const FieldLabel({super.key, required this.label, this.optional = false});
  final String label;
  final bool optional;

  @override
  Widget build(BuildContext context) => Text.rich(
    TextSpan(
      children: [
        TextSpan(text: label),
        if (optional) TextSpan(text: ' (${S.optional})', style: AppText.bodySmall),
      ],
    ),
    style: AppText.label,
  );
}

/// Dropdown with the same label-above layout.
class AppDropdown<T> extends StatelessWidget {
  const AppDropdown({
    super.key,
    required this.label,
    required this.items,
    required this.value,
    required this.onChanged,
    this.hint,
    this.error,
    this.helper,
    this.focusNode,
  });

  final String label;
  final List<DropdownMenuItem<T>> items;
  final T? value;
  final ValueChanged<T?>? onChanged;
  final String? hint;
  final String? error;
  final String? helper;
  final FocusNode? focusNode;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    mainAxisSize: MainAxisSize.min,
    children: [
      ExcludeSemantics(child: FieldLabel(label: label)),
      const SizedBox(height: Space.s),
      MergeSemantics(
        child: Semantics(
          label: label,
          child: DropdownButtonFormField<T>(
            // Rebuild when the value is changed from outside.
            key: ValueKey(value),
            items: items,
            initialValue: value,
            onChanged: onChanged,
            focusNode: focusNode,
            isExpanded: true,
            style: AppText.body,
            borderRadius: Radii.inputAll,
            dropdownColor: AppColors.surface,
            decoration: InputDecoration(hintText: hint, errorText: error, helperText: error == null ? helper : null),
          ),
        ),
      ),
    ],
  );
}

/// A labelled switch row with optional helper text.
class SwitchRow extends StatelessWidget {
  const SwitchRow({super.key, required this.label, required this.value, required this.onChanged, this.helper});

  final String label;
  final String? helper;
  final bool value;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: InkWell(
      borderRadius: Radii.inputAll,
      onTap: onChanged == null ? null : () => onChanged!(!value),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: Sizes.touch),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(label, style: AppText.itemTitle),
                  if (helper != null) Text(helper!, style: AppText.bodySmall),
                ],
              ),
            ),
            const SizedBox(width: Space.m),
            Switch(value: value, onChanged: onChanged),
          ],
        ),
      ),
    ),
  );
}
