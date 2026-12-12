part of 'navigator.dart';

/// The role of an [AlertDialogAction]. UIKit uses it to choose native styling.
enum AlertDialogActionStyle {
  /// A regular action with the platform's default button treatment.
  standard,

  /// A UIKit cancel action. A Material action with no explicit slot uses
  /// [AndroidAlertDialogButton.negative].
  cancel,

  /// A UIKit destructive action. Material keeps its theme's button styling
  /// for the assigned slot.
  destructive,
}

/// The native Material button slot. UIKit uses the declared actions and roles.
enum AndroidAlertDialogButton {
  /// The primary action, such as Save or Confirm.
  positive,

  /// The opposing action, such as Cancel or Keep editing.
  negative,

  /// An alternative action, such as Remind me later.
  neutral,
}

/// UIKit options for [AlertDialogAction.label]. Ignored on Android.
final class IOSAlertDialogAction {
  /// Choose the action's native role and optional preferred status.
  const IOSAlertDialogAction({this.style = .standard, this.preferred = false});

  /// Cancelling or destructive intent changes the native treatment.
  final AlertDialogActionStyle style;

  /// Emphasize this action as the default choice. At most one per alert.
  final bool preferred;
}

/// Material options for [AlertDialogAction.label]. Ignored on iOS.
final class AndroidAlertDialogAction {
  /// Assign a unique native slot or leave it to declaration order.
  const AndroidAlertDialogAction({this.button, this.icon});

  /// Application drawable resource name for the native action.
  final String? icon;

  /// Material positions this slot using the current layout direction.
  final AndroidAlertDialogButton? button;
}

/// A native button that closes an [AlertDialog] and supplies a typed result.
///
/// The platform lays out, presents and dismisses the button and alert. An
/// action declares a [result] instead of an `onPressed` callback. Await
/// [showDialog] to act on that result after dismissal.
///
/// See the [native dialog guide](https://github.com/natvly/natively/blob/main/packages/natively/doc/native_dialogs.md)
/// for a complete example.
final class AlertDialogAction<T extends Object?> {
  /// Creates a native action with a plain text label and optional result.
  const AlertDialogAction({
    required Text this._child,
    this.result,
    AlertDialogActionStyle style = .standard,
    this.enabled = true,
    bool iosPreferred = false,
    AndroidAlertDialogButton? androidButton,
  }) : _capturesInput = false,
       _label = null,
       _sharedStyle = style,
       _preferred = iosPreferred,
       _slot = androidButton,
       ios = null,
       android = null;

  /// Declares a plain string with independent native platform options.
  const AlertDialogAction.label(
    String label, {
    this.result,
    this.enabled = true,
    this.ios,
    this.android,
  }) : _capturesInput = false,
       _label = label,
       _child = null,
       _sharedStyle = .standard,
       _preferred = false,
       _slot = null;

  AlertDialogAction._submit(
    String label, {
    required this.result,
    required this.enabled,
    this.ios,
    this.android,
  }) : _capturesInput = true,
       _label = label,
       _child = null,
       _sharedStyle = .standard,
       _preferred = false,
       _slot = null;

  final bool _capturesInput;

  /// Create a dismissing action that returns a snapshot of native input.
  /// A normal action never captures input, including an ordinary Cancel.
  static AlertDialogAction<AlertDialogSubmission<A>> submit<A>(
    String label, {
    required A result,
    bool enabled = true,
    IOSAlertDialogAction? ios,
    AndroidAlertDialogAction? android,
  }) {
    return AlertDialogAction<AlertDialogSubmission<A>>._submit(
      label,
      result: AlertDialogSubmission<A>._(result, const {}, const []),
      enabled: enabled,
      ios: ios,
      android: android,
    );
  }

  /// Native UIKit settings for the label constructor.
  final IOSAlertDialogAction? ios;

  /// Native Material settings for the label constructor.
  final AndroidAlertDialogAction? android;

  final String? _label;
  final Text? _child;
  final AlertDialogActionStyle _sharedStyle;
  final bool _preferred;
  final AndroidAlertDialogButton? _slot;

  /// The label supplied to the native button, including its accessible name.
  ///
  /// Use an unstyled, nonblank `Text('Label')`. The text becomes the native
  /// string and does not mount a retained child. Rich text, styling, separate
  /// semantic labels and text layout overrides are unsupported.
  Text get child => _child ?? Text(_label!);

  /// The value returned by [showDialog] when the user activates this action.
  ///
  /// Use a value compatible with the dialog future's type. An omitted or null
  /// value yields null, just like a system dismissal. Give a declared cancel
  /// action a distinct value if your app needs to tell those outcomes apart.
  final T? result;

  /// The UIKit action role and Material's implicit cancel-slot hint.
  ///
  /// Defaults to [AlertDialogActionStyle.standard]. UIKit accepts one cancel
  /// action. Material uses its theme for all roles.
  AlertDialogActionStyle get style => ios?.style ?? _sharedStyle;

  /// Whether the native button can be activated. Defaults to true.
  final bool enabled;

  /// Whether UIKit should emphasize this action as the default choice.
  /// This does not activate it or change the result. Defaults to false.
  ///
  /// Set this on at most one action. Android ignores this option.
  bool get iosPreferred => ios?.preferred ?? _preferred;

  /// The explicit Material button slot. UIKit ignores this option.
  ///
  /// Material reserves explicit slots first, then puts any unassigned
  /// [AlertDialogActionStyle.cancel] action in the negative slot. A conflict
  /// requires distinct explicit slots. The remaining actions use the free
  /// slots from last to first, preferring positive, negative, then neutral.
  /// Two ordinary actions therefore receive negative then positive.
  AndroidAlertDialogButton? get androidButton => android?.button ?? _slot;
}

/// A native UIKit or Material alert declaration for the root of [showDialog].
///
/// Return this widget directly from [showDialog]'s builder. iOS presents a
/// `UIAlertController` with the `alert` style. Android presents a Material
/// alert using the application's resolved native alert theme.
///
/// The declaration is read when the alert opens. UIKit or Material owns text
/// styling, button layout, focus and dismissal. With a current host, the
/// caller's [ThemeData.colorScheme] supplies Android's Material color roles.
/// UIKit uses the scheme's brightness with its native alert colors. See the
/// [native dialog guide](https://github.com/natvly/natively/blob/main/packages/natively/doc/native_dialogs.md)
/// for results, platform options and examples.
final class AlertDialog<T extends Object?> extends StatelessWidget {
  /// Creates an alert with an optional title, message and list of actions.
  const AlertDialog({
    Text? this.title,
    Text? this.content,
    this.actions = const [],
    this.fields = const [],
    this.controller,
    this.android,
  }) : actionArea = null,
       _custom = false;

  /// Mounts ordinary widgets in a centered dialog. Buttons can keep the
  /// dialog open or close it explicitly with [Navigator.pop].
  const AlertDialog.custom({this.title, this.content, this.actionArea})
    : actions = const [],
      fields = const [],
      controller = null,
      android = null,
      _custom = true;

  /// The native plain text title, or a mounted title in [AlertDialog.custom].
  final Widget? title;

  /// The native plain text message, or a mounted body in [AlertDialog.custom].
  final Widget? content;

  /// An optional custom footer, for example a Row of buttons.
  final Widget? actionArea;

  final bool _custom;

  /// Native alert text inputs. Use [AlertDialogAction.submit] to read them.
  final List<AlertDialogField> fields;

  /// Optional binding for live native label and action updates.
  final AlertDialogController? controller;

  /// Material-specific resources, lists and cancellation policy.
  final AndroidAlertDialogOptions<T>? android;

  /// The native buttons and values they return when activated.
  ///
  /// Android accepts up to three distinct slots. UIKit accepts at most one
  /// cancel and one preferred action. Omitting this list creates no buttons
  /// on a host with stock dialog capability 2 or later. Use [Navigator.pop] to
  /// explicitly close an alert without buttons.
  final List<AlertDialogAction<T>> actions;

  /// Whether the chosen [Navigator] has a paired stock alert host.
  ///
  /// Capability 1 requires at least one declared action. Capability 2
  /// supports an empty [actions] list. Capability 3 also applies the caller's
  /// theme. Use [requireActionless] for alerts without buttons or
  /// [requireTheme] for native theme projection. By default all three qualify.
  static bool isSupported(
    BuildContext context, {
    bool useRootNavigator = true,
    bool requireActionless = false,
    bool requireTheme = false,
    bool requireNativeInput = false,
    bool requireLiveUpdates = false,
    bool requireAndroidBinding = false,
    bool requireAndroidOptions = false,
  }) {
    final navigator = Navigator.maybeOf(
      context,
      rootNavigator: useRootNavigator,
    );
    if (_stockDialogPlatform(navigator) == null) return false;
    final version = navigator!._nativeRoot!.stockDialogVersion;
    if (requireAndroidBinding &&
        (version < 5 || _stockDialogPlatform(navigator) != 2)) {
      return false;
    }
    if (requireAndroidOptions && _stockDialogPlatform(navigator) != 2) {
      return false;
    }
    if ((requireNativeInput || requireLiveUpdates || requireAndroidOptions) &&
        version < 4) {
      return false;
    }
    return (!requireActionless || version >= 2) &&
        (!requireTheme || version >= 3);
  }

  @override
  Widget build(BuildContext context) {
    if (!_custom) {
      throw StateError(
        'AlertDialog must be returned directly by showDialog(builder:).',
      );
    }

    return Padding(
      padding: const EdgeInsets.all(20),

      child: Column(
        mainAxisSize: .min,
        crossAxisAlignment: .start,
        spacing: 16,

        children: [
          ?title,

          // An empty single-line editor measures a space under loose constraints.
          // Stretch only the body, leaving title and action widgets intrinsic.
          if (content case final body?)
            Flexible(
              child: SizedBox(width: double.infinity, child: body),
            ),

          ?actionArea,
        ],
      ),
    );
  }
}

int? _stockDialogPlatform(NavigatorState? navigator) {
  final root = navigator?._nativeRoot;
  final version = root?.stockDialogVersion;
  if (version != 1 &&
      version != 2 &&
      version != 3 &&
      version != 4 &&
      version != 5) {
    return null;
  }
  return switch (root?.measurementContext?.platform) {
    1 => 1,
    2 => 2,
    _ => null,
  };
}

/// Whether the selected Navigator has a host for retained content dialogs.
bool isDialogSupported(BuildContext context, {bool useRootNavigator = true}) {
  final navigator = Navigator.maybeOf(context, rootNavigator: useRootNavigator);
  return _dialogPlatform(navigator) != null;
}

int? _dialogPlatform(NavigatorState? navigator) {
  final root = navigator?._nativeRoot;
  final metrics = root?.measurementContext;
  if (root == null || metrics == null) return null;
  return switch (metrics.platform) {
    1 when root.floatingDialogVersion == 1 => 1,
    2 when root.floatingDialogVersion == 1 => 2,
    _ => null,
  };
}

/// Presents an alert declaration or retained content in a native modal.
///
/// Return an [AlertDialog] directly from `builder` for a stock UIKit or
/// Material alert. Await the result of type `T?` after dismissal. A declared
/// action supplies its [AlertDialogAction.result]. Explicit [Navigator.pop]
/// can supply a result in either presentation. Other dismissal returns null.
///
/// A composed body uses retained content. Initial builder execution inherits
/// the presenter's geometry. Retained children then lay out in the measured
/// popup and keep their context as its bounds change. The retained
/// presentation on iPhone uses a centered custom UIKit controller.
///
/// `barrierDismissible` controls outside touch and Back on Android and native
/// backdrop and escape dismissal of the retained UIKit dialog. UIKit stock alerts ignore outside
/// taps. `useSafeArea` applies only to retained content. The navigator is
/// selected from `context`, with the root used unless `useRootNavigator` is
/// false. `routeSettings` supplies the route's settings.
///
/// See the [native dialog guide](https://github.com/natvly/natively/blob/main/packages/natively/doc/native_dialogs.md)
/// for platform behavior and a runnable example.
/// [androidBinding] selects an application Material builder binding for a
/// retained widget body. For a stock alert use [AndroidAlertDialogOptions.binding].
/// iOS ignores Android binding names.
Future<T?> showDialog<T>({
  required BuildContext context,
  required Widget Function(BuildContext context) builder,
  bool barrierDismissible = true,
  bool useSafeArea = true,
  bool useRootNavigator = true,
  RouteSettings? routeSettings,
  String? androidBinding,
}) {
  final navigator = Navigator.of(context, rootNavigator: useRootNavigator);
  final retainedPlatform = _dialogPlatform(navigator);
  final stockPlatform = _stockDialogPlatform(navigator);
  if (retainedPlatform == null && stockPlatform == null) {
    throw UnsupportedError('showDialog requires a paired native dialog host.');
  }

  final callerTheme = context.getInheritedWidgetOfExactType<Theme>();
  final navigatorTheme = navigator.context
      .getInheritedWidgetOfExactType<Theme>();
  final theme = identical(callerTheme, navigatorTheme)
      ? null
      : callerTheme?.data;
  final callerDirection = context
      .getInheritedWidgetOfExactType<Directionality>()
      ?.textDirection;
  final binding = retainedPlatform == 2 ? androidBinding : null;
  _validateBinding(binding, navigator._nativeRoot?.stockDialogVersion ?? 0);
  final route = _DialogRouteSpec<T>(
    retained: switch (retainedPlatform) {
      1 || 2 => nativeAndroidFloatingDialogPresentation(
        dismissible: barrierDismissible,
        binding: binding,
      ),
      _ => null,
    },
    stockPlatform: stockPlatform,
    stockVersion: navigator._nativeRoot?.stockDialogVersion ?? 0,
    dismissible: barrierDismissible,
  );

  return navigator._pushRoute(
    _DialogRoute<T>(
      route,
      settings: routeSettings,
      builder: (_) => _NativeDialogContent(
        builder,
        route,
        theme,
        callerDirection,
        useSafeArea,
      ),
    ),
    coalesce: false,
  );
}

final class _DialogRoute<T> extends NativePageRoute<T> {
  _DialogRoute(this._dialogSpec, {required super.builder, super.settings});

  final _DialogRouteSpec<T> _dialogSpec;

  @override
  NavigationRouteSpec<T> get _spec => _dialogSpec;
}

final class _DialogRouteSpec<T> extends NavigationRouteSpec<T> {
  _DialogRouteSpec({
    required this.retained,
    required this.stockPlatform,
    required this.stockVersion,
    required this.dismissible,
  }) : super(
         // The object must have a different identity for each invocation.
         // ignore: prefer_const_constructors
         key: ValueKey(Object()),
         compatibility: _DialogRoute<T>,
         presentation: const NavigationPresentation.sheet(),
       );

  final NavigationPresentation? retained;
  final int? stockPlatform;
  final int stockVersion;
  final bool dismissible;
  NavigationPresentation? _selected;
  Object? _error;
  List<T?> _results = [];

  @override
  NavigationPresentation get presentation =>
      _selected ?? const NavigationPresentation.sheet();

  @override
  bool get selectsPresentationFromRoot => true;

  @override
  Object? get presentationSelectionError => _error;

  AlertDialogController? _controller;
  List<String> _fieldIds = const [];
  Set<int> _captureIndices = const {};
  int _choiceCount = 0;
  bool _single = false;

  @override
  bool acceptsStockAction(int index) {
    if (index < 0 || index >= _results.length) return false;
    if (index >= presentation.stockDialog!.actions.length) return true;
    return _controller != null || super.acceptsStockAction(index);
  }

  @override
  T? stockDialogResult(int action, String? input) {
    final result = _results[action];
    if (!_captureIndices.contains(action)) {
      if (input != null) throw const FormatException('Unexpected alert input');
      return result;
    }
    if (input == null || result is! AlertDialogSubmission) {
      throw const FormatException('Missing alert input');
    }
    final values = jsonDecode(input);
    if (values is! List) throw const FormatException('Malformed alert input');
    if (_fieldIds.isNotEmpty) {
      if (values.length != _fieldIds.length ||
          values.any((v) => v is! String)) {
        throw const FormatException('Invalid prompt fields');
      }
      return result._withInput(
            Map.fromIterables(_fieldIds, values.cast<String>()),
            const [],
          )
          as T;
    }
    if ((_single && values.length > 1) ||
        values.toSet().length != values.length ||
        values.any((i) => i is! int || i < 0 || i >= _choiceCount)) {
      throw const FormatException('Invalid checked items');
    }
    return result._withInput(const {}, values.cast<int>()) as T;
  }

  String? _configure(AlertDialog<Object?> candidate, int platform) {
    final android = platform == 2 ? candidate.android : null;
    _validateBinding(android?.binding, stockVersion);
    final fields = candidate.fields;
    final actions = candidate.actions;
    final capture = [
      for (var i = 0; i < actions.length; i++)
        if (actions[i]._capturesInput) i,
    ];
    _captureIndices = capture.toSet();

    final icons = {
      if (platform == 2)
        for (var i = 0; i < actions.length; i++)
          i.toString(): ?actions[i].android?.icon,
    };
    _controller = candidate.controller;
    if (_controller?.isAttached == true) {
      throw StateError('Controller already attached.');
    }
    final choices =
        android != null && android.listMode != AndroidAlertListMode.items;
    if (capture.isNotEmpty && fields.isEmpty && !choices) {
      throw ArgumentError(
        'Submit requires text fields or a native choice list.',
      );
    }
    if (fields.isEmpty &&
        android == null &&
        icons.isEmpty &&
        _controller == null) {
      return null;
    }
    if (stockVersion < 4) {
      throw UnsupportedError(
        'Rebuild the native alert host for extended options.',
      );
    }
    if (android != null &&
        (android.items.isNotEmpty || android.itemResults.isNotEmpty) &&
        (fields.isNotEmpty || candidate.content != null)) {
      throw ArgumentError('A native list occupies the alert message panel.');
    }
    if (android != null) {
      if ((android.icon != null && android.iconAttribute != null) ||
          (android.titleLayout != null &&
              (candidate.title != null ||
                  android.icon != null ||
                  android.iconAttribute != null)) ||
          (android.contentLayout != null && fields.isNotEmpty)) {
        throw ArgumentError('Each native alert slot can have only one source.');
      }
      for (final name in [
        android.themeOverlay,
        android.backgroundDrawable,
        android.icon,
        android.iconAttribute,
        android.titleLayout,
        android.contentLayout,
        ...icons.values,
      ].nonNulls) {
        if (!RegExp(r'^[a-zA-Z_][a-zA-Z0-9_.]*$').hasMatch(name)) {
          throw ArgumentError('Use an application resource entry name.');
        }
      }
    }
    if ((android?.icon != null || android?.iconAttribute != null) &&
        candidate.title == null) {
      throw ArgumentError('A Material title icon requires a title.');
    }
    if (fields.any(
          (f) =>
              f.id.trim().isEmpty ||
              f.accessibilityLabel.trim().isEmpty ||
              (f.obscureText && f.initialValue.isNotEmpty),
        ) ||
        fields.map((f) => f.id).toSet().length != fields.length) {
      throw ArgumentError(
        'Provide unique field IDs, accessible names and no initial secrets.',
      );
    }
    for (final field in fields) {
      if (field.keyboardType == TextInputType.multiline ||
          field.textInputAction == TextInputAction.newline ||
          (field.obscureText && ![0, 2].contains(field.keyboardType.index))) {
        throw ArgumentError(
          'Use single-line input and text or number for secure fields.',
        );
      }
    }
    _fieldIds = [for (final f in fields) f.id];
    _choiceCount = android?.items.length ?? 0;
    _single = android?.listMode == AndroidAlertListMode.singleChoice;
    return jsonEncode({
      'fields': [
        for (final f in fields)
          {
            'label': f.accessibilityLabel,
            'hint': f.placeholder ?? '',
            'value': f.initialValue,
            'secure': f.obscureText,
            'keyboard': f.keyboardType.index,
            'signed': f.keyboardType.signed ?? false,
            'decimal': f.keyboardType.decimal ?? false,
            'capitalization': f.textCapitalization.indexCode,
            'action': f.textInputAction.indexCode,
          },
      ],
      'capture': capture,
      'icons': icons,
      ...?android?._encode(),
    });
  }

  bool get selected => _selected != null || _error != null;

  void select(Widget Function() build) {
    try {
      final candidate = build();
      if (candidate is AlertDialog<Object?> && !candidate._custom) {
        if (retained?.androidDialogBinding != null) {
          throw ArgumentError(
            'Use AndroidAlertDialogOptions.binding for a stock alert.',
          );
        }
        final platform = stockPlatform;
        if (platform == null) {
          throw UnsupportedError(
            'This Navigator requires a paired stock alert host. '
            'Check AlertDialog.isSupported(context) before presenting.',
          );
        }
        final actions = candidate.actions;
        if (actions.isEmpty && stockVersion < 2) {
          throw UnsupportedError(
            'This paired stock alert host requires an action. '
            'Rebuild the native host for alerts without actions.',
          );
        }
        final native = _stockActions(actions, platform);
        final title = _stockText(candidate.title);
        final message = _stockText(candidate.content);
        final configuration = _configure(candidate, platform);
        var bytes =
            7 +
            (configuration == null ? 0 : 2 + utf8.encode(configuration).length);
        for (final text in [title, message]) {
          if (text != null) bytes += 2 + utf8.encode(text).length;
        }
        for (final action in native) {
          bytes += 5 + utf8.encode(action.label).length;
        }
        if (bytes > 16384) {
          throw ArgumentError(
            'Stock alert text exceeds the host protocol limit.',
          );
        }
        _results = List.unmodifiable(
          [
            for (final action in actions) action.result,
            if (platform == 2)
              if (candidate.android case final options?)
                if (options.listMode == AndroidAlertListMode.items)
                  for (
                    var i = 0;
                    i <
                        (options.items.isEmpty
                            ? options.itemResults.length
                            : options.items.length);
                    i++
                  )
                    options.itemResults.isEmpty ? null : options.itemResults[i],
          ].map((value) {
            if (!accepts(value)) {
              throw ArgumentError(
                'Alert action result must match showDialog<$T>.',
              );
            }
            return value as T?;
          }),
        );
        _selected = nativeStockDialogPresentation(
          NativeStockDialog(
            title: title,
            message: message,
            dismissible: dismissible,
            actions: native,
            configuration: configuration,
          ),
        );
      } else {
        _selected =
            retained ??
            (throw UnsupportedError(
              'This Navigator has no retained dialog host.',
            ));
      }
    } catch (error) {
      _error = error;
    }
  }
}

void _validateBinding(String? name, int version) {
  if (name == null) return;
  if (name.trim().isEmpty || utf8.encode(name).length > 1024) {
    throw ArgumentError(
      'An Android dialog binding needs a name of 1–1024 UTF-8 bytes.',
    );
  }
  if (version < 5) {
    throw UnsupportedError(
      'Rebuild with Android dialog host 5 for native bindings.',
    );
  }
}

String? _stockText(Widget? label) {
  if (label == null) return null;
  if (label is! Text ||
      label.runtimeType != Text ||
      label.data == null ||
      label.style != null ||
      label.textAlign != null ||
      label.textDirection != null ||
      label.semanticsLabel != null ||
      label.maxLines != null ||
      label.softWrap != null ||
      label.overflow != null ||
      label.textScaler != null ||
      // ignore: deprecated_member_use_from_same_package
      label.textScaleFactor != null) {
    throw ArgumentError('Stock alert slots require unstyled plain Text.');
  }
  return label.data;
}

List<NativeStockDialogAction> _stockActions(
  List<AlertDialogAction<Object?>> actions,
  int platform,
) {
  final material = platform == 2;
  final slots = List<AndroidAlertDialogButton?>.filled(actions.length, null);
  if (material) {
    _assignMaterialSlots(actions, slots);
  } else if (actions.where((action) => action.iosPreferred).length > 1 ||
      actions
              .where((action) => action.style == AlertDialogActionStyle.cancel)
              .length >
          1) {
    throw ArgumentError(
      'UIKit admits one Cancel and one preferred alert action.',
    );
  }

  return [
    for (var index = 0; index < actions.length; index++)
      _nativeStockAction(actions[index], slots[index], material),
  ];
}

NativeStockDialogAction _nativeStockAction(
  AlertDialogAction<Object?> action,
  AndroidAlertDialogButton? slot,
  bool material,
) {
  final label = _stockText(action.child)!;
  if (label.trim().isEmpty) {
    throw ArgumentError('Alert action labels cannot be empty.');
  }
  return (
    label: label,
    style: (material ? action._sharedStyle : action.style).index,
    enabled: action.enabled,
    preferred: !material && action.iosPreferred,
    androidButton: slot == null ? 0 : slot.index + 1,
  );
}

void _assignMaterialSlots(
  List<AlertDialogAction<Object?>> actions,
  List<AndroidAlertDialogButton?> slots,
) {
  final available = {
    AndroidAlertDialogButton.positive,
    AndroidAlertDialogButton.negative,
    AndroidAlertDialogButton.neutral,
  };
  if (actions.length > available.length) {
    throw ArgumentError('Material alerts admit three native button slots.');
  }
  for (var index = 0; index < actions.length; index++) {
    if (actions[index].androidButton case final slot?) {
      if (!available.remove(slot)) {
        throw ArgumentError('Duplicate Material alert button slot.');
      }
      slots[index] = slot;
    }
  }
  for (var index = 0; index < actions.length; index++) {
    if (slots[index] == null &&
        actions[index]._sharedStyle == AlertDialogActionStyle.cancel) {
      const cancel = AndroidAlertDialogButton.negative;
      if (!available.remove(cancel)) {
        throw ArgumentError(
          'Declare distinct slots for Material cancel actions.',
        );
      }
      slots[index] = cancel;
    }
  }
  for (var index = slots.length - 1; index >= 0; index--) {
    if (slots[index] == null) {
      final slot = available.first;
      available.remove(slot);
      slots[index] = slot;
    }
  }
}

class _NativeDialogContent extends StatelessWidget {
  const _NativeDialogContent(
    this.builder,
    this.route,
    this.theme,
    this.direction,
    this.useSafeArea,
  );

  final Widget Function(BuildContext) builder;
  final _DialogRouteSpec<Object?> route;
  final ThemeData? theme;
  final TextDirection? direction;
  final bool useSafeArea;

  @override
  Widget build(BuildContext context) {
    final measured =
        context
            .dependOnInheritedWidgetOfExactType<NavigationActivity>()
            ?.hasMeasuredViewport ==
        true;
    Widget content = _DialogBuilder(builder, route, measured);
    if (useSafeArea) {
      content = SafeArea(
        left: measured,
        top: measured,
        right: measured,
        bottom: measured,

        child: content,
      );
    }
    if (theme case final data?) content = Theme(data: data, child: content);
    if (direction case final textDirection?) {
      content = Directionality(textDirection: textDirection, child: content);
    }
    return content;
  }
}

class _DialogBuilder extends StatelessWidget {
  const _DialogBuilder(this.builder, this.route, this.measured);

  final Widget Function(BuildContext) builder;
  final _DialogRouteSpec<Object?> route;
  final bool measured;

  @override
  Widget build(BuildContext context) {
    if (!route.selected) route.select(() => builder(context));
    if (route.presentation.stockDialog != null) {
      if (route.stockVersion >= 3) {
        final element = context as Element;
        reportStockAlertTheme(element, (root) {
          return nativeThemeProperties(
            context,
            root.measurementContext,
          )['nativeTheme'];
        });
      }
      if (route._controller case final controller?) {
        return _StockDialogBinding(route, controller);
      }
      return const SizedBox.shrink();
    }
    if (route.presentationSelectionError != null || !measured) {
      return const SizedBox.shrink();
    }

    final content = builder(context);
    if (content is AlertDialog<Object?> && !content._custom) {
      throw StateError(
        'showDialog cannot switch from retained content to a stock alert.',
      );
    }
    return content;
  }
}
