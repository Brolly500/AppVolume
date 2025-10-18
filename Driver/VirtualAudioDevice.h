// VirtualAudioDevice.h
// User-space AudioServerPlugIn stub for a virtual output device (stereo 48 kHz)

#pragma once

#include <AudioToolbox/AudioToolbox.h>
#include <CoreAudio/CoreAudio.h>

#ifdef __cplusplus
extern "C" {
#endif

// Expose minimal C interface for the plugin factory (required by CoreAudio)
void *BGM_CreatePlugIn(CFAllocatorRef allocator, CFUUIDRef requestedTypeUUID);

// C wrappers for Swift bridging
void VirtualAudioDevice_setMasterGain(Float32 gain);
Float32 VirtualAudioDevice_getMasterGain(void);

#ifdef __cplusplus
}
#endif

// C++ helper interfaces (not part of the plugin C entry points)
#ifdef __cplusplus
namespace VirtualAudioDevice {

struct StreamFormat {
    double sampleRate;
    UInt32 channels;
    AudioFormatID formatId;
};

// Simple configuration for MVP
struct DeviceConfig {
    StreamFormat streamFormat; // stereo 48kHz float32
};

// Device state management
struct DeviceState {
    AudioDeviceID deviceID;
    AudioStreamID outputStreamID;
    AudioDeviceID outputDevice;  // Physical output device for pass-through
    std::atomic<bool> isRunning{false};
    std::atomic<Float32> masterGain{1.0f};
    
    // Ring buffer for pass-through (RT-safe)
    void* inputBuffer;
    void* outputBuffer;
    std::atomic<UInt32> writePosition{0};
    std::atomic<UInt32> readPosition{0};
    UInt32 bufferFrames;
};

// Initialize internal state; must be RT-safe after initialization
void initializeDeviceOnce(const DeviceConfig &config);
DeviceState* getDeviceState();

// RT-safe audio processing
OSStatus processAudio(AudioObjectID deviceID, const AudioTimeStamp* inTimeStamp,
                     const AudioBufferList* inInputData, const AudioTimeStamp* inOutputTimeStamp,
                     UInt32 inNumberFrames, AudioBufferList* outOutputData);

// Master gain control (thread-safe)
void setMasterGain(Float32 gain);
Float32 getMasterGain();

}
#endif


