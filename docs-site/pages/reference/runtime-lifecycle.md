## Reload or restart

Use hot reload when editing Dart widgets and you want to keep compatible state, such as a counter or a text field's current value. Stop and rebuild the native app after editing Swift or Kotlin.

Use hot restart when you want a fresh start. The Dart app and its native views start again, which resets state such as an in-memory counter.

## Framework error reporting

Start with the console when a screen fails to build or update. If your app needs to record handled framework errors, register a callback with `setFrameworkErrorObserver`. Startup checks can also throw from `runApp`, and independent app exceptions still use normal Dart error handling.

Register the callback before calling `runApp` if you need to observe managed errors from startup. `FrameworkErrorDetails` supplies the exception, stack, operation and an optional diagnostic context. Keep the observer separate from the UI that failed.

```dart
setFrameworkErrorObserver((details) {
  reportFailure(details.operation, details.exception, details.stack);
});
```

Replace `reportFailure` with your app's diagnostic function. Pass null to clear the observer. This adds an observer to handled framework errors. Keep ordinary error handling for your own asynchronous operations.
