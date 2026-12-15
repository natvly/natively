/// Natively FFI library.
///
/// Architecturally owns the C ABI definitions, memory layout, binary wire encoding,
/// and FFI transport.
///
/// See `docs/MODULE_BOUNDARIES.md`, `docs/FFI_ABI.md`, and `ARCHITECTURE.md`.
library;

export 'src/transport/bindings.dart'
    show
        NativeClipboardGetTextFn,
        NativeClipboardHasTextFn,
        NativeClipboardSetTextFn,
        NativeEventCallback,
        NativeResolveColorFn,
        NativePrepareVisibleRange,
        NativeSetLazyRangePreparer,
        NativeGetEnvironmentFn,
        NativeMeasureTextFn,
        NativeMeasureTextWithDiagnosticsFn,
        NativelyFfiBindings;
export 'src/transport/ffi_clipboard_service.dart' show FfiClipboardService;
export 'src/transport/ffi_color_service.dart' show FfiColorSnapshotService;
export 'src/transport/ffi_consumer.dart' show FfiMutationConsumer;
export 'src/transport/ffi_event_bridge.dart' show FfiEventBridge;
export 'src/transport/ffi_ingress_bridge.dart'
    show FfiIngressBridge, NativeIngressDelivery;
export 'src/transport/ffi_lazy_range_bridge.dart' show FfiLazyRangeBridge;
export 'src/transport/ffi_measurement_transport.dart'
    show FfiMeasurementTransport;
export 'src/transport/ffi_standalone_accessory_layout_bridge.dart'
    show FfiStandaloneAccessoryLayoutBridge;
export 'src/wire/decoder.dart' show BinaryMutationBatchDecoder;
export 'src/wire/encoder.dart' show BinaryMutationBatchEncoder;
export 'src/wire/environment_wire.dart'
    show NativeEnvironmentCodec, NativeEnvironmentSnapshot;
export 'src/wire/measurement_decoder.dart'
    show
        NativeMeasurementResult,
        NativeParagraphResult,
        NativeConfiguredButtonContext,
        NativelyMeasurementDecoder;
export 'src/wire/measurement_encoder.dart'
    show
        NativeMeasurementRequest,
        NativeParagraphRequest,
        NativeProgressIndicatorRequest,
        NativeConfiguredButtonRequest,
        NativeStaticAppBarRequest,
        NativeAppBarSubtreeSize,
        NativeSystemSymbolRequest,
        NativeMeasurementSpan,
        NativelyMeasurementEncoder;
export 'src/wire/measurement_protocol.dart' show NativelyMeasurementProtocol;
export 'src/wire/navigation_wire.dart' show NativeNavigationCodec;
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
export 'src/wire/publication_wire.dart' show NativePublicationCodec;
