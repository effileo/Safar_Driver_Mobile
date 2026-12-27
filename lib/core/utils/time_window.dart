/// Display helpers for the demand time blocks the server labels like "06–08h".
class TimeWindow {
  final int from;
  final int to;

  const TimeWindow._(this.from, this.to);

  static final RegExp _pattern = RegExp(r'^(\d{1,2})[–-](\d{1,2})h$');

  static TimeWindow? parse(String label) {
    final match = _pattern.firstMatch(label.trim());
    if (match == null) return null;
    return TimeWindow._(int.parse(match[1]!), int.parse(match[2]!));
  }

  static String _two(int value) => value.toString().padLeft(2, '0');

  /// "06:00–08:00", or the original [label] when it is not a time block.
  static String clock(String label) {
    final window = parse(label);
    if (window == null) return label;
    return '${_two(window.from)}:00–${_two(window.to % 24)}:00';
  }

  /// "06–08", for narrow chart labels.
  static String short(String label) {
    final window = parse(label);
    return window == null ? label : '${_two(window.from)}–${_two(window.to)}';
  }

  /// The same block as people say it in Ethiopia, where the day's hours are
  /// counted from 6:00: "ጠዋት 12–2 ሰዓት". Null in English.
  static String? spoken(String label, String lang, String Function(String) tr) {
    final window = parse(label);
    if (window == null || lang == 'EN') return null;
    final part = switch (window.from) {
      < 6 => 'et_time_night',
      < 12 => 'et_time_morning',
      < 18 => 'et_time_afternoon',
      _ => 'et_time_evening',
    };
    int hour(int h) => (h + 5) % 12 + 1;
    return tr(part)
        .replaceAll('{from}', '${hour(window.from)}')
        .replaceAll('{to}', '${hour(window.to)}');
  }

  /// [clock] followed by [spoken] in brackets when there is one.
  static String full(String label, String lang, String Function(String) tr) {
    final local = spoken(label, lang, tr);
    return local == null ? clock(label) : '${clock(label)} ($local)';
  }
}
