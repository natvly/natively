import 'dart:math' show Random;

String randomDay() {
  final random = Random();

  const days = [
    'Sunday',
    'Monday',
    'Tuesday',
    'Wednesday',
    'Thursday',
    'Friday',
    'Saturday',
  ];

  return days[random.nextInt(days.length)];
}
