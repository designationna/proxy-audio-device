#import <Cocoa/Cocoa.h>

NS_ASSUME_NONNULL_BEGIN

@interface EqualizerView : NSWindowController

@property (nonatomic, strong) IBOutlet NSSlider *band1Slider;
@property (nonatomic, strong) IBOutlet NSSlider *band2Slider;
@property (nonatomic, strong) IBOutlet NSSlider *band3Slider;
@property (nonatomic, strong) IBOutlet NSSlider *band4Slider;
@property (nonatomic, strong) IBOutlet NSSlider *band5Slider;
@property (nonatomic, strong) IBOutlet NSSlider *band6Slider;
@property (nonatomic, strong) IBOutlet NSSlider *band7Slider;
@property (nonatomic, strong) IBOutlet NSSlider *band8Slider;

// Fenster zentrieren und anzeigen
- (void)showWindowCentered;

// JSON Import/Export
- (IBAction)importJSON:(id)sender;
- (IBAction)exportJSON:(id)sender;

@end

NS_ASSUME_NONNULL_END
