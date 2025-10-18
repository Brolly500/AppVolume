# 🔄 Фоновые обновления для постоянно работающего AppVolume

## 📋 Проблема

AppVolume - это menu bar приложение, которое работает постоянно и не закрывается пользователем. Стандартная система обновлений проверяет обновления только при запуске и по таймеру, что недостаточно для постоянно работающего приложения.

## 🎯 Решение

Реализована улучшенная система фоновых обновлений, которая проверяет обновления в следующих случаях:

### **1. Периодические проверки**
```swift
// Настраиваемый интервал (по умолчанию 24 часа)
Timer.scheduledTimer(withTimeInterval: interval, repeats: true) { _ in
    self.checkForUpdatesInBackground()
}
```

### **2. При возврате из сна**
```swift
// Мониторинг возврата из сна
NSWorkspace.shared.notificationCenter.addObserver(
    self,
    selector: #selector(systemDidWakeUp),
    name: NSWorkspace.didWakeNotification,
    object: nil
)
```

### **3. При разблокировке экрана**
```swift
// Мониторинг разблокировки экрана
DistributedNotificationCenter.default.addObserver(
    self,
    selector: #selector(systemDidWakeUp),
    name: NSNotification.Name("com.apple.screenIsUnlocked"),
    object: nil
)
```

### **4. При появлении интернета**
```swift
// Мониторинг сетевого подключения
networkReachability?.startMonitoring { [weak self] isReachable in
    if isReachable {
        // Интернет появился - проверяем обновления
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) {
            self?.checkForUpdatesInBackground()
        }
    }
}
```

## 🔧 Техническая реализация

### **UpdateManager с фоновыми проверками:**

```swift
public class UpdateManager: ObservableObject {
    private var backgroundTimer: Timer?
    private var networkReachability: NetworkReachability?
    
    // Запуск фоновых проверок
    public func startBackgroundUpdateChecking() {
        stopBackgroundUpdateChecking()
        
        let settings = UpdateSettings()
        let interval = settings.checkInterval
        
        // Таймер для периодических проверок
        backgroundTimer = Timer.scheduledTimer(withTimeInterval: interval, repeats: true) { [weak self] _ in
            self?.checkForUpdatesInBackground()
        }
        
        // Мониторинг сети и состояния системы
        setupNetworkMonitoring()
        setupSystemStateMonitoring()
    }
    
    // Остановка фоновых проверок
    public func stopBackgroundUpdateChecking() {
        backgroundTimer?.invalidate()
        backgroundTimer = nil
        networkReachability?.stopMonitoring()
        networkReachability = nil
    }
}
```

### **Умная логика проверок:**

```swift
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
```

## 🕐 Сценарии работы

### **Сценарий 1: Обычная работа**
```
1. AppVolume запущен и работает
2. Каждые 24 часа (настраивается) проверяет обновления
3. Если найдено обновление → показывает уведомление
4. Пользователь может обновить или отложить
```

### **Сценарий 2: Возврат из сна**
```
1. Mac засыпает (AppVolume продолжает работать)
2. Пользователь просыпает Mac
3. AppVolume получает уведомление о пробуждении
4. Через 5 секунд проверяет обновления
5. Если найдено обновление → показывает уведомление
```

### **Сценарий 3: Разблокировка экрана**
```
1. Пользователь блокирует экран (AppVolume работает)
2. Пользователь разблокирует экран
3. AppVolume получает уведомление о разблокировке
4. Через 5 секунд проверяет обновления
5. Если найдено обновление → показывает уведомление
```

### **Сценарий 4: Появление интернета**
```
1. Mac теряет интернет (AppVolume работает)
2. Интернет появляется снова
3. AppVolume получает уведомление о восстановлении сети
4. Через 2 секунды проверяет обновления
5. Если найдено обновление → показывает уведомление
```

## ⚙️ Настройки пользователя

### **Доступные настройки:**

```swift
// В UpdateSettings
@Published var autoUpdateEnabled: Bool           // Автоматические обновления
@Published var checkOnStartup: Bool              // Проверка при запуске
@Published var checkInterval: TimeInterval       // Частота проверок (24ч/неделя/месяц)
@Published var checkOnWake: Bool                 // Проверка при пробуждении
@Published var checkOnNetworkChange: Bool        // Проверка при изменении сети
```

### **UI для настроек:**

```swift
VStack(alignment: .leading, spacing: 12) {
    Text("Фоновые проверки")
        .font(.headline)
    
    Toggle("Проверять при пробуждении Mac", isOn: $settings.checkOnWake)
        .onChange(of: settings.checkOnWake) { _ in
            settings.save()
        }
    
    Toggle("Проверять при появлении интернета", isOn: $settings.checkOnNetworkChange)
        .onChange(of: settings.checkOnNetworkChange) { _ in
            settings.save()
        }
    
    Text("AppVolume будет проверять обновления даже когда работает в фоне")
        .font(.caption)
        .foregroundColor(.secondary)
}
```

## 📊 Аналитика фоновых обновлений

### **Отслеживаемые события:**

```swift
// Новые события для аналитики
enum BackgroundUpdateEvent: String {
    case backgroundCheckStarted = "background_check_started"
    case backgroundCheckCompleted = "background_check_completed"
    case wakeUpCheckTriggered = "wake_up_check_triggered"
    case networkChangeCheckTriggered = "network_change_check_triggered"
    case screenUnlockCheckTriggered = "screen_unlock_check_triggered"
}
```

### **Метрики для анализа:**

- 📈 **Частота фоновых проверок** - сколько раз проверялись обновления в фоне
- 📈 **Триггеры проверок** - что чаще всего вызывает проверку (таймер/пробуждение/сеть)
- 📈 **Успешность фоновых обновлений** - процент успешных обновлений в фоне
- 📈 **Время обнаружения обновлений** - как быстро пользователи получают уведомления

## 🎯 Преимущества

### **Для пользователей:**
- ✅ **Всегда актуальная версия** - обновления обнаруживаются быстро
- ✅ **Не нужно перезапускать** - проверки в фоне
- ✅ **Умные проверки** - только когда нужно
- ✅ **Экономия батареи** - проверки только при необходимости

### **Для разработчика:**
- ✅ **Быстрое распространение** - обновления доходят до всех пользователей
- ✅ **Меньше поддержки** - пользователи всегда на актуальной версии
- ✅ **Аналитика** - понимание поведения пользователей
- ✅ **Гибкость** - настраиваемые параметры проверок

## 🔧 Настройка для продакшена

### **Рекомендуемые параметры:**

```swift
// Для продакшена
public static let defaultCheckInterval: TimeInterval = 86400  // 24 часа
public static let minimumCheckInterval: TimeInterval = 3600   // 1 час
public static let wakeUpCheckDelay: TimeInterval = 5.0        // 5 секунд
public static let networkCheckDelay: TimeInterval = 2.0       // 2 секунды
```

### **Мониторинг производительности:**

```swift
// Отслеживание использования ресурсов
func trackBackgroundCheckPerformance() {
    let startTime = CFAbsoluteTimeGetCurrent()
    
    checkForUpdates { success in
        let timeElapsed = CFAbsoluteTimeGetCurrent() - startTime
        
        // Отправка метрик
        sendAnalytics([
            "event": "background_check_performance",
            "duration": timeElapsed,
            "success": success
        ])
    }
}
```

## 🎉 Результат

**Улучшенная система фоновых обновлений обеспечивает:**

- 🔄 **Постоянную проверку обновлений** для всегда работающего приложения
- 🕐 **Умные триггеры** - проверки только когда нужно
- 📱 **Отзывчивость** - быстрая реакция на изменения системы
- ⚙️ **Гибкость** - настраиваемые параметры для пользователей
- 📊 **Аналитика** - полное понимание процесса обновлений

**AppVolume теперь автоматически обнаруживает и устанавливает обновления даже при постоянной работе в фоне!** 🚀
