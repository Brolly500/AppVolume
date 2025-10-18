import Foundation
import AppKit

final class ActiveAppsViewModel: ObservableObject {
    @Published var apps: [AppItem] = []

    struct AppItem: Identifiable {
        let id: Int
        let name: String
        let bundleId: String
        var gain: Float
        var muted: Bool
        
        var iconURL: URL? {
            // Try to get app icon from bundle
            guard let app = NSRunningApplication(processIdentifier: pid_t(id)) else { return nil }
            guard let bundleURL = app.bundleURL else { return nil }
            return bundleURL
        }
    }

    private let ipc = IPCClient()

    func refresh() {
        ipc.listActiveApps { [weak self] items in
            DispatchQueue.main.async {
                self?.apps = items.map { dto in
                    AppItem(
                        id: dto.pid, 
                        name: dto.displayName, 
                        bundleId: dto.bundleIdentifier, 
                        gain: dto.gain, 
                        muted: dto.muted
                    )
                }
            }
        }
    }

    func setGain(for pid: Int, gain: Float) {
        ipc.setGain(pid: pid, gain: gain) { _ in }
        // Update local state immediately for responsive UI
        if let index = apps.firstIndex(where: { $0.id == pid }) {
            apps[index].gain = gain
            apps[index].muted = (gain == 0.0)
        }
    }
    
    func setMute(for pid: Int, muted: Bool) {
        let gain = muted ? 0.0 : 1.0
        ipc.setGain(pid: pid, gain: gain) { _ in }
        // Update local state immediately for responsive UI
        if let index = apps.firstIndex(where: { $0.id == pid }) {
            apps[index].muted = muted
            apps[index].gain = gain
        }
    }
}


