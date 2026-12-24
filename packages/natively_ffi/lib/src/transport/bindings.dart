import 'dart:convert';
import 'dart:ffi';
import 'dart:io';

import '../wire/environment_wire.dart';

/// Native C function signature for querying the host ABI version.
typedef _AbiVersionC = Uint32 Function();

/// Dart signature for querying the host ABI version.
typedef NativeAbiVersionFn = int Function();

/// Caller-owned ADR-0078 color snapshot buffers. No pointer is retained.
typedef _ResolveColorC =
    Int32 Function(
      Uint64,
      Pointer<Uint8>,
      Uint32,
      Pointer<Double>,
      Pointer<Uint32>,
    );
typedef NativeResolveColorFn =
    int Function(int, Pointer<Uint8>, int, Pointer<Double>, Pointer<Uint32>);

/// Native C function signature for applying a contiguous mutation buffer.
/// Uses fixed-width [Uint64] length parameter.
typedef _ApplyMutationsC = Int32 Function(Pointer<Uint8> bytes, Uint64 length);

/// Dart signature for applying a contiguous mutation buffer.
typedef NativeApplyMutationsFn = int Function(Pointer<Uint8> bytes, int length);

typedef _ApplyDetachedOrdinaryRemovalC =
    Int32 Function(Pointer<Uint8> bytes, Uint64 length, Uint64 oldRoot);
typedef NativeApplyDetachedOrdinaryRemovalFn =
    int Function(Pointer<Uint8> bytes, int length, int oldRoot);

/// Native C callback signature for event dispatching from native host to Dart.
/// Uses fixed-width [Uint64] payload length parameter.
typedef NativeEventCallback =
    Void Function(
      Uint64 nodeId,
      Pointer<Char> eventType,
      Pointer<Uint8> payload,
      Uint64 payloadLen,
    );

/// Native C function signature for registering an event dispatcher callback.
typedef _RegisterEventDispatcherC =
    Void Function(Pointer<NativeFunction<NativeEventCallback>> callback);

/// Dart signature for registering an event dispatcher callback.
typedef NativeRegisterEventDispatcherFn =
    void Function(Pointer<NativeFunction<NativeEventCallback>> callback);

/// Native C function signature for setting the externally owned platform root view.
typedef _SetRootViewC = Void Function(Pointer<Void> hostView);

/// Dart signature for setting the externally owned platform root view.
typedef NativeSetRootViewFn = void Function(Pointer<Void> hostView);

/// Native C function signature for explicitly mounting a logical node as content root.
typedef _MountContentRootC = Int32 Function(Uint64 nodeId);

/// Dart signature for explicitly mounting a logical node as content root.
typedef NativeMountContentRootFn = int Function(int nodeId);

/// Native C function signature for resetting all host state.
typedef _NavigationEpochC = Uint64 Function();

/// Native process identity for the current application session; zero is unavailable.
typedef NativeNavigationEpochFn = int Function();

typedef _ResetC = Void Function();

/// Dart signature for resetting all host state.
typedef NativeResetFn = void Function();

/// Native C function signature for inspecting a registered view pointer.
typedef _GetViewC = Pointer<Void> Function(Uint64 nodeId);

/// Dart signature for inspecting a registered view pointer.
typedef NativeGetViewFn = Pointer<Void> Function(int nodeId);

/// Native C function signature for querying the host registry view count.
/// Uses fixed-width [Uint64] return type.
typedef _ViewCountC = Uint64 Function();

/// Dart signature for querying the host registry view count.
typedef NativeViewCountFn = int Function();

/// Native C function signature for injecting a test event.
typedef _TriggerEventC = Int32 Function(Uint64 nodeId, Pointer<Char> eventType);

/// Dart signature for injecting a test event.
typedef NativeTriggerEventFn =
    int Function(int nodeId, Pointer<Char> eventType);

/// Native C function signature for querying host readiness.
typedef _IsHostReadyC = Int32 Function();

/// Dart signature for querying host readiness.
typedef NativeIsHostReadyFn = int Function();

/// Native C function signature for native text measurement batch.
typedef _MeasureTextC =
    Int32 Function(
      Pointer<Uint8> requestBytes,
      Uint64 requestLen,
      Pointer<Uint8> responseBytes,
      Uint64 responseCapacity,
      Pointer<Uint64> outResponseLen,
    );

/// Dart signature for native text measurement batch.
typedef NativeMeasureTextFn =
    int Function(
      Pointer<Uint8> requestBytes,
      int requestLen,
      Pointer<Uint8> responseBytes,
      int responseCapacity,
      Pointer<Uint64> outResponseLen,
    );

typedef _MeasureTextWithDiagnosticsC =
    Int32 Function(
      Pointer<Uint8>,
      Uint64,
      Pointer<Uint8>,
      Uint64,
      Pointer<Uint64>,
      Pointer<Uint8>,
      Uint64,
      Pointer<Uint64>,
    );

typedef NativeMeasureTextWithDiagnosticsFn =
    int Function(
      Pointer<Uint8>,
      int,
      Pointer<Uint8>,
      int,
      Pointer<Uint64>,
      Pointer<Uint8>,
      int,
      Pointer<Uint64>,
    );

/// Native C function signature for querying the host environment snapshot.
typedef _GetEnvironmentC =
    Int32 Function(Pointer<Uint8> outBuffer, Uint64 bufferLen);

/// Dart signature for querying the host environment snapshot.
typedef NativeGetEnvironmentFn =
    int Function(Pointer<Uint8> outBuffer, int bufferLen);

/// Native C function signature for setting plain text on the system clipboard.
typedef _ClipboardSetTextC =
    Int32 Function(Pointer<Uint8> utf8Bytes, Uint64 len);

/// Dart signature for setting plain text on the system clipboard.
typedef NativeClipboardSetTextFn =
    int Function(Pointer<Uint8> utf8Bytes, int len);

/// Native C function signature for getting plain text from the system clipboard.
typedef _ClipboardGetTextC =
    Int32 Function(
      Pointer<Uint8> outBuffer,
      Uint64 capacity,
      Pointer<Uint64> outLen,
    );

/// Dart signature for getting plain text from the system clipboard.
typedef NativeClipboardGetTextFn =
    int Function(
      Pointer<Uint8> outBuffer,
      int capacity,
      Pointer<Uint64> outLen,
    );

/// Native C function signature for checking if the system clipboard has text.
typedef _ClipboardHasTextC = Int32 Function();

/// Dart signature for checking if the system clipboard has text.
typedef NativeClipboardHasTextFn = int Function();

/// ADR-0043 optional scalar request/result capability; platform-thread only.
typedef NativePrepareVisibleRange =
    Int32 Function(Int64, Double, Double, Double, Double, Double);
typedef _SetLazyRangePreparerC =
    Void Function(Pointer<NativeFunction<NativePrepareVisibleRange>>);
typedef NativeSetLazyRangePreparer =
    void Function(Pointer<NativeFunction<NativePrepareVisibleRange>>);

/// Direct FFI bindings to the canonical Natively C host ABI.
///
/// Encapsulates all dynamic function lookups from the native host library
/// (e.g. `libNativelyIos.dylib`, `libnatively_android.so`, or process symbols).
/// All length and count parameters use fixed-width 64-bit integer types
/// to preserve cross-platform ABI stability.
class NativelyFfiBindings {
  /// Resolves all C ABI function pointers from [library].
  ///
  /// Uses [prefix] (defaults to `'natively_ios'`).
  NativelyFfiBindings(DynamicLibrary library, {String prefix = 'natively_ios'})
    : lazyRangePreparationAbiVersion =
          library.providesSymbol('${prefix}_lazy_range_preparation_abi_version')
          ? library.lookupFunction<_AbiVersionC, NativeAbiVersionFn>(
              '${prefix}_lazy_range_preparation_abi_version',
            )
          : null,
      setLazyRangePreparer =
          library.providesSymbol('${prefix}_set_lazy_range_preparer')
          ? library.lookupFunction<
              _SetLazyRangePreparerC,
              NativeSetLazyRangePreparer
            >('${prefix}_set_lazy_range_preparer')
          : null,
      abiVersion = library.lookupFunction<_AbiVersionC, NativeAbiVersionFn>(
        '${prefix}_abi_version',
      ),
      requestRuntimeFrame =
          library.providesSymbol('${prefix}_request_runtime_frame')
          ? library.lookupFunction<Void Function(), void Function()>(
              '${prefix}_request_runtime_frame',
            )
          : null,
      applyMutations = library
          .lookupFunction<_ApplyMutationsC, NativeApplyMutationsFn>(
            '${prefix}_apply_mutations',
          ),
      applyDetachedOrdinaryRemoval =
          library.providesSymbol('${prefix}_apply_detached_ordinary_removal_v1')
          ? library.lookupFunction<
              _ApplyDetachedOrdinaryRemovalC,
              NativeApplyDetachedOrdinaryRemovalFn
            >('${prefix}_apply_detached_ordinary_removal_v1')
          : null,
      registerEventDispatcher = library
          .lookupFunction<
            _RegisterEventDispatcherC,
            NativeRegisterEventDispatcherFn
          >('${prefix}_register_event_dispatcher'),
      setRootView = library.lookupFunction<_SetRootViewC, NativeSetRootViewFn>(
        '${prefix}_set_root_view',
      ),
      mountContentRoot = library
          .lookupFunction<_MountContentRootC, NativeMountContentRootFn>(
            '${prefix}_mount_content_root',
          ),
      reset = library.lookupFunction<_ResetC, NativeResetFn>('${prefix}_reset'),
      navigationEpoch = library
          .lookupFunction<_NavigationEpochC, NativeNavigationEpochFn>(
            '${prefix}_navigation_epoch',
          ),
      supportsScopedRetirement =
          library.providesSymbol('${prefix}_supports_scoped_retirement')
          ? library.lookupFunction<_AbiVersionC, NativeAbiVersionFn>(
              '${prefix}_supports_scoped_retirement',
            )
          : null,
      supportsZeroEditNavigation =
          library.providesSymbol('${prefix}_supports_zero_edit_navigation')
          ? library.lookupFunction<_AbiVersionC, NativeAbiVersionFn>(
              '${prefix}_supports_zero_edit_navigation',
            )
          : null,
      getView = library.lookupFunction<_GetViewC, NativeGetViewFn>(
        '${prefix}_get_view',
      ),
      viewCount = library.lookupFunction<_ViewCountC, NativeViewCountFn>(
        '${prefix}_view_count',
      ),
      triggerEvent = library
          .lookupFunction<_TriggerEventC, NativeTriggerEventFn>(
            '${prefix}_trigger_event',
          ),
      isHostReady = library.providesSymbol('${prefix}_is_host_ready')
          ? library.lookupFunction<_IsHostReadyC, NativeIsHostReadyFn>(
              '${prefix}_is_host_ready',
            )
          : null,
      isMainThread =
          library.providesSymbol(
            prefix == 'natively_android'
                ? 'natively_android_is_main_thread'
                : 'natively_ios_is_main_thread',
          )
          ? library.lookupFunction<Bool Function(), bool Function()>(
              prefix == 'natively_android'
                  ? 'natively_android_is_main_thread'
                  : 'natively_ios_is_main_thread',
            )
          : null,
      reportMetrics =
          library.providesSymbol(
            prefix == 'natively_android'
                ? 'natively_phase5_report'
                : 'natively_phase4_report',
          )
          ? library.lookupFunction<
              Void Function(Int64, Int64),
              void Function(int, int)
            >(
              prefix == 'natively_android'
                  ? 'natively_phase5_report'
                  : 'natively_phase4_report',
            )
          : null,
      measureText = library.providesSymbol('${prefix}_measure_text')
          ? library.lookupFunction<_MeasureTextC, NativeMeasureTextFn>(
              '${prefix}_measure_text',
            )
          : null,
      measureTextWithDiagnostics =
          library.providesSymbol('${prefix}_measure_text_with_diagnostics_v1')
          ? library.lookupFunction<
              _MeasureTextWithDiagnosticsC,
              NativeMeasureTextWithDiagnosticsFn
            >('${prefix}_measure_text_with_diagnostics_v1')
          : null,
      measurementAbiVersion =
          library.providesSymbol('${prefix}_measurement_abi_version')
          ? library.lookupFunction<_AbiVersionC, NativeAbiVersionFn>(
              '${prefix}_measurement_abi_version',
            )
          : null,
      styledButtonMeasurementAbiVersion =
          library.providesSymbol(
            '${prefix}_styled_button_measurement_abi_version',
          )
          ? library.lookupFunction<_AbiVersionC, NativeAbiVersionFn>(
              '${prefix}_styled_button_measurement_abi_version',
            )
          : null,
      navigationBarOptionsVersion =
          library.providesSymbol('${prefix}_navigation_bar_options_version')
          ? library.lookupFunction<_AbiVersionC, NativeAbiVersionFn>(
              '${prefix}_navigation_bar_options_version',
            )
          : null,
      navigationArtworkVersion =
          library.providesSymbol('${prefix}_navigation_artwork_version')
          ? library.lookupFunction<_AbiVersionC, NativeAbiVersionFn>(
              '${prefix}_navigation_artwork_version',
            )
          : null,
      platformSheetOptionsVersion =
          library.providesSymbol('${prefix}_platform_sheet_options_version')
          ? library.lookupFunction<_AbiVersionC, NativeAbiVersionFn>(
              '${prefix}_platform_sheet_options_version',
            )
          : null,
      iosNavigationBarBadgeAppearanceVersion =
          library.providesSymbol(
            'natively_ios_navigation_bar_badge_appearance_version',
          )
          ? library.lookupFunction<_AbiVersionC, NativeAbiVersionFn>(
              'natively_ios_navigation_bar_badge_appearance_version',
            )
          : null,
      iosNavigationBarAppearanceVersion =
          library.providesSymbol(
            'natively_ios_navigation_bar_appearance_version',
          )
          ? library.lookupFunction<_AbiVersionC, NativeAbiVersionFn>(
              'natively_ios_navigation_bar_appearance_version',
            )
          : null,
      iosStandalonePersistentSearchVersion =
          library.providesSymbol(
            'natively_ios_standalone_persistent_search_version',
          )
          ? library.lookupFunction<_AbiVersionC, NativeAbiVersionFn>(
              'natively_ios_standalone_persistent_search_version',
            )
          : null,
      detachedSearchVersion =
          library.providesSymbol('${prefix}_detached_search_version')
          ? library.lookupFunction<_AbiVersionC, NativeAbiVersionFn>(
              '${prefix}_detached_search_version',
            )
          : null,
      nativeThemeAbiVersion =
          library.providesSymbol('${prefix}_native_theme_abi_version')
          ? library.lookupFunction<_AbiVersionC, NativeAbiVersionFn>(
              '${prefix}_native_theme_abi_version',
            )
          : null,
      nativeButtonIconMetricsAbiVersion =
          library.providesSymbol(
            '${prefix}_native_button_icon_metrics_abi_version',
          )
          ? library.lookupFunction<_AbiVersionC, NativeAbiVersionFn>(
              '${prefix}_native_button_icon_metrics_abi_version',
            )
          : null,
      labelButtonVariantsAbiVersion =
          library.providesSymbol('${prefix}_label_button_variants_abi_version')
          ? library.lookupFunction<_AbiVersionC, NativeAbiVersionFn>(
              '${prefix}_label_button_variants_abi_version',
            )
          : null,
      nativeButtonTypographyAbiVersion =
          library.providesSymbol(
            '${prefix}_native_button_typography_abi_version',
          )
          ? library.lookupFunction<_AbiVersionC, NativeAbiVersionFn>(
              '${prefix}_native_button_typography_abi_version',
            )
          : null,
      searchResultsReleasePublication =
          library.providesSymbol(
            'natively_search_results_release_publication_capability',
          )
          ? library.lookupFunction<_AbiVersionC, NativeAbiVersionFn>(
              'natively_search_results_release_publication_capability',
            )
          : null,
      appBarSearchResultsLifecycleVersion =
          library.providesSymbol(
            '${prefix}_app_bar_search_results_lifecycle_version',
          )
          ? library.lookupFunction<_AbiVersionC, NativeAbiVersionFn>(
              '${prefix}_app_bar_search_results_lifecycle_version',
            )
          : null,
      scrollKeyboardDismissalVersion =
          library.providesSymbol('${prefix}_scroll_keyboard_dismissal_version')
          ? library.lookupFunction<_AbiVersionC, NativeAbiVersionFn>(
              '${prefix}_scroll_keyboard_dismissal_version',
            )
          : null,
      scrollPagingVersion =
          library.providesSymbol('${prefix}_scroll_paging_version')
          ? library.lookupFunction<_AbiVersionC, NativeAbiVersionFn>(
              '${prefix}_scroll_paging_version',
            )
          : null,
      listSectionHeadingVersion =
          library.providesSymbol('${prefix}_list_section_heading_version')
          ? library.lookupFunction<_AbiVersionC, NativeAbiVersionFn>(
              '${prefix}_list_section_heading_version',
            )
          : null,
      searchScrollPolicyVersion =
          library.providesSymbol('${prefix}_search_scroll_policy_abi_version')
          ? library.lookupFunction<_AbiVersionC, NativeAbiVersionFn>(
              '${prefix}_search_scroll_policy_abi_version',
            )
          : null,
      ordinaryScrollIndicatorVersion =
          library.providesSymbol(
            '${prefix}_ordinary_scroll_indicator_abi_version',
          )
          ? library.lookupFunction<_AbiVersionC, NativeAbiVersionFn>(
              '${prefix}_ordinary_scroll_indicator_abi_version',
            )
          : null,
      contentInsetAdjustmentVersion =
          library.providesSymbol(
            '${prefix}_content_inset_adjustment_abi_version',
          )
          ? library.lookupFunction<_AbiVersionC, NativeAbiVersionFn>(
              '${prefix}_content_inset_adjustment_abi_version',
            )
          : null,
      groupedListScrollIndicatorVersion =
          library.providesSymbol(
            '${prefix}_grouped_list_scroll_indicator_abi_version',
          )
          ? library.lookupFunction<_AbiVersionC, NativeAbiVersionFn>(
              '${prefix}_grouped_list_scroll_indicator_abi_version',
            )
          : null,
      groupedListAppBarVersion =
          library.providesSymbol('${prefix}_grouped_list_app_bar_abi_version')
          ? library.lookupFunction<_AbiVersionC, NativeAbiVersionFn>(
              '${prefix}_grouped_list_app_bar_abi_version',
            )
          : null,
      listTileVersion = library.providesSymbol('${prefix}_list_tile_version')
          ? library.lookupFunction<_AbiVersionC, NativeAbiVersionFn>(
              '${prefix}_list_tile_version',
            )
          : null,
      switchVersion = library.providesSymbol('${prefix}_switch_abi_version')
          ? library.lookupFunction<_AbiVersionC, NativeAbiVersionFn>(
              '${prefix}_switch_abi_version',
            )
          : null,
      sliderVersion = library.providesSymbol('${prefix}_slider_abi_version')
          ? library.lookupFunction<_AbiVersionC, NativeAbiVersionFn>(
              '${prefix}_slider_abi_version',
            )
          : null,
      linearProgressVersion =
          library.providesSymbol('${prefix}_linear_progress_abi_version')
          ? library.lookupFunction<_AbiVersionC, NativeAbiVersionFn>(
              '${prefix}_linear_progress_abi_version',
            )
          : null,
      segmentedButtonVersion =
          library.providesSymbol('${prefix}_segmented_button_abi_version')
          ? library.lookupFunction<_AbiVersionC, NativeAbiVersionFn>(
              '${prefix}_segmented_button_abi_version',
            )
          : null,
      refreshIndicatorVersion =
          library.providesSymbol('${prefix}_refresh_indicator_abi_version')
          ? library.lookupFunction<_AbiVersionC, NativeAbiVersionFn>(
              '${prefix}_refresh_indicator_abi_version',
            )
          : null,
      timePickerVersion =
          library.providesSymbol('${prefix}_time_picker_abi_version')
          ? library.lookupFunction<_AbiVersionC, NativeAbiVersionFn>(
              '${prefix}_time_picker_abi_version',
            )
          : null,
      datePickerVersion =
          library.providesSymbol('${prefix}_date_picker_abi_version')
          ? library.lookupFunction<_AbiVersionC, NativeAbiVersionFn>(
              '${prefix}_date_picker_abi_version',
            )
          : null,
      floatingDialogVersion =
          library.providesSymbol('${prefix}_floating_dialog_abi_version')
          ? library.lookupFunction<_AbiVersionC, NativeAbiVersionFn>(
              '${prefix}_floating_dialog_abi_version',
            )
          : null,
      colorVersion = library.providesSymbol('${prefix}_color_abi_version')
          ? library.lookupFunction<_AbiVersionC, NativeAbiVersionFn>(
              '${prefix}_color_abi_version',
            )
          : null,
      resolveColor = library.providesSymbol('${prefix}_resolve_color')
          ? library.lookupFunction<_ResolveColorC, NativeResolveColorFn>(
              '${prefix}_resolve_color',
            )
          : null,
      stockDialogVersion =
          library.providesSymbol('${prefix}_stock_dialog_abi_version')
          ? library.lookupFunction<_AbiVersionC, NativeAbiVersionFn>(
              '${prefix}_stock_dialog_abi_version',
            )
          : null,
      appBarSearchEntryVersion =
          library.providesSymbol('${prefix}_app_bar_search_entry_version')
          ? library.lookupFunction<_AbiVersionC, NativeAbiVersionFn>(
              '${prefix}_app_bar_search_entry_version',
            )
          : null,
      appBarSearchPlacementVersion =
          library.providesSymbol('${prefix}_app_bar_search_placement_version')
          ? library.lookupFunction<_AbiVersionC, NativeAbiVersionFn>(
              '${prefix}_app_bar_search_placement_version',
            )
          : null,
      appBarSearchAbiVersion =
          library.providesSymbol('${prefix}_app_bar_search_abi_version')
          ? library.lookupFunction<_AbiVersionC, NativeAbiVersionFn>(
              '${prefix}_app_bar_search_abi_version',
            )
          : null,
      textParagraphOptionsVersion =
          library.providesSymbol('${prefix}_text_paragraph_options_version')
          ? library.lookupFunction<_AbiVersionC, NativeAbiVersionFn>(
              '${prefix}_text_paragraph_options_version',
            )
          : null,
      paragraphMetricsVersion =
          library.providesSymbol('${prefix}_paragraph_metrics_version')
          ? library.lookupFunction<_AbiVersionC, NativeAbiVersionFn>(
              '${prefix}_paragraph_metrics_version',
            )
          : null,
      decorationImageStretchVersion =
          library.providesSymbol('${prefix}_decoration_image_stretch_version')
          ? library.lookupFunction<_AbiVersionC, NativeAbiVersionFn>(
              '${prefix}_decoration_image_stretch_version',
            )
          : null,
      iosGlassVersion = library.providesSymbol('natively_ios_glass_version')
          ? library.lookupFunction<_AbiVersionC, NativeAbiVersionFn>(
              'natively_ios_glass_version',
            )
          : null,
      iosGlassMorphVersion =
          library.providesSymbol('natively_ios_glass_morph_version')
          ? library.lookupFunction<_AbiVersionC, NativeAbiVersionFn>(
              'natively_ios_glass_morph_version',
            )
          : null,
      glassFallbackVersion =
          library.providesSymbol('${prefix}_glass_fallback_version')
          ? library.lookupFunction<_AbiVersionC, NativeAbiVersionFn>(
              '${prefix}_glass_fallback_version',
            )
          : null,
      nativeImageAbiVersion =
          library.providesSymbol('${prefix}_image_abi_version')
          ? library.lookupFunction<_AbiVersionC, NativeAbiVersionFn>(
              '${prefix}_image_abi_version',
            )
          : null,
      circularProgressAbiVersion =
          library.providesSymbol('${prefix}_circular_progress_abi_version')
          ? library.lookupFunction<_AbiVersionC, NativeAbiVersionFn>(
              '${prefix}_circular_progress_abi_version',
            )
          : null,
      passiveAppBarActionsAbiVersion =
          library.providesSymbol(
            '${prefix}_passive_app_bar_actions_abi_version',
          )
          ? library.lookupFunction<_AbiVersionC, NativeAbiVersionFn>(
              '${prefix}_passive_app_bar_actions_abi_version',
            )
          : null,
      appBarMenuAbiVersion =
          library.providesSymbol('${prefix}_app_bar_menu_abi_version')
          ? library.lookupFunction<_AbiVersionC, NativeAbiVersionFn>(
              '${prefix}_app_bar_menu_abi_version',
            )
          : null,
      appBarSubtreeAbiVersion =
          library.providesSymbol('${prefix}_app_bar_subtree_abi_version')
          ? library.lookupFunction<_AbiVersionC, NativeAbiVersionFn>(
              '${prefix}_app_bar_subtree_abi_version',
            )
          : null,
      appBarContentAbiVersion =
          library.providesSymbol('${prefix}_app_bar_content_abi_version')
          ? library.lookupFunction<_AbiVersionC, NativeAbiVersionFn>(
              '${prefix}_app_bar_content_abi_version',
            )
          : null,
      appBarPaintVersion =
          library.providesSymbol('${prefix}_app_bar_paint_version')
          ? library.lookupFunction<_AbiVersionC, NativeAbiVersionFn>(
              '${prefix}_app_bar_paint_version',
            )
          : null,
      appBarEdgeSurfaceVersion =
          library.providesSymbol('${prefix}_app_bar_edge_surface_version')
          ? library.lookupFunction<_AbiVersionC, NativeAbiVersionFn>(
              '${prefix}_app_bar_edge_surface_version',
            )
          : null,
      appBarStatusIconVersion =
          library.providesSymbol('${prefix}_app_bar_status_icon_version')
          ? library.lookupFunction<_AbiVersionC, NativeAbiVersionFn>(
              '${prefix}_app_bar_status_icon_version',
            )
          : null,
      staticAppBarMeasurementAbiVersion =
          library.providesSymbol(
            '${prefix}_static_appbar_measurement_abi_version',
          )
          ? library.lookupFunction<_AbiVersionC, NativeAbiVersionFn>(
              '${prefix}_static_appbar_measurement_abi_version',
            )
          : null,
      appBarButtonHostingAbiVersion =
          library.providesSymbol('${prefix}_app_bar_button_abi_version')
          ? library.lookupFunction<_AbiVersionC, NativeAbiVersionFn>(
              '${prefix}_app_bar_button_abi_version',
            )
          : null,
      contentButtonMeasurementAbiVersion =
          library.providesSymbol(
            '${prefix}_content_button_measurement_abi_version',
          )
          ? library.lookupFunction<_AbiVersionC, NativeAbiVersionFn>(
              '${prefix}_content_button_measurement_abi_version',
            )
          : null,
      getEnvironment = library.providesSymbol('${prefix}_get_environment')
          ? library.lookupFunction<_GetEnvironmentC, NativeGetEnvironmentFn>(
              '${prefix}_get_environment',
            )
          : null,
      getSystemColorSchemes =
          library.providesSymbol('${prefix}_get_system_color_schemes')
          ? library.lookupFunction<_GetEnvironmentC, NativeGetEnvironmentFn>(
              '${prefix}_get_system_color_schemes',
            )
          : null,
      clipboardSetText = library.providesSymbol('${prefix}_clipboard_set_text')
          ? library
                .lookupFunction<_ClipboardSetTextC, NativeClipboardSetTextFn>(
                  '${prefix}_clipboard_set_text',
                )
          : null,
      clipboardGetText = library.providesSymbol('${prefix}_clipboard_get_text')
          ? library
                .lookupFunction<_ClipboardGetTextC, NativeClipboardGetTextFn>(
                  '${prefix}_clipboard_get_text',
                )
          : null,
      clipboardHasText = library.providesSymbol('${prefix}_clipboard_has_text')
          ? library
                .lookupFunction<_ClipboardHasTextC, NativeClipboardHasTextFn>(
                  '${prefix}_clipboard_has_text',
                )
          : null;

  /// Creates FFI bindings for the iOS native host (`natively_ios_*`).
  factory NativelyFfiBindings.ios(DynamicLibrary library) =>
      NativelyFfiBindings(library, prefix: 'natively_ios');

  /// Creates FFI bindings for the Android native host (`natively_android_*`).
  factory NativelyFfiBindings.android(DynamicLibrary library) =>
      NativelyFfiBindings(library, prefix: 'natively_android');

  /// Creates default FFI bindings for the current platform (iOS or Android).
  ///
  /// On Android, opens `libnatively_android.so`.
  /// On iOS, resolves symbols from the process via `DynamicLibrary.process()`.
  factory NativelyFfiBindings.fromPlatform() {
    if (Platform.isAndroid) {
      return NativelyFfiBindings.android(
        DynamicLibrary.open('libnatively_android.so'),
      );
    }
    return NativelyFfiBindings.ios(DynamicLibrary.process());
  }

  /// Opts the current iOS session into the below-bar route metrics extension.
  static void enableIosBelowBarPrimaryScrollMetrics(int epoch) {
    if (!Platform.isIOS) return;
    final library = DynamicLibrary.process();
    const symbol = 'natively_ios_enable_below_bar_primary_scroll_metrics';
    if (!library.providesSymbol(symbol)) return;
    library.lookupFunction<Void Function(Uint64), void Function(int)>(symbol)(
      epoch,
    );
  }

  final NativeAbiVersionFn? lazyRangePreparationAbiVersion;
  final NativeSetLazyRangePreparer? setLazyRangePreparer;

  /// Returns the host ABI version.
  final NativeAbiVersionFn abiVersion;

  /// Requests one timestamped display pulse from the platform thread.
  final void Function()? requestRuntimeFrame;

  /// Commits a binary mutation buffer atomically to the host.
  final NativeApplyMutationsFn applyMutations;

  /// Optional guarded commit for removal from a retained, detached native page.
  final NativeApplyDetachedOrdinaryRemovalFn? applyDetachedOrdinaryRemoval;

  /// Registers or unregisters the native event dispatcher callback.
  final NativeRegisterEventDispatcherFn registerEventDispatcher;

  /// Sets the host's container root view pointer.
  final NativeSetRootViewFn setRootView;

  /// Explicitly mounts an existing node as the content root.
  final NativeMountContentRootFn mountContentRoot;

  /// Resets all host state (registry, recognizers, dispatcher).
  final NativeResetFn reset;
  final NativeNavigationEpochFn navigationEpoch;

  /// Optional on older ABI v4 hosts; required by Dart scoped retirement.
  final NativeAbiVersionFn? supportsScopedRetirement;

  /// Required before admitting configuration-only navigation transactions.
  final NativeAbiVersionFn? supportsZeroEditNavigation;

  /// Test inspection: retrieves a native view pointer for the supplied node ID.
  final NativeGetViewFn getView;

  /// Test inspection: returns the count of active registered views.
  final NativeViewCountFn viewCount;

  /// Test injection: programmatically fires an event on the supplied node ID.
  final NativeTriggerEventFn triggerEvent;

  /// Startup readiness inspection: queries whether the host is ready for mutations.
  final NativeIsHostReadyFn? isHostReady;

  /// Optional native host check: reports whether execution is on the platform main thread.
  final bool Function()? isMainThread;

  /// Native text measurement API: measures a batch of text requests on the host platform.
  final NativeMeasureTextFn? measureText;

  /// Optional same-exchange measurement rejection details.
  final NativeMeasureTextWithDiagnosticsFn? measureTextWithDiagnostics;

  /// Independently negotiated capability; absent hosts remain text-only.
  final NativeAbiVersionFn? measurementAbiVersion;

  final NativeAbiVersionFn? styledButtonMeasurementAbiVersion;
  final NativeAbiVersionFn? contentButtonMeasurementAbiVersion;
  final NativeAbiVersionFn? appBarButtonHostingAbiVersion;
  final NativeAbiVersionFn? staticAppBarMeasurementAbiVersion;
  final NativeAbiVersionFn? circularProgressAbiVersion;
  final NativeAbiVersionFn? nativeImageAbiVersion;
  final NativeAbiVersionFn? paragraphMetricsVersion;
  final NativeAbiVersionFn? textParagraphOptionsVersion;
  final NativeAbiVersionFn? decorationImageStretchVersion;
  final NativeAbiVersionFn? iosGlassVersion;
  final NativeAbiVersionFn? iosGlassMorphVersion;
  final NativeAbiVersionFn? glassFallbackVersion;
  final NativeAbiVersionFn? passiveAppBarActionsAbiVersion;
  final NativeAbiVersionFn? appBarSubtreeAbiVersion;
  final NativeAbiVersionFn? appBarMenuAbiVersion;
  final NativeAbiVersionFn? appBarContentAbiVersion;
  final NativeAbiVersionFn? appBarPaintVersion;
  final NativeAbiVersionFn? appBarEdgeSurfaceVersion;
  final NativeAbiVersionFn? appBarStatusIconVersion;
  final NativeAbiVersionFn? appBarSearchAbiVersion;
  final NativeAbiVersionFn? appBarSearchPlacementVersion;
  final NativeAbiVersionFn? appBarSearchEntryVersion;
  final NativeAbiVersionFn? scrollKeyboardDismissalVersion;
  final NativeAbiVersionFn? scrollPagingVersion;
  final NativeAbiVersionFn? listSectionHeadingVersion;
  final NativeAbiVersionFn? listTileVersion;
  final NativeAbiVersionFn? groupedListAppBarVersion;
  final NativeAbiVersionFn? searchScrollPolicyVersion;
  final NativeAbiVersionFn? ordinaryScrollIndicatorVersion;
  final NativeAbiVersionFn? contentInsetAdjustmentVersion;
  final NativeAbiVersionFn? groupedListScrollIndicatorVersion;
  final NativeAbiVersionFn? switchVersion;
  final NativeAbiVersionFn? sliderVersion;
  final NativeAbiVersionFn? linearProgressVersion;
  final NativeAbiVersionFn? segmentedButtonVersion;
  final NativeAbiVersionFn? refreshIndicatorVersion;
  final NativeAbiVersionFn? timePickerVersion;
  final NativeAbiVersionFn? datePickerVersion;
  final NativeAbiVersionFn? floatingDialogVersion;
  final NativeAbiVersionFn? stockDialogVersion;
  final NativeAbiVersionFn? colorVersion;
  final NativeResolveColorFn? resolveColor;
  final NativeAbiVersionFn? appBarSearchResultsLifecycleVersion;
  final NativeAbiVersionFn? searchResultsReleasePublication;
  final NativeAbiVersionFn? nativeButtonTypographyAbiVersion;
  final NativeAbiVersionFn? labelButtonVariantsAbiVersion;
  final NativeAbiVersionFn? nativeButtonIconMetricsAbiVersion;
  final NativeAbiVersionFn? nativeThemeAbiVersion;
  final NativeAbiVersionFn? navigationBarOptionsVersion;
  final NativeAbiVersionFn? navigationArtworkVersion;
  final NativeAbiVersionFn? platformSheetOptionsVersion;
  final NativeAbiVersionFn? iosNavigationBarBadgeAppearanceVersion;
  final NativeAbiVersionFn? iosNavigationBarAppearanceVersion;
  final NativeAbiVersionFn? iosStandalonePersistentSearchVersion;
  final NativeAbiVersionFn? detachedSearchVersion;

  /// Queries the current native environment snapshot synchronously.
  final NativeGetEnvironmentFn? getEnvironment;

  /// Optional platform-thread query for the full light and dark system palettes.
  final NativeGetEnvironmentFn? getSystemColorSchemes;

  /// Sets plain text on the system clipboard.
  final NativeClipboardSetTextFn? clipboardSetText;

  /// Gets plain text from the system clipboard.
  final NativeClipboardGetTextFn? clipboardGetText;

  /// Returns whether the system clipboard currently contains plain text.
  final NativeClipboardHasTextFn? clipboardHasText;

  /// Optional instrumentation hook: reports commits and materialized count to native host.
  final void Function(int commits, int materialized)? reportMetrics;

  /// Queries the current native environment snapshot synchronously using the [getEnvironment] binding.
  NativeEnvironmentSnapshot? queryEnvironment() {
    final func = getEnvironment;
    if (func == null) return null;
    final ptr = _malloc(NativeEnvironmentCodec.rootPacketSize);
    if (ptr == nullptr) return null;
    try {
      final res = func(ptr, NativeEnvironmentCodec.rootPacketSize);
      if (res != 0) return null;
      final bytes = ptr.asTypedList(NativeEnvironmentCodec.rootPacketSize);
      return NativeEnvironmentCodec.decodeRoot(bytes);
    } catch (_) {
      return null;
    } finally {
      _free(ptr);
    }
  }

  /// Reads the optional platform observation and copies it before freeing it.
  String? querySystemColorSchemes() {
    final query = getSystemColorSchemes;
    if (query == null) return null;

    const capacity = 4096;
    final buffer = _malloc(capacity);
    if (buffer == nullptr) throw StateError('Cannot allocate palette buffer.');
    try {
      final length = query(buffer, capacity);
      if (length == 0) return null;
      if (length < 0 || length > capacity) {
        throw FormatException(
          'Invalid system color schemes byte count: $length',
        );
      }
      return utf8.decode(buffer.asTypedList(length));
    } finally {
      _free(buffer);
    }
  }
}

final _malloc = DynamicLibrary.process()
    .lookupFunction<
      Pointer<Uint8> Function(IntPtr),
      Pointer<Uint8> Function(int)
    >('malloc');

final _free = DynamicLibrary.process()
    .lookupFunction<Void Function(Pointer), void Function(Pointer)>('free');
