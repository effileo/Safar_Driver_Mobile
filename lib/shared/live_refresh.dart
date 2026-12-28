import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

/// Listens to the shell's [liveTickListenable] and triggers [refreshSilently]
/// only while the screen is mounted, active, on top of the navigation stack,
/// and not loading. A tick during a silent refresh starts another one after it,
/// because the running one may have read the data before it changed.
mixin LiveRefreshMixin<T extends StatefulWidget> on State<T> {
  ValueListenable<int>? _attachedLiveTick;
  bool _isSilentRefreshing = false;
  bool _refreshAgain = false;

  /// Tick counter owned by the shell; `null` disables automatic live refreshes.
  ValueListenable<int>? get liveTickListenable;

  /// Whether this widget is the active tab (`true` for non-tab pushed screens).
  bool get isActiveTab => true;

  /// Whether a normal user-visible load is currently running.
  bool get isLoadingData;

  /// Whether a silent background refresh is currently running.
  bool get isSilentRefreshing => _isSilentRefreshing;

  /// Fetches fresh data for the current selection without altering loading,
  /// error, snackbar, or scroll state.
  Future<void> refreshSilently();

  @override
  void initState() {
    super.initState();
    _attachLiveTick(liveTickListenable);
  }

  @override
  void didUpdateWidget(covariant T oldWidget) {
    super.didUpdateWidget(oldWidget);
    final next = liveTickListenable;
    if (next != _attachedLiveTick) {
      _detachLiveTick();
      _attachLiveTick(next);
    }
  }

  @override
  void dispose() {
    _detachLiveTick();
    super.dispose();
  }

  void _attachLiveTick(ValueListenable<int>? listenable) {
    _attachedLiveTick = listenable;
    listenable?.addListener(_onLiveTick);
  }

  void _detachLiveTick() {
    _attachedLiveTick?.removeListener(_onLiveTick);
    _attachedLiveTick = null;
  }

  void _onLiveTick() {
    if (_isSilentRefreshing) {
      _refreshAgain = true;
      return;
    }
    if (!mounted || !isActiveTab || isLoadingData) return;
    final isCurrent = ModalRoute.of(context)?.isCurrent ?? true;
    if (!isCurrent) return;

    _isSilentRefreshing = true;
    _runSilentRefresh();
  }

  Future<void> _runSilentRefresh() async {
    try {
      await refreshSilently();
    } catch (_) {
      // Silent refreshes never surface unhandled errors to the UI.
    } finally {
      _isSilentRefreshing = false;
      if (_refreshAgain) {
        _refreshAgain = false;
        _onLiveTick();
      }
    }
  }
}
