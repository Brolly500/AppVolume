// MenuBarApp.swift
// Menu bar application with NSStatusItem and popover

import SwiftUI
import AppKit

@main
struct MenuBarApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate
    
    var body: some Scene {
        Settings {
            EmptyView()
        }
    }
}

class AppDelegate: NSObject, NSApplicationDelegate {
    private var statusItem: NSStatusItem?
    private var popover: NSPopover?
    private let updateManager = UpdateManager.shared
    
    func applicationDidFinishLaunching(_ notification: Notification) {
        // Hide the app from dock
        NSApp.setActivationPolicy(.accessory)
        
        // Create status item
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        
        if let button = statusItem?.button {
            button.image = NSImage(systemSymbolName: "speaker.wave.2.fill", accessibilityDescription: "Volume Mixer")
            button.action = #selector(togglePopover)
        }
        
        // Create popover
        popover = NSPopover()
        popover?.contentSize = NSSize(width: 400, height: 300)
        popover?.behavior = .transient
        popover?.contentViewController = NSHostingController(rootView: MixerPopoverView())
        
        // Start auto-refresh
        startAutoRefresh()
        
        // Initialize update system
        initializeUpdateSystem()
    }
    
    @objc func togglePopover() {
        guard let button = statusItem?.button else { return }
        
        if let popover = popover {
            if popover.isShown {
                popover.performClose(nil)
            } else {
                popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
                NSApp.activate(ignoringOtherApps: true)
            }
        }
    }
    
    private func startAutoRefresh() {
        Timer.scheduledTimer(withTimeInterval: 3.0, repeats: true) { _ in
            // Trigger refresh in the popover view model
            NotificationCenter.default.post(name: .refreshApps, object: nil)
        }
    }
    
    private func initializeUpdateSystem() {
        // Check for updates on startup if enabled
        let settings = UpdateSettings()
        if settings.checkOnStartup {
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) {
                self.updateManager.checkForUpdates()
            }
        }
        
        // Start background update checking
        updateManager.startBackgroundUpdateChecking()
        
        // Handle auto-updates
        if updateManager.isAutoUpdateEnabled && updateManager.updateAvailable {
            DispatchQueue.main.asyncAfter(deadline: .now() + 5.0) {
                self.updateManager.downloadAndInstallUpdate()
            }
        }
    }
    
    func applicationWillTerminate(_ notification: Notification) {
        // Stop background update checking when app terminates
        updateManager.stopBackgroundUpdateChecking()
    }
}

extension Notification.Name {
    static let refreshApps = Notification.Name("refreshApps")
}

struct MixerPopoverView: View {
    @StateObject private var vm = ActiveAppsViewModel()
    @StateObject private var deviceVM = DeviceSelectionViewModel()
    @StateObject private var updateManager = UpdateManager.shared
    @State private var showingUpdateSettings = false
    
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            // Header
            HStack {
                Text("Per‑App Volume Mixer")
                    .font(.headline)
                    .foregroundColor(.primary)
                
                // Update status indicator
                UpdateStatusIndicator(updateManager: updateManager)
                
                Spacer()
                
                Button(action: { vm.refresh() }) {
                    Image(systemName: "arrow.clockwise")
                }
                .buttonStyle(PlainButtonStyle())
            }
            
            Divider()
            
            // Device Selection
            VStack(alignment: .leading, spacing: 8) {
                Text("Output Device")
                    .font(.subheadline)
                    .foregroundColor(.secondary)
                
                Picker("Device", selection: $deviceVM.selectedDeviceUID) {
                    ForEach(deviceVM.devices, id: \.uid) { device in
                        Text(device.name).tag(device.uid)
                    }
                }
                .pickerStyle(MenuPickerStyle())
                .onChange(of: deviceVM.selectedDeviceUID) { newUID in
                    deviceVM.selectDevice(uid: newUID)
                }
            }
            
            // Update notification
            UpdateNotificationView(updateManager: updateManager)
            
            Divider()
            
            // Apps List
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 8) {
                    ForEach(vm.apps, id: \.id) { app in
                        AppVolumeRow(app: app, onGainChange: { gain in
                            vm.setGain(for: app.id, gain: gain)
                        }, onMuteToggle: { muted in
                            vm.setMute(for: app.id, muted: muted)
                        })
                    }
                }
            }
            .frame(maxHeight: 200)
            
            Divider()
            
            // Footer
            HStack {
                Button("Quit") {
                    NSApplication.shared.terminate(nil)
                }
                .buttonStyle(PlainButtonStyle())
                
                Spacer()
                
                Button("Настройки") {
                    showingUpdateSettings = true
                }
                .buttonStyle(PlainButtonStyle())
                .font(.caption)
                .foregroundColor(.secondary)
                
                Text("v\(updateManager.currentVersion)")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
        }
        .padding(16)
        .frame(width: 400, height: 300)
        .onAppear {
            vm.refresh()
            deviceVM.refresh()
        }
        .onReceive(NotificationCenter.default.publisher(for: .refreshApps)) { _ in
            vm.refresh()
            deviceVM.refresh()
        }
        .sheet(isPresented: $showingUpdateSettings) {
            UpdateSettingsView()
        }
    }
}

struct AppVolumeRow: View {
    let app: ActiveAppsViewModel.AppItem
    let onGainChange: (Float) -> Void
    let onMuteToggle: (Bool) -> Void
    
    var body: some View {
        HStack(spacing: 12) {
            // App icon
            AsyncImage(url: app.iconURL) { image in
                image
                    .resizable()
                    .aspectRatio(contentMode: .fit)
            } placeholder: {
                Image(systemName: "app.fill")
                    .foregroundColor(.secondary)
            }
            .frame(width: 24, height: 24)
            
            // App name
            VStack(alignment: .leading, spacing: 2) {
                Text(app.name)
                    .font(.subheadline)
                    .lineLimit(1)
                
                if app.muted {
                    Text("Muted")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }
            
            Spacer()
            
            // Mute button
            Button(action: { onMuteToggle(!app.muted) }) {
                Image(systemName: app.muted ? "speaker.slash.fill" : "speaker.fill")
                    .foregroundColor(app.muted ? .red : .primary)
            }
            .buttonStyle(PlainButtonStyle())
            .frame(width: 24, height: 24)
            
            // Volume slider
            VStack(alignment: .leading, spacing: 2) {
                Slider(
                    value: Binding(
                        get: { Double(app.gain) },
                        set: { onGainChange(Float($0)) }
                    ),
                    in: 0...2
                )
                .frame(width: 120)
                
                Text(String(format: "%.0f%%", app.gain * 100))
                    .font(.caption2)
                    .foregroundColor(.secondary)
                    .frame(width: 120, alignment: .center)
            }
        }
        .padding(.vertical, 4)
    }
}

class DeviceSelectionViewModel: ObservableObject {
    @Published var devices: [OutputDeviceDTO] = []
    @Published var selectedDeviceUID: String = ""
    
    private let ipc = IPCClient()
    
    func refresh() {
        ipc.getAvailableOutputDevices { [weak self] devices in
            DispatchQueue.main.async {
                self?.devices = devices
                if let selected = devices.first(where: { $0.isSelected }) {
                    self?.selectedDeviceUID = selected.uid
                } else if !devices.isEmpty {
                    self?.selectedDeviceUID = devices.first?.uid ?? ""
                }
            }
        }
    }
    
    func selectDevice(uid: String) {
        ipc.selectOutputDevice(uid: uid) { [weak self] success in
            if success {
                DispatchQueue.main.async {
                    self?.selectedDeviceUID = uid
                    // Update isSelected flags
                    for i in 0..<self?.devices.count ?? 0 {
                        self?.devices[i].isSelected = (self?.devices[i].uid == uid)
                    }
                }
            }
        }
    }
}


