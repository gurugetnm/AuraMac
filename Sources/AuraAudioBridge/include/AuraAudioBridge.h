// SPDX-License-Identifier: GPL-3.0-or-later
#pragma once
#include <CoreAudio/CoreAudio.h>
#include <stdint.h>
typedef struct AMAudioRing AMAudioRing;
AMAudioRing * _Nullable AMAudioRingCreate(void);
void AMAudioRingDestroy(AMAudioRing * _Nullable ring);
uint32_t AMAudioReadLatest(AMAudioRing * _Nullable ring, float * _Nullable destination, uint32_t count);
OSStatus AMAudioIOProc(AudioObjectID device, const AudioTimeStamp * _Nonnull now,
    const AudioBufferList * _Nonnull input, const AudioTimeStamp * _Nonnull inputTime,
    AudioBufferList * _Nonnull output, const AudioTimeStamp * _Nonnull outputTime, void * _Nullable context);
