// SPDX-License-Identifier: GPL-3.0-or-later
#include "AuraAudioBridge.h"
#include <assert.h>
#include <stdlib.h>
#include <stdio.h>
int main(void) {
    AMAudioRing *ring = AMAudioRingCreate(); assert(ring);
    float samples[2048], result[100];
    for (int i=0; i<2048; i++) samples[i] = (float)i / 2048;
    AudioBufferList input = { .mNumberBuffers = 1, .mBuffers = {{1, sizeof(samples), samples}} };
    float outputSentinel = 0.25;
    AudioBufferList output = { .mNumberBuffers = 1, .mBuffers = {{1, sizeof(float), &outputSentinel}} };
    AudioTimeStamp stamp = {0};
    assert(AMAudioReadLatest(ring, result, 100) == 0);
    assert(AMAudioIOProc(0,&stamp,&input,&stamp,&output,&stamp,ring) == noErr);
    assert(outputSentinel == 0.25); // playback buffers are untouched
    assert(AMAudioReadLatest(ring,result,100) == 100);
    for(int i=0; i<100; i++) assert(result[i] == samples[1948+i]);
    assert(AMAudioReadLatest(ring,result,100) == 0);
    for(int i=0; i<40; i++) AMAudioIOProc(0,&stamp,&input,&stamp,&output,&stamp,ring);
    assert(AMAudioReadLatest(ring,result,100) == 100); // overflow is bounded, consumer recovers
    AMAudioRingDestroy(ring); AMAudioRingDestroy(NULL);
    puts("Passed audio ring checks: latest samples, bounded overflow, cleanup and untouched playback buffers.");
}
