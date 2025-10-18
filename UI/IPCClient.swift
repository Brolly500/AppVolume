import Foundation

final class IPCClient {
    private var connection: NSXPCConnection?

    private var proxy: MixerControlXPC? {
        connection?.remoteObjectProxyWithErrorHandler { error in
            print("XPC error: \(error)")
        } as? MixerControlXPC
    }

    init() {
        let conn = NSXPCConnection(machServiceName: IPCConstants.mixerServiceName, options: [])
        conn.remoteObjectInterface = NSXPCInterface(with: MixerControlXPC.self)
        conn.resume()
        self.connection = conn
    }

    func listActiveApps(completion: @escaping ([AppInfoDTO]) -> Void) {
        proxy?.listActiveApps(reply: completion)
    }

    func setGain(pid: Int, gain: Float, completion: @escaping (Bool) -> Void) {
        proxy?.setGain(pid: pid, linearGain: gain, reply: completion)
    }
    
    func getAvailableOutputDevices(completion: @escaping ([OutputDeviceDTO]) -> Void) {
        proxy?.getAvailableOutputDevices(reply: completion)
    }
    
    func selectOutputDevice(uid: String, completion: @escaping (Bool) -> Void) {
        proxy?.selectOutputDevice(uid: uid, reply: completion)
    }
}


