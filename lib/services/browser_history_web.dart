import 'dart:js_interop';

@JS('window.history.go')
external void _windowHistoryGo(int delta);

/// Steps the browser's session history forward or backward by [delta] entries.
void browserHistoryGo(int delta) {
  if (delta == 0) return;
  try {
    _windowHistoryGo(delta);
  } catch (_) {}
}
