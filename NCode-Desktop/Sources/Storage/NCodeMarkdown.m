#import "NCodeMarkdown.h"
#import <dispatch/dispatch.h>
static NSColor *rgb(int n) { return [NSColor colorWithSRGBRed:((n>>16)&255)/255.0 green:((n>>8)&255)/255.0 blue:(n&255)/255.0 alpha:1]; }
static NSFont *mono(CGFloat s) { return [NSFont fontWithName:@"Menlo" size:s] ?: [NSFont userFixedPitchFontOfSize:s]; }
static void append(NSMutableAttributedString *out,NSString *s,NSDictionary *a) { [out appendAttributedString:[[NSAttributedString alloc] initWithString:s attributes:a]]; }
// Share one parser between copy and display. Preserve line endings inside code verbatim.
typedef void (^Segment)(BOOL code, NSString *lang, NSString *value);
static void segments(NSString *s, Segment sink) {
    NSUInteger i=0, start=0, n=s.length, fenceLength=0; unichar marker=0; NSString *lang=@"";
    while(i<n) {
        NSUInteger end=0, body=0;
        [s getLineStart:NULL end:&end contentsEnd:&body forRange:NSMakeRange(i,0)];
        NSString *line=[s substringWithRange:NSMakeRange(i,body-i)]; NSUInteger p=0;
        while(p<line.length && p<3 && [line characterAtIndex:p]==' ') p++;
        unichar c=p<line.length?[line characterAtIndex:p]:0;
        NSUInteger j=p; if(c=='`' || c=='~') while(j<line.length && [line characterAtIndex:j]==c) j++;
        NSUInteger count=j-p;
        if(!marker && count>=3) {
            NSString *info=[[line substringFromIndex:j] stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceCharacterSet];
            if(!(c=='`' && [info containsString:@"`"])) {
                if(i>start) sink(NO,@"",[s substringWithRange:NSMakeRange(start,i-start)]);
                marker=c; fenceLength=count; lang=[info componentsSeparatedByCharactersInSet:NSCharacterSet.whitespaceCharacterSet].firstObject ?: @""; start=end;
            }
        } else if(marker && c==marker && count>=fenceLength && ![[[line substringFromIndex:j] stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceCharacterSet] length]) {
            sink(YES,lang,[s substringWithRange:NSMakeRange(start,i-start)]); start=end; marker=0; lang=@"";
        }
        i=end;
    }
    if(marker || start<n) sink(marker!=0,lang,[s substringFromIndex:start]);
}
static NSMutableAttributedString *codeText(NSString *s,CGFloat size,BOOL dark,BOOL diff) {
    NSColor *normal=rgb(dark?0xe2e4ec:0x263344), *bg=rgb(dark?0x23252c:0xedf0f5);
    NSMutableAttributedString *v=[[NSMutableAttributedString alloc] initWithString:s attributes:@{NSFontAttributeName:mono(size),NSForegroundColorAttributeName:normal,NSBackgroundColorAttributeName:bg}];
    if(diff) {
        [s enumerateSubstringsInRange:NSMakeRange(0,s.length) options:NSStringEnumerationByLines usingBlock:^(NSString *line, NSRange r, NSRange full, BOOL *stop){
            int col=[line hasPrefix:@"@@"]?(dark?0xa9bcff:0x274ba1):[line hasPrefix:@"+"]?(dark?0x9fe5b0:0x11632d):[line hasPrefix:@"-"]?(dark?0xffa4ac:0xa01729):0;
            if(col) [v addAttribute:NSForegroundColorAttributeName value:rgb(col) range:r];
        }];
    } else {
        static NSRegularExpression *rx; static dispatch_once_t once;
        dispatch_once(&once,^{rx=[NSRegularExpression regularExpressionWithPattern:@"(//[^\\r\\n]*|#[^\\r\\n]*)|(\"(?:\\\\.|[^\"\\\\])*\"|'(?:\\\\.|[^'\\\\])*')|\\b(func|function|const|let|var|def|class|if|else|for|while|return|import|from|true|false|null|nil|int|void|static|fn|use|struct|match|async|await)\\b|(\\b[0-9]+(?:\\.[0-9]+)?\\b)" options:0 error:NULL];});
        [rx enumerateMatchesInString:s options:0 range:NSMakeRange(0,s.length) usingBlock:^(NSTextCheckingResult *m, NSMatchingFlags flags, BOOL *stop){
            if(!m) return;
            int col=[m rangeAtIndex:1].location!=NSNotFound?(dark?0x9ca5b5:0x526170):[m rangeAtIndex:2].location!=NSNotFound?(dark?0xb5e7ad:0x246522):[m rangeAtIndex:3].location!=NSNotFound?(dark?0xd4b0ff:0x76399c):(dark?0xf9cb93:0x864210);
            [v addAttribute:NSForegroundColorAttributeName value:rgb(col) range:m.range];
        }];
    }
    return v;
}
@implementation NCodeMarkdown
+ (NSArray *)codeBlocksInText:(NSString *)text {
    NSMutableArray *out=[NSMutableArray new];
    segments(text ?: @"", ^(BOOL code,NSString *lang,NSString *value){ if(code)[out addObject:@{@"language":lang,@"code":value}]; });
    return out;
}
+ (NSAttributedString *)renderDiff:(NSString *)text fontSize:(CGFloat)size dark:(BOOL)dark { return codeText(text ?: @"",MAX(10,MIN(32,size)),dark,YES); }
+ (NSAttributedString *)renderText:(NSString *)text fontSize:(CGFloat)size dark:(BOOL)dark {
    size=MAX(10,MIN(32,size)); NSMutableAttributedString *out=[NSMutableAttributedString new];
    NSColor *ink=rgb(dark?0xf0f0f3:0x212327);
    static NSRegularExpression *inlineRx; static dispatch_once_t once;
    dispatch_once(&once,^{inlineRx=[NSRegularExpression regularExpressionWithPattern:@"`([^`]+)`|\\*\\*([^*]+)\\*\\*|\\*([^*]+)\\*" options:0 error:NULL];});
    segments(text ?: @"", ^(BOOL code,NSString *lang,NSString *value){
        if(code){ [out appendAttributedString:codeText(value,size,dark,[lang.lowercaseString isEqual:@"diff"] || [lang.lowercaseString isEqual:@"patch"])]; return; }
        NSUInteger i=0;
        while(i<value.length){
            NSUInteger end=0,body=0; [value getLineStart:NULL end:&end contentsEnd:&body forRange:NSMakeRange(i,0)];
            NSString *line=[value substringWithRange:NSMakeRange(i,body-i)];
            NSFont *base=[NSFont systemFontOfSize:size]; NSUInteger h=0;
            while(h<line.length && [line characterAtIndex:h]=='#' && h<6) h++;
            if(h && h<line.length && [line characterAtIndex:h]==' ') {base=[NSFont boldSystemFontOfSize:size+MAX(1,6-(NSInteger)h)]; line=[line substringFromIndex:h+1];}
            if([line hasPrefix:@"- "] || [line hasPrefix:@"* "]) line=[@"• " stringByAppendingString:[line substringFromIndex:2]];
            if([line hasPrefix:@"> "]) line=[@"│ " stringByAppendingString:[line substringFromIndex:2]];
            NSDictionary *attrs=@{NSFontAttributeName:base,NSForegroundColorAttributeName:ink};
            NSUInteger p=0;
            for(NSTextCheckingResult *m in [inlineRx matchesInString:line options:0 range:NSMakeRange(0,line.length)]) {
                append(out,[line substringWithRange:NSMakeRange(p,m.range.location-p)],attrs);
                NSUInteger g=[m rangeAtIndex:1].location!=NSNotFound?1:[m rangeAtIndex:2].location!=NSNotFound?2:3;
                NSFont *font=g==1?mono(size):g==2?[NSFont boldSystemFontOfSize:base.pointSize]:[[NSFontManager sharedFontManager] convertFont:base toHaveTrait:NSItalicFontMask];
                append(out,[line substringWithRange:[m rangeAtIndex:g]],@{NSFontAttributeName:font?:base,NSForegroundColorAttributeName:ink});
                p=NSMaxRange(m.range);
            }
            append(out,[line substringFromIndex:p],attrs);
            append(out,[value substringWithRange:NSMakeRange(body,end-body)],attrs); i=end;
        }
    }); return out;
}
@end
