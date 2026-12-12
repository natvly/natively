part of 'navigator.dart';

/// Whether the selected Navigator is paired with the native time-picker host.
bool isTimePickerSupported(
  BuildContext context, {
  bool useRootNavigator = true,
}) {
  final navigator = Navigator.maybeOf(context, rootNavigator: useRootNavigator);
  return _timePickerPlatform(navigator) != null;
}

int? _timePickerPlatform(NavigatorState? navigator) {
  final root = navigator?._nativeRoot;
  if (root?.timePickerVersion != 1) return null;
  return switch (root?.measurementContext?.platform) {
    1 => 1,
    2 => 2,
    _ => null,
  };
}

/// Presents stock iOS time wheels in a sheet or an Android Material dialog.
///
/// Confirm returns the committed native selection. While an iOS wheel is
/// moving, its committed value can still be the previous selection. Native
/// dismissal resolves to null. Check [isTimePickerSupported] on older host
/// builds. A host without picker capability 1 rejects presentation.
Future<TimeOfDay?> showTimePicker({
  required BuildContext context,
  required TimeOfDay initialTime,
  bool useRootNavigator = true,
  RouteSettings? routeSettings,
}) {
  if (initialTime.hour < 0 ||
      initialTime.hour >= TimeOfDay.hoursPerDay ||
      initialTime.minute < 0 ||
      initialTime.minute >= TimeOfDay.minutesPerHour) {
    throw ArgumentError.value(
      initialTime,
      'initialTime',
      'Invalid wall-clock time',
    );
  }
  final navigator = Navigator.of(context, rootNavigator: useRootNavigator);
  return switch (_timePickerPlatform(navigator)) {
    1 => _showIOSTimePicker(navigator, initialTime, routeSettings),
    2 => navigator.push(
      NativePageRoute<TimeOfDay>(
        settings: routeSettings,
        presentation: nativeAndroidTimePickerPresentation((
          hour: initialTime.hour,
          minute: initialTime.minute,
        )),
        builder: (_) => const SizedBox.expand(),
      ),
    ),
    _ => throw UnsupportedError(
      'showTimePicker requires native host capability 1. '
      'Rebuild the host or check isTimePickerSupported(context).',
    ),
  };
}

Future<TimeOfDay?> _showIOSTimePicker(
  NavigatorState navigator,
  TimeOfDay initialTime,
  RouteSettings? settings,
) {
  late final NativePageRoute<TimeOfDay> route;
  route = NativePageRoute<TimeOfDay>(
    settings: settings,
    presentation: NavigationPresentation.sheet(
      ios: IOSSheetOptions(prefersGrabberVisible: true),
    ),
    builder: (_) => SizedBox.expand(child: _IOSTimePicker(initialTime, route)),
  );
  return navigator.push(route);
}

class _IOSTimePicker extends NativeControl {
  const _IOSTimePicker(this.initialTime, this.route);

  final TimeOfDay initialTime;
  final Route<TimeOfDay> route;

  @override
  NativeViewType get viewType => const NativeViewType('NativeTimePicker');

  @override
  Map<String, NativeValue> get properties => {
    'timePickerInitialMinutes': NativeValue.int(
      initialTime.hour * TimeOfDay.minutesPerHour + initialTime.minute,
    ),
  };

  @override
  Map<String, Function> get callbacks => {
    'timePickerConfirmed': _confirm,
    'timePickerCancelled': () => _finish(null),
  };

  void _confirm(Object? payload) {
    if (payload is! Uint8List || payload.length != 2) {
      throw const FormatException('Invalid native time picker confirmation');
    }
    final minutes = ByteData.sublistView(payload).getUint16(0, Endian.little);
    if (minutes >= TimeOfDay.hoursPerDay * TimeOfDay.minutesPerHour) {
      throw const FormatException('Invalid native time picker selection');
    }
    _finish(
      TimeOfDay(
        hour: minutes ~/ TimeOfDay.minutesPerHour,
        minute: minutes % TimeOfDay.minutesPerHour,
      ),
    );
  }

  void _finish(TimeOfDay? time) {
    _finishNativePicker(route, time);
  }
}

void _finishNativePicker<T extends Object?>(Route<T> route, T? result) {
  if (!route.isCurrent) return;
  final navigator = route.navigator;
  final active = navigator?._navigation?.active;
  if (active != null && !active.desired.contains(route._entry)) return;
  navigator?.pop<T>(result);
}
