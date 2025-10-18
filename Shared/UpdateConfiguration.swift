//
//  UpdateConfiguration.swift
//  Shared
//
//  Configuration for the update system
//

import Foundation

public struct UpdateConfiguration {
    
    // MARK: - URLs
    
    public static let updateCheckURL = "https://api.appvolume.com/updates/latest"
    public static let analyticsURL = "https://api.appvolume.com/analytics"
    public static let releasesBaseURL = "https://releases.appvolume.com"
    
    // MARK: - Timeouts
    
    public static let updateCheckTimeout: TimeInterval = 30.0
    public static let downloadTimeout: TimeInterval = 300.0 // 5 minutes
    
    // MARK: - Intervals
    
    public static let defaultCheckInterval: TimeInterval = 86400 // 24 hours
    public static let minimumCheckInterval: TimeInterval = 3600 // 1 hour
    
    // MARK: - File Management
    
    public static let maxUpdateFileSize: Int64 = 100 * 1024 * 1024 // 100MB
    public static let updateFileExtension = "pkg"
    
    // MARK: - User Agent
    
    public static func userAgent(for version: String) -> String {
        let osVersion = ProcessInfo.processInfo.operatingSystemVersionString
        return "AppVolume/\(version) (\(osVersion))"
    }
    
    // MARK: - Validation
    
    public static func isValidDownloadURL(_ url: String) -> Bool {
        guard let url = URL(string: url) else { return false }
        return url.scheme == "https" && url.host != nil
    }
    
    public static func isValidVersion(_ version: String) -> Bool {
        let versionRegex = #"^\d+\.\d+\.\d+$"#
        return NSPredicate(format: "SELF MATCHES %@", versionRegex).evaluate(with: version)
    }
    
    // MARK: - Environment Detection
    
    public static var isDebugBuild: Bool {
        #if DEBUG
        return true
        #else
        return false
        #endif
    }
    
    public static var isTestFlightBuild: Bool {
        return Bundle.main.path(forResource: "embedded", ofType: "mobileprovision") != nil
    }
    
    // MARK: - Update Behavior
    
    public static var shouldCheckForUpdates: Bool {
        // Don't check for updates in debug builds
        if isDebugBuild { return false }
        
        // Don't check for updates in TestFlight builds
        if isTestFlightBuild { return false }
        
        return true
    }
    
    public static var canAutoUpdate: Bool {
        // Auto-update is only available for direct distribution
        return !isTestFlightBuild
    }
}
