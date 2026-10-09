#ifndef NATIVELY_INGRESS_STORE_H
#define NATIVELY_INGRESS_STORE_H

#include <algorithm>
#include <condition_variable>
#include <cstdint>
#include <cstring>
#include <mutex>
#include <string>
#include <vector>

namespace natively {

struct IngressRecord {
    uint64_t host_incarnation;
    uint64_t delivery_sequence;
    uint64_t session_epoch;
    uint64_t uri_length;
};

static_assert(sizeof(IngressRecord) == 32, "Ingress ABI v1 record must be 32 bytes");

// The Activity owns this store. It retains OS deliveries, never route state.
class IngressStore {
public:
    using Notification = void (*)(uint64_t);

    void begin_host(uint64_t incarnation) {
        std::unique_lock<std::mutex> lock(mutex_);
        notification_ = nullptr;
        while (notifications_in_flight_ != 0) condition_.wait(lock);

        incarnation_ = incarnation;
        sequence_ = 0;
        epoch_ = 0;
        closed_epoch_ = 0;
        has_initial_ = false;
        malformed_initial_ = false;
        pending_.clear();
    }

    void end_host() {
        std::unique_lock<std::mutex> lock(mutex_);
        notification_ = nullptr;
        while (notifications_in_flight_ != 0) condition_.wait(lock);

        incarnation_ = 0;
        epoch_ = 0;
        pending_.clear();
    }

    uint64_t capture(const std::string& uri, bool cold) {
        if (uri.empty() || uri.size() > 8192 || !valid_utf8(uri)) return 0;

        bool notify = false;
        uint64_t captured_sequence = 0;
        {
            std::lock_guard<std::mutex> lock(mutex_);
            if (incarnation_ == 0 || sequence_ == UINT64_MAX) return 0;

            captured_sequence = ++sequence_;
            const bool initial = cold && !has_initial_;
            if (initial) has_initial_ = true;
            pending_.push_back({captured_sequence, uri, initial});
            notify = !initial && notification_ != nullptr;
        }

        if (notify) signal();
        return captured_sequence;
    }

    void reject_malformed_initial() {
        std::lock_guard<std::mutex> lock(mutex_);
        malformed_initial_ = true;
    }

    int32_t read(bool initial, uint64_t requested_epoch,
                 IngressRecord* record, uint8_t* buffer, uint32_t capacity) {
        if (requested_epoch == 0 || record == nullptr || buffer == nullptr) return -1;

        std::lock_guard<std::mutex> lock(mutex_);
        if (incarnation_ == 0) return -5;
        if (!admit_epoch(requested_epoch)) return -2;
        if (initial && malformed_initial_) return -4;

        const auto delivery = std::find_if(pending_.begin(), pending_.end(),
            [initial](const Delivery& item) { return item.initial == initial; });
        if (delivery == pending_.end()) return 1;

        const IngressRecord fields = {
            incarnation_, delivery->sequence, requested_epoch, delivery->uri.size()
        };
        std::memcpy(record, &fields, sizeof(fields));
        if (capacity < delivery->uri.size()) return 2;

        std::memcpy(buffer, delivery->uri.data(), delivery->uri.size());
        return 0;
    }

    int32_t bind(uint64_t requested_epoch, Notification callback) {
        if (requested_epoch == 0 || callback == nullptr) return -1;

        bool has_warm = false;
        {
            std::lock_guard<std::mutex> lock(mutex_);
            if (incarnation_ == 0) return -5;
            if (!admit_epoch(requested_epoch) || notification_ != nullptr) return -2;

            notification_ = callback;
            has_warm = std::any_of(pending_.begin(), pending_.end(),
                [](const Delivery& item) { return !item.initial; });
        }

        if (has_warm) signal();
        return 0;
    }

    int32_t acknowledge(uint64_t requested_epoch, uint64_t incarnation,
                        uint64_t sequence) {
        std::lock_guard<std::mutex> lock(mutex_);
        if (incarnation_ == 0) return -5;
        if (requested_epoch != epoch_ || incarnation != incarnation_ ||
            sequence == 0 || sequence > sequence_) return -2;

        pending_.erase(std::remove_if(pending_.begin(), pending_.end(),
            [sequence](const Delivery& item) { return item.sequence == sequence; }),
            pending_.end());
        return 0;
    }

    void unbind(uint64_t requested_epoch) {
        std::unique_lock<std::mutex> lock(mutex_);
        if (requested_epoch != epoch_) return;

        notification_ = nullptr;
        while (notifications_in_flight_ != 0) condition_.wait(lock);
        closed_epoch_ = requested_epoch;
        epoch_ = 0;
    }

private:
    struct Delivery {
        uint64_t sequence;
        std::string uri;
        bool initial;
    };

    bool admit_epoch(uint64_t requested_epoch) {
        if (epoch_ == 0) {
            if (requested_epoch <= closed_epoch_) return false;
            epoch_ = requested_epoch;
        }
        return epoch_ == requested_epoch;
    }

    void signal() {
        Notification callback = nullptr;
        uint64_t current_epoch = 0;
        {
            std::lock_guard<std::mutex> lock(mutex_);
            if (notification_ == nullptr || epoch_ == 0) return;

            callback = notification_;
            current_epoch = epoch_;
            ++notifications_in_flight_;
        }

        callback(current_epoch);

        {
            std::lock_guard<std::mutex> lock(mutex_);
            --notifications_in_flight_;
            condition_.notify_all();
        }
    }

    static bool valid_utf8(const std::string& text) {
        for (size_t index = 0; index < text.size();) {
            const uint8_t first = static_cast<uint8_t>(text[index]);
            if (first < 0x80) {
                if (first == 0) return false;
                ++index;
                continue;
            }

            const size_t continuation_count =
                (first >= 0xC2 && first <= 0xDF) ? 1 :
                (first >= 0xE0 && first <= 0xEF) ? 2 :
                (first >= 0xF0 && first <= 0xF4) ? 3 : 0;
            if (continuation_count == 0 || index + continuation_count >= text.size()) {
                return false;
            }
            for (size_t offset = 1; offset <= continuation_count; ++offset) {
                const uint8_t next = static_cast<uint8_t>(text[index + offset]);
                if ((next & 0xC0) != 0x80) return false;
            }
            const uint8_t second = static_cast<uint8_t>(text[index + 1]);
            if ((first == 0xE0 && second < 0xA0) ||
                (first == 0xED && second >= 0xA0) ||
                (first == 0xF0 && second < 0x90) ||
                (first == 0xF4 && second >= 0x90)) return false;

            index += continuation_count + 1;
        }
        return true;
    }

    std::mutex mutex_;
    std::condition_variable condition_;
    uint64_t incarnation_ = 0;
    uint64_t sequence_ = 0;
    uint64_t epoch_ = 0;
    uint64_t closed_epoch_ = 0;
    bool has_initial_ = false;
    bool malformed_initial_ = false;
    std::vector<Delivery> pending_;
    Notification notification_ = nullptr;
    size_t notifications_in_flight_ = 0;
};

} // namespace natively

#endif
