/// Whether a wall-clock time is before noon or from noon onward.
enum DayPeriod { am, pm }

/// An hour and minute independent of a date or time zone.
class TimeOfDay implements Comparable<TimeOfDay> {
  const TimeOfDay({required this.hour, required this.minute});

  TimeOfDay.fromDateTime(DateTime time)
    : hour = time.hour,
      minute = time.minute;

  TimeOfDay.now() : this.fromDateTime(DateTime.now());

  static const hoursPerDay = 24;
  static const hoursPerPeriod = 12;
  static const minutesPerHour = 60;

  final int hour;
  final int minute;

  DayPeriod get period => hour < hoursPerPeriod ? DayPeriod.am : DayPeriod.pm;
  int get hourOfPeriod =>
      hour == 0 || hour == 12 ? hoursPerPeriod : hour - periodOffset;
  int get periodOffset => period == DayPeriod.am ? 0 : hoursPerPeriod;

  TimeOfDay replacing({int? hour, int? minute}) {
    assert(hour == null || hour >= 0 && hour < hoursPerDay);
    assert(minute == null || minute >= 0 && minute < minutesPerHour);
    return TimeOfDay(hour: hour ?? this.hour, minute: minute ?? this.minute);
  }

  bool isBefore(TimeOfDay other) => compareTo(other) < 0;
  bool isAfter(TimeOfDay other) => compareTo(other) > 0;
  bool isAtSameTimeAs(TimeOfDay other) => compareTo(other) == 0;

  @override
  int compareTo(TimeOfDay other) {
    final hours = hour.compareTo(other.hour);
    return hours == 0 ? minute.compareTo(other.minute) : hours;
  }

  @override
  bool operator ==(Object other) =>
      other is TimeOfDay && hour == other.hour && minute == other.minute;

  @override
  int get hashCode => Object.hash(hour, minute);

  @override
  String toString() =>
      'TimeOfDay(${hour.toString().padLeft(2, '0')}:${minute.toString().padLeft(2, '0')})';
}
