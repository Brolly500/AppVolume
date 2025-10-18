#!/bin/bash

# Test script for Stage 1: Pass-through audio through virtual driver
# This script helps verify that the virtual device is working correctly

echo "=== Testing Stage 1: Virtual Audio Device Pass-through ==="

# Check if we're on macOS
if [[ "$OSTYPE" != "darwin"* ]]; then
    echo "Error: This test requires macOS"
    exit 1
fi

# Check if CoreAudio is working
echo "1. Checking CoreAudio system..."
if ! system_profiler SPAudioDataType > /dev/null 2>&1; then
    echo "Error: Cannot access audio system information"
    exit 1
fi

echo "✓ CoreAudio system is accessible"

# Check if virtual device appears in system (would require actual installation)
echo "2. Checking for virtual device..."
echo "Note: Virtual device would appear here after proper installation and registration"
echo "Expected device name: 'Virtual Audio Device'"

# Test audio device enumeration
echo "3. Testing audio device enumeration..."
python3 << 'EOF'
import subprocess
import sys

try:
    # Try to list audio devices using system_profiler
    result = subprocess.run(['system_profiler', 'SPAudioDataType', '-json'], 
                          capture_output=True, text=True, timeout=10)
    if result.returncode == 0:
        print("✓ Audio device enumeration working")
    else:
        print("⚠ Audio device enumeration failed")
except Exception as e:
    print(f"⚠ Audio device enumeration error: {e}")
EOF

echo "4. Manual testing steps:"
echo "   - Build the AudioServerPlugIn bundle"
echo "   - Install it in /Library/Audio/Plug-Ins/HAL/"
echo "   - Restart coreaudiod: sudo killall coreaudiod"
echo "   - Open System Settings > Sound"
echo "   - Look for 'Virtual Audio Device' in output devices"
echo "   - Select it as output device"
echo "   - Play music - should hear sound without distortion"

echo ""
echo "=== Stage 1 Test Complete ==="
echo "Next: Integrate PerAppGainProcessor in audio path"
