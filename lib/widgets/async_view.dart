import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../core/tokens.dart';
import 'states.dart';

/// Renders loading (shimmer), error with Try again, and data states.
/// Keeps showing old data while refreshing, so live updates never show the
/// shimmer. A load that takes longer than 10 seconds shows the error with
/// Try again instead of an endless shimmer.
class AsyncView<T> extends StatefulWidget {
  const AsyncView({super.key, required this.value, required this.data, required this.loading, required this.onRetry});

  final AsyncValue<T> value;
  final Widget Function(T data) data;
  final Widget loading;
  final VoidCallback onRetry;

  @override
  State<AsyncView<T>> createState() => _AsyncViewState<T>();
}

class _AsyncViewState<T> extends State<AsyncView<T>> {
  Timer? _timer;
  bool _tooSlow = false;

  @override
  void initState() {
    super.initState();
    _watch();
  }

  @override
  void didUpdateWidget(AsyncView<T> old) {
    super.didUpdateWidget(old);
    _watch();
  }

  void _watch() {
    final waiting = !widget.value.hasValue && !widget.value.hasError;
    if (waiting) {
      _timer ??= Timer(Motion.loadTimeout, () {
        if (mounted) setState(() => _tooSlow = true);
      });
    } else {
      _timer?.cancel();
      _timer = null;
      _tooSlow = false;
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final v = widget.value;
    if (v.hasValue) return widget.data(v.requireValue);
    if (v.hasError || _tooSlow) {
      return ErrorState(
        onRetry: () {
          setState(() => _tooSlow = false);
          _timer = null;
          _watch();
          widget.onRetry();
        },
      );
    }
    return widget.loading;
  }
}

/// For lists whose filter can change: while the new answer loads, the old list
/// stays, slightly faded, and the shimmer shows only after 300 ms.
class FilteredAsyncView<T> extends StatefulWidget {
  const FilteredAsyncView({
    super.key,
    required this.value,
    required this.data,
    required this.loading,
    required this.onRetry,
  });

  final AsyncValue<T> value;
  final Widget Function(T data) data;
  final Widget loading;
  final VoidCallback onRetry;

  @override
  State<FilteredAsyncView<T>> createState() => _FilteredAsyncViewState<T>();
}

class _FilteredAsyncViewState<T> extends State<FilteredAsyncView<T>> {
  T? _last;
  bool _hasLast = false;
  bool _showShimmer = false;
  Timer? _timer;

  @override
  void didUpdateWidget(FilteredAsyncView<T> old) {
    super.didUpdateWidget(old);
    final v = widget.value;
    if (v.hasValue) {
      _timer?.cancel();
      _timer = null;
      _showShimmer = false;
    } else if (_hasLast && !v.hasError) {
      _timer ??= Timer(Motion.filterDelay, () {
        if (mounted) setState(() => _showShimmer = true);
      });
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final v = widget.value;
    if (v.hasValue) {
      _last = v.requireValue;
      _hasLast = true;
      return widget.data(v.requireValue);
    }
    if (_hasLast && !v.hasError && !_showShimmer) {
      return AnimatedOpacity(
        opacity: 0.5,
        duration: Motion.of(context, Motion.fast),
        child: IgnorePointer(child: widget.data(_last as T)),
      );
    }
    return AsyncView<T>(value: v, data: widget.data, loading: widget.loading, onRetry: widget.onRetry);
  }
}
