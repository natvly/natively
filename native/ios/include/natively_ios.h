#ifndef NATIVELY_IOS_H
#define NATIVELY_IOS_H

#include <stdint.h>
#include <stdbool.h>

#ifdef __cplusplus
extern "C" {
#endif

/** Optional semantic native palette and selected-destination image capability. */
/* ADR-0078: optional bounded UI-thread color snapshot; caller owns outputs. */
int32_t natively_ios_resolve_color(uint64_t node_id, const uint8_t* record, uint32_t length, double* out_rgba, uint32_t* out_space);
uint32_t natively_ios_color_abi_version(void);

uint32_t natively_ios_native_theme_abi_version(void);
uint32_t natively_ios_label_button_variants_abi_version(void);
/** Optional native Liquid Glass view and grouping capability. */
uint32_t natively_ios_glass_version(void);
uint32_t natively_ios_glass_morph_version(void);
uint32_t natively_ios_glass_fallback_version(void);

/**
 * Function pointer callback type invoked by the native host when an interactive
 * event occurs on a registered native node.
 *
 * @param node_id Logical NativeNodeId identifying the event source.
 * @param event_type Null-terminated UTF-8 event name (e.g. "onPressed", "onTap").
 *                   The pointer is borrowed and valid only for the duration of the call.
 * @param payload Optional event payload bytes (nullable if payload_len == 0).
 *                The pointer is borrowed and valid only for the duration of the call.
 * @param payload_len Length of the payload buffer in bytes (fixed-width uint64_t).
 *
 * Threading: Invoked synchronously on the platform main UI thread.
 * Callbacks must not reentrantly commit a new MutationBatch during event dispatch.
 */
typedef void (*NativelyEventDispatcher)(
    uint64_t node_id,
    const char* event_type,
    const uint8_t* payload,
    uint64_t payload_len
);

/** Optional synchronous visible-range capability v1 (ADR-0043).
 * Called only on the main/isolate thread, during status-bar scroll-to-top layout.
 * Scalars are borrowed for this call. Offsets and dimensions are logical points;
 * start/end cover the full physical bounds, expressed in list logical order.
 * Results: 0 complete (committed and acknowledged); 1 busy; 2 failure barrier;
 * 3 closed; 4 invalid geometry; 5 scope escape; 6 failed. Only 0 means ready.
 * Registration must be removed before freeing the callback; reset removes it.
 */
typedef int32_t (*NativelyLazyRangePreparer)(
    int64_t node_id, double offset, double width, double height,
    double visible_start, double visible_end
);
uint32_t natively_ios_lazy_range_preparation_abi_version(void);
void natively_ios_set_lazy_range_preparer(NativelyLazyRangePreparer callback);

/** Retained standalone accessory allocation (ADR-0057). Both borrowed buffers
 * are valid only during the synchronous main/isolate-thread offer. */
typedef int32_t (*NativelyStandaloneAccessoryLayoutPreparer)(
    uint64_t footer_node_id, uint64_t accessory_root_node_id,
    const uint8_t* environment_bytes, uint64_t environment_length
);
uint32_t natively_ios_standalone_accessory_layout_abi_version(void);
void natively_ios_set_standalone_accessory_layout_preparer(
    NativelyStandaloneAccessoryLayoutPreparer callback
);
int32_t natively_ios_apply_standalone_accessory_frames(
    uint64_t footer_node_id, uint64_t accessory_root_node_id,
    const uint8_t* batch_bytes, uint64_t batch_length
);

/**
 * Returns the supported binary wire protocol ABI version.
 * Callers must verify this matches their expected ABI version (currently 5)
 * before passing mutation buffers.
 */
uint32_t natively_ios_abi_version(void);
uint32_t natively_ios_list_section_heading_version(void);
uint32_t natively_ios_list_tile_version(void);
uint32_t natively_ios_grouped_list_app_bar_abi_version(void);
uint32_t natively_ios_search_scroll_policy_abi_version(void);
uint32_t natively_ios_ordinary_scroll_indicator_abi_version(void);
uint32_t natively_ios_content_inset_adjustment_abi_version(void);
uint32_t natively_ios_grouped_list_scroll_indicator_abi_version(void);
uint32_t natively_ios_switch_abi_version(void);
uint32_t natively_ios_slider_abi_version(void);
uint32_t natively_ios_linear_progress_abi_version(void);
uint32_t natively_ios_segmented_button_abi_version(void);
uint32_t natively_ios_refresh_indicator_abi_version(void);
uint32_t natively_ios_time_picker_abi_version(void);
uint32_t natively_ios_date_picker_abi_version(void);
uint32_t natively_ios_floating_dialog_abi_version(void);
uint32_t natively_ios_stock_dialog_abi_version(void);

/** Returns 5 for ADR-0047 flat v2, recursive v3, styled v4 and destructive v5 MenuAnchor descriptors; 0 on unavailable runtimes. */
uint32_t natively_ios_app_bar_menu_abi_version(void);

/** Returns 2 for ADR-0045 AppBar and finite-constrained body content hosting. */
uint32_t natively_ios_app_bar_subtree_abi_version(void);

/** Returns 1 when the ABI v4 host supports scoped Navigator retirement. */
uint32_t natively_ios_supports_scoped_retirement(void);

/** Returns 1 when the host supports zero-edit navigation transactions. */
uint32_t natively_ios_supports_zero_edit_navigation(void);

/** Accept navigation metrics v4 for the current session epoch. Optional. */
void natively_ios_enable_below_bar_primary_scroll_metrics(uint64_t epoch);

/**
 * Atomically parses and applies a binary MutationBatch buffer to the native host.
 *
 * @param buffer Contiguous Little-Endian binary wire buffer starting with the
 *               16-byte NATV header. Must not be null.
 * @param length Total length of the buffer in bytes (fixed-width uint64_t).
 *               Values exceeding native platform address limits fail safely.
 *
 * @return 0 (NATIVELY_OK) on success, or a negative int32_t host error code on failure.
 *
 * Atomicity: Two-phase commit. If any validation check fails in Phase A,
 * the entire batch is rejected with zero partial modifications to the host registry.
 * Threading: Must be invoked strictly on the iOS main UI thread.
 */
int32_t natively_ios_apply_mutations(const uint8_t* buffer, uint64_t length);

/** Ordinary commit gated on the old subtree in a settled detached page. */
int32_t natively_ios_apply_detached_ordinary_removal_v1(
    const uint8_t* buffer,
    uint64_t length,
    uint64_t old_root_id);

/**
 * Registers or unregisters the native event dispatcher callback.
 * Pass NULL to unregister the dispatcher.
 *
 * Ownership: The function pointer must remain valid until unregistered or until
 * host reset. The host does not take ownership of any memory behind the callback.
 */
void natively_ios_register_event_dispatcher(NativelyEventDispatcher dispatcher);

/**
 * Sets the externally owned platform container UIView that hosts Natively content.
 *
 * Ownership: The pointer is held weakly by the host. The caller (typically the
 * host UIViewController) retains ownership of the root view.
 * If a content root node was previously mounted via natively_ios_mount_content_root,
 * it is reattached to this new root view.
 */
void natively_ios_set_root_view(void* root_view_ptr);

/**
 * Attaches an existing logical NativeNode's platform view to the externally owned
 * root UIView.
 *
 * NativeNodeId(0) is an ordinary logical node ID and is never reserved as a synthetic
 * platform root. Content mounting is explicit.
 *
 * @param node_id Logical NativeNodeId of the node to mount. The node must exist in
 *                the registry and must not have a logical parent.
 *
 * @return 0 on success, or a negative int32_t error code if the node is unknown
 *         or logically parented.
 */
int32_t natively_ios_mount_content_root(uint64_t node_id);

/**
 * Resets all host state.
 *
 * Lifecycle teardown:
 * - Unregisters and removes all event recognizers and button targets
 * - Detaches and clears all views from the registry
 * - Clears parent-child hierarchy tracking
 * - Clears mounted content root selection
 * - Clears the registered event dispatcher callback
 */
void natively_ios_reset(void);

/** Current native session epoch; zero when unavailable or off the platform thread. */
uint64_t natively_ios_navigation_epoch(void);

/**
 * Test & inspection API: returns the UIView pointer registered for node_id, or NULL.
 */
void* natively_ios_get_view(uint64_t node_id);

/**
 * Test & inspection API: returns the total count of active views in the host registry.
 * Fixed-width uint64_t return type.
 */
uint64_t natively_ios_view_count(void);

/**
 * Test injection API: programmatically triggers an event on a registered node.
 * This is for headless/integration test injection only, not real UIKit acceptance.
 *
 * @return 0 on success, -1 if the node or event registration is not present.
 */
int32_t natively_ios_trigger_event(uint64_t node_id, const char* event_type);

/** Required bootstrap capabilities; neither call mutates the view tree. */
bool natively_ios_is_main_thread(void);
int32_t natively_ios_is_host_ready(void);

/** Optional main-thread request for one timestamped display pulse. */
void natively_ios_request_runtime_frame(void);

/**
 * Measures a batch of text measurement requests.
 *
 * @param request_bytes Contiguous binary buffer starting with 16-byte NATM header.
 * @param request_len Length of request buffer in bytes.
 * @param response_bytes Output buffer allocated by caller to receive the NATR binary response.
 * @param response_capacity Total allocated capacity of response_bytes.
 * @param out_response_len Pointer to uint64_t where actual written response bytes length will be stored.
 *
 * @return 0 (NATIVELY_OK) on success, or a negative int32_t host error code on failure.
 * Threading: Must be invoked on the iOS main UI thread.
 */
/** Optional configured-button/context capability; exactly 3 admits ADR-0037 framing. */
uint32_t natively_ios_measurement_abi_version(void);
uint32_t natively_ios_styled_button_measurement_abi_version(void);
/** v10 adds numeric OS context fields; v5-v9 records remain accepted. */
uint32_t natively_ios_content_button_measurement_abi_version(void);

int32_t natively_ios_measure_text(
    const uint8_t* request_bytes,
    uint64_t request_len,
    uint8_t* response_bytes,
    uint64_t response_capacity,
    uint64_t* out_response_len
);

/** Optional ABI v1 with a synchronous caller-owned failure diagnostic. */
int32_t natively_ios_measure_text_with_diagnostics_v1(
    const uint8_t* request_bytes,
    uint64_t request_len,
    uint8_t* response_bytes,
    uint64_t response_capacity,
    uint64_t* out_response_len,
    uint8_t* diagnostic_bytes,
    uint64_t diagnostic_capacity,
    uint64_t* out_diagnostic_len
);

/**
 * Queries the current native environment snapshot synchronously.
 *
 * @param out_buffer Destination buffer allocated by caller (at least 176 bytes).
 * @param buffer_len Length of out_buffer in bytes (fixed-width uint64_t).
 *
 * @return 0 on success, or negative int32_t on failure.
 */
int32_t natively_ios_get_environment(uint8_t* out_buffer, uint64_t buffer_len);


/**
 * Reads a native scroll host's current logical offset synchronously.
 *
 * @param node_id Native scroll node identifier.
 * @param out_offset Pointer receiving the current logical scroll offset.
 * @return 0 on success, or a negative int32_t error code on failure.
 */

/**
 * Sets plain text on the system clipboard (UIPasteboard.general).
 *
 * @param utf8_bytes Pointer to UTF-8 encoded text bytes (nullable if len == 0).
 * @param len Length of the text in bytes.
 *
 * @return 0 on success, or a negative int32_t error code on failure.
 */
int32_t natively_ios_clipboard_set_text(const uint8_t* utf8_bytes, uint64_t len);

/**
 * Gets plain text from the system clipboard (UIPasteboard.general).
 *
 * @param out_buffer Destination buffer allocated by caller. If NULL or capacity is
 *                   insufficient, the function writes the required byte count to *out_len
 *                   and returns 0 (if out_buffer is NULL) or -2 (NATIVELY_ERROR_INVALID_LENGTH).
 * @param capacity Maximum capacity in bytes of out_buffer.
 * @param out_len Pointer to uint64_t receiving the actual length in bytes of the text.
 *                If clipboard contains no text, *out_len is set to 0 and returns 0.
 *
 * @return 0 on success, -2 if the supplied buffer is too small, or another negative int32_t error code on failure.
 */
int32_t natively_ios_clipboard_get_text(uint8_t* out_buffer, uint64_t capacity, uint64_t* out_len);

/**
 * Checks whether the system clipboard currently contains plain text.
 *
 * @return 1 if clipboard contains text, 0 if not or on failure.
 */
int32_t natively_ios_clipboard_has_text(void);


/// Optional paint for a visible iOS 18 UIKit navigation bar.
uint32_t natively_ios_navigation_bar_appearance_version(void);

/// Optional persistent Search browse mode in the direct standalone navigation bar.
uint32_t natively_ios_standalone_persistent_search_version(void);

#ifdef __cplusplus
}
#endif

#endif // NATIVELY_IOS_H
