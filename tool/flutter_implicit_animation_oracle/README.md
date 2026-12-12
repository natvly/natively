# Pinned Flutter implicit animation oracle

Run the widget tests with Flutter **3.47.2** and Dart **3.13.2**, framework
revision `d3b14c876900e553bc736ca19295fc09e3853e8e`. Recorded on
2026-11-28. Fixture schema version 1.

```sh
flutter --version --machine
cd tool/flutter_implicit_animation_oracle
flutter test --reporter expanded
```

The expected values come from independently specified geometry and timing.
The pinned Flutter tests establish layout, nullable inputs, mid-flight
retargeting, changing the callback and duration, callback lifecycle, curve
replacement, directional geometry and platform reduced motion. They do not
exercise Natively or establish native presentation and hit testing.
