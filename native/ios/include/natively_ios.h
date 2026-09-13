// Natively iOS Native Host C ABI
//
// Conforms to docs/FFI_ABI.md, docs/NATIVE_HOSTS.md, and ARCHITECTURE.md.

#ifndef NATIVELY_IOS_H
#define NATIVELY_IOS_H

#include <stddef.h>
#include <stdint.h>

#ifdef __cplusplus
extern "C" {
#endif

/// Function pointer type for native events dispatched from iOS host to Dart.
///
/// Parameters:
/// - node_id: The logical NativeNodeId that triggered the event.
/// - event_type: NUL-terminated UTF-8 string describing the event (e.g. "onTap").
/// - payload: Optional pointer to payload bytes (or NULL).
/// - payload_len: Length of payload bytes in bytes.
typedef void (*NativelyEventDispatcher)(
    uint64_t node_id,
    const char* event_type,
    const uint8_t* payload,
    size_t payload_len
);

/// Returns the current Natively ABI protocol version supported by this host.
/// Always returns 1 for ABI v1.
uint32_t natively_ios_abi_version(void);

/// Atomically applies a contiguous binary MutationBatch buffer to UIKit.
///
/// Must be invoked on the iOS main thread.
/// Returns NATIVELY_OK (0) on success, or a negative NATIVELY_ERR_* code on failure.
int32_t natively_ios_apply_mutations(const uint8_t* buffer, size_t length);

/// Registers the event dispatcher callback from Dart into the iOS host.
void natively_ios_register_event_dispatcher(NativelyEventDispatcher dispatcher);

/// Sets the externally owned root UIView container.
///
/// The host retains a weak reference to this view.
/// Top-level Natively child views are attached as subviews of this root view.
void natively_ios_set_root_view(void* root_view_ptr);

/// Clears all Natively-created UIKit views, object registrations, and event routes.
///
/// The externally owned root view remains alive, but its subviews are removed.
void natively_ios_reset(void);

/// Retrieves the live UIView pointer for a given NativeNodeId.
///
/// Used for testing, inspection, and verification.
/// Returns NULL if the node is not found in the registry.
void* natively_ios_get_view(uint64_t node_id);

/// Returns the number of live views currently registered in the iOS host.
size_t natively_ios_view_count(void);

/// Programmatically triggers an event on a node for testing and verification.
///
/// Returns 0 on success, or -1 if the node or event is not found.
int32_t natively_ios_trigger_event(uint64_t node_id, const char* event_type);

#ifdef __cplusplus
}
#endif

#endif // NATIVELY_IOS_H
