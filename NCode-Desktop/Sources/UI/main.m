#import <Cocoa/Cocoa.h>
#import "NCodeWindow.h"
@interface NCDelegate : NSObject <NSApplicationDelegate>
@property(strong) NCodeWindow *controller;
@end
@implementation NCDelegate
- (void)applicationDidFinishLaunching:(NSNotification *)n {
  NSMenu *bar = [NSMenu new];
  NSMenuItem *app = [NSMenuItem new];
  [bar addItem:app];
  app.submenu = [[NSMenu alloc] initWithTitle:@"Codex NCode"];
  [app.submenu addItemWithTitle:@"Quit Codex NCode" action:@selector(terminate:) keyEquivalent:@"q"];
  NSMenuItem *edit = [NSMenuItem new];
  edit.title = @"Edit";
  [bar addItem:edit];
  edit.submenu = [[NSMenu alloc] initWithTitle:@"Edit"];
  NSArray *titles = @[ @"Undo", @"Redo", @"Cut", @"Copy", @"Paste", @"Select All" ],
          *actions = @[ @"undo:", @"redo:", @"cut:", @"copy:", @"paste:", @"selectAll:" ],
          *keys = @[ @"z", @"Z", @"x", @"c", @"v", @"a" ];
  for (NSUInteger i = 0; i < titles.count; i++)
    [edit.submenu addItemWithTitle:titles[i] action:NSSelectorFromString(actions[i]) keyEquivalent:keys[i]];
  [NSApp setMainMenu:bar];
  self.controller = [NCodeWindow new];
  [self.controller showWindow:nil];
  if ([NSProcessInfo.processInfo.arguments containsObject:@"--ui-smoke"]) {
    BOOL ok = [self.controller smoke];
    fprintf(stderr, "NCode UI smoke: %s\n", ok ? "PASS" : "FAIL");
    exit(ok ? 0 : 1);
  }
  [NSApp activateIgnoringOtherApps:YES];
}
- (BOOL)applicationShouldTerminateAfterLastWindowClosed:(NSApplication *)app {
  return YES;
}
- (void)applicationWillTerminate:(NSNotification *)n {
  [self.controller shutdown];
}
@end
int main(int argc, const char *argv[]) {
  @autoreleasepool {
    [NSApplication sharedApplication];
    [NSApp setActivationPolicy:NSApplicationActivationPolicyRegular];
    static NCDelegate *d;
    d = [NCDelegate new];
    NSApp.delegate = d;
    [NSApp run];
    (void)d;
  }
  return 0;
}
