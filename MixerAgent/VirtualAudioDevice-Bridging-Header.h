//
//  VirtualAudioDevice-Bridging-Header.h
//  MixerAgent
//
//  Bridging header for C++ VirtualAudioDevice functions
//

#ifndef VirtualAudioDevice_Bridging_Header_h
#define VirtualAudioDevice_Bridging_Header_h

#import "../Driver/VirtualAudioDevice.h"

// C++ functions exposed to Swift
void VirtualAudioDevice_setMasterGain(Float32 gain);
Float32 VirtualAudioDevice_getMasterGain(void);

#endif /* VirtualAudioDevice_Bridging_Header_h */
