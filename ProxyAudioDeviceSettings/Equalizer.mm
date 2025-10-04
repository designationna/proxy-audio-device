#import "EqualizerView.h"

@implementation EqualizerView

- (void)windowDidLoad {
	[super windowDidLoad];
	NSLog(@"EqualizerView windowDidLoad called");
	[self.window center];
	self.window.title = @"Equalizer";
	NSLog(@"EqualizerView window title set to: %@", self.window.title);
}

// Fenster öffnen und zentrieren
- (void)showWindowCentered {
	[self.window makeKeyAndOrderFront:nil];
	[self.window center];
	[NSApp activateIgnoringOtherApps:YES];
}

// Importiere Equalizer-Einstellungen aus JSON
- (IBAction)importJSON:(id)sender {
	NSOpenPanel *openPanel = [NSOpenPanel openPanel];
	openPanel.allowedFileTypes = @[@"json"];
	openPanel.canChooseFiles = YES;
	openPanel.canChooseDirectories = NO;
	openPanel.allowsMultipleSelection = NO;

	[openPanel beginSheetModalForWindow:self.window completionHandler:^(NSInteger result) {
		if (result == NSModalResponseOK) {
			NSURL *fileURL = openPanel.URL;
			[self loadEqualizerFromJSONFile:fileURL];
		}
	}];
}

// Exportiere Equalizer-Einstellungen nach JSON
- (IBAction)exportJSON:(id)sender {
	NSSavePanel *savePanel = [NSSavePanel savePanel];
	savePanel.allowedFileTypes = @[@"json"];
	savePanel.nameFieldStringValue = @"equalizer_config.json";

	[savePanel beginSheetModalForWindow:self.window completionHandler:^(NSInteger result) {
		if (result == NSModalResponseOK) {
			NSURL *fileURL = savePanel.URL;
			[self saveEqualizerToJSONFile:fileURL];
		}
	}];
}

// Private Hilfsmethoden

- (void)loadEqualizerFromJSONFile:(NSURL *)fileURL {
	NSError *error = nil;
	NSData *jsonData = [NSData dataWithContentsOfURL:fileURL options:0 error:&error];
	if (error) {
		[self showErrorAlert:@"Failed to read JSON file" message:error.localizedDescription];
		return;
	}

	NSDictionary *json = [NSJSONSerialization JSONObjectWithData:jsonData options:0 error:&error];
	if (error) {
		[self showErrorAlert:@"Invalid JSON format" message:error.localizedDescription];
		return;
	}

	NSArray *bands = json[@"bands"];
	if (!bands || bands.count < 8) {
		[self showErrorAlert:@"Invalid JSON structure" message:@"Expected at least 8 bands"];
		return;
	}

	self.band1Slider.floatValue = [bands[0][@"gain"] floatValue];
	self.band2Slider.floatValue = [bands[1][@"gain"] floatValue];
	self.band3Slider.floatValue = [bands[2][@"gain"] floatValue];
	self.band4Slider.floatValue = [bands[3][@"gain"] floatValue];
	self.band5Slider.floatValue = [bands[4][@"gain"] floatValue];
	self.band6Slider.floatValue = [bands[5][@"gain"] floatValue];
	self.band7Slider.floatValue = [bands[6][@"gain"] floatValue];
	self.band8Slider.floatValue = [bands[7][@"gain"] floatValue];

	[self updateLabels];
	[self showInfoAlert:@"Equalizer Loaded" message:@"Equalizer settings imported successfully."];
}

- (void)saveEqualizerToJSONFile:(NSURL *)fileURL {
	NSArray *bands = @[
		@{ @"frequency": @32, @"gain": @(self.band1Slider.floatValue) },
		@{ @"frequency": @64, @"gain": @(self.band2Slider.floatValue) },
		@{ @"frequency": @125, @"gain": @(self.band3Slider.floatValue) },
		@{ @"frequency": @250, @"gain": @(self.band4Slider.floatValue) },
		@{ @"frequency": @500, @"gain": @(self.band5Slider.floatValue) },
		@{ @"frequency": @1000, @"gain": @(self.band6Slider.floatValue) },
		@{ @"frequency": @2000, @"gain": @(self.band7Slider.floatValue) },
		@{ @"frequency": @4000, @"gain": @(self.band8Slider.floatValue) }
	];

	NSDictionary *config = @{ @"bands": bands };
	NSError *error = nil;
	NSData *jsonData = [NSJSONSerialization dataWithJSONObject:config options:NSJSONWritingPrettyPrinted error:&error];

	if (error) {
		[self showErrorAlert:@"Failed to create JSON" message:error.localizedDescription];
		return;
	}

	[jsonData writeToURL:fileURL options:NSDataWritingAtomic error:&error];

	if (error) {
		[self showErrorAlert:@"Failed to save file" message:error.localizedDescription];
		return;
	}

	[self showInfoAlert:@"Equalizer Exported" message:@"Equalizer configuration saved successfully."];
}

- (void)updateLabels {
	// Labels are static in the XIB file showing frequencies
	// No dynamic labels needed for this 8-band equalizer
}

- (void)showErrorAlert:(NSString *)title message:(NSString *)message {
	NSAlert *alert = [[NSAlert alloc] init];
	alert.messageText = title;
	alert.informativeText = message;
	alert.alertStyle = NSAlertStyleWarning;
	[alert addButtonWithTitle:@"OK"];
	[alert runModal];
}

- (void)showInfoAlert:(NSString *)title message:(NSString *)message {
	NSAlert *alert = [[NSAlert alloc] init];
	alert.messageText = title;
	alert.informativeText = message;
	alert.alertStyle = NSAlertStyleInformational;
	[alert addButtonWithTitle:@"OK"];
	[alert runModal];
}

@end
