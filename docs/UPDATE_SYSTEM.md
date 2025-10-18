# 🔄 Система автообновлений AppVolume

## 📋 Обзор

AppVolume включает полноценную систему автообновлений для прямого распространения (вне App Store). Система обеспечивает автоматическую проверку, скачивание и установку обновлений.

## 🏗️ Архитектура

### Компоненты системы:

1. **UpdateManager** - основной менеджер обновлений
2. **UpdateConfiguration** - конфигурация URL и параметров
3. **UpdateUI** - пользовательский интерфейс
4. **UpdateSettings** - настройки пользователя

### Поток обновлений:

```
AppVolume → UpdateManager → API Server → Download → Install → Restart
```

## 🔧 Настройка

### 1. API сервер

Создайте простой API сервер для проверки обновлений:

```javascript
// Пример на Node.js (docs/update-api-example.js)
app.get('/updates/latest', (req, res) => {
    const latestUpdate = {
        version: "1.1.0",
        downloadURL: "https://releases.appvolume.com/AppVolume-1.1.0.pkg",
        releaseNotes: "• Исправлены ошибки\n• Улучшена производительность",
        minimumOSVersion: "13.0",
        fileSize: 15728640,
        checksum: "sha256:abc123...",
        releaseDate: "2024-12-15T10:00:00Z"
    };
    
    res.json(latestUpdate);
});
```

### 2. Конфигурация URL

Обновите `UpdateConfiguration.swift`:

```swift
public static let updateCheckURL = "https://your-domain.com/api/updates/latest"
public static let releasesBaseURL = "https://your-domain.com/releases"
```

### 3. Настройка CDN

Разместите PKG файлы на CDN:
- `https://releases.appvolume.com/AppVolume-1.1.0.pkg`
- `https://releases.appvolume.com/AppVolume-1.2.0.pkg`

## 🚀 Использование

### Автоматическая проверка:

```swift
// При запуске приложения
UpdateManager.shared.checkForUpdates()

// Периодическая проверка
Timer.scheduledTimer(withTimeInterval: 86400, repeats: true) { _ in
    UpdateManager.shared.checkForUpdates()
}
```

### Ручная проверка:

```swift
// Принудительная проверка
UpdateManager.shared.checkForUpdates(force: true)
```

### Скачивание и установка:

```swift
// Автоматическое обновление
UpdateManager.shared.downloadAndInstallUpdate()
```

## 🎛️ Настройки пользователя

### Доступные настройки:

- **Автоматические обновления** - включить/выключить
- **Проверка при запуске** - проверять обновления при старте
- **Частота проверки** - ежедневно/еженедельно/ежемесячно
- **Пропуск версии** - возможность пропустить конкретную версию

### Хранение настроек:

```swift
// UserDefaults ключи
"autoUpdateEnabled" - Bool
"checkOnStartup" - Bool
"checkInterval" - TimeInterval
"skipVersion" - String
"lastUpdateCheck" - Date
```

## 🔒 Безопасность

### Проверка целостности:

```swift
// SHA256 проверка скачанного файла
func verifyUpdateIntegrity(data: Data, expectedHash: String) -> Bool {
    let hash = SHA256.hash(data: data)
    let hashString = hash.compactMap { String(format: "%02x", $0) }.joined()
    return hashString == expectedHash
}
```

### HTTPS и подпись:

- ✅ Все соединения через HTTPS
- ✅ Проверка сертификатов SSL
- ✅ Цифровая подпись PKG файлов
- ✅ Нотаризация Apple

## 📊 Аналитика

### Отслеживание событий:

```swift
enum UpdateEvent: String {
    case updateCheck = "update_check"
    case updateAvailable = "update_available"
    case updateDownloaded = "update_downloaded"
    case updateInstalled = "update_installed"
    case updateFailed = "update_failed"
}
```

### Отправка аналитики:

```swift
func trackUpdateEvent(_ event: UpdateEvent) {
    let analytics = [
        "event": event.rawValue,
        "version": currentVersion,
        "osVersion": ProcessInfo.processInfo.operatingSystemVersionString,
        "timestamp": Date().timeIntervalSince1970
    ]
    
    sendAnalytics(analytics)
}
```

## 🎨 UI компоненты

### Уведомление об обновлении:

```swift
struct UpdateNotificationView: View {
    @ObservedObject var updateManager: UpdateManager
    
    var body: some View {
        if updateManager.updateAvailable {
            VStack {
                Text("Доступно обновление")
                Text("Версия \(updateManager.updateInfo?.version ?? "")")
                Button("Обновить") {
                    updateManager.downloadAndInstallUpdate()
                }
            }
        }
    }
}
```

### Настройки обновлений:

```swift
struct UpdateSettingsView: View {
    @StateObject private var settings = UpdateSettings()
    
    var body: some View {
        VStack {
            Toggle("Автоматические обновления", isOn: $settings.autoUpdateEnabled)
            Toggle("Проверка при запуске", isOn: $settings.checkOnStartup)
            // ...
        }
    }
}
```

## 🔄 Процесс обновления

### Для пользователя:

1. **Уведомление** - приложение показывает уведомление о доступном обновлении
2. **Скачивание** - пользователь нажимает "Обновить" или происходит автоматическое скачивание
3. **Установка** - запускается PKG установщик
4. **Перезапуск** - приложение автоматически перезапускается

### Для разработчика:

1. **Подготовка релиза** - сборка, подпись, нотаризация
2. **Загрузка на сервер** - размещение PKG файла на CDN
3. **Обновление API** - обновление информации о версии в API
4. **Мониторинг** - отслеживание успешности обновлений

## 🛠️ Разработка

### Тестирование:

```swift
// Тестовый режим
#if DEBUG
UpdateConfiguration.isDebugBuild = true
#endif

// Принудительная проверка
UpdateManager.shared.checkForUpdates(force: true)
```

### Отладка:

```swift
// Логирование
print("Update check result: \(updateInfo?.version ?? "none")")
print("Download progress: \(downloadProgress)")
print("Installation status: \(installationSuccess)")
```

## 📋 Чек-лист развертывания

### Перед релизом:

- [ ] API сервер настроен и работает
- [ ] CDN настроен для хостинга PKG файлов
- [ ] PKG файл подписан и нотаризован
- [ ] API возвращает корректную информацию об обновлении
- [ ] Тестирование на разных версиях macOS

### После релиза:

- [ ] Мониторинг API сервера
- [ ] Отслеживание успешности обновлений
- [ ] Анализ ошибок и проблем
- [ ] Подготовка следующего релиза

## 🎯 Рекомендации

### Лучшие практики:

1. **Постепенное внедрение** - начните с уведомлений, затем добавьте автоматические обновления
2. **Тестирование** - всегда тестируйте обновления на разных системах
3. **Мониторинг** - отслеживайте успешность обновлений
4. **Откат** - имейте план отката при проблемах
5. **Коммуникация** - информируйте пользователей о важных обновлениях

### Производительность:

- Проверяйте обновления не чаще раза в час
- Кэшируйте результаты проверки
- Используйте фоновые очереди для загрузки
- Оптимизируйте размер PKG файлов

---

**Система автообновлений AppVolume готова к использованию и обеспечит пользователям всегда актуальную версию приложения!** 🚀
