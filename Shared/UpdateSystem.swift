//
//  UpdateSystem.swift
//  Shared
//
//  Auto-update system for direct distribution
//

import Foundation
import AppKit

// MARK: - Update Models

public struct UpdateInfo: Codable {
    public let version: String
    public let downloadURL: String
    public let releaseNotes: String
    public let minimumOSVersion: String
    public let fileSize: Int64
    public let checksum: String
    public let releaseDate: String
    
    public init(version: String, downloadURL: String, releaseNotes: String, minimumOSVersion: String, fileSize: Int64, checksum: String, releaseDate: String) {
        self.version = version
        self.downloadURL = downloadURL
        self.releaseNotes = releaseNotes
        self.minimumOSVersion = minimumOSVersion
        self.fileSize = fileSize
        self.checksum = checksum
        self.releaseDate = releaseDate
    }
}

public enum UpdateError: Error, LocalizedError {
    case networkError(String)
    case invalidResponse
    case downloadFailed
    case installationFailed
    case incompatibleOS
    case checksumMismatch
    
    public var errorDescription: String? {
        switch self {
        case .networkError(let message):
            return "Network error: \(message)"
        case .invalidResponse:
            return "Invalid response from update server"
        case .downloadFailed:
            return "Failed to download update"
        case .installationFailed:
            return "Failed to install update"
        case .incompatibleOS:
            return "Update requires newer macOS version"
        case .checksumMismatch:
            return "Downloaded file is corrupted"
        }
    }
}

// MARK: - Update Manager

public class UpdateManager: ObservableObject {
    public static let shared = UpdateManager()
    
    @Published public var updateAvailable = false
    @Published public var updateInfo: UpdateInfo?
    @Published public var isCheckingForUpdates = false
    @Published public var isDownloading = false
    @Published public var downloadProgress: Double = 0.0
    @Published public var lastUpdateCheck: Date?
    
    private let currentVersion: String
    private let userDefaults = UserDefaults.standard
    private var backgroundTimer: Timer?
    private var networkReachability: NetworkReachability?
    
    // Keys for UserDefaults
    private enum Keys {
        static let lastUpdateCheck = "lastUpdateCheck"
        static let skipVersion = "skipVersion"
        static let autoUpdateEnabled = "autoUpdateEnabled"
    }
    
    private init() {
        self.currentVersion = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0.0"
        self.lastUpdateCheck = userDefaults.object(forKey: Keys.lastUpdateCheck) as? Date
    }
    
    // MARK: - Public Methods
    
    public func checkForUpdates(force: Bool = false) {
        // Skip if checking too frequently (unless forced)
        if !force, let lastCheck = lastUpdateCheck, Date().timeIntervalSince(lastCheck) < UpdateConfiguration.minimumCheckInterval {
            return
        }
        
        // Skip if updates are disabled
        guard UpdateConfiguration.shouldCheckForUpdates else {
            return
        }
        
        isCheckingForUpdates = true
        
        guard let url = URL(string: UpdateConfiguration.updateCheckURL) else {
            isCheckingForUpdates = false
            return
        }
        
        var request = URLRequest(url: url)
        request.setValue(UpdateConfiguration.userAgent(for: currentVersion), forHTTPHeaderField: "User-Agent")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.timeoutInterval = UpdateConfiguration.updateCheckTimeout
        
        URLSession.shared.dataTask(with: request) { [weak self] data, response, error in
            DispatchQueue.main.async {
                self?.isCheckingForUpdates = false
                self?.lastUpdateCheck = Date()
                self?.userDefaults.set(Date(), forKey: Keys.lastUpdateCheck)
                
                if let error = error {
                    print("Update check failed: \(error)")
                    return
                }
                
                guard let data = data,
                      let updateInfo = try? JSONDecoder().decode(UpdateInfo.self, from: data) else {
                    print("Failed to decode update info")
                    return
                }
                
                self?.processUpdateInfo(updateInfo)
            }
        }.resume()
    }
    
    public func downloadAndInstallUpdate() {
        guard let updateInfo = updateInfo else { return }
        
        isDownloading = true
        downloadProgress = 0.0
        
        downloadUpdate(from: updateInfo.downloadURL) { [weak self] result in
            DispatchQueue.main.async {
                self?.isDownloading = false
                
                switch result {
                case .success(let tempURL):
                    self?.installUpdate(from: tempURL)
                case .failure(let error):
                    self?.handleUpdateError(error)
                }
            }
        }
    }
    
    public func skipCurrentVersion() {
        guard let version = updateInfo?.version else { return }
        userDefaults.set(version, forKey: Keys.skipVersion)
        updateAvailable = false
    }
    
    public func setAutoUpdateEnabled(_ enabled: Bool) {
        userDefaults.set(enabled, forKey: Keys.autoUpdateEnabled)
    }
    
    public var isAutoUpdateEnabled: Bool {
        return userDefaults.bool(forKey: Keys.autoUpdateEnabled)
    }
    
    // MARK: - Background Update Management
    
    public func startBackgroundUpdateChecking() {
        stopBackgroundUpdateChecking()
        
        let settings = UpdateSettings()
        let interval = settings.checkInterval
        
        // Создаем таймер для фоновых проверок
        backgroundTimer = Timer.scheduledTimer(withTimeInterval: interval, repeats: true) { [weak self] _ in
            self?.checkForUpdatesInBackground()
        }
        
        // Настраиваем мониторинг сети
        setupNetworkMonitoring()
        
        // Настраиваем мониторинг состояния системы
        setupSystemStateMonitoring()
    }
    
    public func stopBackgroundUpdateChecking() {
        backgroundTimer?.invalidate()
        backgroundTimer = nil
        
        networkReachability?.stopMonitoring()
        networkReachability = nil
    }
    
    private func checkForUpdatesInBackground() {
        // Проверяем, нужно ли проверять обновления
        guard shouldCheckForUpdatesInBackground() else { return }
        
        // Проверяем обновления в фоне
        checkForUpdates(force: false)
    }
    
    private func shouldCheckForUpdatesInBackground() -> Bool {
        // Не проверяем если уже проверяем
        guard !isCheckingForUpdates else { return false }
        
        // Не проверяем если нет интернета
        guard networkReachability?.isReachable ?? true else { return false }
        
        // Не проверяем если слишком часто
        if let lastCheck = lastUpdateCheck {
            let timeSinceLastCheck = Date().timeIntervalSince(lastCheck)
            if timeSinceLastCheck < UpdateConfiguration.minimumCheckInterval {
                return false
            }
        }
        
        return true
    }
    
    private func setupNetworkMonitoring() {
        // Простой мониторинг сети через URLSession
        networkReachability = NetworkReachability()
        networkReachability?.startMonitoring { [weak self] isReachable in
            if isReachable {
                // Интернет появился - проверяем обновления
                DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) {
                    self?.checkForUpdatesInBackground()
                }
            }
        }
    }
    
    private func setupSystemStateMonitoring() {
        // Мониторинг состояния системы
        DistributedNotificationCenter.default.addObserver(
            self,
            selector: #selector(systemDidWakeUp),
            name: NSNotification.Name("com.apple.screensaver.didstop"),
            object: nil
        )
        
        DistributedNotificationCenter.default.addObserver(
            self,
            selector: #selector(systemDidWakeUp),
            name: NSNotification.Name("com.apple.screenIsUnlocked"),
            object: nil
        )
        
        // Мониторинг возврата из сна
        NSWorkspace.shared.notificationCenter.addObserver(
            self,
            selector: #selector(systemDidWakeUp),
            name: NSWorkspace.didWakeNotification,
            object: nil
        )
    }
    
    @objc private func systemDidWakeUp() {
        // Система проснулась - проверяем обновления через некоторое время
        DispatchQueue.main.asyncAfter(deadline: .now() + 5.0) {
            self.checkForUpdatesInBackground()
        }
    }
    
    // MARK: - Private Methods
    
    private func processUpdateInfo(_ info: UpdateInfo) {
        // Check if this version is newer
        guard isNewerVersion(info.version) else {
            updateAvailable = false
            return
        }
        
        // Check if this version was skipped
        if let skippedVersion = userDefaults.string(forKey: Keys.skipVersion), skippedVersion == info.version {
            updateAvailable = false
            return
        }
        
        // Check OS compatibility
        guard checkOSCompatibility(info.minimumOSVersion) else {
            handleUpdateError(.incompatibleOS)
            return
        }
        
        updateInfo = info
        updateAvailable = true
        
        // Show notification if auto-update is disabled
        if !isAutoUpdateEnabled {
            showUpdateNotification()
        }
    }
    
    private func isNewerVersion(_ newVersion: String) -> Bool {
        return newVersion.compare(currentVersion, options: .numeric) == .orderedDescending
    }
    
    private func checkOSCompatibility(_ minimumVersion: String) -> Bool {
        let currentVersion = ProcessInfo.processInfo.operatingSystemVersion
        let minimumVersionArray = minimumVersion.split(separator: ".").compactMap { Int($0) }
        
        guard minimumVersionArray.count >= 2 else { return true }
        
        return currentVersion.majorVersion > minimumVersionArray[0] ||
               (currentVersion.majorVersion == minimumVersionArray[0] && currentVersion.minorVersion >= minimumVersionArray[1])
    }
    
    private func downloadUpdate(from urlString: String, completion: @escaping (Result<URL, UpdateError>) -> Void) {
        guard let url = URL(string: urlString) else {
            completion(.failure(.networkError("Invalid download URL")))
            return
        }
        
        let downloadTask = URLSession.shared.downloadTask(with: url) { [weak self] localURL, response, error in
            if let error = error {
                completion(.failure(.networkError(error.localizedDescription)))
                return
            }
            
            guard let localURL = localURL else {
                completion(.failure(.downloadFailed))
                return
            }
            
            // Verify checksum if available
            if let updateInfo = self?.updateInfo, !updateInfo.checksum.isEmpty {
                do {
                    let data = try Data(contentsOf: localURL)
                    let hash = SHA256.hash(data: data)
                    let hashString = hash.compactMap { String(format: "%02x", $0) }.joined()
                    
                    if hashString != updateInfo.checksum {
                        completion(.failure(.checksumMismatch))
                        return
                    }
                } catch {
                    completion(.failure(.downloadFailed))
                    return
                }
            }
            
            // Move to permanent location
            let documentsPath = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            let destinationURL = documentsPath.appendingPathComponent("AppVolume-\(self?.updateInfo?.version ?? "update").pkg")
            
            do {
                try FileManager.default.removeItem(at: destinationURL)
                try FileManager.default.moveItem(at: localURL, to: destinationURL)
                completion(.success(destinationURL))
            } catch {
                completion(.failure(.downloadFailed))
            }
        }
        
        // Track download progress
        let observation = downloadTask.progress.observe(\.fractionCompleted) { [weak self] progress, _ in
            DispatchQueue.main.async {
                self?.downloadProgress = progress.fractionCompleted
            }
        }
        
        downloadTask.resume()
    }
    
    private func installUpdate(from pkgURL: URL) {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/sbin/installer")
        process.arguments = ["-pkg", pkgURL.path, "-target", "/"]
        
        do {
            try process.run()
            process.waitUntilExit()
            
            if process.terminationStatus == 0 {
                // Installation successful, restart the app
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
                    NSApplication.shared.terminate(nil)
                }
            } else {
                handleUpdateError(.installationFailed)
            }
        } catch {
            handleUpdateError(.installationFailed)
        }
    }
    
    private func handleUpdateError(_ error: UpdateError) {
        let alert = NSAlert()
        alert.messageText = "Update Failed"
        alert.informativeText = error.localizedDescription
        alert.addButton(withTitle: "OK")
        alert.runModal()
    }
    
    private func showUpdateNotification() {
        let notification = NSUserNotification()
        notification.title = "AppVolume Update Available"
        notification.informativeText = "Version \(updateInfo?.version ?? "") is available"
        notification.soundName = NSUserNotificationDefaultSoundName
        notification.actionButtonTitle = "Update Now"
        notification.otherButtonTitle = "Later"
        
        NSUserNotificationCenter.default.deliver(notification)
    }
}

// MARK: - SHA256 Extension

import CryptoKit

extension SHA256 {
    static func hash(data: Data) -> Data {
        let hash = SHA256.hash(data: data)
        return Data(hash)
    }
}

// MARK: - Update Settings

public class UpdateSettings: ObservableObject {
    @Published public var autoUpdateEnabled: Bool
    @Published public var checkOnStartup: Bool
    @Published public var checkInterval: TimeInterval
    
    private let userDefaults = UserDefaults.standard
    
    private enum Keys {
        static let autoUpdateEnabled = "autoUpdateEnabled"
        static let checkOnStartup = "checkOnStartup"
        static let checkInterval = "checkInterval"
    }
    
    public init() {
        self.autoUpdateEnabled = userDefaults.bool(forKey: Keys.autoUpdateEnabled)
        self.checkOnStartup = userDefaults.bool(forKey: Keys.checkOnStartup)
        self.checkInterval = userDefaults.double(forKey: Keys.checkInterval) == 0 ? 86400 : userDefaults.double(forKey: Keys.checkInterval)
    }
    
    public func save() {
        userDefaults.set(autoUpdateEnabled, forKey: Keys.autoUpdateEnabled)
        userDefaults.set(checkOnStartup, forKey: Keys.checkOnStartup)
        userDefaults.set(checkInterval, forKey: Keys.checkInterval)
    }
}
