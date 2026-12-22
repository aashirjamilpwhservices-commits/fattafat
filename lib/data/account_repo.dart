import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/supa.dart';
import 'cart.dart';
import 'location_repo.dart';
import 'models.dart';

/// Email check used before calling the server, which checks again.
bool isValidEmail(String v) {
  final e = v.trim();
  return e.length <= 254 && RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(e);
}

/// What this browser knows about the customer's account. Customers use only an
/// email and a 6-digit code, never a password.
class Account {
  const Account({
    this.email,
    this.signedIn = false,
    this.hasOrdered = false,
    this.withEmail = false,
    this.emailPending = false,
  });

  /// The email typed at checkout or used to sign in, lower case.
  final String? email;

  /// Signed in with the code on this browser.
  final bool signedIn;

  /// This browser has placed an order (shows My account in the top bar).
  final bool hasOrdered;

  /// The "With email" chip was chosen last time.
  final bool withEmail;

  /// The email couldn't be saved to the orders yet.
  final bool emailPending;

  bool get showAccount => signedIn || hasOrdered;
}

/// Problems the account steps report to the screen.
class AccountException implements Exception {
  const AccountException(this.code);

  /// BAD_EMAIL, SEND_FAILED, BAD_CODE or SAVE_FAILED.
  final String code;
}

class AccountNotifier extends Notifier<Account> {
  static const _emailKey = 'ff_account_email';
  static const _withEmailKey = 'ff_with_email';
  static const _orderedKey = 'ff_has_ordered';
  static const _pendingKey = 'ff_email_pending';

  @override
  Account build() {
    final sub = supa.auth.onAuthStateChange.listen((s) {
      if (s.event == AuthChangeEvent.signedIn ||
          s.event == AuthChangeEvent.signedOut ||
          s.event == AuthChangeEvent.userUpdated) {
        state = _read();
      }
    });
    ref.onDispose(sub.cancel);
    return _read();
  }

  /// A customer signed in with the code: a real email session that isn't the admin.
  static String? signedInEmail() {
    final u = supa.auth.currentUser;
    if (u == null || u.isAnonymous || isAdminSession) return null;
    final e = u.email?.trim().toLowerCase();
    return (e == null || e.isEmpty) ? null : e;
  }

  Account _read() {
    final signed = signedInEmail();
    return Account(
      email: signed ?? prefs.getString(_emailKey),
      signedIn: signed != null,
      hasOrdered: prefs.getBool(_orderedKey) ?? false,
      withEmail: signed != null || (prefs.getBool(_withEmailKey) ?? false),
      emailPending: prefs.getBool(_pendingKey) ?? false,
    );
  }

  void _refresh() => state = _read();

  /// Remembers the checkout choice so the same chip is chosen next time.
  Future<void> rememberChoice({required bool withEmail, String? email}) async {
    await prefs.setBool(_withEmailKey, withEmail);
    final e = email?.trim().toLowerCase();
    if (withEmail && e != null && isValidEmail(e)) await prefs.setString(_emailKey, e);
    _refresh();
  }

  /// Marks that this browser ordered, then attaches [email] to all of this
  /// browser's orders. Returns false if saving the email failed; the order
  /// still stands and "Add your email" is offered.
  Future<bool> afterOrder({String? email}) async {
    await prefs.setBool(_orderedKey, true);
    _refresh();
    final e = email?.trim().toLowerCase();
    if (e == null || e.isEmpty) return true;
    final ok = await _saveWithRetry(e);
    _refresh();
    return ok;
  }

  /// A guest adds an email later (Order confirmed or My account).
  Future<void> addEmail(String email) async {
    final e = email.trim().toLowerCase();
    if (!isValidEmail(e)) throw const AccountException('BAD_EMAIL');
    await prefs.setBool(_withEmailKey, true);
    await prefs.setString(_emailKey, e);
    final ok = await _saveWithRetry(e);
    _refresh();
    if (!ok) throw const AccountException('SAVE_FAILED');
  }

  Future<bool> _saveWithRetry(String email) async {
    await prefs.setString(_emailKey, email);
    for (var i = 0; i < 3; i++) {
      try {
        await supa.rpc('save_account_email', params: {'p_email': email});
        await prefs.remove(_pendingKey);
        return true;
      } on PostgrestException catch (e) {
        // A bad email or an admin session won't get better by retrying.
        if (e.message.contains('BAD_EMAIL') || e.message.contains('NOT_ALLOWED')) break;
      } catch (_) {
        // Network: wait a moment and try again quietly.
      }
      await Future<void>.delayed(Duration(milliseconds: 800 * (i + 1)));
    }
    await prefs.setBool(_pendingKey, true);
    return false;
  }

  /// Step 1 of signing in: email a 6-digit code. Always says it was sent,
  /// whether or not the email has orders.
  Future<void> sendCode(String email) async {
    final e = email.trim().toLowerCase();
    if (!isValidEmail(e)) throw const AccountException('BAD_EMAIL');
    try {
      await supa.auth.signInWithOtp(email: e, shouldCreateUser: true);
    } catch (_) {
      throw const AccountException('SEND_FAILED');
    }
  }

  /// Step 2: check the code. Guest orders on this browser are attached to the
  /// same email first, so they aren't left behind.
  Future<void> verifyCode(String email, String code) async {
    final e = email.trim().toLowerCase();
    final user = supa.auth.currentUser;
    if (user != null && user.isAnonymous && (prefs.getBool(_orderedKey) ?? false)) {
      try {
        await supa.rpc('save_account_email', params: {'p_email': e});
      } catch (_) {
        // Not fatal: sign in still goes ahead.
      }
    }
    try {
      await supa.auth.verifyOTP(email: e, token: code.trim(), type: OtpType.email);
    } on AuthException {
      throw const AccountException('BAD_CODE');
    }
    await prefs.setString(_emailKey, e);
    await prefs.setBool(_withEmailKey, true);
    await prefs.remove(_pendingKey);
    _refresh();
  }

  /// Fills the next order's details from the latest order, on a browser that
  /// has none saved yet (a new phone after signing in).
  void fillDetailsFrom(Order? latest) {
    if (latest == null) return;
    final saved = SavedDetails.load();
    if (saved.name.isNotEmpty || saved.phone.isNotEmpty) return;
    SavedDetails(
      name: latest.customerName,
      phone: latest.customerPhone,
      address: latest.address,
      landmark: latest.landmark ?? '',
    ).save();
    if (ref.read(deliveryLocationProvider) == null && latest.lat != null && latest.lng != null) {
      ref
          .read(deliveryLocationProvider.notifier)
          .set(DeliveryLocation(lat: latest.lat!, lng: latest.lng!, areaName: latest.areaName, line: latest.address));
    }
  }

  /// Signs out and clears personal details from this browser. The next order
  /// starts a new guest.
  Future<void> signOut() async {
    try {
      await supa.auth.signOut();
    } catch (_) {
      // Clear the browser even if the server can't be reached.
    }
    for (final k in [_emailKey, _withEmailKey, _orderedKey, _pendingKey, SavedDetails.key]) {
      await prefs.remove(k);
    }
    ref.read(deliveryLocationProvider.notifier).set(null);
    _refresh();
  }
}

final accountProvider = NotifierProvider<AccountNotifier, Account>(AccountNotifier.new);
