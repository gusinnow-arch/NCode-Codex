#import <Cocoa/Cocoa.h>
@class NCodeSettings, NCodeHistory;
@interface NCodeWindow : NSWindowController <NSTableViewDataSource, NSTableViewDelegate, NSTextFieldDelegate>
- (instancetype)initWithSettings:(NCodeSettings *)settings
                         history:(NCodeHistory *)history
                   connectOnOpen:(BOOL)connect;
- (void)shutdown;
- (BOOL)smoke;
@end
