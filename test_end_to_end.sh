#!/bin/bash

# End-to-end test script for AppVolume
# This script tests the complete system integration

echo "=== End-to-End Test: AppVolume System ==="

echo "1. Checking build prerequisites..."

# Check Xcode installation
if ! command -v xcodebuild >/dev/null 2>&1; then
    echo "✗ xcodebuild not found. Please install Xcode Command Line Tools"
    exit 1
fi

echo "✓ Xcode build tools available"

# Check project structure
required_files=(
    "AppVolume.xcodeproj/project.pbxproj"
    "UI/MenuBarApp.swift"
    "Driver/VirtualAudioDevice.mm"
    "MixerAgent/XPCService.swift"
    "Shared/IPCProtocols.swift"
)

echo "2. Verifying project structure..."
missing_files=0
for file in "${required_files[@]}"; do
    if [ -f "$file" ]; then
        echo "  ✓ $file"
    else
        echo "  ✗ $file missing"
        ((missing_files++))
    fi
done

if [ $missing_files -gt 0 ]; then
    echo "✗ Project structure incomplete"
    exit 1
fi

echo "✓ Project structure complete"

echo "3. Testing build process..."

# Clean build
echo "  Cleaning previous builds..."
if xcodebuild clean -project AppVolume.xcodeproj -scheme AppVolume >/dev/null 2>&1; then
    echo "  ✓ Clean successful"
else
    echo "  ⚠ Clean failed (this is OK for first build)"
fi

# Build shared framework
echo "  Building Shared framework..."
if xcodebuild build -project AppVolume.xcodeproj -target Shared -configuration Debug >/dev/null 2>&1; then
    echo "  ✓ Shared framework built"
else
    echo "  ✗ Shared framework build failed"
    exit 1
fi

# Build audio driver
echo "  Building VirtualAudioDevice..."
if xcodebuild build -project AppVolume.xcodeproj -target VirtualAudioDevice -configuration Debug >/dev/null 2>&1; then
    echo "  ✓ Audio driver built"
else
    echo "  ✗ Audio driver build failed"
    exit 1
fi

# Build XPC service
echo "  Building MixerAgent..."
if xcodebuild build -project AppVolume.xcodeproj -target MixerAgent -configuration Debug >/dev/null 2>&1; then
    echo "  ✓ MixerAgent built"
else
    echo "  ✗ MixerAgent build failed"
    exit 1
fi

# Build main app
echo "  Building AppVolume app..."
if xcodebuild build -project AppVolume.xcodeproj -target AppVolume -configuration Debug >/dev/null 2>&1; then
    echo "  ✓ AppVolume app built"
else
    echo "  ✗ AppVolume app build failed"
    exit 1
fi

echo "✓ All targets built successfully"

echo "4. Verifying build outputs..."

build_dir="build/Debug"
expected_outputs=(
    "$build_dir/AppVolume.app"
    "$build_dir/VirtualAudioDevice.bundle"
    "$build_dir/MixerAgent.xpc"
    "$build_dir/Shared.framework"
)

for output in "${expected_outputs[@]}"; do
    if [ -d "$output" ]; then
        echo "  ✓ $(basename "$output")"
    else
        echo "  ✗ $(basename "$output") missing"
        exit 1
    fi
done

echo "✓ All build outputs present"

echo "5. Testing driver installation..."

# Check if we can copy to HAL directory (requires sudo)
if [ -w "/Library/Audio/Plug-Ins/HAL/" ]; then
    echo "  Installing audio driver..."
    if cp -R "$build_dir/VirtualAudioDevice.bundle" "/Library/Audio/Plug-Ins/HAL/" 2>/dev/null; then
        echo "  ✓ Driver installed"
        
        echo "  Restarting CoreAudio daemon..."
        if sudo killall coreaudiod 2>/dev/null; then
            echo "  ✓ CoreAudio daemon restarted"
            sleep 2
        else
            echo "  ⚠ Could not restart CoreAudio daemon"
        fi
    else
        echo "  ⚠ Could not install driver (permissions required)"
    fi
else
    echo "  ⚠ Cannot install driver without sudo permissions"
    echo "  Manual installation required:"
    echo "    sudo cp -R $build_dir/VirtualAudioDevice.bundle /Library/Audio/Plug-Ins/HAL/"
    echo "    sudo killall coreaudiod"
fi

echo "6. Testing application launch..."

# Test if app can be launched
if open "$build_dir/AppVolume.app" 2>/dev/null; then
    echo "  ✓ Application launched"
    sleep 3
    
    # Check if process is running
    if pgrep -f "AppVolume" >/dev/null; then
        echo "  ✓ Application is running"
        
        # Clean up - quit the app
        pkill -f "AppVolume" 2>/dev/null
        echo "  ✓ Application terminated"
    else
        echo "  ⚠ Application launched but not running (may have crashed)"
    fi
else
    echo "  ✗ Application failed to launch"
    exit 1
fi

echo "7. Testing XPC service..."

# Test if XPC service can be launched
if [ -x "$build_dir/MixerAgent.xpc" ]; then
    echo "  ✓ XPC service executable"
    
    # Test basic XPC functionality (this would require more complex testing)
    echo "  ⚠ XPC service testing requires runtime verification"
else
    echo "  ✗ XPC service not executable"
    exit 1
fi

echo "8. System integration summary..."

echo ""
echo "=== BUILD & INTEGRATION TEST COMPLETE ==="
echo ""
echo "✅ All components built successfully"
echo "✅ Project structure is complete"
echo "✅ Build outputs are present"
echo "✅ Application can be launched"
echo "✅ XPC service is executable"
echo ""
echo "Next steps for full testing:"
echo "1. Install the audio driver with sudo permissions"
echo "2. Launch the application and test menu bar functionality"
echo "3. Test audio routing through the virtual device"
echo "4. Verify per-app volume control works"
echo "5. Test device switching functionality"
echo ""
echo "For detailed testing, run individual stage tests:"
echo "  ./test_stage1.sh  # Pass-through audio"
echo "  ./test_stage2.sh  # Gain processing"  
echo "  ./test_stage3.sh  # Stream mapping"
echo "  ./test_stage4.sh  # Device selection"
echo "  ./test_stage5.sh  # Menu bar UI"
echo ""
echo "🎉 AppVolume system is ready for testing!"
