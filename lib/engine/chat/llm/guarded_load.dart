/// Holds one heavy native handle (a loaded model) that may be asked for again, or
/// given up, while it is still being opened. Pure Dart.
library;

/// The handle [T], opened by [load] and freed by [unload].
///
/// Every [unload] bumps an epoch. A handle whose opening finishes after an
/// [unload] (or after the caller stopped waiting) is closed at once instead of
/// being kept, so a model never stays in memory with nothing to free it. Two
/// [load] calls at once share one opening.
class GuardedLoad<T extends Object> {
  /// Creates the holder. [close] frees a handle.
  GuardedLoad({required this.close});

  /// Frees a handle.
  final Future<void> Function(T handle) close;

  T? _handle;
  Future<T>? _loading;
  int _epoch = 0;

  /// The loaded handle, if any.
  T? get handle => _handle;

  /// Whether a handle is loaded.
  bool get isLoaded => _handle != null;

  /// Opens a handle with [open] unless one is loaded or loading. Throws
  /// [StateError] when [unload] was called while it was opening (the late handle
  /// is closed).
  Future<T> load(Future<T> Function() open) {
    final loaded = _handle;
    if (loaded != null) return Future.value(loaded);
    return _loading ??= _open(open).whenComplete(() => _loading = null);
  }

  Future<T> _open(Future<T> Function() open) async {
    final epoch = _epoch;
    final handle = await open();
    if (epoch != _epoch) {
      await close(handle);
      throw StateError('Unloaded while loading.');
    }
    return _handle = handle;
  }

  /// Gives the handle up: frees the loaded one and makes any one still opening
  /// close itself when it arrives.
  Future<void> unload() async {
    _epoch++;
    final handle = _handle;
    _handle = null;
    if (handle != null) await close(handle);
  }
}
