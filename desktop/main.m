#import <Cocoa/Cocoa.h>
#import <WebKit/WebKit.h>
@interface Host:NSObject<NSApplicationDelegate,WKScriptMessageHandler,WKNavigationDelegate>
@property(strong) NSWindow *window;
@property(strong) WKWebView *view;
@property(strong) NSTask *task;
@property(strong) NSFileHandle *writer;
@end
@implementation Host
- (BOOL)applicationShouldTerminateAfterLastWindowClosed:(NSApplication*)app{return YES;}
- (void)applicationWillTerminate:(NSNotification*)n{if(self.task.running)[self.task terminate];}
- (void)webView:(WKWebView*)v decidePolicyForNavigationAction:(WKNavigationAction*)a decisionHandler:(void(^)(WKNavigationActionPolicy))done{
 done([a.request.URL.absoluteString isEqual:@"about:blank"]?WKNavigationActionPolicyAllow:WKNavigationActionPolicyCancel);
}
- (void)applicationDidFinishLaunching:(NSNotification*)n{
 [NSApp activateIgnoringOtherApps:YES];
 NSOpenPanel *p=[NSOpenPanel openPanel];
 p.message=@"Выбери bin/codex из распакованного NCode Legacy";
 if([p runModal]!=NSModalResponseOK){[NSApp terminate:nil];return;}
 NSString *cli=p.URL.path;
 p=[NSOpenPanel openPanel];p.canChooseDirectories=YES;p.canChooseFiles=NO;
 p.message=@"Выбери папку проекта";
 if([p runModal]!=NSModalResponseOK){[NSApp terminate:nil];return;}
 NSString *cwd=p.URL.path;
 WKWebViewConfiguration *config=[WKWebViewConfiguration new];
 [config.userContentController addScriptMessageHandler:self name:@"codex"];
 NSRect frame=NSMakeRect(0,0,1000,680);
 self.window=[[NSWindow alloc]initWithContentRect:frame styleMask:15 backing:NSBackingStoreBuffered defer:NO];
 self.window.releasedWhenClosed=NO;self.window.minSize=NSMakeSize(600,420);
 self.window.title=[@"NCode — " stringByAppendingString:cwd.lastPathComponent];
 self.view=[[WKWebView alloc]initWithFrame:frame configuration:config];self.view.navigationDelegate=self;
 self.window.contentView=self.view;[self.window center];[self.window makeKeyAndOrderFront:nil];
 NSMenu *bar=[NSMenu new];NSApp.mainMenu=bar;
 for(NSString *title in @[@"NCode",@"Правка"]){
 NSMenu *m=[NSMenu new];m.title=title;[bar addItemWithTitle:title action:nil keyEquivalent:@""].submenu=m;
 if([title isEqual:@"NCode"])[m addItemWithTitle:@"Завершить NCode" action:@selector(terminate:) keyEquivalent:@"q"];
 else for(NSArray *a in @[@[@"Копировать",@"copy:",@"c"],@[@"Вставить",@"paste:",@"v"],@[@"Вырезать",@"cut:",@"x"],@[@"Выбрать всё",@"selectAll:",@"a"],@[@"Отменить",@"undo:",@"z"]])
 [m addItemWithTitle:a[0] action:NSSelectorFromString(a[1]) keyEquivalent:a[2]];
 }
 NSTask *t=[NSTask new];self.task=t;t.launchPath=cli;t.arguments=@[@"app-server"];t.currentDirectoryPath=cwd;
 NSMutableDictionary *env=[NSProcessInfo.processInfo.environment mutableCopy];
 env[@"PATH"]=[NSString stringWithFormat:@"%@/codex-path:/usr/local/bin:%@",cli.stringByDeletingLastPathComponent.stringByDeletingLastPathComponent,env[@"PATH"]];t.environment=env;
 NSPipe *inPipe=[NSPipe pipe],*outPipe=[NSPipe pipe];t.standardInput=inPipe;t.standardOutput=outPipe;self.writer=inPipe.fileHandleForWriting;
 NSError *err=nil;if(![t launchAndReturnError:&err]){[NSApp presentError:err];[NSApp terminate:nil];return;}
 dispatch_async(dispatch_get_global_queue(0,0),^{
 NSMutableData *buf=[NSMutableData data];
 while(YES){@autoreleasepool{
 NSData *chunk=outPipe.fileHandleForReading.availableData;if(!chunk.length)break;
 [buf appendData:chunk];
 while(buf.length){const char *base=buf.bytes,*end=memchr(base,10,buf.length);if(!end)break;
 NSUInteger len=end-base;NSData *line=[buf subdataWithRange:NSMakeRange(0,len)];[buf replaceBytesInRange:NSMakeRange(0,len+1) withBytes:NULL length:0];
 if(![NSJSONSerialization JSONObjectWithData:line options:0 error:nil])continue;
 NSString *js=[NSString stringWithFormat:@"receive(JSON.parse(decodeURIComponent(escape(atob('%@')))))",[line base64EncodedStringWithOptions:0]];
 dispatch_async(dispatch_get_main_queue(),^{[self.view evaluateJavaScript:js completionHandler:nil];});
 }
 }}
 dispatch_async(dispatch_get_main_queue(),^{[self.view evaluateJavaScript:@"offline()" completionHandler:nil];});
 });
 NSString *html=[NSString stringWithContentsOfFile:[NSBundle.mainBundle pathForResource:@"NCode" ofType:@"html"] encoding:NSUTF8StringEncoding error:nil];
 [self.view loadHTMLString:html baseURL:nil];
}
- (void)userContentController:(WKUserContentController*)u didReceiveScriptMessage:(WKScriptMessage*)msg{
 if(!msg.frameInfo.mainFrame||![msg.body isKindOfClass:NSDictionary.class])return;
 NSMutableData *d=[[NSJSONSerialization dataWithJSONObject:msg.body options:0 error:nil] mutableCopy];[d appendBytes:"\n" length:1];
 @try{[self.writer writeData:d];}@catch(NSException *ex){[self.view evaluateJavaScript:@"offline()" completionHandler:nil];}
}
@end
int main(){@autoreleasepool{NSApplication *app=NSApplication.sharedApplication;Host *host=[Host new];app.delegate=host;[app setActivationPolicy:NSApplicationActivationPolicyRegular];[app run];[host self];}return 0;}
