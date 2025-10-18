# AppVolume - Per-App Volume Mixer for macOS

A professional-grade per-application volume mixer for macOS that provides independent volume control for each running application through a virtual audio device.

## 🎯 Features

- **Per-App Volume Control**: Independent volume sliders for each application
- **Real-time Audio Processing**: Low-latency virtual audio device with gain processing
- **Menu Bar Interface**: Clean, intuitive menu bar application with popover interface
- **Device Selection**: Choose output device for processed audio
- **Soft Limiting**: Anti-clipping protection with soft limiting
- **Auto-Detection**: Automatically detects applications with active audio streams

## 🏗️ Architecture

The system consists of four main components:

1. **VirtualAudioDevice.bundle** - CoreAudio AudioServerPlugIn driver
2. **MixerAgent.xpc** - XPC service for audio processing and stream management
3. **AppVolume.app** - Menu bar application with SwiftUI interface
4. **Shared.framework** - Common IPC protocols and data structures

## 📋 Requirements

- macOS 13.0+ (Ventura or later)
- Xcode 15.0+ with Command Line Tools
- Developer ID certificate (for distribution)

## 🚀 Quick Start

### Building the Project

```bash
# Clone the repository
git clone <repository-url>
cd AppVolume

# Open in Xcode
open AppVolume.xcodeproj

# Or build from command line
xcodebuild build -project AppVolume.xcodeproj -scheme AppVolume -configuration Debug
```

### Installation

```bash
# Install the audio driver (requires sudo)
sudo cp -R build/Debug/VirtualAudioDevice.bundle /Library/Audio/Plug-Ins/HAL/

# Restart CoreAudio daemon
sudo killall coreaudiod

# Launch the application
open build/Debug/AppVolume.app
```

### Usage

1. The app icon will appear in your menu bar
2. Click the icon to open the volume mixer
3. Adjust volume sliders for individual applications
4. Use the device selector to choose output device
5. Mute/unmute applications as needed

## 🔧 Development

### Project Structure

```
AppVolume/
├── AppVolume.xcodeproj/          # Xcode project with 4 targets
├── UI/                          # Menu bar application (SwiftUI)
│   ├── MenuBarApp.swift         # Main app with NSStatusItem
│   ├── ActiveAppsViewModel.swift # App list management
│   └── IPCClient.swift          # XPC communication client
├── Driver/                      # AudioServerPlugIn driver (C++)
│   ├── VirtualAudioDevice.h     # Driver interface
│   ├── VirtualAudioDevice.mm    # Driver implementation
│   └── Info.plist              # Driver bundle configuration
├── MixerAgent/                  # XPC service (Swift/C++)
│   ├── XPCService.swift        # XPC service implementation
│   ├── AppStreamRegistry.swift # Stream to PID mapping
│   ├── DeviceRouter.mm         # Output device management
│   ├── PerAppGainProcessor.cpp # DSP audio processing
│   └── main.swift              # Service entry point
├── Shared/                      # Common components
│   └── IPCProtocols.swift      # XPC protocol definitions
└── docs/                        # Documentation
    └── BUILD.md                # Build instructions
```

### Testing

Run the comprehensive test suite:

```bash
# Individual component tests
./test_stage1.sh  # Pass-through audio
./test_stage2.sh  # Gain processing
./test_stage3.sh  # Stream mapping
./test_stage4.sh  # Device selection
./test_stage5.sh  # Menu bar UI

# End-to-end system test
./test_end_to_end.sh
```

### Debugging

```bash
# Enable CoreAudio logging
sudo log config --mode "level:debug" --subsystem com.apple.audio.coreaudiod

# Monitor driver loading
log stream --predicate 'subsystem == "com.apple.audio.coreaudiod"' --info

# Debug XPC service
lldb build/Debug/MixerAgent.xpc
```

## 📖 Technical Details

### Audio Processing Pipeline

1. Applications output audio → Virtual Audio Device
2. Driver intercepts audio frames and applies per-app gain
3. Processed audio is routed to selected physical output device
4. Soft limiting prevents clipping at high gain levels

### Stream Detection

The system uses CoreAudio APIs to:
- Enumerate active audio streams
- Map streams to process IDs (PID)
- Track stream lifecycle (creation/destruction)
- Cache stream information for performance

### Real-time Safety

- Audio processing runs in real-time context
- No memory allocations in audio callbacks
- Lock-free data structures for gain coefficients
- Thread-safe communication between components

## 🔒 Security

- Hardened Runtime enabled for all targets
- No microphone access required
- User-space audio driver (no kernel extensions)
- Code signing with Developer ID for distribution

## 📦 Distribution

### Creating Installer Package

```bash
# Build for release
xcodebuild build -project AppVolume.xcodeproj -scheme AppVolume -configuration Release

# Create PKG installer
pkgbuild --root build/Release --identifier com.example.AppVolume --version 1.0 --install-location /Applications AppVolume.pkg
```

### Notarization

```bash
# Submit for notarization
xcrun notarytool submit AppVolume.pkg --apple-id your@email.com --password app-specific-password --team-id YOUR_TEAM_ID --wait

# Staple the notarization
xcrun stapler staple AppVolume.pkg
```

## 🐛 Troubleshooting

### Common Issues

**Driver not loading:**
- Check file permissions: `ls -la /Library/Audio/Plug-Ins/HAL/`
- Verify bundle structure: `file VirtualAudioDevice.bundle`
- Check CoreAudio logs for errors

**XPC connection issues:**
- Verify service is running: `ps aux | grep MixerAgent`
- Check XPC entitlements in MixerAgent.entitlements
- Test with `xpc_lookup` command

**Audio not routing:**
- Confirm virtual device is selected in System Settings
- Check that audio applications are detected in the mixer
- Verify gain settings are being applied

## 🤝 Contributing

1. Fork the repository
2. Create a feature branch
3. Make your changes
4. Add tests for new functionality
5. Submit a pull request

## 📄 License

This project is licensed under the MIT License - see the LICENSE file for details.

## 🙏 Acknowledgments

- Inspired by [Background Music](https://github.com/kyleneideck/BackgroundMusic.git)
- Built with CoreAudio AudioServerPlugIn framework
- Uses SwiftUI for modern macOS interface

## 🔮 Future Enhancements

- [ ] Virtual input for system audio recording
- [ ] Per-app audio profiles and presets
- [ ] Automation API for external control
- [ ] Advanced audio processing (EQ, compressor)
- [ ] Multi-channel audio support
- [ ] Audio visualization features

---

**Status**: ✅ MVP Complete - Ready for testing and distribution
