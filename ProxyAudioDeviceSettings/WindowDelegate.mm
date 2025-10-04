#include <vector>
#include <CoreAudio/CoreAudio.h>
#import "WindowDelegate.h"
#import "AudioDevice.h"
#import "ProxyAudioDevice.h"
#import "EqualizerView.h"

int onDevicesChanged(AudioObjectID inObjectID,
					 UInt32 inNumberAddresses,
					 const AudioObjectPropertyAddress *inAddresses,
					 void *inClientData);

@implementation WindowDelegate {
	std::vector<AudioDeviceID> currentDeviceList;
	int initializationAttemptInterval;
}

- (void)awakeFromNib {
	self.deviceNameTextField.stringValue = NSLocalizedString(@"< Loading... >", nil);
	self.deviceNameTextField.enabled = NO;
	self.outputDeviceComboBox.enabled = NO;
	self.bufferSizeComboBox.enabled = NO;
	self.proxiedDeviceIsActiveRadioButton.enabled = NO;
	self.userIsActiveRadioButton.enabled = NO;
	self.alwaysRadioButton.enabled = NO;
	initializationAttemptInterval = 3;
	[self keepTryingToInitializeUntilSuccess];
}

- (void)keepTryingToInitializeUntilSuccess {
	bool success = [self initialize];
	
	if (!success) {
		NSLog(@"NB: failed to initialize, will try again in a sec...");
		[NSTimer scheduledTimerWithTimeInterval:initializationAttemptInterval
										 target:self
									   selector:@selector(keepTryingToInitializeUntilSuccess)
									   userInfo:nil
										repeats:NO];
		initializationAttemptInterval += 2;
	}
}

- (bool)initialize {
	if (![self setCurrentProcessAsConfigurator]) {
		return false;
	}
	
	self.deviceNameTextField.stringValue = [self currentDeviceName];
	
	if (![self proxyAudioDeviceAvailable]) {
		return true;
	}
	
	if (![self refreshOutputDevices]) {
		return false;
	}
	
	if (![self setupListenerForCurrentAudioDevices]) {
		return false;
	}
	
	[self.bufferSizeComboBox selectItemWithObjectValue:[self currentOutputDeviceBufferFrameSize]];
	self.deviceNameTextField.enabled = YES;
	self.outputDeviceComboBox.enabled = YES;
	self.bufferSizeComboBox.enabled = YES;
	self.proxiedDeviceIsActiveRadioButton.enabled = YES;
	self.userIsActiveRadioButton.enabled = YES;
	self.alwaysRadioButton.enabled = YES;
	
	ProxyAudioDevice::ActiveCondition condition = [self currentOutputDeviceActiveCondition];
	
	if (condition == ProxyAudioDevice::ActiveCondition::proxiedDeviceActive) {
		self.proxiedDeviceIsActiveRadioButton.state = NSControlStateValueOn;
		self.userIsActiveRadioButton.state = NSControlStateValueOff;
		self.alwaysRadioButton.state = NSControlStateValueOff;
	} else if (condition == ProxyAudioDevice::ActiveCondition::userActive) {
		self.proxiedDeviceIsActiveRadioButton.state = NSControlStateValueOff;
		self.userIsActiveRadioButton.state = NSControlStateValueOn;
		self.alwaysRadioButton.state = NSControlStateValueOff;
	} else {
		self.proxiedDeviceIsActiveRadioButton.state = NSControlStateValueOff;
		self.userIsActiveRadioButton.state = NSControlStateValueOff;
		self.alwaysRadioButton.state = NSControlStateValueOn;
	}
	
	return true;
}

- (bool)setCurrentProcessAsConfigurator {
	AudioDeviceID proxyAudioBox = AudioDevice::audioDeviceIDForBoxUID(CFSTR(kBox_UID));
	
	if (proxyAudioBox == kAudioObjectUnknown) {
		NSLog(@"Error: unable to find proxy audio device");
		return true;
	}
	
	if (!AudioDevice::setIdentifyValue(proxyAudioBox, getpid())) {
		NSLog(@"Error: unable to set current process as configurator");
		return false;
	}
	
	return true;
}

int onDevicesChanged(AudioObjectID inObjectID,
					 UInt32 inNumberAddresses,
					 const AudioObjectPropertyAddress *inAddresses,
					 void *inClientData) {
#pragma unused(inObjectID, inNumberAddresses, inAddresses)
	dispatch_async(dispatch_get_main_queue(), ^{
		WindowDelegate *delegate = (__bridge WindowDelegate *)inClientData;
		[delegate refreshOutputDevices];
	});
	return noErr;
}

- (bool)setupListenerForCurrentAudioDevices {
	AudioObjectPropertyAddress listenerPropertyAddress = {
		kAudioHardwarePropertyDevices, kAudioObjectPropertyScopeGlobal, kAudioObjectPropertyElementMaster};
	OSStatus err =
	AudioObjectAddPropertyListener(kAudioObjectSystemObject, &listenerPropertyAddress, &onDevicesChanged, (__bridge_retained void *)self);
	
	if (err != noErr) {
		NSLog(@"Error: could not set up listener for audio devices changing");
		return false;
	}
	
	return true;
}

- (bool)proxyAudioDeviceAvailable {
	return AudioDevice::audioDeviceIDForBoxUID(CFSTR(kBox_UID)) != kAudioObjectUnknown;
}

- (NSString *)currentDeviceName {
	AudioDeviceID proxyAudioBox = AudioDevice::audioDeviceIDForBoxUID(CFSTR(kBox_UID));
	AudioDevice::setIdentifyValue(proxyAudioBox, -((SInt32)ProxyAudioDevice::ConfigType::deviceName));
	NSString *result = (__bridge_transfer NSString *)AudioDevice::copyObjectName(proxyAudioBox);
	
	return result ? result : NSLocalizedString(@"< Proxy Audio Device not found >", nil);
}

- (IBAction)deviceNameEntered:(id)sender {
#pragma unused(sender)
	NSString *newName = [self.deviceNameTextField.stringValue
						 stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
	
	if (newName.length == 0) {
		self.deviceNameTextField.stringValue = [self currentDeviceName];
		return;
	}
	
	AudioDeviceID proxyAudioBox = AudioDevice::audioDeviceIDForBoxUID(CFSTR(kBox_UID));
	AudioDevice::setObjectName(proxyAudioBox,
							   (__bridge_retained CFStringRef)[NSString stringWithFormat:@"deviceName=%@", newName]);
}

- (AudioDeviceID)currentOutputDevice {
	AudioDeviceID proxyAudioBox = AudioDevice::audioDeviceIDForBoxUID(CFSTR(kBox_UID));
	AudioDevice::setIdentifyValue(proxyAudioBox, -((SInt32)ProxyAudioDevice::ConfigType::outputDevice));
	NSString *outputDeviceUID = (__bridge_transfer NSString *)AudioDevice::copyObjectName(proxyAudioBox);
	return AudioDevice::audioDeviceIDForDeviceUID((__bridge_retained CFStringRef)outputDeviceUID);
}

- (bool)refreshOutputDevices {
	bool success = false;
	[self.outputDeviceComboBox removeAllItems];
	currentDeviceList = AudioDevice::devicesWithOutputCapabilitiesThatAreNotProxyAudioDevice();
	AudioDeviceID outputDevice = [self currentOutputDevice];
	
	for (unsigned int i = 0; i < currentDeviceList.size(); ++i) {
		NSString *deviceName = (__bridge_transfer NSString *)AudioDevice::copyObjectName(currentDeviceList[i]);
		
		if (!deviceName) continue;
		[self.outputDeviceComboBox addItemWithObjectValue:deviceName];
		if (outputDevice == currentDeviceList[i]) {
			[self.outputDeviceComboBox selectItemAtIndex:i];
		}
		success = true;
	}
	
	return success;
}

- (IBAction)outputDeviceSelected:(id)sender {
#pragma unused(sender)
	NSInteger index = self.outputDeviceComboBox.indexOfSelectedItem;
	if (index < 0 || index >= (NSInteger)currentDeviceList.size()) return;
	NSString *uid = (__bridge_transfer NSString *)AudioDevice::copyDeviceUID(currentDeviceList[index]);
	if (!uid) return;
	AudioDeviceID proxyAudioBox = AudioDevice::audioDeviceIDForBoxUID(CFSTR(kBox_UID));
	AudioDevice::setObjectName(proxyAudioBox,
							   (__bridge_retained CFStringRef)[NSString stringWithFormat:@"outputDevice=%@", uid]);
}

- (NSString *)currentOutputDeviceBufferFrameSize {
	AudioDeviceID proxyAudioBox = AudioDevice::audioDeviceIDForBoxUID(CFSTR(kBox_UID));
	AudioDevice::setIdentifyValue(proxyAudioBox, -((SInt32)ProxyAudioDevice::ConfigType::outputDeviceBufferFrameSize));
	NSString *result = (__bridge_transfer NSString *)AudioDevice::copyObjectName(proxyAudioBox);
	return result ? result : @"";
}

- (IBAction)outputDeviceBufferFrameSizeSelected:(id)sender {
#pragma unused(sender)
	NSString *newBufferFrameSizeString = self.bufferSizeComboBox.objectValueOfSelectedItem;
	if (!newBufferFrameSizeString) return;
	AudioDeviceID proxyAudioBox = AudioDevice::audioDeviceIDForBoxUID(CFSTR(kBox_UID));
	AudioDevice::setObjectName(proxyAudioBox,
							   (__bridge_retained CFStringRef)
							   [NSString stringWithFormat:@"outputDeviceBufferFrameSize=%@", newBufferFrameSizeString]);
}

- (ProxyAudioDevice::ActiveCondition)currentOutputDeviceActiveCondition {
	AudioDeviceID proxyAudioBox = AudioDevice::audioDeviceIDForBoxUID(CFSTR(kBox_UID));
	AudioDevice::setIdentifyValue(proxyAudioBox, -((SInt32)ProxyAudioDevice::ConfigType::deviceActiveCondition));
	NSString *result = (__bridge_transfer NSString *)AudioDevice::copyObjectName(proxyAudioBox);
	return (ProxyAudioDevice::ActiveCondition)[result intValue];
}

- (void)setCurrentOutputDeviceActiveCondition:(ProxyAudioDevice::ActiveCondition)condition {
	AudioDeviceID proxyAudioBox = AudioDevice::audioDeviceIDForBoxUID(CFSTR(kBox_UID));
	AudioDevice::setObjectName(proxyAudioBox,
							   (__bridge_retained CFStringRef)
							   [NSString stringWithFormat:@"outputDeviceActiveCondition=%d", condition]);
}

- (IBAction)proxiedDeviceIsActiveConditionSelected:(id)sender {
#pragma unused(sender)
	self.alwaysRadioButton.state = NSControlStateValueOff;
	self.userIsActiveRadioButton.state = NSControlStateValueOff;
	[self setCurrentOutputDeviceActiveCondition:ProxyAudioDevice::ActiveCondition::proxiedDeviceActive];
}

- (IBAction)userIsActiveConditionSelected:(id)sender {
#pragma unused(sender)
	self.alwaysRadioButton.state = NSControlStateValueOff;
	self.proxiedDeviceIsActiveRadioButton.state = NSControlStateValueOff;
	[self setCurrentOutputDeviceActiveCondition:ProxyAudioDevice::ActiveCondition::userActive];
}

- (IBAction)alwaysConditionSelected:(id)sender {
#pragma unused(sender)
	self.proxiedDeviceIsActiveRadioButton.state = NSControlStateValueOff;
	self.userIsActiveRadioButton.state = NSControlStateValueOff;
	[self setCurrentOutputDeviceActiveCondition:ProxyAudioDevice::ActiveCondition::always];
}

#pragma mark - Equalizer Window

- (IBAction)openEqualizerWindow:(id)sender {
    NSLog(@"openEqualizerWindow: called");

    if (!self.equalizerView) {
        NSLog(@"Creating new EqualizerView instance");
        self.equalizerView = [[EqualizerView alloc] initWithWindowNibName:@"Equalizer"];
        if (!self.equalizerView) {
            NSLog(@"ERROR: Failed to create EqualizerView");
            return;
        }
    }
    
    [self.equalizerView loadWindow];
    
    if (![self.equalizerView window]) {
        NSLog(@"ERROR: EqualizerView window is nil after loadWindow");
        return;
    }
    
    [[self.equalizerView window] center];
    [[self.equalizerView window] makeKeyAndOrderFront:nil];
}

- (IBAction)importEqualizerJSON:(id)sender {
#pragma unused(sender)
	[self.equalizerView importJSON:nil];
}

- (IBAction)exportEqualizerJSON:(id)sender {
#pragma unused(sender)
	[self.equalizerView exportJSON:nil];
}

@end
