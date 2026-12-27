#import "NCodeSettings.h"
#import <math.h>
@implementation NCodeSettings { NSUserDefaults *_d; }
- (instancetype)init { return [self initWithDefaults:NSUserDefaults.standardUserDefaults]; }
- (instancetype)initWithDefaults:(NSUserDefaults *)defaults {
    if ((self=[super init])) _d=defaults;
    return self;
}
- (NSString *)theme { return [[_d stringForKey:@"NCode.theme"] isEqual:@"light"] ? @"light" : @"dark"; }
- (void)setTheme:(NSString *)theme { [_d setObject:[theme isEqual:@"light"] ? @"light" : @"dark" forKey:@"NCode.theme"]; }
- (NSString *)language { return [[_d stringForKey:@"NCode.language"] isEqual:@"en"] ? @"en" : @"ru"; }
- (void)setLanguage:(NSString *)language { [_d setObject:[language isEqual:@"en"] ? @"en" : @"ru" forKey:@"NCode.language"]; }
- (NSString *)cliPath { return [_d stringForKey:@"NCode.cliPath"] ?: @""; }
- (void)setCliPath:(NSString *)cliPath { [_d setObject:cliPath ?: @"" forKey:@"NCode.cliPath"]; }
- (NSString *)defaultFolder { return [_d stringForKey:@"NCode.defaultFolder"] ?: NSHomeDirectory(); }
- (void)setDefaultFolder:(NSString *)defaultFolder { [_d setObject:defaultFolder.length ? defaultFolder : NSHomeDirectory() forKey:@"NCode.defaultFolder"]; }
- (NSString *)modelID { return [_d stringForKey:@"NCode.modelID"] ?: @""; }
- (void)setModelID:(NSString *)modelID { [_d setObject:modelID ?: @"" forKey:@"NCode.modelID"]; }
- (CGFloat)fontSize { double v=[_d doubleForKey:@"NCode.fontSize"]; return (v>=10 && v<=32)?v:15; }
- (void)setFontSize:(CGFloat)fontSize { [_d setDouble:isfinite(fontSize)?MAX(10,MIN(32,fontSize)):15 forKey:@"NCode.fontSize"]; }
@end
