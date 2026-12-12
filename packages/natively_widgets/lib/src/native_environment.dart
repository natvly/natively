import 'package:natively_native_model/natively_native_model.dart';

import 'media_query.dart';

/// Converts a native snapshot while preserving root/route appearance provenance.
MediaQueryData snapshotToMediaQueryData(NativeEnvironmentSnapshot snapshot) =>
    mediaQueryDataFromNativeSnapshot(snapshot);
