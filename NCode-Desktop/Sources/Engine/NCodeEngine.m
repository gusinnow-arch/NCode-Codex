#import "NCodeEngine.h"
#import <dispatch/dispatch.h>
#import <sys/stat.h>
#import <fcntl.h>
#import <signal.h>
#import <unistd.h>
#import <errno.h>
#import <string.h>

static NSString *const NCErrorDomain = @"NCodeEngine";
static NSError *NCError(NSInteger c, NSString *s) { return [NSError errorWithDomain:NCErrorDomain code:c userInfo:@{NSLocalizedDescriptionKey:s ?: @"Codex error"}]; }
static BOOL NCRunnable(NSString *p) {
    struct stat s; return p.isAbsolutePath && stat(p.fileSystemRepresentation,&s)==0 && S_ISREG(s.st_mode) && access(p.fileSystemRepresentation,X_OK)==0;
}
static BOOL NCID(id x) { return [x isKindOfClass:NSString.class] || [x isKindOfClass:NSNumber.class]; }
static const NSUInteger NCMaxLine = 32 * 1024 * 1024;
@interface NCodeEngine () {
    NSTask *_task; NSFileHandle *_input, *_output, *_diagnostic;
    NSString *_lastDiagnostic; NSMutableData *_line; NSMutableDictionary *_pending; NSMutableSet *_serverIDs;
    NSUInteger _serial, _generation; BOOL _ready; dispatch_queue_t _writer;
}
@end
@implementation NCodeEngine
@synthesize ready = _ready;
+ (NSString *)discoverCodex {
    // Never use shell lookup, search current directory, or source a user's shell configuration.
    NSMutableArray *ps=[NSMutableArray arrayWithArray:@[@"~/Applications/NCode-Codex/commands/codex",@"~/Applications/NCode-Codex/bin/codex",@"~/.local/bin/codex",@"~/bin/codex",@"~/.cargo/bin/codex",@"/usr/local/bin/codex",@"/opt/homebrew/bin/codex",@"/opt/local/bin/codex"]];
    for (NSString *d in [NSProcessInfo.processInfo.environment[@"PATH"] componentsSeparatedByString:@":"]) if (d.isAbsolutePath) [ps addObject:[d stringByAppendingPathComponent:@"codex"]];
    for (NSString *p in ps) { NSString *e=p.stringByExpandingTildeInPath; if(NCRunnable(e))return e; }
    return nil;
}
- (void)event:(NSString *)method params:(NSDictionary *)params { if(self.eventHandler)self.eventHandler(@{@"method":method,@"params":params ?: @{}}); }
- (BOOL)launchAtPath:(NSString *)path error:(NSError **)error {
    NSAssert(NSThread.isMainThread,@"Main thread required"); [self stop];
    NSString *p=path.stringByExpandingTildeInPath;
    if(!NCRunnable(p)){if(error)*error=NCError(1,@"Codex CLI: executable not found or not executable. Select its full path.");return NO;}
    NSTask *task=[[NSTask alloc]init]; task.launchPath=p; task.currentDirectoryPath=NSHomeDirectory(); task.arguments=@[@"app-server"];
    NSPipe *in=[NSPipe pipe], *out=[NSPipe pipe], *err=[NSPipe pipe]; task.standardInput=in; task.standardOutput=out; task.standardError=err;
    _input=in.fileHandleForWriting; _output=out.fileHandleForReading; _diagnostic=err.fileHandleForReading;
    // A closed subprocess pipe must not kill the GUI via SIGPIPE.
    if(fcntl(_input.fileDescriptor,F_SETNOSIGPIPE,1)<0){if(error)*error=NCError(errno,@"Cannot configure Codex input pipe");_input=nil;_output=nil;_diagnostic=nil;return NO;}
    _lastDiagnostic=nil; _line=[NSMutableData data]; _pending=[NSMutableDictionary dictionary]; _serverIDs=[NSMutableSet set]; _writer=dispatch_queue_create("NCode.Engine.writer",DISPATCH_QUEUE_SERIAL); _task=task; NSUInteger gen=++_generation;
    __weak typeof(self) weakSelf=self;
    task.terminationHandler=^(NSTask *terminated){dispatch_async(dispatch_get_main_queue(),^{
        NCodeEngine *me=weakSelf; if(!me||me->_generation!=gen)return;
        // Drain stdout through EOF before reporting exit. A stray inherited descriptor must not hold UI open.
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW,NSEC_PER_SEC),dispatch_get_main_queue(),^{NCodeEngine *e=weakSelf;if(e&&e->_generation==gen)[e finish:[NSString stringWithFormat:@"Codex exited (%d)",terminated.terminationStatus] report:YES];});
    });};
    NSError *launch=nil; if(![task launchAndReturnError:&launch]){[self finish:@"Codex launch failed" report:NO];if(error)*error=launch;return NO;}
    NSNotificationCenter *c=NSNotificationCenter.defaultCenter;
    [c addObserver:self selector:@selector(received:) name:NSFileHandleReadCompletionNotification object:_output];
    [c addObserver:self selector:@selector(received:) name:NSFileHandleReadCompletionNotification object:_diagnostic];
    NSArray *modes=@[NSRunLoopCommonModes]; [_output readInBackgroundAndNotifyForModes:modes]; [_diagnostic readInBackgroundAndNotifyForModes:modes];
    [self request:@"initialize" params:@{@"clientInfo":@{@"name":@"ncode_desktop",@"title":@"Codex NCode",@"version":@"1.0"},@"capabilities":@{@"experimentalApi":@NO}} completion:^(NSDictionary *result,NSError *e){
        NCodeEngine *me=weakSelf;if(!me||me->_generation!=gen)return;
        if(e){[me finish:e.localizedDescription report:YES];return;}
        [me notify:@"initialized" params:nil];me->_ready=YES;[me event:@"ncode/ready" params:result];
    }];
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW,15*NSEC_PER_SEC),dispatch_get_main_queue(),^{NCodeEngine *me=weakSelf;if(me&&me->_generation==gen&&!me->_ready)[me finish:@"No Codex app-server handshake after 15 seconds. Check CLI version, architecture and macOS compatibility." report:YES];});
    return YES;
}
- (void)received:(NSNotification *)n {
    NSFileHandle *h=n.object; BOOL isOut=(h==_output); if(!isOut && h!=_diagnostic)return;
    NSData *d=n.userInfo[NSFileHandleNotificationDataItem];
    if(!d.length){ if(isOut){NSString *reason=_task.isRunning ? @"Codex closed its output stream" : [NSString stringWithFormat:@"Codex exited (%d)",_task.terminationStatus];[self finish:reason report:YES];}return; }
    if(isOut){const unsigned char *p=d.bytes;NSUInteger cursor=0;
        while(cursor<d.length){const unsigned char *lf=memchr(p+cursor,'\n',d.length-cursor);NSUInteger len=lf?(NSUInteger)(lf-(p+cursor)):d.length-cursor;
            if(_line.length+len>NCMaxLine){[self finish:@"Codex protocol frame exceeds 32 MiB" report:YES];return;}
            [_line appendBytes:p+cursor length:len];cursor+=len;if(!lf)break;cursor++;
            if(_line.length){NSError *err=nil;id obj=[NSJSONSerialization JSONObjectWithData:_line options:0 error:&err]; [_line setLength:0];
                if(![obj isKindOfClass:NSDictionary.class]){[self finish:@"Invalid JSON from Codex app-server" report:YES];return;}
                [self route:obj]; if(h!=_output)return; }
        }
    } else { NSString *s=[[NSString alloc]initWithData:d encoding:NSUTF8StringEncoding];if(s.length){
        // Do not surface raw stderr; CLI diagnostics can contain tokens, private paths or input text.
        NSString *v=s.lowercaseString; NSString *category=nil;
        if([v containsString:@"dyld"]||[v containsString:@"library not loaded"]||[v containsString:@"symbol not found"])category=@"Required macOS library or symbol unavailable";
        else if([v containsString:@"bad cpu type"]||[v containsString:@"exec format"])category=@"Executable architecture mismatch";
        else if([v containsString:@"permission denied"])category=@"OS permission denied";
        else if([v containsString:@"sandbox"])category=@"Codex reported a sandbox diagnostic";
        else if([v containsString:@"unauthorized"]||[v containsString:@"not logged in"])category=@"Codex requires authentication";
        else if([v containsString:@"panic"]||[v containsString:@"fatal"])category=@"Codex reported a fatal error";
        if(category)_lastDiagnostic=category; [self event:@"ncode/stderr" params:@{@"text":category?:@"Codex wrote a diagnostic"}];
    } }
    if(h==_output || h==_diagnostic) [h readInBackgroundAndNotifyForModes:@[NSRunLoopCommonModes]];
}
- (void)route:(NSDictionary *)m {
    NSString *method=m[@"method"]; id rid=m[@"id"];
    if([method isKindOfClass:NSString.class]){
        if(!rid && [method isEqual:@"serverRequest/resolved"] && [m[@"params"] isKindOfClass:NSDictionary.class]){
            id obsolete=m[@"params"][@"requestId"];if(NCID(obsolete))[_serverIDs removeObject:obsolete];
        }
        if(rid){if(!NCID(rid))return;
            if([_serverIDs containsObject:rid]){[self finish:@"Duplicate server request ID" report:YES];return;}
            [_serverIDs addObject:rid];
            // Fail closed on new authentication, permission or tool requests unsupported by this client.
            if(![@[@"item/commandExecution/requestApproval",@"item/fileChange/requestApproval"] containsObject:method] || !self.eventHandler){[self rejectRequest:rid reason:@"This client does not support this interaction"];[self event:@"ncode/unsupported" params:@{@"method":method}];return;}
        }
        if(self.eventHandler)self.eventHandler(m);return;
    }
    if(!NCID(rid))return; NCReply callback=_pending[rid];if(!callback)return;[_pending removeObjectForKey:rid];
    NSDictionary *err=m[@"error"], *r=m[@"result"];
    if([err isKindOfClass:NSDictionary.class]){callback(nil,NCError([err[@"code"] respondsToSelector:@selector(integerValue)]?[err[@"code"] integerValue]:-1,[err[@"message"] isKindOfClass:NSString.class]?err[@"message"]:@"Codex rejected the request"));}
    else if([r isKindOfClass:NSDictionary.class])callback(r,nil);
    else callback(nil,NCError(-2,@"Malformed Codex response"));
}
- (void)send:(NSDictionary *)packet {
    if(!_task)return; NSError *err=nil; NSData *json=[NSJSONSerialization dataWithJSONObject:packet options:0 error:&err];if(!json){[self finish:err.localizedDescription report:YES];return;}
    NSMutableData *data=[json mutableCopy];[data appendBytes:"\n" length:1]; NSFileHandle *input=_input; NSUInteger gen=_generation; __weak typeof(self) weakSelf=self;
    dispatch_async(_writer,^{@autoreleasepool { @try{[input writeData:data];} @catch(NSException *ex){dispatch_async(dispatch_get_main_queue(),^{NCodeEngine *me=weakSelf;if(me&&me->_generation==gen)[me finish:ex.reason report:YES];});} }});
}
- (void)request:(NSString *)method params:(NSDictionary *)params completion:(NCReply)completion {
    NSAssert(NSThread.isMainThread,@"Main thread required");
    if(!_task || (!_ready && ![method isEqual:@"initialize"])) {if(completion)completion(nil,NCError(2,@"Codex is not ready"));return;}
    NSNumber *rid=@(++_serial);if(completion)_pending[rid]=[completion copy];[self send:@{@"id":rid,@"method":method,@"params":params?:@{}}];
}
- (void)notify:(NSString *)method params:(NSDictionary *)params { [self send:params?@{@"method":method,@"params":params}:@{@"method":method}]; }
- (void)respondToRequest:(id)rid result:(NSDictionary *)result {
    if(!rid || ![_serverIDs containsObject:rid])return;
    if(![@[@"accept",@"decline",@"cancel"] containsObject:result[@"decision"]?:@""] || result.count!=1){[self rejectRequest:rid reason:@"Unsupported decision"];return;}
    [_serverIDs removeObject:rid]; [self send:@{@"id":rid,@"result":result}];
}
- (void)rejectRequest:(id)rid reason:(NSString *)reason {
    if(!rid||![_serverIDs containsObject:rid])return;[_serverIDs removeObject:rid];[self send:@{@"id":rid,@"error":@{@"code":@(-32601),@"message":reason?:@"Unknown request"}}];
}
- (void)finish:(NSString *)reason report:(BOOL)report {
    NSTask *t=_task;if(!t)return;if(report&&_lastDiagnostic.length)reason=[NSString stringWithFormat:@"%@ (%@)",reason,_lastDiagnostic];_lastDiagnostic=nil;_task=nil;++_generation;_ready=NO;
    NSNotificationCenter *nc=NSNotificationCenter.defaultCenter;if(_output)[nc removeObserver:self name:nil object:_output];if(_diagnostic)[nc removeObserver:self name:nil object:_diagnostic];
    _output=nil;_diagnostic=nil;_line=nil; [_serverIDs removeAllObjects]; NSFileHandle *input=_input; _input=nil;
    if(_writer)dispatch_async(_writer,^{@try{[input closeFile];}@catch(NSException *ignored){}});
    t.terminationHandler=nil; if(t.running){[t terminate];dispatch_after(dispatch_time(DISPATCH_TIME_NOW,2*NSEC_PER_SEC),dispatch_get_main_queue(),^{if(t.running)kill(t.processIdentifier,SIGKILL);});}
    NSArray *pending=_pending.allValues;_pending=nil; NSError *e=NCError(3,reason); for(NCReply cb in pending)cb(nil,e);
    if(report&&self.errorHandler)self.errorHandler(reason); [self event:@"ncode/closed" params:@{@"reason":reason?:@""}];
}
- (void)stop { [self finish:@"Stopped" report:NO]; }
- (void)dealloc { [NSNotificationCenter.defaultCenter removeObserver:self]; if(_task.running)[_task terminate]; }
@end
