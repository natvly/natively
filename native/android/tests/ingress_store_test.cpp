#include "natively_ingress_store.h"

#include <cassert>
#include <cstdint>
#include <string>
#include <vector>

namespace {

std::vector<uint64_t> signalled_epochs;

void record_signal(uint64_t epoch) { signalled_epochs.push_back(epoch); }

int32_t read(natively::IngressStore& store, bool initial, uint64_t epoch,
             natively::IngressRecord& record, std::vector<uint8_t>& bytes,
             uint32_t capacity) {
    return store.read(initial, epoch, &record, bytes.data(), capacity);
}

void test_cold_warm_acknowledgement_and_rebind() {
    natively::IngressStore store;
    store.begin_host(71);

    const std::string uri = "https://example.com/app?x=1";
    assert(store.capture(uri, true) == 1);
    assert(store.capture(uri, false) == 2);

    natively::IngressRecord record{};
    std::vector<uint8_t> bytes(8192);
    assert(read(store, true, 1, record, bytes, 2) == 2);
    assert(record.host_incarnation == 71);
    assert(record.delivery_sequence == 1);
    assert(record.session_epoch == 1);
    assert(record.uri_length == uri.size());
    assert(read(store, true, 1, record, bytes, bytes.size()) == 0);
    assert(std::string(bytes.begin(), bytes.begin() + record.uri_length) == uri);

    signalled_epochs.clear();
    assert(store.bind(1, record_signal) == 0);
    assert(signalled_epochs == std::vector<uint64_t>{1});
    assert(read(store, false, 1, record, bytes, bytes.size()) == 0);
    assert(record.delivery_sequence == 2);
    assert(store.acknowledge(1, 71, 1) == 0);
    assert(store.acknowledge(1, 71, 1) == 0);
    assert(read(store, true, 1, record, bytes, bytes.size()) == 1);
    assert(store.acknowledge(1, 72, 2) == -2);

    store.unbind(1);
    assert(read(store, false, 1, record, bytes, bytes.size()) == -2);
    assert(read(store, false, 2, record, bytes, bytes.size()) == 0);
    assert(record.host_incarnation == 71);
    assert(record.delivery_sequence == 2);
    assert(record.session_epoch == 2);
    assert(store.acknowledge(2, 71, 2) == 0);
    assert(read(store, false, 2, record, bytes, bytes.size()) == 1);
}

void test_repeated_uri_is_distinct_and_old_host_is_closed() {
    natively::IngressStore store;
    store.begin_host(9);

    assert(store.capture("https://example.com/a", true) == 1);
    assert(store.capture("https://example.com/a", true) == 2);

    natively::IngressRecord record{};
    std::vector<uint8_t> bytes(64);
    assert(read(store, false, 1, record, bytes, bytes.size()) == 0);
    assert(record.delivery_sequence == 2);

    store.end_host();
    assert(read(store, true, 1, record, bytes, bytes.size()) == -5);
    store.begin_host(10);
    assert(read(store, true, 1, record, bytes, bytes.size()) == 1);
    assert(store.capture("https://example.com/b", true) == 1);
    assert(read(store, true, 1, record, bytes, bytes.size()) == 0);
    assert(record.host_incarnation == 10);
}

void test_malformed_and_invalid_utf8_are_rejected() {
    natively::IngressStore store;
    store.begin_host(12);
    assert(store.capture(std::string("\xED\xA0\x80", 3), true) == 0);
    assert(store.capture(std::string(8193, 'a'), true) == 0);
    assert(store.capture("https://example.com/\xF0\x9F\x8C\x8D", true) == 1);

    store.reject_malformed_initial();
    natively::IngressRecord record{};
    std::vector<uint8_t> bytes(64);
    assert(read(store, true, 1, record, bytes, bytes.size()) == -4);
}

void test_unbind_prevents_callback_and_preserves_warm_identity() {
    natively::IngressStore store;
    store.begin_host(83);
    signalled_epochs.clear();

    assert(store.bind(4, record_signal) == 0);
    assert(store.capture("https://example.com/first", false) == 1);
    assert(signalled_epochs == std::vector<uint64_t>{4});

    store.unbind(4);
    assert(store.capture("https://example.com/second", false) == 2);
    assert(signalled_epochs == std::vector<uint64_t>{4});
    assert(store.bind(4, record_signal) == -2);
    assert(store.bind(5, record_signal) == 0);
    assert(signalled_epochs == (std::vector<uint64_t>{4, 5}));

    natively::IngressRecord record{};
    std::vector<uint8_t> bytes(64);
    assert(read(store, false, 5, record, bytes, bytes.size()) == 0);
    assert(record.host_incarnation == 83);
    assert(record.delivery_sequence == 1);
    assert(store.acknowledge(5, 83, 1) == 0);
    assert(read(store, false, 5, record, bytes, bytes.size()) == 0);
    assert(record.delivery_sequence == 2);
}

} // namespace

int main() {
    test_cold_warm_acknowledgement_and_rebind();
    test_repeated_uri_is_distinct_and_old_host_is_closed();
    test_malformed_and_invalid_utf8_are_rejected();
    test_unbind_prevents_callback_and_preserves_warm_identity();
}
