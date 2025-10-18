# Build & Run Guide

## Prerequisites

- macOS 13.0+ (Ventura or later)
- Xcode 15.0+ with Command Line Tools
- Developer ID certificate for code signing (for distribution)

## Project Structure

The project consists of 4 targets:

1. **AppVolume.app** - Main menu bar application (SwiftUI)
2. **VirtualAudioDevice.bundle** - CoreAudio AudioServerPlugIn driver
3. **MixerAgent.xpc** - XPC service for audio processing
4. **Shared.framework** - Common IPC protocols and data structures

## Building the Project

### 1. Open the Project

```bash
open AppVolume.xcodeproj
```

### 2. Build Configuration

The project is configured with:
- **Deployment Target**: macOS 13.0
- **Hardened Runtime**: Enabled for all targets
- **Code Signing**: Automatic (requires Developer ID for distribution)

### 3. Build All Targets

```bash
# Clean build
xcodebuild clean -project AppVolume.xcodeproj -scheme AppVolume

# Build all targets
xcodebuild build -project AppVolume.xcodeproj -scheme AppVolume -configuration Debug
```

### 4. Individual Target Builds

```bash
# Build just the UI app
xcodebuild build -project AppVolume.xcodeproj -target AppVolume -configuration Debug

# Build the audio driver
xcodebuild build -project AppVolume.xcodeproj -target VirtualAudioDevice -configuration Debug

# Build the mixer agent
xcodebuild build -project AppVolume.xcodeproj -target MixerAgent -configuration Debug

# Build shared framework
xcodebuild build -project AppVolume.xcodeproj -target Shared -configuration Debug
```

## Installation & Testing

### 1. Install the Audio Driver

```bash
# Copy the driver bundle to CoreAudio plugins directory
sudo cp -R build/Debug/VirtualAudioDevice.bundle /Library/Audio/Plug-Ins/HAL/

# Restart CoreAudio daemon
sudo killall coreaudiod
```

### 2. Launch the Application

```bash
# Run the menu bar app
open build/Debug/AppVolume.app
```

### 3. Verify Installation

1. Check that the app icon appears in the menu bar
2. Click the icon to open the mixer popover
3. In System Settings > Sound, verify "Virtual Audio Device" appears as an output option
4. Select the virtual device and test audio playback

## Development Workflow

### Debugging the Driver

```bash
# Enable CoreAudio logging
sudo log config --mode "level:debug" --subsystem com.apple.audio.coreaudiod

# Monitor driver loading
log stream --predicate 'subsystem == "com.apple.audio.coreaudiod"' --info
```

### Debugging the XPC Service

```bash
# Launch with Xcode debugger
xcodebuild build -project AppVolume.xcodeproj -target MixerAgent -configuration Debug
lldb build/Debug/MixerAgent.xpc
```

### Testing Audio Processing

```bash
# Run the test scripts
./test_stage1.sh  # Pass-through audio
./test_stage2.sh  # Gain processing
./test_stage3.sh  # Stream to PID mapping
./test_stage4.sh  # Device selection
./test_stage5.sh  # Menu bar UI
```

## Distribution

### Code Signing Setup

1. Obtain a Developer ID certificate from Apple Developer Program
2. Install the certificate in Keychain Access
3. Update the `DEVELOPMENT_TEAM` setting in project configuration

### Create Installer Package

```bash
# Build for release
xcodebuild build -project AppVolume.xcodeproj -scheme AppVolume -configuration Release

# Create PKG installer (requires PackageMaker or pkgbuild)
pkgbuild --root build/Release --identifier com.example.AppVolume --version 1.0 --install-location /Applications AppVolume.pkg
```

### Notarization

```bash
# Submit for notarization
xcrun notarytool submit AppVolume.pkg --apple-id your@email.com --password app-specific-password --team-id YOUR_TEAM_ID --wait

# Staple the notarization
xcrun stapler staple AppVolume.pkg
```

## Troubleshooting

### Driver Not Loading

- Check file permissions: `ls -la /Library/Audio/Plug-Ins/HAL/`
- Verify bundle structure: `file VirtualAudioDevice.bundle`
- Check CoreAudio logs for errors

### XPC Connection Issues

- Verify service is running: `ps aux | grep MixerAgent`
- Check XPC entitlements in MixerAgent.entitlements
- Test with `xpc_lookup` command

### Audio Not Routing

- Confirm virtual device is selected in System Settings
- Check that audio applications are detected in the mixer
- Verify gain settings are being applied

## Performance Considerations

- The audio driver runs in real-time context - avoid allocations in audio callbacks
- XPC communication adds latency - minimize round-trips
- Stream enumeration is cached for 2 seconds to reduce CPU usage
- Use Instruments to profile audio processing performance

## Security Notes

- Hardened Runtime is enabled for all targets
- Audio driver requires system-level installation
- XPC service runs with user privileges
- No microphone access required for MVP
