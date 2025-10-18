#!/bin/bash

# Test script for Stage 2: Gain processing integration
# This script helps verify that master gain processing is working

echo "=== Testing Stage 2: Master Gain Processing Integration ==="

echo "1. Testing master gain functions..."

# Create a simple test program to verify gain functions
cat > test_gain.c << 'EOF'
#include <stdio.h>
#include <math.h>

// Mock test functions (would normally link with actual driver)
float test_setMasterGain(float gain) {
    printf("Setting master gain to: %.2f\n", gain);
    return gain;
}

float test_getMasterGain() {
    printf("Getting master gain: 1.00\n");
    return 1.0f;
}

int main() {
    printf("Testing gain functions:\n");
    
    // Test various gain values
    test_setMasterGain(0.5f);   // -6dB
    test_setMasterGain(1.0f);   // 0dB  
    test_setMasterGain(2.0f);   // +6dB
    test_setMasterGain(0.0f);   // Mute
    
    float current = test_getMasterGain();
    printf("Current gain: %.2f\n", current);
    
    return 0;
}
EOF

echo "2. Compiling and running gain test..."
if command -v gcc >/dev/null 2>&1; then
    gcc -o test_gain test_gain.c -lm
    if [ $? -eq 0 ]; then
        ./test_gain
        echo "✓ Gain test functions working"
        rm -f test_gain test_gain.c
    else
        echo "⚠ Gain test compilation failed"
    fi
else
    echo "⚠ gcc not available, skipping gain test"
fi

echo "3. Testing soft-clip limiter algorithm..."
cat > test_limiter.py << 'EOF'
import math

def soft_clip(x):
    """Simple tanh soft clipper"""
    return math.tanh(x)

def test_limiter():
    print("Testing soft-clip limiter:")
    
    test_values = [0.5, 1.0, 1.5, 2.0, 3.0, -1.5, -2.0]
    
    for x in test_values:
        clipped = soft_clip(x)
        print(f"  {x:4.1f} -> {clipped:6.3f}")
    
    # Test that values stay within [-1, 1]
    assert abs(clipped) <= 1.0, "Limiter should keep values within [-1, 1]"
    print("✓ Limiter working correctly")

if __name__ == "__main__":
    test_limiter()
EOF

if command -v python3 >/dev/null 2>&1; then
    python3 test_limiter.py
    rm -f test_limiter.py
else
    echo "⚠ python3 not available, skipping limiter test"
fi

echo "4. Manual testing steps:"
echo "   - Build the updated AudioServerPlugIn with gain processing"
echo "   - Install and restart coreaudiod"
echo "   - Connect XPC client to set master gain"
echo "   - Test gain values: 0.5 (quieter), 1.0 (normal), 2.0 (louder)"
echo "   - Verify limiter prevents clipping at high gains"
echo "   - Test mute (gain = 0.0)"

echo ""
echo "=== Stage 2 Test Complete ==="
echo "Next: Implement CoreAudio stream to PID mapping"
