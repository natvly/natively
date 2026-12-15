const _millisecondsPerDay = Duration.millisecondsPerDay;

/// Uses the supplied date's fields, then applies Flutter's local date-only
/// normalization before encoding the civil day independently of time zones.
int nativeCivilDay(DateTime date) {
  final local = DateTime(date.year, date.month, date.day);
  final utc = DateTime.utc(local.year, local.month, local.day);
  return utc.millisecondsSinceEpoch ~/ _millisecondsPerDay;
}

DateTime localDateFromNativeCivilDay(int day) {
  final date = DateTime.fromMillisecondsSinceEpoch(
    day * _millisecondsPerDay,
    isUtc: true,
  );
  return DateTime(date.year, date.month, date.day);
}
