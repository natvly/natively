import 'package:natively/natively.dart';
import 'package:test/test.dart';

void main() {
  test('midnight, noon and late values retain 24-hour wall-clock time', () {
    const midnight = TimeOfDay(hour: 0, minute: 0);
    const noon = TimeOfDay(hour: 12, minute: 0);
    const late = TimeOfDay(hour: 23, minute: 58);
    expect(
      (
        TimeOfDay.hoursPerDay,
        TimeOfDay.hoursPerPeriod,
        TimeOfDay.minutesPerHour,
      ),
      (24, 12, 60),
    );
    expect(
      (midnight.period, midnight.hourOfPeriod, midnight.periodOffset),
      (DayPeriod.am, 12, 0),
    );
    expect(
      (noon.period, noon.hourOfPeriod, noon.periodOffset),
      (DayPeriod.pm, 12, 12),
    );
    expect(
      (late.period, late.hourOfPeriod, late.periodOffset),
      (DayPeriod.pm, 11, 12),
    );
    expect(midnight.toString(), 'TimeOfDay(00:00)');
    expect(late.toString(), 'TimeOfDay(23:58)');
    expect(late.replacing(minute: 7), const TimeOfDay(hour: 23, minute: 7));
    expect(noon.replacing(hour: 0), midnight);
    expect(late.isAfter(noon) && midnight.isBefore(noon), isTrue);
    final same = TimeOfDay.fromDateTime(DateTime.utc(2026, 12, 3, 23, 58));
    expect(late.isAtSameTimeAs(same), isTrue);
    expect(late.hashCode, same.hashCode);
  });
}
