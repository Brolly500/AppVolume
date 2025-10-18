//
//  UpdateUI.swift
//  UI
//
//  Update notification and settings UI
//

import SwiftUI
import AppKit

// MARK: - Update Notification View

struct UpdateNotificationView: View {
    @ObservedObject var updateManager: UpdateManager
    @State private var showingReleaseNotes = false
    
    var body: some View {
        if updateManager.updateAvailable {
            VStack(spacing: 12) {
                // Header
                HStack {
                    Image(systemName: "arrow.down.circle.fill")
                        .foregroundColor(.blue)
                        .font(.title2)
                    
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Доступно обновление")
                            .font(.headline)
                            .foregroundColor(.primary)
                        
                        if let updateInfo = updateManager.updateInfo {
                            Text("Версия \(updateInfo.version)")
                                .font(.subheadline)
                                .foregroundColor(.secondary)
                        }
                    }
                    
                    Spacer()
                    
                    Button("×") {
                        updateManager.updateAvailable = false
                    }
                    .buttonStyle(PlainButtonStyle())
                    .font(.title2)
                    .foregroundColor(.secondary)
                }
                
                // Release notes preview
                if let updateInfo = updateManager.updateInfo {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Что нового:")
                            .font(.caption)
                            .fontWeight(.medium)
                            .foregroundColor(.secondary)
                        
                        Text(updateInfo.releaseNotes)
                            .font(.caption)
                            .lineLimit(3)
                            .foregroundColor(.secondary)
                            .multilineTextAlignment(.leading)
                        
                        if updateInfo.releaseNotes.count > 100 {
                            Button("Показать полностью") {
                                showingReleaseNotes = true
                            }
                            .font(.caption)
                            .foregroundColor(.blue)
                        }
                    }
                    .padding(.vertical, 4)
                }
                
                // Progress indicator
                if updateManager.isDownloading {
                    VStack(spacing: 8) {
                        ProgressView(value: updateManager.downloadProgress)
                            .progressViewStyle(LinearProgressViewStyle())
                        
                        Text("Загрузка обновления... \(Int(updateManager.downloadProgress * 100))%")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                }
                
                // Action buttons
                HStack(spacing: 12) {
                    Button("Пропустить эту версию") {
                        updateManager.skipCurrentVersion()
                    }
                    .buttonStyle(PlainButtonStyle())
                    .font(.caption)
                    .foregroundColor(.secondary)
                    
                    Spacer()
                    
                    Button("Позже") {
                        updateManager.updateAvailable = false
                    }
                    .buttonStyle(.bordered)
                    
                    Button(updateManager.isDownloading ? "Загрузка..." : "Обновить") {
                        updateManager.downloadAndInstallUpdate()
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(updateManager.isDownloading)
                }
            }
            .padding(16)
            .background(Color(NSColor.controlBackgroundColor))
            .cornerRadius(12)
            .shadow(color: .black.opacity(0.1), radius: 4, x: 0, y: 2)
            .sheet(isPresented: $showingReleaseNotes) {
                ReleaseNotesView(updateInfo: updateManager.updateInfo)
            }
        }
    }
}

// MARK: - Release Notes View

struct ReleaseNotesView: View {
    let updateInfo: UpdateInfo?
    @Environment(\.dismiss) private var dismiss
    
    var body: some View {
        NavigationView {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    if let updateInfo = updateInfo {
                        // Version info
                        VStack(alignment: .leading, spacing: 8) {
                            Text("AppVolume \(updateInfo.version)")
                                .font(.title)
                                .fontWeight(.bold)
                            
                            Text("Выпущено: \(formatDate(updateInfo.releaseDate))")
                                .font(.subheadline)
                                .foregroundColor(.secondary)
                        }
                        
                        Divider()
                        
                        // Release notes
                        VStack(alignment: .leading, spacing: 12) {
                            Text("Что нового:")
                                .font(.headline)
                            
                            Text(updateInfo.releaseNotes)
                                .font(.body)
                                .lineSpacing(4)
                        }
                        
                        Divider()
                        
                        // Technical info
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Техническая информация:")
                                .font(.headline)
                            
                            HStack {
                                Text("Размер файла:")
                                Spacer()
                                Text(formatFileSize(updateInfo.fileSize))
                                    .foregroundColor(.secondary)
                            }
                            
                            HStack {
                                Text("Минимальная версия macOS:")
                                Spacer()
                                Text(updateInfo.minimumOSVersion)
                                    .foregroundColor(.secondary)
                            }
                        }
                    }
                }
                .padding()
            }
            .navigationTitle("Обновление")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Закрыть") {
                        dismiss()
                    }
                }
            }
        }
        .frame(width: 500, height: 400)
    }
    
    private func formatDate(_ dateString: String) -> String {
        let formatter = ISO8601DateFormatter()
        guard let date = formatter.date(from: dateString) else { return dateString }
        
        let displayFormatter = DateFormatter()
        displayFormatter.dateStyle = .medium
        displayFormatter.locale = Locale(identifier: "ru_RU")
        
        return displayFormatter.string(from: date)
    }
    
    private func formatFileSize(_ bytes: Int64) -> String {
        let formatter = ByteCountFormatter()
        formatter.allowedUnits = [.useMB, .useGB]
        formatter.countStyle = .file
        return formatter.string(fromByteCount: bytes)
    }
}

// MARK: - Update Settings View

struct UpdateSettingsView: View {
    @StateObject private var settings = UpdateSettings()
    @StateObject private var updateManager = UpdateManager.shared
    @State private var showingUpdateCheck = false
    
    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            Text("Настройки обновлений")
                .font(.title2)
                .fontWeight(.semibold)
            
            // Auto-update settings
            VStack(alignment: .leading, spacing: 12) {
                Text("Автоматические обновления")
                    .font(.headline)
                
                Toggle("Включить автоматические обновления", isOn: $settings.autoUpdateEnabled)
                    .onChange(of: settings.autoUpdateEnabled) { enabled in
                        updateManager.setAutoUpdateEnabled(enabled)
                        settings.save()
                    }
                
                if settings.autoUpdateEnabled {
                    Text("Приложения будут обновляться автоматически в фоновом режиме")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }
            
            // Update check settings
            VStack(alignment: .leading, spacing: 12) {
                Text("Проверка обновлений")
                    .font(.headline)
                
                Toggle("Проверять обновления при запуске", isOn: $settings.checkOnStartup)
                    .onChange(of: settings.checkOnStartup) { _ in
                        settings.save()
                    }
                
                VStack(alignment: .leading, spacing: 8) {
                    Text("Частота проверки:")
                        .font(.subheadline)
                    
                    Picker("Интервал проверки", selection: $settings.checkInterval) {
                        Text("Ежедневно").tag(86400.0)
                        Text("Еженедельно").tag(604800.0)
                        Text("Ежемесячно").tag(2592000.0)
                    }
                    .pickerStyle(SegmentedPickerStyle())
                    .onChange(of: settings.checkInterval) { _ in
                        settings.save()
                    }
                }
            }
            
            // Manual update check
            VStack(alignment: .leading, spacing: 12) {
                Text("Ручная проверка")
                    .font(.headline)
                
                HStack {
                    Button("Проверить обновления") {
                        showingUpdateCheck = true
                        updateManager.checkForUpdates(force: true)
                    }
                    .buttonStyle(.bordered)
                    
                    if updateManager.isCheckingForUpdates {
                        ProgressView()
                            .scaleEffect(0.8)
                    }
                    
                    Spacer()
                    
                    if let lastCheck = updateManager.lastUpdateCheck {
                        Text("Последняя проверка: \(formatLastCheck(lastCheck))")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                }
            }
            
            // Current version info
            VStack(alignment: .leading, spacing: 8) {
                Text("Текущая версия")
                    .font(.headline)
                
                HStack {
                    Text("AppVolume \(updateManager.currentVersion)")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                    
                    Spacer()
                    
                    if updateManager.updateAvailable {
                        Text("Доступно обновление")
                            .font(.caption)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(Color.blue.opacity(0.2))
                            .foregroundColor(.blue)
                            .cornerRadius(4)
                    }
                }
            }
            
            Spacer()
        }
        .padding()
        .frame(width: 400, height: 500)
        .alert("Проверка обновлений", isPresented: $showingUpdateCheck) {
            Button("OK") { }
        } message: {
            if updateManager.updateAvailable {
                Text("Доступно обновление до версии \(updateManager.updateInfo?.version ?? "")")
            } else {
                Text("У вас установлена последняя версия")
            }
        }
    }
    
    private func formatLastCheck(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateStyle = .short
        formatter.timeStyle = .short
        formatter.locale = Locale(identifier: "ru_RU")
        return formatter.string(from: date)
    }
}

// MARK: - Update Status Indicator

struct UpdateStatusIndicator: View {
    @ObservedObject var updateManager: UpdateManager
    
    var body: some View {
        HStack(spacing: 4) {
            if updateManager.isCheckingForUpdates {
                ProgressView()
                    .scaleEffect(0.6)
                    .frame(width: 12, height: 12)
            } else if updateManager.updateAvailable {
                Image(systemName: "arrow.down.circle.fill")
                    .foregroundColor(.orange)
                    .font(.caption)
            }
        }
    }
}

// MARK: - Preview

#if DEBUG
struct UpdateUI_Previews: PreviewProvider {
    static var previews: some View {
        UpdateNotificationView(updateManager: UpdateManager.shared)
            .frame(width: 400)
        
        UpdateSettingsView()
            .frame(width: 400, height: 500)
    }
}
#endif
