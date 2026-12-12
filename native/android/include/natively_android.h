#ifndef NATIVELY_ANDROID_H
#define NATIVELY_ANDROID_H

#include <stdint.h>
#include <stdbool.h>

#ifdef __cplusplus
extern "C" {
#endif

/** Optional semantic native palette and selected-destination image capability. */
uint32_t natively_android_native_theme_abi_version(void);
uint32_t natively_android_color_abi_version(void);
uint32_t natively_android_label_button_variants_abi_version(void);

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
 * Threading: Invoked synchronously on the Android main UI thread.
 * Callbacks must not reentrantly commit a new MutationBatch during event dispatch.
 */
typedef void (*NativelyEventDispatcher)(
    uint64_t node_id,
    const char* event_type,
    const uint8_t* payload,
    uint64_t payload_len
);

/**
 * Returns the supported binary wire protocol ABI version.
 * Callers must verify this matches their expected ABI version (currently 5)
 * before passing mutation buffers.
 */
uint32_t natively_android_abi_version(void);
uint32_t natively_android_list_section_heading_version(void);
uint32_t natively_android_list_tile_version(void);
uint32_t natively_android_switch_abi_version(void);
uint32_t natively_android_slider_abi_version(void);
uint32_t natively_android_linear_progress_abi_version(void);
uint32_t natively_android_segmented_button_abi_version(void);
uint32_t natively_android_refresh_indicator_abi_version(void);
uint32_t natively_android_time_picker_abi_version(void);
uint32_t natively_android_date_picker_abi_version(void);
uint32_t natively_android_floating_dialog_abi_version(void);
uint32_t natively_android_stock_dialog_abi_version(void);

/** Returns 5 for ADR-0047 flat v2, recursive v3, styled v4 and destructive v5 MenuAnchor descriptors; 0 on unavailable runtimes. */
uint32_t natively_android_app_bar_menu_abi_version(void);

/** Returns 2 for ADR-0045 AppBar and finite-constrained body content hosting. */
uint32_t natively_android_app_bar_subtree_abi_version(void);

/** Returns 1 when the ABI v4 host supports scoped Navigator retirement. */
uint32_t natively_android_supports_scoped_retirement(void);

/** Returns 1 when the host supports zero-edit navigation transactions. */
uint32_t natively_android_supports_zero_edit_navigation(void);

/**
 * Atomically parses and applies a binary MutationBatch buffer to the Android native host.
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
 * Threading: Must be invoked strictly on the Android main UI thread.
 */
int32_t natively_android_apply_mutations(const uint8_t* buffer, uint64_t length);

/**
 * Measures a batch of text requests from a binary NATM wire buffer and writes
 * the results into a NATR binary response buffer.
 *
 * @param request_bytes Borrowed pointer to Little-Endian NATM request buffer.
 * @param request_len Total length of request buffer in bytes.
 * @param response_bytes Destination pointer for Little-Endian NATR response buffer.
 * @param response_capacity Total allocated capacity of response buffer in bytes.
 * @param out_response_len Out pointer receiving the actual number of bytes written to response_bytes.
 *
 * @return 0 on success, or negative error code on failure.
 */
uint32_t natively_android_measurement_abi_version(void);
uint32_t natively_android_glass_fallback_version(void);
uint32_t natively_android_styled_button_measurement_abi_version(void);

int32_t natively_android_measure_text(
    const uint8_t* request_bytes,
    uint64_t request_len,
    uint8_t* response_bytes,
    uint64_t response_capacity,
    uint64_t* out_response_len
);

/** Optional ABI v1 with a synchronous caller-owned failure diagnostic. */
int32_t natively_android_measure_text_with_diagnostics_v1(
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
 * Registers or unregisters the native event dispatcher callback.
 * Pass NULL to unregister the dispatcher.
 *
 * Ownership: The function pointer must remain valid until unregistered or until
 * host reset. The host does not take ownership of any memory behind the callback.
 */
void natively_android_register_event_dispatcher(NativelyEventDispatcher dispatcher);

/**
 * Sets the externally owned platform container ViewGroup that hosts Natively content.
 *
 * Ownership: The pointer/reference is held weakly or managed through JNI.
 * If a content root node was previously mounted via natively_android_mount_content_root,
 * it is reattached to this new root view.
 */
void natively_android_set_root_view(void* root_view_ptr);

/**
 * Attaches an existing logical NativeNode's platform view to the externally owned
 * root ViewGroup.
 *
 * NativeNodeId(0) is an ordinary logical node ID and is never reserved as a synthetic
 * platform root. Content mounting is explicit.
 *
 * @param node_id Logical NativeNodeId of the node to mount. The node must exist in
 *                the registry and must not have a logical parent.
 *
 * @return 0 on success, or a negative int32_t error code if the node is unknown,
 *         logically parented, or host is not ready.
 */
int32_t natively_android_mount_content_root(uint64_t node_id);

/**
 * Resets all Android host state.
 *
 * Lifecycle teardown:
 * - Unregisters and removes all event listeners on Android Views
 * - Detaches and clears all views from the registry
 * - Clears parent-child hierarchy tracking
 * - Clears mounted content root selection
 * - Clears the registered event dispatcher callback
 */
void natively_android_reset(void);

/** Current native session epoch; zero when unavailable or off the platform thread. */
uint64_t natively_android_navigation_epoch(void);

/**
 * Test & inspection API: returns the native View pointer/handle registered for node_id, or NULL.
 */
void* natively_android_get_view(uint64_t node_id);

/**
 * Test & inspection API: returns the total count of active views in the host registry.
 * Fixed-width uint64_t return type.
 */
uint64_t natively_android_view_count(void);

/**
 * Test injection API: programmatically triggers an event on a registered node.
 * This is for headless/integration test injection only, not real Android View acceptance.
 *
 * @return 0 on success, -1 if the node or event registration is not present.
 */
int32_t natively_android_trigger_event(uint64_t node_id, const char* event_type);

/**
 * Startup readiness API: returns 1 if the Android native host container is ready
 * to receive mutations and content mounting, or 0 if unready.
 */
int32_t natively_android_is_host_ready(void);

/** Optional main-thread request for one timestamped display pulse. */
void natively_android_request_runtime_frame(void);

/**
 * Queries the current native environment snapshot synchronously.
 *
 * @param out_buffer Destination buffer allocated by caller (at least 176 bytes).
 * @param buffer_len Length of out_buffer in bytes (fixed-width uint64_t).
 *
 * @return 0 on success, or negative int32_t on failure.
 */
int32_t natively_android_get_environment(uint8_t* out_buffer, uint64_t buffer_len);

// Writes the root system palettes as UTF-8 JSON to a 4096-byte buffer.
// Returns the byte count, zero when unavailable, or a negative error.
int32_t natively_android_get_system_color_schemes(uint8_t* out_buffer, uint64_t buffer_len);


/**
 * Threading inspection API: returns true if called on the Android main UI thread.
 */
bool natively_android_is_main_thread(void);

/**
 * Sets UTF-8 text into the system clipboard.
 *
 * @param utf8_bytes Pointer to UTF-8 encoded bytes.
 * @param len Length of bytes.
 * @return 0 on success, or a negative int32_t error code.
 */
int32_t natively_android_clipboard_set_text(const uint8_t* utf8_bytes, uint64_t len);

/**
 * Retrieves UTF-8 text from the system clipboard.
 *
 * If out_buffer is NULL and capacity is 0, queries the needed byte length into out_len.
 *
 * @param out_buffer Destination buffer.
 * @param capacity Allocated capacity of destination buffer in bytes.
 * @param out_len Pointer receiving actual length copied (or needed length if querying).
 * @return 0 on success, -2 if the supplied buffer is too small, or another negative int32_t error code.
 */
int32_t natively_android_clipboard_get_text(uint8_t* out_buffer, uint64_t capacity, uint64_t* out_len);

/**
 * Checks if the system clipboard currently contains text.
 *
 * @return 1 if text is present, 0 if empty or non-text, or a negative error code on host failure.
 */
int32_t natively_android_clipboard_has_text(void);

/** Color capability 2: retained Android roles and bounded registered-view read. */
int32_t natively_android_resolve_color(uint64_t native_node_id,
    const uint8_t* record, uint32_t length, double* out_rgba, uint32_t* out_space);

#ifdef __cplusplus
}
#endif

#endif // NATIVELY_ANDROID_H
