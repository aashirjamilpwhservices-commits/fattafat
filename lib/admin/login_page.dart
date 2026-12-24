import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/admin_path.dart';
import '../core/icons.dart';
import '../core/strings.dart';
import '../core/tone.dart';
import '../core/supa.dart';
import '../core/tokens.dart';
import '../data/admin_repo.dart';
import '../data/cart.dart' show prefs;
import '../widgets/app_button.dart';
import '../widgets/app_text_field.dart';
import '../widgets/layout.dart';
import '../widgets/logo.dart';

class AdminLoginPage extends ConsumerStatefulWidget {
  const AdminLoginPage({super.key, this.from});
  final String? from;

  @override
  ConsumerState<AdminLoginPage> createState() => _AdminLoginPageState();
}

class _AdminLoginPageState extends ConsumerState<AdminLoginPage> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _emailFocus = FocusNode();
  final _passwordFocus = FocusNode();
  bool _show = false;
  bool _busy = false;
  String? _emailError;
  String? _passwordError;
  String? _error;
  Timer? _tick;

  // After 5 wrong passwords in a row the next try waits 1 minute. Kept in
  // the browser so a refresh doesn't skip it; Supabase's own limits stay on.
  static const _failsKey = 'ff_admin_fails';
  static const _waitKey = 'ff_admin_wait_until';
  static const _maxFails = 5;
  static const _wait = Duration(minutes: 1);

  int get _secondsLeft {
    final until = prefs.getInt(_waitKey) ?? 0;
    final ms = until - DateTime.now().millisecondsSinceEpoch;
    return ms <= 0 ? 0 : (ms / 1000).ceil();
  }

  void _startTick() {
    _tick?.cancel();
    if (_secondsLeft == 0) return;
    _tick = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return t.cancel();
      setState(() {});
      if (_secondsLeft == 0) {
        t.cancel();
        prefs.remove(_waitKey);
      }
    });
  }

  void _wrongPassword() {
    final fails = (prefs.getInt(_failsKey) ?? 0) + 1;
    if (fails >= _maxFails) {
      prefs.setInt(_failsKey, 0);
      prefs.setInt(_waitKey, DateTime.now().add(_wait).millisecondsSinceEpoch);
      _startTick();
    } else {
      prefs.setInt(_failsKey, fails);
    }
  }

  @override
  void initState() {
    super.initState();
    // Typing or tapping Sign in already turns on the order sound.
    Tone.instance.unlockOnTaps();
    _startTick();
  }

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    _emailFocus.dispose();
    _passwordFocus.dispose();
    _tick?.cancel();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_secondsLeft > 0) return;
    setState(() {
      _emailError = _email.text.trim().isEmpty ? S.enterEmail : null;
      _passwordError = _password.text.isEmpty ? S.enterPassword : null;
      _error = null;
    });
    if (_emailError != null) return _emailFocus.requestFocus();
    if (_passwordError != null) return _passwordFocus.requestFocus();
    setState(() => _busy = true);
    try {
      await ref.read(adminRepoProvider).signIn(_email.text, _password.text);
      if (!isAdminSession) {
        await ref.read(adminRepoProvider).signOut();
        setState(() => _error = S.notAdmin);
      } else if (mounted) {
        prefs.remove(_failsKey);
        final from = widget.from;
        // Only back to a page of the panel, never to another site.
        context.go(from != null && isAdminPath(Uri.tryParse(from)?.path ?? '') ? from : adminRoot);
      }
    } on AuthException catch (e) {
      final wrong = e.code == 'invalid_credentials' || e.statusCode == '400';
      if (wrong) _wrongPassword();
      setState(() => _error = wrong ? S.signInFailed : S.somethingWrong);
    } catch (_) {
      setState(() => _error = S.somethingWrong);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: EdgeInsets.all(Space.pageMargin(MediaQuery.sizeOf(context).width)),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: Sizes.formMaxWidth),
              child: AutofillGroup(
                child: Spaced(
                  gap: Space.fieldToField,
                  children: [
                    const Align(alignment: Alignment.centerLeft, child: Wordmark()),
                    const SizedBox(height: Space.s),
                    const PageTitle(title: S.signIn, subtitle: S.adminTitle),
                    if (_secondsLeft > 0)
                      InfoBanner.error(text: S.tooManyTries(_secondsLeft), icon: AppIcons.timer)
                    else if (_error != null)
                      InfoBanner.error(text: _error!, icon: AppIcons.error),
                    AppTextField(
                      label: S.email,
                      controller: _email,
                      focusNode: _emailFocus,
                      error: _emailError,
                      keyboardType: TextInputType.emailAddress,
                      autofillHints: const [AutofillHints.email, AutofillHints.username],
                      textInputAction: TextInputAction.next,
                      onSubmitted: (_) => _passwordFocus.requestFocus(),
                    ),
                    AppTextField(
                      label: S.password,
                      controller: _password,
                      focusNode: _passwordFocus,
                      error: _passwordError,
                      obscureText: !_show,
                      autofillHints: const [AutofillHints.password],
                      textInputAction: TextInputAction.done,
                      onSubmitted: (_) => _submit(),
                      suffix: AppIconButton(
                        icon: _show ? AppIcons.visibilityOff : AppIcons.visibility,
                        label: _show ? S.hidePassword : S.showPassword,
                        onPressed: () => setState(() => _show = !_show),
                      ),
                    ),
                    const SizedBox(height: Space.s),
                    AppButton(
                      label: S.signIn,
                      large: true,
                      expand: true,
                      loading: _busy,
                      onPressed: _secondsLeft > 0 ? null : _submit,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
