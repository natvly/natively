/// Natively FFI library.
///
/// Architecturally owns the C ABI definitions, memory layout, binary wire encoding,
/// and FFI transport.
///
/// See `docs/MODULE_BOUNDARIES.md`, `docs/FFI_ABI.md`, and `ARCHITECTURE.md`.
library;

export 'src/transport/bindings.dart'
    show NativeEventCallback, NativelyFfiBindings;
export 'src/transport/ffi_consumer.dart' show FfiMutationConsumer;
export 'src/transport/ffi_event_bridge.dart' show FfiEventBridge;
export 'src/wire/decoder.dart' show BinaryMutationBatchDecoder;
export 'src/wire/encoder.dart' show BinaryMutationBatchEncoder;
export 'src/wire/protocol.dart'
    show
        NativeHostErrorCode,
        NativeOpcode,
        NativeValueTag,
        NativelyHostException,
        NativelyWireFormatException,
        nativelyWireAbiVersion,
        nativelyWireHeaderLength,
        nativelyWireMagic;
