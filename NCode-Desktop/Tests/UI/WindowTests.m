#import <Cocoa/Cocoa.h>
#import "NCodeWindow.h"
#import "NCodeSettings.h"
#import "NCodeHistory.h"
#import <stdlib.h>

// Observe actual AppKit controls; send clicks through their wired targets/actions.
// No app-server calls are made by this test: those must come from the production UI.
static BOOL Wait(BOOL (^predicate)(void)) {
    NSDate *deadline=[NSDate dateWithTimeIntervalSinceNow:8];
    while(!predicate() && [deadline timeIntervalSinceNow]>0)
        [[NSRunLoop mainRunLoop] runUntilDate:[NSDate dateWithTimeIntervalSinceNow:.015]];
    return predicate();
}
static BOOL Mark(NSURL *dir,NSString *name) {
    return [[NSData data] writeToURL:[dir URLByAppendingPathComponent:name] options:0 error:NULL];
}
static void Snapshot(NSView *view, NSString *name) {
    NSString *dir=[NSProcessInfo processInfo].environment[@"NCODE_TEST_SCREENSHOTS"];
    if(!dir.length)return;
    @try {
        [view layoutSubtreeIfNeeded];[view displayIfNeeded];NSRect bounds=view.bounds;
        NSBitmapImageRep *rep=[view bitmapImageRepForCachingDisplayInRect:bounds];if(!rep)return;
        [view cacheDisplayInRect:bounds toBitmapImageRep:rep];
        NSData *data=[rep representationUsingType:NSBitmapImageFileTypePNG properties:@{}];
        [data writeToFile:[dir stringByAppendingPathComponent:name] atomically:YES];
    } @catch(NSException *e) { NSLog(@"Optional snapshot skipped: %@",e.reason); }
}
#define REQUIRE(expr,note) do { if(!(expr)) { NSLog(@"FAIL: %@ (UI status: %@)",note,[[w valueForKey:@"status"] stringValue]); return 1; } } while(0)

int main(int argc, const char **argv) { @autoreleasepool {
    if(argc!=2) { fprintf(stderr,"usage: WindowTests temporary-root\n");return 2; }
    [NSApplication sharedApplication];[NSApp setActivationPolicy:NSApplicationActivationPolicyAccessory];
    [NSApp finishLaunching];
    NSString *suite=[@"NCode.WindowTest." stringByAppendingString:NSUUID.UUID.UUIDString];
    NSUserDefaults *ud=[[NSUserDefaults alloc] initWithSuiteName:suite];
    NSURL *tmp=[NSURL fileURLWithPath:[NSString stringWithUTF8String:argv[1]] isDirectory:YES];
    NSURL *proj=[tmp URLByAppendingPathComponent:@"Пробел в пути" isDirectory:YES];
    NSURL *store=[tmp URLByAppendingPathComponent:@"Storage" isDirectory:YES];
    [NSFileManager.defaultManager createDirectoryAtURL:proj withIntermediateDirectories:YES attributes:nil error:NULL];
    if(!Mark(proj,@".ncode-test-directory"))return 2;
    NCodeSettings *prefs=[[NCodeSettings alloc] initWithDefaults:ud];
    prefs.defaultFolder=proj.path;prefs.language=@"ru";prefs.theme=@"dark";
    prefs.cliPath=[NSFileManager.defaultManager.currentDirectoryPath stringByAppendingPathComponent:@"Tests/UI/fake-app-server"];
    NCodeHistory *history=[[NCodeHistory alloc] initWithDirectory:store];
    NCodeWindow *w=[[NCodeWindow alloc] initWithSettings:prefs history:history connectOnOpen:YES];
    @try {
        [w showWindow:nil];[w.window.contentView layoutSubtreeIfNeeded];
        NSTextView *input=[w valueForKey:@"input"],*chat=[w valueForKey:@"chat"];
        NSButton *send=[w valueForKey:@"sendButton"],*fresh=[w valueForKey:@"newButton"];
        NSTableView *table=[w valueForKey:@"table"];
        REQUIRE(Wait(^BOOL{return send.enabled;}),@"Initialize and enable Send");
        Snapshot(w.window.contentView,@"start.png");
        input.string=@"Проверка: \"$HOME\"\n2+2?";[send performClick:nil];
        REQUIRE(Wait(^BOOL{return [chat.string containsString:@"Часть первая"];}),@"First partial delta renders before final reply");
        REQUIRE(![chat.string containsString:@": четыре."] && [send.title isEqual:@"■"],@"Still generating");
        REQUIRE(Mark(proj,@".saw-first-delta"),@"Acknowledge rendered delta");
        REQUIRE(Wait(^BOOL{return [chat.string containsString:@"Часть первая: четыре."] && [send.title isEqual:@"↑"];}),@"Completed streamed reply");
        REQUIRE([chat.string containsString:@"+четыре"] && [chat.string containsString:@"fixture output"],@"Diff and command output");
        NSArray *saved=[[[[NCodeHistory alloc] initWithDirectory:store] sessionForID:@"ncode-e2e-session"] objectForKey:@"messages"];
        REQUIRE([saved count]>=3,@"Saved transcript reopened from disk");
        Snapshot(w.window.contentView,@"transcript.png");
        [fresh performClick:nil]; REQUIRE([[w valueForKey:@"welcome"] isHidden]==NO,@"New session returns to welcome");
        NSArray *rows=[w valueForKey:@"rows"];NSUInteger row=[rows indexOfObjectPassingTest:^BOOL(NSDictionary *r,NSUInteger i,BOOL *stop){return [r[@"id"] isEqual:@"ncode-e2e-session"];}];
        REQUIRE(row!=NSNotFound,@"History shows original session");
        [table selectRowIndexes:[NSIndexSet indexSetWithIndex:row] byExtendingSelection:NO];
        REQUIRE(Wait(^BOOL{return [NSFileManager.defaultManager fileExistsAtPath:[[proj URLByAppendingPathComponent:@".read-after-resume"] path]] && send.enabled && [chat.string containsString:@"Часть первая: четыре."];}),@"Reopen row → resume/read");
        input.string=@"Длинный вопрос";[send performClick:nil];
        REQUIRE(Wait(^BOOL{return [chat.string containsString:@"Ожидаю остановку"] && [send.title isEqual:@"■"] && send.enabled;}),@"Second request streaming");
        [send performClick:nil]; REQUIRE(Wait(^BOOL{return [[[w valueForKey:@"status"] stringValue] containsString:@"остановлен"] && send.enabled;}),@"Stop interrupts active request");
        input.string=@"Ещё один";[send performClick:nil];
        REQUIRE(Wait(^BOOL{return [chat.string containsString:@"После остановки"] && [send.title isEqual:@"↑"];}),@"Can send after interrupt");
        NSLog(@"PASS UI: send, incremental render, command/diff, persist/reopen, resume, stop, send again.");
    } @finally { [w shutdown]; [w.window orderOut:nil]; [ud removePersistentDomainForName:suite]; }
    return 0;
} }
