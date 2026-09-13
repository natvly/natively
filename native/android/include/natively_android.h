#ifndef NATIVELY_ANDROID_H
#define NATIVELY_ANDROID_H

#include <stdint.h>
#include <stdbool.h>

#ifdef __cplusplus
extern "C" {
#endif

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
 * Callers must verify this matches their expected ABI version (currently 1)
 * before passing mutation buffers.
 */
uint32_t natively_android_abi_version(void);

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

/**
 * Threading inspection API: returns true if called on the Android main UI thread.
 */
bool natively_android_is_main_thread(void);

#ifdef __cplusplus
}
#endif

#endif // NATIVELY_ANDROID_H
