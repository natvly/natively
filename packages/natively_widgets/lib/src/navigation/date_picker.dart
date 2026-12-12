part of 'navigator.dart';

/// Whether the selected Navigator is paired with the native date-picker host.
/// UIKit's stock calendar requires iOS 16 or later.
bool isDatePickerSupported(
  BuildContext context, {
  bool useRootNavigator = true,
}) {
  final navigator = Navigator.maybeOf(context, rootNavigator: useRootNavigator);
  return _datePickerPlatform(navigator) != null;
}

int? _datePickerPlatform(NavigatorState? navigator) {
  final root = navigator?._nativeRoot;
  if (root?.datePickerVersion != 1) return null;
  return switch (root?.measurementContext?.platform) {
    1 => 1,
    2 => 2,
    _ => null,
  };
}

/// Selects a Gregorian civil day in a UIKit sheet or stock MDC dialog.
///
/// The bounds are inclusive and ignore the time of day. The first supported
/// Gregorian day is 1582-10-15. An omitted [initialDate] leaves the selection
/// empty. Done becomes available after selecting a day and returns a local
/// [DateTime]. Dismissal without confirmation returns null. Use
/// [isDatePickerSupported] to query availability before presenting.
Future<DateTime?> showDatePicker({
  required BuildContext context,
  DateTime? initialDate,
  required DateTime firstDate,
  required DateTime lastDate,
  bool useRootNavigator = true,
  RouteSettings? routeSettings,
}) {
  final firstDay = nativeCivilDay(firstDate);
  final lastDay = nativeCivilDay(lastDate);
  final initialDay = initialDate == null ? null : nativeCivilDay(initialDate);
  if (firstDay < nativeFirstGregorianDay ||
      lastDay > nativeLastCivilDay ||
      firstDay > lastDay ||
      initialDay != null && (initialDay < firstDay || initialDay > lastDay)) {
    throw ArgumentError(
      'showDatePicker requires ordered Gregorian bounds and an initial day within them.',
    );
  }
  final options = (
    firstDay: firstDay,
    lastDay: lastDay,
    initialDay: initialDay,
    openDay:
        initialDay ?? nativeCivilDay(DateTime.now()).clamp(firstDay, lastDay),
  );

  final navigator = Navigator.of(context, rootNavigator: useRootNavigator);
  return switch (_datePickerPlatform(navigator)) {
    1 => _showIOSDatePicker(navigator, options, routeSettings),
    2 => navigator.push(
      NativePageRoute<DateTime>(
        settings: routeSettings,
        presentation: nativeAndroidDatePickerPresentation(options),
        builder: (_) => const SizedBox.expand(),
      ),
    ),
    _ => throw UnsupportedError(
      'showDatePicker requires a paired date-picker host. '
      'Check isDatePickerSupported(context) before presenting.',
    ),
  };
}

Future<DateTime?> _showIOSDatePicker(
  NavigatorState navigator,
  NativeDatePickerConfiguration options,
  RouteSettings? settings,
) {
  late final NativePageRoute<DateTime> route;
  route = NativePageRoute<DateTime>(
    settings: settings,
    presentation: NavigationPresentation.sheet(
      ios: IOSSheetOptions(prefersGrabberVisible: true),
    ),
    builder: (_) => SizedBox.expand(child: _IOSDatePicker(options, route)),
  );
  return navigator.push(route);
}

class _IOSDatePicker extends NativeControl {
  const _IOSDatePicker(this.options, this.route);

  final NativeDatePickerConfiguration options;
  final Route<DateTime> route;

  @override
  NativeViewType get viewType => const NativeViewType('NativeDatePicker');

  @override
  Map<String, NativeValue> get properties => {
    'datePickerDescriptor': NativeValue.string(
      jsonEncode([
        options.firstDay,
        options.lastDay,
        options.initialDay,
        options.openDay,
      ]),
    ),
  };

  @override
  Map<String, Function> get callbacks => {
    'datePickerConfirmed': _confirm,
    'datePickerCancelled': () => _finishNativePicker(route, null),
  };

  void _confirm(Object? payload) {
    if (payload is! Uint8List || payload.length != 4) {
      throw const FormatException('Invalid native date picker confirmation');
    }
    final day = ByteData.sublistView(payload).getInt32(0, Endian.little);
    if (!options.contains(day)) {
      throw const FormatException(
        'Native date picker result was outside its bounds',
      );
    }
    _finishNativePicker(route, localDateFromNativeCivilDay(day));
  }
}
