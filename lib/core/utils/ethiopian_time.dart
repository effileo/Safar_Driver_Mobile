import '../l10n/app_localizations.dart';

/// Time-zone independent helper for Ethiopian time (UTC+3, 24-hour clock).
///
/// All wall-clock calculations operate on UTC-flagged [DateTime] values shifted
/// by [offset] so results never depend on the host device's local time zone.
class EthiopianTime {
  EthiopianTime._();

  static const Duration offset = Duration(hours: 3);

  /// Converts an instant to a UTC-flagged [DateTime] whose date and time
  /// fields represent Ethiopian wall-clock time (UTC+3).
  static DateTime toEthiopianWall(DateTime instant) =>
      instant.toUtc().add(offset);

  /// Converts an Ethiopian wall-clock date and 24-hour time (UTC+3) into the
  /// corresponding UTC instant.
  static DateTime fromEthiopianWall(
    int year,
    int month,
    int day, [
    int hour = 0,
    int minute = 0,
  ]) =>
      DateTime.utc(year, month, day, hour, minute).subtract(offset);

  /// Returns today's calendar date in Ethiopian time as a UTC-flagged midnight
  /// [DateTime].
  static DateTime todayEthiopianDate({DateTime? now}) {
    final wall = toEthiopianWall(now ?? DateTime.now());
    return DateTime.utc(wall.year, wall.month, wall.day);
  }

  /// Whether [a] and [b] fall on the same calendar day in Ethiopian time.
  static bool isSameEthiopianDate(DateTime a, DateTime b) {
    final wa = toEthiopianWall(a);
    final wb = toEthiopianWall(b);
    return wa.year == wb.year && wa.month == wb.month && wa.day == wb.day;
  }

  /// Returns the next half-hour instant in Ethiopian time that is at least two
  /// hours after [now].
  static DateTime defaultAnnounceDeparture({DateTime? now}) {
    final baseUtc = (now ?? DateTime.now()).toUtc();
    final minWall = toEthiopianWall(baseUtc.add(const Duration(hours: 2)));
    var roundedWall = DateTime.utc(
      minWall.year,
      minWall.month,
      minWall.day,
      minWall.hour,
      minWall.minute < 30 ? 0 : 30,
    );
    if (roundedWall.isBefore(minWall)) {
      roundedWall = roundedWall.add(const Duration(minutes: 30));
    }
    return roundedWall.subtract(offset);
  }

  /// Formats [instant] as 24-hour `HH:mm` in Ethiopian time.
  static String formatTime(DateTime instant) {
    final wall = toEthiopianWall(instant);
    return '${wall.hour.toString().padLeft(2, '0')}:'
        '${wall.minute.toString().padLeft(2, '0')}';
  }

  /// Formats [instant]'s Ethiopian calendar date as `yyyy-MM-dd`.
  static String formatDate(DateTime instant) {
    final wall = toEthiopianWall(instant);
    return '${wall.year.toString().padLeft(4, '0')}-'
        '${wall.month.toString().padLeft(2, '0')}-'
        '${wall.day.toString().padLeft(2, '0')}';
  }

  /// Formats an Ethiopian wall-clock date [wallDate] as `yyyy-MM-dd`.
  static String formatWallDate(DateTime wallDate) =>
      '${wallDate.year.toString().padLeft(4, '0')}-'
      '${wallDate.month.toString().padLeft(2, '0')}-'
      '${wallDate.day.toString().padLeft(2, '0')}';

  /// Returns the localized short month name (1–12) via the shared catalog.
  static String shortMonthName(int month, {String lang = 'EN'}) =>
      AppLocalizations.shortMonthName(month, lang: lang);

  /// Formats [instant]'s Ethiopian date concisely (`MMM d`, or `MMM d, yyyy`
  /// when the Ethiopian year differs from [now]'s Ethiopian year).
  static String formatShortDate(
    DateTime instant, {
    DateTime? now,
    String lang = 'EN',
  }) {
    final wall = toEthiopianWall(instant);
    final refWall = toEthiopianWall(now ?? DateTime.now());
    final base = '${shortMonthName(wall.month, lang: lang)} ${wall.day}';
    return wall.year == refWall.year ? base : '$base, ${wall.year}';
  }

  /// Formats [instant] in Ethiopian time (24-hour clock), including its date
  /// whenever it is not on today's Ethiopian date.
  static String formatDeparture(
    DateTime instant, {
    DateTime? now,
    String lang = 'EN',
  }) {
    final ref = now ?? DateTime.now();
    final time = formatTime(instant);
    if (isSameEthiopianDate(instant, ref)) {
      return time;
    }
    return '${formatShortDate(instant, now: ref, lang: lang)}, $time';
  }
}
