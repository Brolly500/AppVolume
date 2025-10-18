// DeviceRouter.mm
// Device routing for pass-through audio to physical output devices

#import <Foundation/Foundation.h>
#import <CoreAudio/CoreAudio.h>
#import "../Driver/VirtualAudioDevice.h"

@interface DeviceRouter : NSObject
@property(nonatomic, assign) AudioDeviceID currentOutputDevice;
@property(nonatomic, readonly) NSArray<NSDictionary*> *availableDevices;
- (BOOL)selectDefaultOutputDevice;
- (BOOL)selectDeviceByUID:(NSString *)uid;
- (BOOL)setVirtualDeviceOutput:(AudioDeviceID)deviceID;
@end

@implementation DeviceRouter

- (instancetype)init {
    if (self = [super init]) {
        _currentOutputDevice = kAudioObjectUnknown;
        [self selectDefaultOutputDevice];
    }
    return self;
}

- (NSArray<NSDictionary*> *)availableDevices {
    NSMutableArray *devices = [NSMutableArray array];
    
    UInt32 size = 0;
    AudioObjectPropertyAddress propertyAddress = {
        kAudioHardwarePropertyDevices,
        kAudioObjectPropertyScopeGlobal,
        kAudioObjectPropertyElementMaster
    };
    
    OSStatus status = AudioObjectGetPropertyDataSize(kAudioObjectSystemObject, &propertyAddress, 0, NULL, &size);
    if (status != noErr) return @[];
    
    AudioDeviceID *deviceIDs = (AudioDeviceID*)malloc(size);
    status = AudioObjectGetPropertyData(kAudioObjectSystemObject, &propertyAddress, 0, NULL, &size, deviceIDs);
    if (status != noErr) {
        free(deviceIDs);
        return @[];
    }
    
    UInt32 deviceCount = size / sizeof(AudioDeviceID);
    for (UInt32 i = 0; i < deviceCount; i++) {
        AudioDeviceID deviceID = deviceIDs[i];
        
        // Check if device has output streams
        propertyAddress.mSelector = kAudioDevicePropertyStreams;
        propertyAddress.mScope = kAudioDevicePropertyScopeOutput;
        propertyAddress.mElement = kAudioObjectPropertyElementMaster;
        
        UInt32 streamSize = 0;
        status = AudioObjectGetPropertyDataSize(deviceID, &propertyAddress, 0, NULL, &streamSize);
        if (status == noErr && streamSize > 0) {
            // Get device name
            CFStringRef deviceName = NULL;
            size = sizeof(deviceName);
            propertyAddress.mSelector = kAudioDevicePropertyDeviceNameCFString;
            propertyAddress.mScope = kAudioObjectPropertyScopeGlobal;
            status = AudioObjectGetPropertyData(deviceID, &propertyAddress, 0, NULL, &size, &deviceName);
            
            if (status == noErr && deviceName) {
                [devices addObject:@{
                    @"deviceID": @(deviceID),
                    @"name": (__bridge NSString*)deviceName,
                    @"uid": [self getDeviceUID:deviceID] ?: @"unknown"
                }];
                CFRelease(deviceName);
            }
        }
    }
    
    free(deviceIDs);
    return [devices copy];
}

- (NSString *)getDeviceUID:(AudioDeviceID)deviceID {
    CFStringRef uid = NULL;
    UInt32 size = sizeof(uid);
    AudioObjectPropertyAddress propertyAddress = {
        kAudioDevicePropertyDeviceUID,
        kAudioObjectPropertyScopeGlobal,
        kAudioObjectPropertyElementMaster
    };
    
    OSStatus status = AudioObjectGetPropertyData(deviceID, &propertyAddress, 0, NULL, &size, &uid);
    if (status == noErr && uid) {
        NSString *uidString = (__bridge_transfer NSString*)uid;
        return uidString;
    }
    return nil;
}

- (BOOL)selectDefaultOutputDevice {
    AudioObjectPropertyAddress propertyAddress = {
        kAudioHardwarePropertyDefaultOutputDevice,
        kAudioObjectPropertyScopeGlobal,
        kAudioObjectPropertyElementMaster
    };
    
    AudioDeviceID deviceID = kAudioObjectUnknown;
    UInt32 size = sizeof(deviceID);
    OSStatus status = AudioObjectGetPropertyData(kAudioObjectSystemObject, &propertyAddress, 0, NULL, &size, &deviceID);
    
    if (status == noErr && deviceID != kAudioObjectUnknown) {
        _currentOutputDevice = deviceID;
        [self setVirtualDeviceOutput:deviceID];
        return YES;
    }
    return NO;
}

- (BOOL)selectDeviceByUID:(NSString *)uid {
    for (NSDictionary *device in self.availableDevices) {
        if ([device[@"uid"] isEqualToString:uid]) {
            AudioDeviceID deviceID = [device[@"deviceID"] unsignedIntValue];
            _currentOutputDevice = deviceID;
            [self setVirtualDeviceOutput:deviceID];
            return YES;
        }
    }
    return NO;
}

- (BOOL)setVirtualDeviceOutput:(AudioDeviceID)deviceID {
    // Set the output device in the virtual driver state
    using namespace VirtualAudioDevice;
    DeviceState *state = getDeviceState();
    if (state) {
        state->outputDevice = deviceID;
        return YES;
    }
    return NO;
}

@end


