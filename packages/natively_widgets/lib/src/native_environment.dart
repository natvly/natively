import 'package:natively_native_model/natively_native_model.dart';

import 'media_query.dart';

/// Converts a NATE v2 [NativeEnvironmentSnapshot] into [MediaQueryData].
MediaQueryData snapshotToMediaQueryData(NativeEnvironmentSnapshot snapshot) {
  return MediaQueryData(
    size: Size(snapshot.logicalWidth, snapshot.logicalHeight),
    devicePixelRatio: snapshot.devicePixelRatio,
    textScaleFactor: snapshot.textScaleFactor,
    padding: EdgeInsets.fromLTRB(
      snapshot.paddingLeft,
      snapshot.paddingTop,
      snapshot.paddingRight,
      snapshot.paddingBottom,
    ),
    viewPadding: EdgeInsets.fromLTRB(
      snapshot.viewPaddingLeft,
      snapshot.viewPaddingTop,
      snapshot.viewPaddingRight,
      snapshot.viewPaddingBottom,
    ),
    viewInsets: EdgeInsets.fromLTRB(
      snapshot.viewInsetsLeft,
      snapshot.viewInsetsTop,
      snapshot.viewInsetsRight,
      snapshot.viewInsetsBottom,
    ),
    systemGestureInsets: EdgeInsets.fromLTRB(
      snapshot.systemGestureInsetsLeft,
      snapshot.systemGestureInsetsTop,
      snapshot.systemGestureInsetsRight,
      snapshot.systemGestureInsetsBottom,
    ),
  );
}
