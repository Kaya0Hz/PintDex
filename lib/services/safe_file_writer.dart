import 'dart:io';

/// Saves files one at a time, each by writing a temporary file and swapping
/// it in, so the app being killed mid-save can never leave a half-written one.
class SafeFileWriter {
  Future<void> _last = Future<void>.value();

  /// Runs [work] after every earlier save has finished, in the order asked.
  Future<void> enqueue(Future<void> Function() work) {
    final done = _last.then((_) => work());
    _last = done.catchError((Object _) {});
    return done;
  }

  /// Replaces [file] with [contents] in one step.
  static Future<void> replace(File file, String contents) async {
    final temp = File('${file.path}.tmp');
    await temp.writeAsString(contents, flush: true);
    await temp.rename(file.path);
  }
}
