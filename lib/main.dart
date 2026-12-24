import 'dart:async';

import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_web_plugins/url_strategy.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'core/boot.dart';
import 'core/strings.dart';
import 'core/supa.dart';
import 'core/theme.dart';
import 'data/cart.dart';
import 'data/catalog_repo.dart';
import 'data/models.dart';
import 'router.dart';

Future<void> main() async {
  usePathUrlStrategy();
  WidgetsFlutterBinding.ensureInitialized();
  prefs = await SharedPreferences.getInstance();
  if (Env.isConfigured) {
    await Supabase.initialize(url: Env.supabaseUrl, publishableKey: Env.supabaseAnonKey);
  }
  runApp(
    ProviderScope(
      retry: _noRetry,
      overrides: [
        maxQuantityProvider.overrideWith(
          (ref) => ref.watch(storeStatusProvider).value?.maxQuantity ?? StoreStatus.defaultMaxQuantity,
        ),
      ],
      child: const FattaFatApp(),
    ),
  );
  WidgetsBinding.instance.addPostFrameCallback((_) {
    // Home replaces the HTML first screen itself once its shops are drawn.
    // Every other page replaces its skeleton at once. The timer is a safety net.
    if (firstScreenShowing) {
      Timer(const Duration(seconds: 4), firstScreenDone);
    } else {
      firstScreenDone();
    }
  });
}

Duration? _noRetry(int retryCount, Object error) => null;

class FattaFatApp extends ConsumerWidget {
  const FattaFatApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return MaterialApp.router(
      title: S.appName,
      debugShowCheckedModeBanner: false,
      theme: buildTheme(platform: defaultTargetPlatform),
      themeMode: ThemeMode.light,
      routerConfig: ref.watch(routerProvider),
    );
  }
}
