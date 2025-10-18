// PerAppGainProcessor.hpp
// Apply per-PID gain and soft limiting to interleaved float32 stereo frames

#pragma once

#include <cstdint>
#include <unordered_map>

class PerAppGainProcessor {
public:
    void setHeadroomDb(float db);
    void setGainForPid(int pid, float linearGain);
    void removePid(int pid);
    float getGainForPid(int pid) const;

    // In-place processing of interleaved float32 stereo frames
    void process(float *interleavedStereo, std::size_t frames,
                 int pidOfStream, float masterGain = 1.0f) const;

private:
    float headroomLinear = 0.5f; // ~ -6 dB
    std::unordered_map<int, float> pidToGain; // not RT-safe; update from control thread

    static float softClip(float x);
};


