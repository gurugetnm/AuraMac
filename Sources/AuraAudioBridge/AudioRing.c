// SPDX-License-Identifier: GPL-3.0-or-later
#include "AuraAudioBridge.h"
#include <stdatomic.h>
#include <stdlib.h>
#include <math.h>
#define CAPACITY 65536u
struct AMAudioRing { _Atomic uint32_t read; _Atomic uint32_t write; float samples[CAPACITY]; };
AMAudioRing *AMAudioRingCreate(void) { return calloc(1, sizeof(AMAudioRing)); }
void AMAudioRingDestroy(AMAudioRing *ring) { if (ring) { free(ring); } }
uint32_t AMAudioReadLatest(AMAudioRing *ring, float *destination, uint32_t count) {
    if (!ring || !destination || count > CAPACITY) return 0;
    uint32_t write = atomic_load_explicit(&ring->write, memory_order_acquire);
    uint32_t read = atomic_load_explicit(&ring->read, memory_order_relaxed);
    if (write - read < count) return 0;
    // Consumer drops stale audio instead of allowing processing latency to accumulate.
    read = write - count;
    for (uint32_t i=0; i<count; ++i) destination[i] = ring->samples[(read+i) % CAPACITY];
    atomic_store_explicit(&ring->read, write, memory_order_release);
    return count;
}
OSStatus AMAudioIOProc(AudioObjectID device, const AudioTimeStamp *now,
    const AudioBufferList *input, const AudioTimeStamp *inputTime,
    AudioBufferList *output, const AudioTimeStamp *outputTime, void *context) {
    AMAudioRing *ring = context;
    if (!ring || !input || input->mNumberBuffers == 0) return noErr;
    uint32_t frames = UINT32_MAX, channels = 0;
    for (uint32_t b=0; b<input->mNumberBuffers; ++b) {
        const AudioBuffer *buffer = &input->mBuffers[b];
        if (!buffer->mData || !buffer->mNumberChannels) continue;
        uint32_t n = buffer->mDataByteSize / (sizeof(float) * buffer->mNumberChannels);
        if (n < frames) frames = n;
        channels += buffer->mNumberChannels;
    }
    if (!channels || frames == UINT32_MAX) return noErr;
    uint32_t write = atomic_load_explicit(&ring->write, memory_order_relaxed);
    uint32_t read = atomic_load_explicit(&ring->read, memory_order_acquire);
    uint32_t freeCount = CAPACITY - (write - read);
    if (frames > freeCount) frames = freeCount; // bounded overflow: drop, never block audio
    for (uint32_t f=0; f<frames; ++f) {
        float sample = 0;
        for (uint32_t b=0; b<input->mNumberBuffers; ++b) {
            const AudioBuffer *buffer = &input->mBuffers[b];
            if (!buffer->mData) continue;
            const float *source = buffer->mData;
            for (uint32_t c=0; c<buffer->mNumberChannels; ++c) sample += source[f*buffer->mNumberChannels+c];
        }
        sample /= channels;
        ring->samples[(write+f) % CAPACITY] = isfinite(sample) ? sample : 0;
    }
    atomic_store_explicit(&ring->write, write+frames, memory_order_release);
    // No allocation, locks, logging, Swift calls or output-device mutations in this callback.
    return noErr;
}
