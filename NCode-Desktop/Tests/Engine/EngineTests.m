#import <Foundation/Foundation.h>
#import "../../Sources/Engine/NCodeEngine.h"
#define CHECK(x) do { if(!(x)){ NSLog(@"FAIL %s:%d: %s", __FILE__,__LINE__,#x); exit(1); } }while(0)

int main(void){@autoreleasepool{
  NCodeEngine *engine=[NCodeEngine new]; NSError *err=nil;
  CHECK(![engine launchAtPath:@"/not/a/codex" error:&err]); CHECK(err!=nil);
  __block BOOL done=NO,closed=NO,protocolError=NO; __block int unsupported=0,approvals=0;
  NSMutableString *text=[NSMutableString string];
  engine.errorHandler=^(NSString *e){NSLog(@"ERROR %@",e);protocolError=YES;};
  engine.eventHandler=^(NSDictionary *msg){
    CHECK(NSThread.isMainThread); NSString *m=msg[@"method"];NSDictionary *p=msg[@"params"];
    if([m isEqual:@"ncode/ready"]){
      CHECK(engine.ready);[engine request:@"thread/start" params:@{@"cwd":@"/tmp"} completion:^(NSDictionary *r,NSError *e){
        CHECK(!e && [r[@"thread"][@"id"] isEqual:@"t1"]);
        [engine request:@"turn/start" params:@{@"threadId":@"t1",@"input":@[@{@"type":@"text",@"text":@"два\n$(echo shell) $HOME; «ё»"}]} completion:^(NSDictionary *r,NSError *e){CHECK(!e && [r[@"turn"][@"id"] isEqual:@"u1"]);}];
      }];
    }else if([m isEqual:@"item/agentMessage/delta"])[text appendString:p[@"delta"]];
    else if([m isEqual:@"ncode/unsupported"])unsupported++;
    else if([m hasSuffix:@"/requestApproval"]){approvals++;NSString *decision=[m containsString:@"commandExecution"]?@"decline":@"accept";[engine respondToRequest:msg[@"id"] result:@{@"decision":decision}];[engine respondToRequest:msg[@"id"] result:@{@"decision":decision}];}
    else if([m isEqual:@"turn/diff/updated"]){CHECK([p[@"diff"] isEqual:@"+ok"]);[engine request:@"turn/interrupt" params:@{@"threadId":@"t1",@"turnId":@"u1"} completion:^(NSDictionary *r,NSError *e){CHECK(!e);}];}
    else if([m isEqual:@"turn/completed"]){CHECK([p[@"turn"][@"status"] isEqual:@"interrupted"]);[engine request:@"thread/list" params:@{} completion:^(NSDictionary *r,NSError *e){CHECK(!e && [r[@"data"] count]==1);[engine request:@"thread/read" params:@{@"threadId":@"t1",@"includeTurns":@YES} completion:^(NSDictionary *r,NSError *e){CHECK(!e && r[@"thread"][@"turns"]);[engine request:@"thread/resume" params:@{@"threadId":@"t1"} completion:^(NSDictionary *r,NSError *e){CHECK(!e);[engine request:@"deliberately/invalid" params:@{} completion:^(NSDictionary *r,NSError *e){CHECK(!r && e.code==-32601);}];}];}];}];}
    else if([m isEqual:@"fixture/pass"])done=YES;
    else if([m isEqual:@"ncode/closed"])closed=YES;
  };
  NSString *p=[NSFileManager.defaultManager.currentDirectoryPath stringByAppendingPathComponent:@"Tests/Engine/fake-codex"];
  CHECK([engine launchAtPath:p error:&err]); NSDate *limit=[NSDate dateWithTimeIntervalSinceNow:20];
  while(!done&&!closed&&limit.timeIntervalSinceNow>0)[NSRunLoop.currentRunLoop runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.02]];
  CHECK(done && !protocolError && [text isEqual:@"тест"] && approvals==2 && unsupported==1);[engine stop];CHECK(closed && !engine.ready);engine.eventHandler=nil;
  puts("PASS native engine (launch, NDJSON, literal multiline, stream, deny/accept, unknown request, interrupt, history, resume, close)");return 0;
}}
