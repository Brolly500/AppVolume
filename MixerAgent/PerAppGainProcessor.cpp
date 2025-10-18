// PerAppGainProcessor.cpp

#include "PerAppGainProcessor.hpp"
#include <algorithm>
#include <cmath>

void PerAppGainProcessor::setHeadroomDb(float db) {
    headroomLinear = std::pow(10.0f, db / 20.0f);
}

void PerAppGainProcessor::setGainForPid(int pid, float linearGain) {
    pidToGain[pid] = std::clamp(linearGain, 0.0f, 4.0f);
}

void PerAppGainProcessor::removePid(int pid) {
    pidToGain.erase(pid);
}

float PerAppGainProcessor::getGainForPid(int pid) const {
    auto it = pidToGain.find(pid);
    return (it != pidToGain.end()) ? it->second : 1.0f;
}

void PerAppGainProcessor::process(float *samples, std::size_t frames,
                                  int pidOfStream, float masterGain) const {
    float perApp = 1.0f;
    if (auto it = pidToGain.find(pidOfStream); it != pidToGain.end()) {
        perApp = it->second;
    }
    const float gain = headroomLinear * masterGain * perApp;

    const std::size_t count = frames * 2; // stereo interleaved
    for (std::size_t i = 0; i < count; ++i) {
        float x = samples[i] * gain;
        samples[i] = softClip(x);
    }
}

float PerAppGainProcessor::softClip(float x) {
    // Simple tanh soft clipper
    return std::tanh(x);
}


