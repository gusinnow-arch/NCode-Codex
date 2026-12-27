#import <AppKit/AppKit.h>
@interface NCodeMarkdown : NSObject
+ (NSAttributedString *)renderText:(NSString *)text fontSize:(CGFloat)size dark:(BOOL)dark;
+ (NSAttributedString *)renderDiff:(NSString *)text fontSize:(CGFloat)size dark:(BOOL)dark;
+ (NSArray<NSDictionary *> *)codeBlocksInText:(NSString *)text;
@end
