import Foundation

final class MixerControlXPCImpl: NSObject, MixerControlXPC {
    private let registry = AppStreamRegistry()
    private let gains = PerAppGainProcessor()
    private let deviceRouter = DeviceRouter()

    func setGain(pid: Int, linearGain: Float, reply: @escaping (Bool) -> Void) {
        if pid == -1 {
            // Special PID -1 means master gain
            VirtualAudioDevice_setMasterGain(linearGain)
        } else {
            gains.setGainForPid(pid, linearGain: linearGain)
        }
        reply(true)
    }

    func mute(pid: Int, muted: Bool, reply: @escaping (Bool) -> Void) {
        if pid == -1 {
            // Special PID -1 means master mute
            VirtualAudioDevice_setMasterGain(muted ? 0.0 : 1.0)
        } else {
            gains.setGainForPid(pid, linearGain: muted ? 0.0 : 1.0)
        }
        reply(true)
    }

    func listActiveApps(reply: @escaping ([AppInfoDTO]) -> Void) {
        let apps = registry.activeApps().map { info in
            // Get current gain for this app from PerAppGainProcessor
            let currentGain = gains.getGainForPid(info.pid) ?? 1.0
            let isMuted = currentGain == 0.0
            
            return AppInfoDTO(
                pid: info.pid,
                bundleIdentifier: info.bundleIdentifier,
                displayName: "\(info.displayName) (\(info.streamCount) streams)",
                gain: currentGain,
                muted: isMuted
            )
        }
        
        // Add master gain entry
        let masterGain = VirtualAudioDevice_getMasterGain()
        let masterEntry = AppInfoDTO(
            pid: -1,
            bundleIdentifier: "com.example.master",
            displayName: "Master",
            gain: masterGain,
            muted: masterGain == 0.0
        )
        
        var result = [masterEntry]
        result.append(contentsOf: apps)
        
        reply(result)
    }
    
    func getAvailableOutputDevices(reply: @escaping ([OutputDeviceDTO]) -> Void) {
        let devices = deviceRouter.availableDevices.map { deviceDict in
            let deviceID = (deviceDict["deviceID"] as? NSNumber)?.uint32Value ?? 0
            let name = deviceDict["name"] as? String ?? "Unknown Device"
            let uid = deviceDict["uid"] as? String ?? "unknown"
            let isSelected = deviceID == deviceRouter.currentOutputDevice
            
            return OutputDeviceDTO(
                deviceID: deviceID,
                name: name,
                uid: uid,
                isSelected: isSelected
            )
        }
        reply(devices)
    }
    
    func selectOutputDevice(uid: String, reply: @escaping (Bool) -> Void) {
        let success = deviceRouter.selectDeviceByUID(uid)
        reply(success)
    }
}

final class XPCRunLoop {
    private var listener: NSXPCListener?

    func start() {
        let listener = NSXPCListener(machServiceName: IPCConstants.mixerServiceName)
        listener.delegate = self
        self.listener = listener
        listener.resume()
        RunLoop.current.run()
    }
}

extension XPCRunLoop: NSXPCListenerDelegate {
    func listener(_ listener: NSXPCListener, shouldAcceptNewConnection newConnection: NSXPCConnection) -> Bool {
        newConnection.exportedInterface = NSXPCInterface(with: MixerControlXPC.self)
        newConnection.exportedObject = MixerControlXPCImpl()
        newConnection.resume()
        return true
    }
}


