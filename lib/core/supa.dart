import 'package:supabase_flutter/supabase_flutter.dart';

/// Keys come from `--dart-define-from-file=env.json`.
abstract final class Env {
  static const supabaseUrl = String.fromEnvironment('SUPABASE_URL');
  static const supabaseAnonKey = String.fromEnvironment('SUPABASE_ANON_KEY');
  static bool get isConfigured => supabaseUrl.isNotEmpty && supabaseAnonKey.isNotEmpty;
}

SupabaseClient get supa => Supabase.instance.client;

bool get isAdminSession {
  final user = supa.auth.currentUser;
  return user != null && user.appMetadata['role'] == 'admin';
}
