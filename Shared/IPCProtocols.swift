// IPCProtocols.swift
// XPC protocol definitions between UI and MixerAgent (placeholders)

import Foundation

public enum IPCConstants {
    public static let mixerServiceName = "com.example.PerAppMixer.Agent"
}

@objc public protocol MixerControlXPC {
    func setGain(pid: Int, linearGain: Float, reply: @escaping (Bool) -> Void)
    func mute(pid: Int, muted: Bool, reply: @escaping (Bool) -> Void)
    func listActiveApps(reply: @escaping ([AppInfoDTO]) -> Void)
    func getAvailableOutputDevices(reply: @escaping ([OutputDeviceDTO]) -> Void)
    func selectOutputDevice(uid: String, reply: @escaping (Bool) -> Void)
}

@objc public class AppInfoDTO: NSObject, NSSecureCoding {
    public static var supportsSecureCoding: Bool { true }

    public let pid: Int
    public let bundleIdentifier: String
    public let displayName: String
    public var gain: Float
    public var muted: Bool

    public init(pid: Int, bundleIdentifier: String, displayName: String, gain: Float, muted: Bool) {
        self.pid = pid
        self.bundleIdentifier = bundleIdentifier
        self.displayName = displayName
        self.gain = gain
        self.muted = muted
    }

    public func encode(with coder: NSCoder) {
        coder.encode(pid, forKey: "pid")
        coder.encode(bundleIdentifier, forKey: "bundleIdentifier")
        coder.encode(displayName, forKey: "displayName")
        coder.encode(gain, forKey: "gain")
        coder.encode(muted, forKey: "muted")
    }

    public required convenience init?(coder: NSCoder) {
        let pid = coder.decodeInteger(forKey: "pid")
        guard let bid = coder.decodeObject(of: NSString.self, forKey: "bundleIdentifier") as String?,
              let name = coder.decodeObject(of: NSString.self, forKey: "displayName") as String? else { return nil }
        let gain = coder.decodeFloat(forKey: "gain")
        let muted = coder.decodeBool(forKey: "muted")
        self.init(pid: pid, bundleIdentifier: bid, displayName: name, gain: gain, muted: muted)
    }
}

@objc public class OutputDeviceDTO: NSObject, NSSecureCoding {
    public static var supportsSecureCoding: Bool { true }

    public let deviceID: UInt32
    public let name: String
    public let uid: String
    public var isSelected: Bool

    public init(deviceID: UInt32, name: String, uid: String, isSelected: Bool) {
        self.deviceID = deviceID
        self.name = name
        self.uid = uid
        self.isSelected = isSelected
    }

    public func encode(with coder: NSCoder) {
        coder.encode(Int(deviceID), forKey: "deviceID")
        coder.encode(name, forKey: "name")
        coder.encode(uid, forKey: "uid")
        coder.encode(isSelected, forKey: "isSelected")
    }

    public required convenience init?(coder: NSCoder) {
        let deviceID = UInt32(coder.decodeInteger(forKey: "deviceID"))
        guard let name = coder.decodeObject(of: NSString.self, forKey: "name") as String?,
              let uid = coder.decodeObject(of: NSString.self, forKey: "uid") as String? else { return nil }
        let isSelected = coder.decodeBool(forKey: "isSelected")
        self.init(deviceID: deviceID, name: name, uid: uid, isSelected: isSelected)
    }
}


