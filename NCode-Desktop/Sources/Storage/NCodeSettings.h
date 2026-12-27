#import <Foundation/Foundation.h>
@interface NCodeSettings : NSObject
@property(copy) NSString *theme, *language, *cliPath, *defaultFolder, *modelID;
@property CGFloat fontSize;
- (instancetype)initWithDefaults:(NSUserDefaults *)defaults;
@end
