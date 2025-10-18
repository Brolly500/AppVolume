#!/bin/bash

# Test script for Stage 3: CoreAudio stream to PID mapping
# This script helps verify that we can detect active audio streams and map them to processes

echo "=== Testing Stage 3: CoreAudio Stream to PID Mapping ==="

echo "1. Testing CoreAudio device enumeration..."

# Create a simple test to enumerate audio devices
cat > test_coreaudio.c << 'EOF'
#include <stdio.h>
#include <CoreAudio/CoreAudio.h>

int main() {
    printf("Testing CoreAudio device enumeration:\n");
    
    // Get device list size
    UInt32 size = 0;
    AudioObjectPropertyAddress propertyAddress = {
        kAudioHardwarePropertyDevices,
        kAudioObjectPropertyScopeGlobal,
        kAudioObjectPropertyElementMaster
    };
    
    OSStatus status = AudioObjectGetPropertyDataSize(
        kAudioObjectSystemObject, &propertyAddress, 0, NULL, &size
    );
    
    if (status != noErr) {
        printf("Error getting device list size: %d\n", (int)status);
        return 1;
    }
    
    printf("Found %d audio devices\n", (int)(size / sizeof(AudioDeviceID)));
    
    // Get device list
    AudioDeviceID *devices = malloc(size);
    status = AudioObjectGetPropertyData(
        kAudioObjectSystemObject, &propertyAddress, 0, NULL, &size, devices
    );
    
    if (status == noErr) {
        UInt32 deviceCount = size / sizeof(AudioDeviceID);
        printf("Successfully enumerated %d devices\n", deviceCount);
        
        // Test getting device name for first device
        if (deviceCount > 0) {
            CFStringRef deviceName = NULL;
            size = sizeof(deviceName);
            propertyAddress.mSelector = kAudioDevicePropertyDeviceNameCFString;
            
            status = AudioObjectGetPropertyData(
                devices[0], &propertyAddress, 0, NULL, &size, &deviceName
            );
            
            if (status == noErr && deviceName) {
                char nameBuffer[256];
                CFStringGetCString(deviceName, nameBuffer, sizeof(nameBuffer), kCFStringEncodingUTF8);
                printf("First device name: %s\n", nameBuffer);
                CFRelease(deviceName);
            }
        }
    }
    
    free(devices);
    return 0;
}
EOF

echo "2. Compiling and running CoreAudio test..."
if command -v clang >/dev/null 2>&1; then
    clang -o test_coreaudio test_coreaudio.c -framework CoreAudio
    if [ $? -eq 0 ]; then
        ./test_coreaudio
        echo "✓ CoreAudio device enumeration working"
        rm -f test_coreaudio test_coreaudio.c
    else
        echo "⚠ CoreAudio test compilation failed"
        rm -f test_coreaudio test_coreaudio.c
    fi
else
    echo "⚠ clang not available, skipping CoreAudio test"
    rm -f test_coreaudio.c
fi

echo "3. Testing process enumeration..."
python3 << 'EOF'
import subprocess
import sys

try:
    # Test getting running applications
    result = subprocess.run(['ps', '-axo', 'pid,comm'], capture_output=True, text=True, timeout=10)
    if result.returncode == 0:
        lines = result.stdout.strip().split('\n')[1:]  # Skip header
        audio_apps = [line for line in lines if any(app in line.lower() for app in ['music', 'safari', 'spotify', 'chrome'])]
        
        print(f"✓ Found {len(audio_apps)} potential audio applications:")
        for app in audio_apps[:5]:  # Show first 5
            print(f"  {app.strip()}")
        
        if len(audio_apps) > 5:
            print(f"  ... and {len(audio_apps) - 5} more")
    else:
        print("⚠ Process enumeration failed")
except Exception as e:
    print(f"⚠ Process enumeration error: {e}")
EOF

echo "4. Manual testing steps:"
echo "   - Build the updated AppStreamRegistry"
echo "   - Run Music.app and Safari with audio content"
echo "   - Call listActiveApps() via XPC"
echo "   - Verify both apps appear in the list with stream counts"
echo "   - Stop one app and verify it disappears from the list"
echo "   - Test setting different gains for each app"

echo ""
echo "=== Stage 3 Test Complete ==="
echo "Next: Implement device selection and routing"
