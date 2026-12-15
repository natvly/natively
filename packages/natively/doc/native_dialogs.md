## Present a native alert

Return an `AlertDialog<T>` directly from `showDialog<T>(builder: ...)`. UIKit
presents a `UIAlertController` using `.alert`. Android presents a
`MaterialAlertDialogBuilder` using the app's resolved native alert theme.
The platform lays out the alert, names and styles its actions, and handles
activation and dismissal. Supply an optional `title` and `content` as plain
`Text('…')`. The text supplies a native title or message string.

Copy the [complete alert example](https://github.com/binemmanuel/natively/blob/main/packages/natively/example/native_alert_dialog.dart)
into a generated app's `lib/main.dart`. In a vendored SDK, find the same file
at `packages/natively/example/native_alert_dialog.dart`.

## Handle results and cancellation

Each `AlertDialogAction<T>` declares a visible label with `child: Text('…')`
and can supply a typed `result`. The platform creates the accessible native
button with that label. Use a nonblank plain string. Rich text, custom styles,
text layout overrides and separate semantic labels are unsupported. The
definition is fixed while the alert is open.

Await `showDialog<T>` and handle the result after the alert has dismissed.
The action has no `onPressed` callback. For example, the runnable draft alert
returns a distinct enum value for **Keep editing**, **Remind me later** or
**Discard**. An action whose result is null and a native dismissal without
an action both produce null. Use a non-null value on the declared cancel
button to distinguish it from native dismissal.

On Android, `barrierDismissible: true` allows Back and outside touch to
close the alert without a result. UIKit stock alerts ignore outside taps.
Setting `barrierDismissible: false` keeps Android open on Back and outside
touch while letting declared actions and explicit `Navigator.pop` close it.
UIKit always owns stock alert placement and safe areas.

## Configure platform action roles

| Option | iOS | Android |
| --- | --- | --- |
| `style: .standard` | Regular native action | Assigned native button slot |
| `style: .cancel` | UIKit cancel action, at most one | Uses the negative slot when `androidButton` is omitted |
| `style: .destructive` | UIKit destructive treatment | Uses the assigned slot's native theme |
| `iosPreferred: true` | Marks one action as preferred | Has no effect |
| `androidButton` | Has no effect | Explicit positive, negative or neutral slot |
| `enabled: false` | Displays a disabled native action | Displays a disabled native button |

Material alerts have one positive, one neutral and one negative slot. The
framework reserves all explicit slots first, then assigns an implicit cancel
action to negative. Give conflicting cancel actions distinct explicit slots.
Assign remaining slots from the last declaration to the first, preferring
positive, negative, then neutral. One ordinary action is positive. Two are
negative and positive. Three are neutral, negative and positive. Set slots
explicitly to preserve an earlier assignment.
The native layout determines the buttons' on-screen order.

The example opens the same alert with its reminder enabled or disabled. Its
enabled reminder is preferred on iOS and neutral on Android. Its discard
action uses UIKit's destructive treatment and Android's positive slot.

## Open an alert without buttons

Omit `actions` or pass an empty list. Neither platform adds a close button.
Arrange a way to finish the operation, such as popping the same navigator when
your work completes. This is especially important on UIKit, where touching
outside a stock alert leaves it open. The example simulates work completing
after two seconds and closes the alert with `navigator.pop<bool>(true)`.

`AlertDialog.isSupported(context)` checks whether the selected navigator has
a stock alert host. Host capability 1 requires at least one action.
Capability 2 and later support alerts without buttons. Rebuild the paired native
host before using an empty action list. An older paired host reports an
unsupported request before presenting anything. This capability is a build
property and is independent of the device's OS version.

## Use the caller's theme

Stock alert capability 3 uses the caller's `ThemeData.colorScheme`. A theme
shared with the selected navigator updates the open alert when its palette
changes. A nearer local `Theme` is captured at opening and supplies that
presentation's palette. Capability 1 and 2 use the native theme.

On Android, `surfaceContainerHigh` colors the Material container, `onSurface`
colors the title and supplies the disabled action color, and
`onSurfaceVariant` colors the message. `primary` supplies the ordinary action
color and ripple, with an explicit `ThemeData.accentColor` taking precedence.
Material still supplies disabled and interaction opacity. A component style
with different native colors retains those colors. Removing the Dart
palette restores the current native colors on the open alert.

On iOS, UIKit uses the scheme's light or dark brightness. UIKit supplies its
own stock surface, title, message and action colors. An absent scheme lets
the alert follow the system appearance.

## Present retained content

A different builder root is retained content. For example, a text editor
returned directly from `showDialog` can keep its state as the popup resizes.
Android uses the native Material custom panel. On iPhone UIKit presents a
centered custom panel with a backdrop. Rebuild older native hosts to enable
this presentation. A missing capability never falls back to a sheet. Use the direct
`AlertDialog` root for a stock Apple alert. `useSafeArea` applies to retained
content. Keep sheet-specific navigation on the sheet API.

## Compose a title, body and actions

The custom body fills the available width inside the panel padding. Give
each editor an accessible name or a meaningful hint, such as
`TextField(decoration: InputDecoration(hintText: 'Message draft'))`.
The dialog title does not automatically label a child editor. Keep durable
drafts in app storage if they must survive process death.

Use `AlertDialog.custom` when any slot needs a mounted widget or a callback
that can leave the dialog open. `actionArea` accepts a single widget, so a
Row or Column can contain several buttons. The calling code decides which
button closes the dialog and what it returns.

```dart
final saved = await showDialog<bool>(
  context: context,
  barrierDismissible: false,

  builder: (dialogContext) {
    return AlertDialog<bool>.custom(
      title: const Text('Edit draft'),

      content: const TextField(),

      actionArea: Row(
        mainAxisSize: .min,

        children: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),

            child: const Text('Cancel'),
          ),

          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),

            child: const Text('Save'),
          ),
        ],
      ),
    );
  },
);
```

The example returns a decision. Supply a text controller if you need the
edited value. Put long content inside a scrollable body. A stock button
always dismisses, so the custom footer never converts a widget into an
AlertDialogAction. Use `isDialogSupported(context)` for widget content.
Use `AlertDialog.isSupported(context, requireActionless: true)` for stock
alerts without buttons or `requireTheme: true` for stock theme projection.

The builder runs first with the presenting geometry to select a presentation.
Retained content rebuilds with its actual bounds. Keep the builder free of
side effects, keep the presentation kind stable, and allocate controllers in
State. A plain stock declaration must be the immediate result of the builder.

## Declare independent platform roles

```dart
const discard = AlertDialogAction<bool>.label(
  'Discard',
  result: true,
  ios: IOSAlertDialogAction(style: .destructive),
  android: AndroidAlertDialogAction(button: .positive),
);
```

The string becomes the accessible native label. UIKit's preferred action
is emphasized as the default choice. It does not run automatically. A
UIKit cancel role on this constructor has no effect on Android. The older
child-based constructor retains its shared cancel hint.

## Native prompts and choices

On a version 4 stock host, use `AlertDialogField` for single-line inputs
and `AlertDialogAction.submit` to collect their values on activation.
UIKit creates alert text fields. Android creates native editors inside
the Material custom view. The platform owns focus, keyboard and editing.

```dart
final response = await showDialog<AlertDialogSubmission<bool>>(
  context: context,

  builder: (_) {
    return AlertDialog<AlertDialogSubmission<bool>>(
      title: const Text('Sign in'),

      fields: const [
        AlertDialogField(
          id: 'email',
          accessibilityLabel: 'Email address',
          keyboardType: TextInputType.emailAddress,
          textInputAction: TextInputAction.next,
        ),

        AlertDialogField(
          id: 'password',
          accessibilityLabel: 'Password',
          obscureText: true,
        ),
      ],

      actions: [
        const AlertDialogAction.label(
          'Cancel',
          ios: IOSAlertDialogAction(style: .cancel),
          android: AndroidAlertDialogAction(button: .negative),
        ),

        AlertDialogAction.submit('Sign in', result: true),
      ],
    );
  },
);
```

Read `response?.fields['email']` after dismissal. Normal actions and
system cancellation never capture draft values. Secure fields must start
empty. Do not log submissions. The keyboard return key is a platform hint.
Use a custom dialog for validation that needs live editor access.

On Android, pass `AndroidAlertDialogOptions<T>` to the stock constructor.
A plain list closes on selection and returns the corresponding item result.
For example, use this declaration on the Android branch of a builder.

```dart
const AlertDialog<int>(
  title: Text('Choose a workspace'),
  android: AndroidAlertDialogOptions(
    items: ['Personal', 'Team'],
    itemResults: [1, 2],
  ),
)
```

For radio buttons or checkboxes use `listMode: .singleChoice` or
`.multiChoice`, supply zero-based `selectedIndices`, and use a submit action
with `showDialog<AlertDialogSubmission<bool>>`. Read `response?.selectedIndices`.
The native list occupies the message panel. Use a widget dialog on iOS for
choices because UIKit alerts have no list slot.

Android options also accept application resource names for title and button
icons, icon attribute, overlay, background drawable, title and content XML
layouts. Keep resources referenced only by name in release builds. Supply
directional insets in dp. A title layout replaces the title and icon.
A content layout uses the same panel as prompt fields. XML views are
Android-owned and supply no automatic Dart result. Choose `useNativeColors`
to preserve XML colors even where they match default role colors. The
dismissal modes are locked, Back only, or Back and outside tap.

## Live stock updates

Pass an `AlertDialogController` to one stock dialog. While `isAttached` is
true, `updateText(title: 'Ready')` replaces an existing title,
`setActionEnabled(1, true)` enables the second declared button, and
`setIOSPreferredAction(1)` requests UIKit emphasis. Pass null to clear
the preference. An update cannot introduce a missing slot or replace
the buttons. Android ignores the iOS preference.

Check `AlertDialog.isSupported` with `requireNativeInput`,
`requireLiveUpdates`, or `requireAndroidOptions` before using these extensions
with an older paired SDK. A native rebuild is required after an upgrade.

## Use a native Android adapter, cursor or key listener

Android host 5 adds a per-presentation binding. Use it for Android objects
that need to stay in the Android process. A Dart list of labels still needs
only `items`. Check `AlertDialog.isSupported(context, requireAndroidBinding: true)`
for host support. Your Application must also implement the provider.

```dart
final city = await showDialog<int>(
  context: context,

  builder: (_) {
    return const AlertDialog<int>(
      title: Text('City'),

      android: AndroidAlertDialogOptions(
        binding: 'cities',
        itemResults: [11, 22],
      ),
    );
  },
);
```

Implement `com.natively.android.NativelyDialogProvider` on your existing
Android Application. Keep its initialization and add this override.

```kotlin
override fun createDialogBinding(name: String): NativelyDialogBinding =
    when (name) {
        "cities" -> CityBinding()
        "review" -> ReviewBinding()
        else -> error("Unknown dialog binding $name")
    }
```

Use the platform builder directly from Kotlin. Here `selectItem` maps the
clicked position to the corresponding Dart result. Keep that order stable
while the alert is open. A cursor needs an integer `_id` column.

```kotlin
import android.content.DialogInterface
import android.database.MatrixCursor
import com.google.android.material.dialog.MaterialAlertDialogBuilder
import com.natively.android.NativelyDialogBinding
import com.natively.android.NativelyDialogProvider

class CityBinding : NativelyDialogBinding {
    private val rows = MatrixCursor(arrayOf("_id", "name")).apply {
        addRow(arrayOf<Any>(11, "Paris"))
        addRow(arrayOf<Any>(22, "Lagos"))
    }

    override fun configure(
        builder: MaterialAlertDialogBuilder,
        selectItem: DialogInterface.OnClickListener?
    ) {
        builder.setCursor(rows, requireNotNull(selectItem), "name")
    }

    override fun close() = rows.close()
}
```

For an existing ListAdapter use `builder.setAdapter(adapter, requireNotNull(selectItem))`.
For single or multiple choice cursor lists use Material's native choice
overloads, keep selection in the binding and handle changes in Kotlin.
Only dismissing rows use the supplied item listener. Leave `itemResults`
empty for native-only listeners. The controller never owns an app cursor.

## Combine a widget body with native Material actions

```dart
await showDialog<void>(
  context: context,
  androidBinding: 'review',

  builder: (_) => const Text('Check your changes.'),
);
```

```kotlin
class ReviewBinding : NativelyDialogBinding {
    override fun configure(
        builder: MaterialAlertDialogBuilder,
        selectItem: DialogInterface.OnClickListener?
    ) {
        builder.setTitle("Review")
        builder.setPositiveButton("Done") { _, _ -> /* Native callback */ }
        builder.setOnKeyListener { _, key, event ->
            key == android.view.KeyEvent.KEYCODE_F1 &&
                event.action == android.view.KeyEvent.ACTION_DOWN
        }
    }
}
```

The retained body owns setView. Use setTitle or setCustomTitle for native
title content. Widget titles can also live in the Dart body. Native-only
buttons dismiss with null. For an explicit typed Dart result use a stock
AlertDialogAction or a widget action with Navigator.pop. Android bindings
have no effect on iOS, so supply an appropriate iOS action there.

configure runs on the UI thread for the real builder. onShown receives
the actual AppCompat AlertDialog for native controls, including XML views.
close releases app resources. Never replace the fragment's dismissal or
cancel listeners, retain its window after close, or replace slots already
owned by the route. Android decides key dispatch synchronously. System
gestures such as predictive Back remain under Android cancellation policy.
