import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../core/formatters.dart';
import '../core/strings.dart';
import 'app_text_field.dart';

/// Keeps only what [phoneDigits] allows, with the cursor after the same digit.
class PhoneInputFormatter extends TextInputFormatter {
  const PhoneInputFormatter();

  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
    final text = phoneDigits(newValue.text);
    if (text == newValue.text) return newValue;
    // Digits before the cursor, counted the same way, keep the cursor in place.
    final cut = newValue.selection.baseOffset.clamp(0, newValue.text.length);
    final before = phoneDigits(newValue.text.substring(0, cut)).length;
    final at = text.length == 11 && cut >= newValue.text.length ? 11 : before.clamp(0, text.length);
    return TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: at),
    );
  }
}

/// The one field for every phone number: digits only, exactly 11, starting with 03.
///
/// The message shows when the field is left or [error] comes from Save, and
/// disappears as soon as the number is right.
class PhoneField extends StatefulWidget {
  const PhoneField({
    super.key,
    required this.label,
    required this.controller,
    this.focusNode,
    this.error,
    this.helper,
    this.optional = false,
    this.textInputAction = TextInputAction.next,
    this.onChanged,
    this.onSubmitted,
    this.autofill = true,
  });

  final String label;
  final TextEditingController controller;
  final FocusNode? focusNode;

  /// A message from Save. Hidden again as soon as the number is right.
  final String? error;
  final String? helper;
  final bool optional;
  final TextInputAction textInputAction;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final bool autofill;

  @override
  State<PhoneField> createState() => _PhoneFieldState();
}

class _PhoneFieldState extends State<PhoneField> {
  FocusNode? _own;
  FocusNode get _focus => widget.focusNode ?? (_own ??= FocusNode());
  String? _shown;
  bool _wasFocused = false;

  @override
  void initState() {
    super.initState();
    _focus.addListener(_focusChanged);
    // A saved or autofilled value may still hold spaces or +92.
    final clean = phoneDigits(widget.controller.text);
    if (clean != widget.controller.text) widget.controller.text = clean;
  }

  @override
  void didUpdateWidget(PhoneField old) {
    super.didUpdateWidget(old);
    if (old.focusNode != widget.focusNode) {
      (old.focusNode ?? _own)?.removeListener(_focusChanged);
      _focus.addListener(_focusChanged);
    }
  }

  @override
  void dispose() {
    _focus.removeListener(_focusChanged);
    _own?.dispose();
    super.dispose();
  }

  void _focusChanged() {
    if (_focus.hasFocus) {
      _wasFocused = true;
    } else if (_wasFocused && mounted) {
      final text = widget.controller.text;
      // An empty required field is only marked by Save, not by passing through it.
      setState(() => _shown = text.isEmpty ? null : phoneError(text, optional: widget.optional));
    }
  }

  @override
  Widget build(BuildContext context) {
    final current = phoneError(widget.controller.text, optional: widget.optional);
    final error = current == null ? null : (_shown ?? (widget.error == null ? null : current));
    return AppTextField(
      label: widget.label,
      controller: widget.controller,
      focusNode: _focus,
      error: error,
      helper: widget.helper,
      optional: widget.optional,
      hint: S.phoneHint,
      keyboardType: TextInputType.phone,
      autofillHints: widget.autofill ? const [AutofillHints.telephoneNumber] : null,
      inputFormatters: const [PhoneInputFormatter()],
      textInputAction: widget.textInputAction,
      onSubmitted: widget.onSubmitted,
      onChanged: (v) {
        // Show the new message, or none, while typing once a message is showing.
        if (_shown != null) _shown = phoneError(v, optional: widget.optional);
        setState(() {});
        widget.onChanged?.call(v);
      },
    );
  }
}
