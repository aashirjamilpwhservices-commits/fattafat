import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/supa.dart';
import 'cart.dart' show prefs;

/// The rider's private link (v2.0 section 7). Needs no sign-in: only `rider_job` and `rider_step`
/// with the token, and the receipt upload the database allows for that link's upload key.
class RiderRepo {
  const RiderRepo();

  /// The job as rider_job returns it: state invalid, done, cancelled or active.
  Future<Map<String, dynamic>> job(String token) async {
    final res = await supa.rpc('rider_job', params: {'p_token': token});
    return Map<String, dynamic>.from(res as Map);
  }

  /// One step: picked, not_picked, bought or delivered. Doing a step twice is safe. Returns the
  /// job after it. Throws [RiderStepException] with the database's code when refused.
  Future<Map<String, dynamic>> step(String token, PendingStep s) async {
    try {
      final res = await supa.rpc(
        'rider_step',
        params: {
          'p_token': token,
          'p_step': s.step,
          'p_store_id': s.storeId,
          'p_amount': s.amount,
          'p_receipt': s.receipt,
        },
      );
      return Map<String, dynamic>.from(res as Map);
    } on PostgrestException catch (e) {
      const codes = [
        'LINK_INVALID',
        'LINK_CLOSED',
        'NOT_FOUND',
        'BAD_RECEIPT',
        'PICK_UP_FIRST',
        'BAD_STEP',
        'BAD_AMOUNT',
        'OVER_LIMIT',
        'ADVANCE_NOT_PAID',
      ];
      throw RiderStepException(codes.firstWhere((c) => e.message.contains(c), orElse: () => 'UNKNOWN'));
    }
  }

  /// Uploads the receipt photo to `receipts/<upload_key>/<random>.jpg` and returns its address.
  Future<String> uploadReceipt(String uploadKey, Uint8List jpeg) async {
    final r = Random.secure();
    final name = '$uploadKey/${List.generate(16, (_) => r.nextInt(16).toRadixString(16)).join()}.jpg';
    await supa.storage
        .from('receipts')
        .uploadBinary(name, jpeg, fileOptions: const FileOptions(contentType: 'image/jpeg', upsert: false));
    return supa.storage.from('receipts').getPublicUrl(name);
  }

  /// Taps not sent yet because the internet dropped, kept on the phone per link.
  List<PendingStep> pending(String token) {
    final raw = prefs.getString(_key(token));
    if (raw == null) return [];
    try {
      return [for (final m in jsonDecode(raw) as List) PendingStep.fromJson(Map<String, dynamic>.from(m as Map))];
    } catch (_) {
      return [];
    }
  }

  Future<void> savePending(String token, List<PendingStep> steps) => steps.isEmpty
      ? prefs.remove(_key(token))
      : prefs.setString(_key(token), jsonEncode([for (final s in steps) s.toJson()]));

  static String _key(String token) => 'ff_rider_pending_${token.hashCode}';
}

class RiderStepException implements Exception {
  const RiderStepException(this.code);
  final String code;

  /// The link stopped working: the rider was changed, or the order ended.
  bool get closed => code == 'LINK_INVALID' || code == 'LINK_CLOSED' || code == 'NOT_FOUND';
}

/// One tap of the rider, kept until the database has it.
class PendingStep {
  const PendingStep(this.step, {this.storeId, this.amount, this.receipt});
  final String step;
  final String? storeId;
  final num? amount;
  final String? receipt;

  Map<String, dynamic> toJson() => {'step': step, 'store_id': storeId, 'amount': amount, 'receipt': receipt};

  factory PendingStep.fromJson(Map<String, dynamic> j) => PendingStep(
    j['step'] as String,
    storeId: j['store_id'] as String?,
    amount: j['amount'] as num?,
    receipt: j['receipt'] as String?,
  );

  /// Picking and un-picking the same shop: only the last tap counts.
  bool sameTarget(PendingStep o) =>
      (step == 'picked' || step == 'not_picked') &&
      (o.step == 'picked' || o.step == 'not_picked') &&
      storeId == o.storeId;
}
