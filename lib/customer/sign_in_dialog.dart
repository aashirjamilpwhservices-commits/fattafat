import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../core/icons.dart';
import '../core/links.dart';
import '../core/strings.dart';
import '../core/tokens.dart';
import '../data/account_repo.dart';
import '../data/catalog_repo.dart';
import '../data/models.dart';
import '../data/order_repo.dart';
import '../widgets/app_button.dart';
import '../widgets/app_text_field.dart';
import '../widgets/feedback.dart';
import '../widgets/layout.dart';

/// Sign in on another device: enter the email, then the 6-digit code.
/// Returns true when signed in. The page behind keeps everything typed.
Future<bool> showSignInDialog(BuildContext context, {String? email}) async {
  final ok = await AppDialog.show<bool>(
    context,
    title: S.signIn,
    builder: (_) => _SignInFlow(email: email),
  );
  return ok ?? false;
}

class _SignInFlow extends ConsumerStatefulWidget {
  const _SignInFlow({this.email});
  final String? email;

  @override
  ConsumerState<_SignInFlow> createState() => _SignInFlowState();
}

class _SignInFlowState extends ConsumerState<_SignInFlow> {
  static const _resendAfter = 60;

  late final _email = TextEditingController(text: widget.email ?? '');
  final _code = TextEditingController();
  final _codeFocus = FocusNode();
  bool _codeStep = false;
  bool _busy = false;
  String? _error;
  bool _contact = false;
  int _wait = 0;
  Timer? _timer;

  @override
  void dispose() {
    _timer?.cancel();
    _email.dispose();
    _code.dispose();
    _codeFocus.dispose();
    super.dispose();
  }

  void _startTimer() {
    _timer?.cancel();
    setState(() => _wait = _resendAfter);
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return t.cancel();
      setState(() => _wait--);
      if (_wait <= 0) t.cancel();
    });
  }

  Future<void> _send({bool again = false}) async {
    final email = _email.text.trim();
    if (!isValidEmail(email)) {
      setState(() => _error = S.enterValidEmail);
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
      _contact = false;
    });
    try {
      await ref.read(accountProvider.notifier).sendCode(email);
      if (!mounted) return;
      setState(() => _codeStep = true);
      _code.clear();
      _startTimer();
      if (again) AppSnackbar.show(context, S.codeResent);
      WidgetsBinding.instance.addPostFrameCallback((_) => _codeFocus.requestFocus());
    } on AccountException {
      if (mounted) {
        setState(() {
          _error = S.codeSendFailed;
          _contact = true;
        });
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _verify() async {
    final code = _code.text.trim();
    if (code.length != 6) {
      setState(() => _error = S.enterCode);
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final account = ref.read(accountProvider.notifier);
      await account.verifyCode(_email.text, code);
      ref.invalidate(myOrdersProvider);
      // A new phone has no saved details yet: use the latest order's.
      final orders = await ref.read(myOrdersProvider.future).catchError((_) => const <Order>[]);
      account.fillDetailsFrom(orders.firstOrNull);
      if (!mounted) return;
      AppSnackbar.show(context, S.signedInDone);
      Navigator.of(context).pop(true);
    } on AccountException {
      if (mounted) setState(() => _error = S.codeWrong);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final phone = ref.watch(contactNumberProvider);
    final error = _error == null
        ? null
        : InfoBanner.error(
            text: _error!,
            icon: AppIcons.error,
            action: _contact
                ? Wrap(
                    spacing: Space.s,
                    children: [
                      AppButton.tonal(label: S.call, icon: AppIcons.call, onPressed: () => callNumber(phone)),
                      AppButton.tonal(
                        label: S.whatsapp,
                        icon: AppIcons.whatsapp,
                        onPressed: () => whatsappNumber(phone),
                      ),
                    ],
                  )
                : null,
          );

    if (!_codeStep) {
      return AutofillGroup(
        child: Spaced(
          gap: Space.l,
          children: [
            const Text(S.signInHelp, style: AppText.body),
            AppTextField(
              label: S.email,
              controller: _email,
              hint: S.emailHint,
              keyboardType: TextInputType.emailAddress,
              autofillHints: const [AutofillHints.email],
              textInputAction: TextInputAction.go,
              autofocus: true,
              maxLength: 254,
              onSubmitted: (_) => _send(),
            ),
            ?error,
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                AppButton.text(label: S.cancel, onPressed: () => Navigator.of(context).pop(false)),
                const SizedBox(width: Space.s),
                AppButton(label: S.sendCode, icon: AppIcons.mail, loading: _busy, onPressed: () => _send()),
              ],
            ),
          ],
        ),
      );
    }

    return AutofillGroup(
      child: Spaced(
        gap: Space.l,
        children: [
          Semantics(
            liveRegion: true,
            container: true,
            child: Text(S.codeSentTo(_email.text.trim().toLowerCase()), style: AppText.itemTitle),
          ),
          const Text(S.enterCode, style: AppText.body),
          AppTextField(
            label: S.codeLabel,
            controller: _code,
            focusNode: _codeFocus,
            keyboardType: TextInputType.number,
            autofillHints: const [AutofillHints.oneTimeCode],
            textInputAction: TextInputAction.done,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(6)],
            onChanged: (v) {
              if (v.length == 6 && !_busy) _verify();
            },
            onSubmitted: (_) => _verify(),
          ),
          ?error,
          Wrap(
            spacing: Space.s,
            runSpacing: Space.s,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              AppButton.text(
                label: _wait > 0 ? S.resendIn(_wait) : S.resendCode,
                onPressed: _wait > 0 || _busy ? null : () => _send(again: true),
              ),
              AppButton(label: S.signIn, icon: AppIcons.forward, loading: _busy, onPressed: _verify),
            ],
          ),
          Align(
            alignment: Alignment.centerLeft,
            child: AppButton.text(
              label: S.differentEmail,
              onPressed: _busy
                  ? null
                  : () => setState(() {
                      _codeStep = false;
                      _error = null;
                      _timer?.cancel();
                      _wait = 0;
                    }),
            ),
          ),
        ],
      ),
    );
  }
}
