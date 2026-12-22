import 'package:material_ui/material_ui.dart';

import '../core/tokens.dart';
import 'states.dart';

/// Loads a deferred library, then builds its widget. loadLibrary is
/// cheap after the first call.
class DeferredWidget extends StatefulWidget {
  const DeferredWidget({super.key, required this.load, required this.builder});
  final Future<void> Function() load;
  final Widget Function() builder;

  @override
  State<DeferredWidget> createState() => _DeferredWidgetState();
}

class _DeferredWidgetState extends State<DeferredWidget> {
  late Future<void> _future = widget.load();

  @override
  Widget build(BuildContext context) => FutureBuilder<void>(
        future: _future,
        builder: (context, snap) {
          if (snap.connectionState == ConnectionState.done && !snap.hasError) return widget.builder();
          if (snap.hasError) {
            return Scaffold(
              body: ErrorState(onRetry: () => setState(() => _future = widget.load())),
            );
          }
          return const Scaffold(
            body: Center(
              child: SizedBox(width: Sizes.cartPanelWidth / 2, child: LinearProgressIndicator()),
            ),
          );
        },
      );
}
