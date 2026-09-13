#ifndef NATIVELY_IOS_H
#define NATIVELY_IOS_H

#include <stddef.h>
#include <stdint.h>

#ifdef __cplusplus
extern "C" {
#endif

typedef void (*NativelyEventDispatcher)(
    uint64_t node_id,
    const char* event_type,
    const uint8_t* payload,
    size_t payload_len
);

uint32_t natively_ios_abi_version(void);
int32_t natively_ios_apply_mutations(const uint8_t* buffer, size_t length);
void natively_ios_register_event_dispatcher(NativelyEventDispatcher dispatcher);
void natively_ios_set_root_view(void* root_view_ptr);

// Attaches an existing logical NativeNode to the externally owned root UIView.
// This keeps NativeNodeId(0) valid; no logical ID is reserved as a synthetic root.
int32_t natively_ios_mount_content_root(uint64_t node_id);

void natively_ios_reset(void);
void* natively_ios_get_view(uint64_t node_id);
size_t natively_ios_view_count(void);
int32_t natively_ios_trigger_event(uint64_t node_id, const char* event_type);

#ifdef __cplusplus
}
#endif
#endif
