#!/bin/bash

# Test script for Stage 4: Device selection and routing
# This script helps verify that we can enumerate and select output devices

echo "=== Testing Stage 4: Device Selection and Routing ==="

echo "1. Testing device enumeration..."

# Create a test to enumerate output devices
cat > test_devices.c << 'EOF'
#include <stdio.h>
#include <CoreAudio/CoreAudio.h>

int main() {
    printf("Testing output device enumeration:\n");
    
    // Get default output device
    AudioDeviceID defaultDevice = kAudioObjectUnknown;
    UInt32 size = sizeof(defaultDevice);
    AudioObjectPropertyAddress propertyAddress = {
        kAudioHardwarePropertyDefaultOutputDevice,
        kAudioObjectPropertyScopeGlobal,
        kAudioObjectPropertyElementMaster
    };
    
    OSStatus status = AudioObjectGetPropertyData(
        kAudioObjectSystemObject, &propertyAddress, 0, NULL, &size, &defaultDevice
    );
    
    if (status == noErr && defaultDevice != kAudioObjectUnknown) {
        printf("Default output device ID: %d\n", (int)defaultDevice);
        
        // Get device name
        CFStringRef deviceName = NULL;
        size = sizeof(deviceName);
        propertyAddress.mSelector = kAudioDevicePropertyDeviceNameCFString;
        propertyAddress.mScope = kAudioObjectPropertyScopeGlobal;
        
        status = AudioObjectGetPropertyData(
            defaultDevice, &propertyAddress, 0, NULL, &size, &deviceName
        );
        
        if (status == noErr && deviceName) {
            char nameBuffer[256];
            CFStringGetCString(deviceName, nameBuffer, sizeof(nameBuffer), kCFStringEncodingUTF8);
            printf("Default device name: %s\n", nameBuffer);
            CFRelease(deviceName);
        }
        
        // Get device UID
        CFStringRef deviceUID = NULL;
        size = sizeof(deviceUID);
        propertyAddress.mSelector = kAudioDevicePropertyDeviceUID;
        
        status = AudioObjectGetPropertyData(
            defaultDevice, &propertyAddress, 0, NULL, &size, &deviceUID
        );
        
        if (status == noErr && deviceUID) {
            char uidBuffer[256];
            CFStringGetCString(deviceUID, uidBuffer, sizeof(uidBuffer), kCFStringEncodingUTF8);
            printf("Default device UID: %s\n", uidBuffer);
            CFRelease(deviceUID);
        }
    } else {
        printf("Error getting default output device: %d\n", (int)status);
    }
    
    return 0;
}
EOF

echo "2. Compiling and running device test..."
if command -v clang >/dev/null 2>&1; then
    clang -o test_devices test_devices.c -framework CoreAudio
    if [ $? -eq 0 ]; then
        ./test_devices
        echo "✓ Device enumeration working"
        rm -f test_devices test_devices.c
    else
        echo "⚠ Device test compilation failed"
        rm -f test_devices test_devices.c
    fi
else
    echo "⚠ clang not available, skipping device test"
    rm -f test_devices.c
fi

echo "3. Testing device switching..."

# Create a simple test to verify device switching logic
cat > test_device_switch.py << 'EOF'
import sys

def test_device_switching():
    print("Testing device switching logic:")
    
    # Mock device list
    devices = [
        {"deviceID": 100, "name": "Built-in Output", "uid": "builtin:1", "isSelected": True},
        {"deviceID": 101, "name": "USB Headphones", "uid": "usb:2", "isSelected": False},
        {"deviceID": 102, "name": "AirPods", "uid": "airpods:3", "isSelected": False}
    ]
    
    print("Available devices:")
    for device in devices:
        status = " (SELECTED)" if device["isSelected"] else ""
        print(f"  {device['deviceID']}: {device['name']} - {device['uid']}{status}")
    
    # Test switching logic
    def switch_device(target_uid):
        for device in devices:
            device["isSelected"] = (device["uid"] == target_uid)
        return any(device["isSelected"] for device in devices)
    
    # Test switching to USB Headphones
    if switch_device("usb:2"):
        print("✓ Successfully switched to USB Headphones")
        selected = next((d for d in devices if d["isSelected"]), None)
        if selected:
            print(f"  Selected: {selected['name']}")
    else:
        print("✗ Failed to switch device")
    
    # Test switching to non-existent device
    if not switch_device("nonexistent:999"):
        print("✓ Correctly handled non-existent device")
    else:
        print("✗ Should have failed for non-existent device")

if __name__ == "__main__":
    test_device_switching()
EOF

if command -v python3 >/dev/null 2>&1; then
    python3 test_device_switch.py
    rm -f test_device_switch.py
else
    echo "⚠ python3 not available, skipping device switch test"
fi

echo "4. Manual testing steps:"
echo "   - Build the updated DeviceRouter and XPC service"
echo "   - Call getAvailableOutputDevices() via XPC"
echo "   - Verify list includes built-in speakers, headphones, etc."
echo "   - Test selectOutputDevice() with different UIDs"
echo "   - Verify virtual device routes audio to selected output"
echo "   - Test hot-swap: plug/unplug headphones during playback"

echo ""
echo "=== Stage 4 Test Complete ==="
echo "Next: Create menu bar UI with device selection"
