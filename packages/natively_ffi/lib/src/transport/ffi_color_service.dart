import 'dart:convert';
import 'dart:ffi';

import 'package:natively_foundation/natively_foundation.dart';

import '../wire/protocol.dart';
import 'bindings.dart';

/// Bounded synchronous snapshot read. The public Future is scheduled by widgets;
/// native code completes on the UI thread before any allocation is released.
final class FfiColorSnapshotService implements ColorSnapshotService {
  FfiColorSnapshotService({required this.bindings})
    : version = bindings.colorVersion?.call() ?? 0;

  final NativelyFfiBindings bindings;

  static final _malloc = DynamicLibrary.process()
      .lookupFunction<
        Pointer<Uint8> Function(IntPtr),
        Pointer<Uint8> Function(int)
      >('malloc');
  static final _free = DynamicLibrary.process()
      .lookupFunction<Void Function(Pointer), void Function(Pointer)>('free');

  @override
  final int version;

  @override
  Color resolve(int nativeNodeId, Color color) {
    final read = bindings.resolveColor;
    if (version < (color.requiresAndroidColorHost ? 2 : 1) || read == null) {
      throw UnsupportedError(
        'Native color snapshot capability 1 is unavailable.',
      );
    }
    if (nativeNodeId <= 0) {
      throw ArgumentError.value(nativeNodeId, 'nativeNodeId');
    }
    final bytes = utf8.encode(jsonEncode(color.toColorRecord()));
    if (bytes.length > 0xffffffff) {
      throw ArgumentError('Color exceeds native record length.');
    }
    final input = _malloc(bytes.length);
    if (input == nullptr) throw const OutOfMemoryError();
    Pointer<Uint8> output = nullptr;
    try {
      input.asTypedList(bytes.length).setAll(0, bytes);
      output = _malloc(40);
      if (output == nullptr) throw const OutOfMemoryError();
      final rgba = output.cast<Double>();
      final space = (output + 32).cast<Uint32>();
      final result = read(nativeNodeId, input, bytes.length, rgba, space);
      if (result != 0) {
        throw NativelyHostException(result, 'Explicit color snapshot');
      }
      final channels = rgba.asTypedList(4);
      if (space.value >= ColorSpace.values.length ||
          channels.any((v) => !v.isFinite) ||
          channels[0] < 0 ||
          channels[0] > 1) {
        throw const FormatException(
          'Native color snapshot contains invalid components.',
        );
      }
      return Color.from(
        alpha: channels[0],
        red: channels[1],
        green: channels[2],
        blue: channels[3],
        colorSpace: ColorSpace.values[space.value],
      );
    } finally {
      if (output != nullptr) _free(output);
      _free(input);
    }
  }
}
