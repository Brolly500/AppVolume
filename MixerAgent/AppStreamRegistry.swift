// AppStreamRegistry.swift
// CoreAudio stream to PID/bundle mapping with active audio detection

import Foundation
import AppKit
import CoreAudio

public struct AppStreamInfo: Hashable {
    public let pid: Int
    public let bundleIdentifier: String
    public let displayName: String
    public let hasAudio: Bool
    public let streamCount: Int
}

public struct AudioStreamInfo: Hashable {
    public let streamID: UInt32
    public let pid: Int
    public let bundleIdentifier: String?
}

public final class AppStreamRegistry {
    private var audioStreams: [UInt32: AudioStreamInfo] = [:]
    private var lastUpdateTime: Date = Date.distantPast
    private let updateInterval: TimeInterval = 2.0 // Update every 2 seconds
    
    public init() {}

    // Return apps that are currently running AND have active audio streams
    public func activeApps() -> [AppStreamInfo] {
        updateStreamMappingIfNeeded()
        
        // Group streams by PID
        var pidToStreams: [Int: [AudioStreamInfo]] = [:]
        for stream in audioStreams.values {
            if pidToStreams[stream.pid] == nil {
                pidToStreams[stream.pid] = []
            }
            pidToStreams[stream.pid]?.append(stream)
        }
        
        // Convert to AppStreamInfo
        return pidToStreams.compactMap { (pid, streams) in
            guard let app = NSRunningApplication(processIdentifier: pid_t(pid)) else { return nil }
            return AppStreamInfo(
                pid: pid,
                bundleIdentifier: app.bundleIdentifier ?? "unknown",
                displayName: app.localizedName ?? app.bundleIdentifier ?? "App",
                hasAudio: true, // Only apps with streams are included
                streamCount: streams.count
            )
        }
    }

    // Get PID for a specific stream ID
    public func pidForStreamId(_ streamId: UInt32) -> Int? {
        updateStreamMappingIfNeeded()
        return audioStreams[streamId]?.pid
    }
    
    // Get all active audio streams
    public func activeAudioStreams() -> [AudioStreamInfo] {
        updateStreamMappingIfNeeded()
        return Array(audioStreams.values)
    }
    
    private func updateStreamMappingIfNeeded() {
        let now = Date()
        if now.timeIntervalSince(lastUpdateTime) < updateInterval {
            return
        }
        
        updateStreamMapping()
        lastUpdateTime = now
    }
    
    private func updateStreamMapping() {
        audioStreams.removeAll()
        
        // Get all audio devices
        var devices: [AudioDeviceID] = []
        var size = UInt32(MemoryLayout<AudioDeviceID>.size * 100) // Reasonable max
        var propertyAddress = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyDevices,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMaster
        )
        
        devices.withUnsafeMutableBytes { bytes in
            var actualSize = size
            AudioObjectGetPropertyData(
                AudioObjectID(kAudioObjectSystemObject),
                &propertyAddress,
                0,
                nil,
                &actualSize,
                bytes.bindMemory(to: AudioDeviceID.self).baseAddress!
            )
        }
        
        let deviceCount = Int(size) / MemoryLayout<AudioDeviceID>.size
        devices = Array(devices.prefix(deviceCount))
        
        // For each device, get its streams
        for deviceID in devices {
            enumerateStreamsForDevice(deviceID)
        }
    }
    
    private func enumerateStreamsForDevice(_ deviceID: AudioDeviceID) {
        var streams: [AudioStreamID] = []
        var size = UInt32(MemoryLayout<AudioStreamID>.size * 50) // Reasonable max
        var propertyAddress = AudioObjectPropertyAddress(
            mSelector: kAudioDevicePropertyStreams,
            mScope: kAudioDevicePropertyScopeOutput,
            mElement: kAudioObjectPropertyElementMaster
        )
        
        streams.withUnsafeMutableBytes { bytes in
            var actualSize = size
            let result = AudioObjectGetPropertyData(
                deviceID,
                &propertyAddress,
                0,
                nil,
                &actualSize,
                bytes.bindMemory(to: AudioStreamID.self).baseAddress!
            )
            
            if result != noErr {
                return
            }
        }
        
        let streamCount = Int(size) / MemoryLayout<AudioStreamID>.size
        streams = Array(streams.prefix(streamCount))
        
        // For each stream, get the owning process
        for streamID in streams {
            if let pid = getOwningProcessForStream(streamID) {
                let bundleID = getBundleIdentifierForPID(pid)
                audioStreams[streamID] = AudioStreamInfo(
                    streamID: streamID,
                    pid: pid,
                    bundleIdentifier: bundleID
                )
            }
        }
    }
    
    private func getOwningProcessForStream(_ streamID: AudioStreamID) -> Int? {
        var pid: pid_t = 0
        var size = UInt32(MemoryLayout<pid_t>.size)
        var propertyAddress = AudioObjectPropertyAddress(
            mSelector: kAudioStreamPropertyOwningProcessID,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMaster
        )
        
        let result = AudioObjectGetPropertyData(
            streamID,
            &propertyAddress,
            0,
            nil,
            &size,
            &pid
        )
        
        if result == noErr && pid != 0 {
            return Int(pid)
        }
        
        // Fallback: try to get process from stream's client
        return getProcessFromStreamClient(streamID)
    }
    
    private func getProcessFromStreamClient(_ streamID: AudioStreamID) -> Int? {
        // This is a fallback method - in practice, we might need to use
        // other CoreAudio properties or heuristics
        return nil
    }
    
    private func getBundleIdentifierForPID(_ pid: Int) -> String? {
        guard let app = NSRunningApplication(processIdentifier: pid_t(pid)) else {
            return nil
        }
        return app.bundleIdentifier
    }
}


