// VirtualAudioDevice.mm
// AudioServerPlugIn implementation for virtual output device with pass-through

#include "VirtualAudioDevice.h"
#include <CoreAudio/AudioServerPlugIn.h>
#include <atomic>
#include <cstring>
#include <memory>
#include <mutex>
#include <algorithm>

using namespace VirtualAudioDevice;

namespace {
static std::atomic<bool> g_initialized{false};
static DeviceConfig g_config{ {48000.0, 2, kAudioFormatLinearPCM} };
static std::unique_ptr<DeviceState> g_deviceState;
static std::mutex g_stateMutex;

// Audio object IDs (CoreAudio assigns these)
static AudioObjectID g_pluginObjectID = kAudioObjectUnknown;
static AudioObjectID g_deviceObjectID = kAudioObjectUnknown;
static AudioObjectID g_streamObjectID = kAudioObjectUnknown;
}

void VirtualAudioDevice::initializeDeviceOnce(const DeviceConfig &config) {
    std::lock_guard<std::mutex> lock(g_stateMutex);
    if (!g_initialized.exchange(true)) {
        g_config = config;
        
        // Allocate device state
        g_deviceState = std::make_unique<DeviceState>();
        g_deviceState->deviceID = g_deviceObjectID;
        g_deviceState->outputStreamID = g_streamObjectID;
        g_deviceState->outputDevice = kAudioObjectUnknown; // Will be set by DeviceRouter
        
        // Allocate ring buffers for pass-through (1024 frames, stereo float32)
        const UInt32 bufferSize = 1024 * 2 * sizeof(Float32);
        g_deviceState->inputBuffer = malloc(bufferSize);
        g_deviceState->outputBuffer = malloc(bufferSize);
        g_deviceState->bufferFrames = 1024;
        
        memset(g_deviceState->inputBuffer, 0, bufferSize);
        memset(g_deviceState->outputBuffer, 0, bufferSize);
    }
}

VirtualAudioDevice::DeviceState* VirtualAudioDevice::getDeviceState() {
    return g_deviceState.get();
}

void VirtualAudioDevice::setMasterGain(Float32 gain) {
    if (g_deviceState) {
        g_deviceState->masterGain.store(std::clamp(gain, 0.0f, 4.0f));
    }
}

Float32 VirtualAudioDevice::getMasterGain() {
    if (g_deviceState) {
        return g_deviceState->masterGain.load();
    }
    return 1.0f;
}

OSStatus VirtualAudioDevice::processAudio(AudioObjectID deviceID, const AudioTimeStamp* inTimeStamp,
                                         const AudioBufferList* inInputData, const AudioTimeStamp* inOutputTimeStamp,
                                         UInt32 inNumberFrames, AudioBufferList* outOutputData) {
    if (!g_deviceState || !g_deviceState->isRunning.load()) {
        return kAudioHardwareNotRunningError;
    }
    
    if (!inInputData || !outOutputData || inInputData->mNumberBuffers == 0 || outOutputData->mNumberBuffers == 0) {
        return noErr;
    }
    
    const AudioBuffer& inBuffer = inInputData->mBuffers[0];
    AudioBuffer& outBuffer = outOutputData->mBuffers[0];
    
    if (!inBuffer.mData || !outBuffer.mData || inBuffer.mDataByteSize == 0) {
        return noErr;
    }
    
    // Copy input to output with gain processing
    const size_t copySize = std::min(inBuffer.mDataByteSize, outBuffer.mDataByteSize);
    const Float32 masterGain = g_deviceState->masterGain.load();
    const Float32 headroom = 0.5f; // -6dB headroom
    
    // For now, we'll use master gain only. Per-app gain will be integrated in the next iteration
    // TODO: Get PID from stream and apply per-app gain
    
    // TODO: Route processed audio to the selected output device
    // For now, we just pass through to the output buffer
    
    if (masterGain == 1.0f && headroom == 1.0f) {
        // Fast path: no processing needed
        memcpy(outBuffer.mData, inBuffer.mData, copySize);
    } else {
        // Apply gain processing
        const Float32* inputSamples = static_cast<const Float32*>(inBuffer.mData);
        Float32* outputSamples = static_cast<Float32*>(outBuffer.mData);
        const size_t sampleCount = copySize / sizeof(Float32);
        
        const Float32 totalGain = masterGain * headroom;
        
        for (size_t i = 0; i < sampleCount; ++i) {
            Float32 sample = inputSamples[i] * totalGain;
            // Simple soft clip limiter
            if (sample > 1.0f) {
                sample = std::tanh(sample);
            } else if (sample < -1.0f) {
                sample = -std::tanh(-sample);
            }
            outputSamples[i] = sample;
        }
    }
    
    outBuffer.mDataByteSize = copySize;
    return noErr;
}

// AudioServerPlugIn implementation
namespace {
    
    static OSStatus driver_Initialize(AudioServerPlugInDriverRef driver, AudioObjectID deviceID, CFDictionaryRef properties) {
        g_pluginObjectID = deviceID;
        initializeDeviceOnce(g_config);
        return noErr;
    }
    
    static OSStatus driver_CreateDevice(AudioServerPlugInDriverRef driver, CFDictionaryRef properties, 
                                       const AudioServerPlugInClientInfo* clientInfo, AudioObjectID* outDeviceID) {
        // Create virtual device
        g_deviceObjectID = 1001; // Simple ID assignment for MVP
        g_streamObjectID = 1002;
        *outDeviceID = g_deviceObjectID;
        
        initializeDeviceOnce(g_config);
        return noErr;
    }
    
    static OSStatus driver_ChangeClientFormat(AudioServerPlugInDriverRef driver, AudioObjectID deviceID, 
                                             const AudioServerPlugInClientInfo* clientInfo, 
                                             const AudioStreamBasicDescription* format) {
        // Accept only our supported format (48kHz stereo float32)
        if (format && format->mSampleRate == 48000.0 && format->mChannelsPerFrame == 2 && 
            format->mFormatID == kAudioFormatLinearPCM && format->mFormatFlags == kAudioFormatFlagIsFloat) {
            return noErr;
        }
        return kAudioDeviceUnsupportedFormatError;
    }
    
    static OSStatus driver_Start(AudioServerPlugInDriverRef driver, AudioObjectID deviceID, 
                                const AudioServerPlugInClientInfo* clientInfo) {
        if (g_deviceState) {
            g_deviceState->isRunning.store(true);
        }
        return noErr;
    }
    
    static OSStatus driver_Stop(AudioServerPlugInDriverRef driver, AudioObjectID deviceID, 
                               const AudioServerPlugInClientInfo* clientInfo) {
        if (g_deviceState) {
            g_deviceState->isRunning.store(false);
        }
        return noErr;
    }
    
    static void driver_Deinitialize(AudioServerPlugInDriverRef driver) {
        std::lock_guard<std::mutex> lock(g_stateMutex);
        if (g_deviceState) {
            if (g_deviceState->inputBuffer) {
                free(g_deviceState->inputBuffer);
                g_deviceState->inputBuffer = nullptr;
            }
            if (g_deviceState->outputBuffer) {
                free(g_deviceState->outputBuffer);
                g_deviceState->outputBuffer = nullptr;
            }
        }
        g_deviceState.reset();
        g_initialized.store(false);
    }

    static AudioServerPlugInDriverInterface gDriverInterface = {
        nullptr, // QueryInterface
        nullptr, // AddRef
        nullptr, // Release
        driver_Initialize,
        driver_Deinitialize,
        driver_CreateDevice,
        nullptr, // DestroyDevice
        nullptr, // AddDeviceClient
        nullptr, // RemoveDeviceClient
        driver_Start,
        driver_Stop,
        /* GetZeroTimeStamp */ [](AudioServerPlugInDriverRef, AudioObjectID, const AudioServerPlugInClientInfo*, Float64*, UInt64*, UInt64*) -> OSStatus { return noErr; },
        /* WillDoIOOperation */ [](AudioServerPlugInDriverRef, AudioObjectID, const AudioServerPlugInClientInfo*, UInt32, Boolean*) -> OSStatus { return noErr; },
        /* BeginIOOperation */  [](AudioServerPlugInDriverRef, AudioObjectID, const AudioServerPlugInClientInfo*, UInt32, UInt32, const AudioTimeStamp*, UInt32, const AudioBufferList*, const AudioTimeStamp*, UInt32, AudioBufferList*, const AudioTimeStamp*) -> OSStatus { return noErr; },
        /* DoIOOperation */     [](AudioServerPlugInDriverRef driver, AudioObjectID deviceID, const AudioServerPlugInClientInfo* clientInfo, UInt32 operation, UInt32 inNumberFrames, const AudioTimeStamp* inTimeStamp, UInt32 inInputBufferCount, const AudioBufferList* inInputData, const AudioTimeStamp* inOutputTimeStamp, UInt32 inOutputBufferCount, AudioBufferList* outOutputData, const AudioTimeStamp* inNow) -> OSStatus {
            if (operation == kAudioServerPlugInIOOperationWriteMix) {
                return VirtualAudioDevice::processAudio(deviceID, inTimeStamp, inInputData, inOutputTimeStamp, inNumberFrames, outOutputData);
            }
            return noErr;
        },
        /* EndIOOperation */    [](AudioServerPlugInDriverRef, AudioObjectID, const AudioServerPlugInClientInfo*, UInt32, UInt32, const AudioTimeStamp*, UInt32, const AudioBufferList*, const AudioTimeStamp*, UInt32, const AudioBufferList*, const AudioTimeStamp*) -> OSStatus { return noErr; },
        nullptr, // GetPropertyDataSize
        nullptr, // GetPropertyData
        nullptr, // SetPropertyData
        driver_ChangeClientFormat,
        nullptr  // TranslateFormat
    };

    static AudioServerPlugInDriver gDriver = { nullptr, &gDriverInterface };
    static AudioServerPlugInDriverRef gDriverRef = &gDriver;
}

extern "C" void *BGM_CreatePlugIn(CFAllocatorRef, CFUUIDRef requestedTypeUUID) {
    if (CFEqual(requestedTypeUUID, kAudioServerPlugInTypeUUID)) {
        return gDriverRef;
    }
    return nullptr;
}

// C wrappers for Swift bridging
extern "C" void VirtualAudioDevice_setMasterGain(Float32 gain) {
    VirtualAudioDevice::setMasterGain(gain);
}

extern "C" Float32 VirtualAudioDevice_getMasterGain(void) {
    return VirtualAudioDevice::getMasterGain();
}


