#import <AppKit/AppKit.h>
#import "../../Sources/Storage/NCodeHistory.h"
#import "../../Sources/Storage/NCodeSettings.h"
#import "../../Sources/Storage/NCodeMarkdown.h"

#define CHECK(...) do { if(!(__VA_ARGS__)){NSLog(@"Failed: %s (%d)",#__VA_ARGS__,__LINE__);return 1;} } while(0)
int main(void) {
    @autoreleasepool {
        [NSApplication sharedApplication];
        NSString *uuid=NSUUID.UUID.UUIDString;
        NSURL *temp=[[NSURL fileURLWithPath:NSTemporaryDirectory() isDirectory:YES] URLByAppendingPathComponent:uuid isDirectory:YES];
        NCodeHistory *h=[[NCodeHistory alloc] initWithDirectory:temp];
        NSError *e=nil; NSString *sid=@"thread/provided-by-backend"; // Stored as data, not a local path.
        NSDictionary *s=@{@"id":sid,@"title":@"Работа",@"updatedAt":@1700000000,@"cwd":@"/test",@"authToken":@"OMIT_THIS",@"messages":@[@{@"role":@"assistant",@"text":@"Фрагмент",@"itemId":@"i1",@"type":@"message",@"debug":@"OMIT_THIS"}]};
        CHECK(h.loadError==nil);
        CHECK([h upsertSession:s error:&e]);
        CHECK([[h sessionsMatching:@"рагме"] count]==1);
        CHECK([h upsertSessions:@[s,s] error:&e]);
        CHECK(![h upsertSessions:@[@{@"id":@"valid"},@{@"title":@"missing id"}] error:&e]);
        CHECK([h sessionForID:@"valid"]==nil);
        CHECK([[h groupsMatching:@"" language:@"ru"] count]==1);
        CHECK([h renameSession:sid title:@" Новое название  " error:&e]);
        h=[[NCodeHistory alloc] initWithDirectory:temp];
        CHECK([[[h sessionForID:sid] objectForKey:@"title"] isEqual:@"Новое название"]);
        CHECK([[[[h sessionForID:sid][@"messages"] firstObject] objectForKey:@"itemId"] isEqual:@"i1"]);
        NSURL *file=[temp URLByAppendingPathComponent:@"history-v1.json"];
        NSString *str=[NSString stringWithContentsOfURL:file encoding:NSUTF8StringEncoding error:&e];
        CHECK(str && ![str containsString:@"OMIT_THIS"]);
        CHECK(![h renameSession:@"nonexistent" title:@"X" error:&e] && e!=nil);
        CHECK([@"bad json" writeToURL:file atomically:YES encoding:NSUTF8StringEncoding error:&e]);
        h=[[NCodeHistory alloc] initWithDirectory:temp];
        CHECK(h.loadError!=nil && ![h upsertSession:s error:&e]);
        CHECK([[NSString stringWithContentsOfURL:file encoding:NSUTF8StringEncoding error:&e] isEqual:@"bad json"]);
        NSUserDefaults *ud=[[NSUserDefaults alloc] initWithSuiteName:uuid];
        NCodeSettings *settings=[[NCodeSettings alloc] initWithDefaults:ud];
        CHECK(settings.modelID.length==0);
        CHECK([settings.language isEqual:@"ru"] && [settings.theme isEqual:@"dark"]);
        settings.theme=@"light"; settings.language=@"en"; settings.fontSize=100; settings.cliPath=@"/some path/codex"; settings.defaultFolder=@"/project"; settings.modelID=@"available/test-model";
        settings=[[NCodeSettings alloc] initWithDefaults:ud];
        CHECK([settings.language isEqual:@"en"] && [settings.theme isEqual:@"light"] && settings.fontSize==32 && [settings.cliPath isEqual:@"/some path/codex"] && [settings.defaultFolder isEqual:@"/project"]);
        CHECK([settings.modelID isEqual:@"available/test-model"]);
        settings.modelID=@"";
        CHECK([[[[NCodeSettings alloc] initWithDefaults:ud] modelID] isEqual:@""]);
        NSString *md=@"## Hello\n**bold** and `literal`\n````objc\n```\nreturn 1;\n````\n~~~text\nunclosed";
        NSArray *blocks=[NCodeMarkdown codeBlocksInText:md];
        CHECK(blocks.count==2 && [blocks[0][@"code"] isEqual:@"```\nreturn 1;\n"] && [blocks[1][@"code"] isEqual:@"unclosed"]);
        NSAttributedString *r=[NCodeMarkdown renderText:md fontSize:15 dark:YES]; CHECK([r.string hasPrefix:@"Hello\nbold and literal\n"]);
        NSAttributedString *diff=[NCodeMarkdown renderDiff:@"+ foo\n- bar\n" fontSize:15 dark:NO];
        CHECK(![[diff attribute:NSForegroundColorAttributeName atIndex:0 effectiveRange:NULL] isEqual:[diff attribute:NSForegroundColorAttributeName atIndex:6 effectiveRange:NULL]]);
        [ud removePersistentDomainForName:uuid];
        CHECK([NSFileManager.defaultManager removeItemAtURL:temp error:&e]);
        NSLog(@"PASS history, settings, Markdown fences, diff colors"); return 0;
    }
}
