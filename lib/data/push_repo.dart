import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/supa.dart';

/// A device that gets order alerts (push_devices).
class PushDevice {
  const PushDevice({required this.id, required this.label, required this.endpoint, required this.createdAt});
  final String id;
  final String label;
  final String endpoint;
  final DateTime createdAt;

  factory PushDevice.fromJson(Map<String, dynamic> j) => PushDevice(
    id: j['id'] as String,
    label: j['label'] as String,
    endpoint: j['endpoint'] as String,
    createdAt: DateTime.parse(j['created_at'] as String),
  );
}

/// The saved devices for order alerts. Only the admin can read or change them.
class PushRepo {
  const PushRepo();

  Future<List<PushDevice>> devices() async {
    final rows = await supa.from('push_devices').select('id,label,endpoint,created_at').order('created_at');
    return rows.map(PushDevice.fromJson).toList();
  }

  Future<void> save({
    required String endpoint,
    required String p256dh,
    required String auth,
    required String label,
    required String adminUrl,
  }) => supa.rpc(
    'save_push_device',
    params: {'p_endpoint': endpoint, 'p_p256dh': p256dh, 'p_auth': auth, 'p_label': label, 'p_admin_url': adminUrl},
  );

  Future<void> remove(String id) => supa.from('push_devices').delete().eq('id', id);

  Future<void> removeEndpoint(String endpoint) => supa.from('push_devices').delete().eq('endpoint', endpoint);

  Future<void> test(String id) => supa.rpc('test_push_device', params: {'p_device_id': id});
}

final pushRepoProvider = Provider((ref) => const PushRepo());

/// Every device with alerts on, for the Settings list and the dashboard.
final pushDevicesProvider = FutureProvider<List<PushDevice>>((ref) => ref.watch(pushRepoProvider).devices());
