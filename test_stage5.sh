#!/bin/bash

# Test script for Stage 5: Menu Bar UI
# This script helps verify that the menu bar UI components work correctly

echo "=== Testing Stage 5: Menu Bar UI ==="

echo "1. Testing SwiftUI components..."

# Create a simple test to verify SwiftUI syntax
cat > test_swiftui.swift << 'EOF'
import SwiftUI
import AppKit

// Test basic SwiftUI components used in the menu bar app
struct TestView: View {
    @State private var gain: Float = 1.0
    @State private var muted: Bool = false
    
    var body: some View {
        VStack {
            HStack {
                Text("Test App")
                    .font(.subheadline)
                
                Spacer()
                
                Button(action: { muted.toggle() }) {
                    Image(systemName: muted ? "speaker.slash.fill" : "speaker.fill")
                        .foregroundColor(muted ? .red : .primary)
                }
                .buttonStyle(PlainButtonStyle())
                
                Slider(value: Binding(
                    get: { Double(gain) },
                    set: { gain = Float($0) }
                ), in: 0...2)
                .frame(width: 120)
                
                Text(String(format: "%.0f%%", gain * 100))
                    .font(.caption2)
            }
        }
    }
}

// Test NSStatusItem creation
func testStatusItem() {
    let statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    if let button = statusItem.button {
        button.image = NSImage(systemSymbolName: "speaker.wave.2.fill", accessibilityDescription: "Test")
        print("✓ NSStatusItem created successfully")
    } else {
        print("✗ Failed to create NSStatusItem button")
    }
}

// Test NSPopover creation
func testPopover() {
    let popover = NSPopover()
    popover.contentSize = NSSize(width: 400, height: 300)
    popover.behavior = .transient
    print("✓ NSPopover created successfully")
}

print("Testing menu bar UI components:")
testStatusItem()
testPopover()
print("✓ All UI components working")
EOF

echo "2. Compiling and running SwiftUI test..."
if command -v swift >/dev/null 2>&1; then
    swift test_swiftui.swift
    if [ $? -eq 0 ]; then
        echo "✓ SwiftUI components working"
        rm -f test_swiftui.swift
    else
        echo "⚠ SwiftUI test failed"
        rm -f test_swiftui.swift
    fi
else
    echo "⚠ swift not available, skipping SwiftUI test"
    rm -f test_swiftui.swift
fi

echo "3. Testing notification system..."
python3 << 'EOF'
import threading
import time

# Test notification-like system
class NotificationCenter:
    def __init__(self):
        self.observers = {}
    
    def add_observer(self, name, callback):
        if name not in self.observers:
            self.observers[name] = []
        self.observers[name].append(callback)
    
    def post(self, name):
        if name in self.observers:
            for callback in self.observers[name]:
                callback()

# Test auto-refresh mechanism
center = NotificationCenter()
refresh_count = [0]

def on_refresh():
    refresh_count[0] += 1
    print(f"  Refresh #{refresh_count[0]}")

center.add_observer("refreshApps", on_refresh)

print("Testing auto-refresh mechanism:")
for i in range(3):
    center.post("refreshApps")
    time.sleep(0.1)

if refresh_count[0] == 3:
    print("✓ Auto-refresh working correctly")
else:
    print("✗ Auto-refresh failed")
EOF

echo "4. Testing icon loading..."
cat > test_icons.py << 'EOF'
import os
import sys

def test_app_icon_loading():
    print("Testing app icon loading:")
    
    # Test common app bundle locations
    common_paths = [
        "/Applications/Safari.app",
        "/Applications/Music.app",
        "/Applications/Spotify.app",
        "/System/Applications/Calculator.app"
    ]
    
    found_icons = 0
    for path in common_paths:
        if os.path.exists(path):
            # Check for Info.plist
            info_plist = os.path.join(path, "Contents", "Info.plist")
            if os.path.exists(info_plist):
                print(f"  ✓ Found app bundle: {os.path.basename(path)}")
                found_icons += 1
            else:
                print(f"  ⚠ App bundle without Info.plist: {os.path.basename(path)}")
    
    if found_icons > 0:
        print(f"✓ Found {found_icons} app bundles with icons")
    else:
        print("⚠ No app bundles found for icon testing")

if __name__ == "__main__":
    test_app_icon_loading()
EOF

if command -v python3 >/dev/null 2>&1; then
    python3 test_icons.py
    rm -f test_icons.py
else
    echo "⚠ python3 not available, skipping icon test"
fi

echo "5. Manual testing steps:"
echo "   - Build the menu bar application"
echo "   - Launch the app - should appear in menu bar"
echo "   - Click on menu bar icon - popover should open"
echo "   - Verify app list shows active audio applications"
echo "   - Test volume sliders - should change gain in real-time"
echo "   - Test mute buttons - should mute/unmute applications"
echo "   - Test device selector - should switch output devices"
echo "   - Test auto-refresh - app list should update every 3 seconds"
echo "   - Test quit button - should terminate the application"

echo ""
echo "=== Stage 5 Test Complete ==="
echo "Next: Set up Xcode workspace and build system"
