#import "NCodeHistory.h"
#import <math.h>
static NSString *String(id x) { return [x isKindOfClass:NSString.class] ? x : @""; }
static NSError *HistoryError(NSString *why) { return [NSError errorWithDomain:@"NCode.History" code:1 userInfo:@{NSLocalizedDescriptionKey:why}]; }
static BOOL Fail(NSError **out, NSError *why) { if (out) *out=why; return NO; }
static NSString *Trim(NSString *s) { return [s stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet]; }
static NSDictionary *Clean(NSDictionary *d, NSDictionary *old) {
    if (![d isKindOfClass:NSDictionary.class]) return nil;
    NSString *sid=String(d[@"id"]); if (!Trim(sid).length || sid.length>512) return nil;
    NSString *title=Trim(String(d[@"title"] ?: old[@"title"]));
    if(title.length>512) title=[title substringWithRange:[title rangeOfComposedCharacterSequencesForRange:NSMakeRange(0,512)]];
    id input=d[@"messages"] ?: old[@"messages"] ?: @[];
    if (![input isKindOfClass:NSArray.class]) return nil;
    NSMutableArray *msgs=[NSMutableArray new];
    for(id m in input) {
        if (![m isKindOfClass:NSDictionary.class] || ![m[@"text"] isKindOfClass:NSString.class]) return nil;
        [msgs addObject:@{@"role":String(m[@"role"]),@"text":String(m[@"text"]),@"itemId":String(m[@"itemId"]),@"type":String(m[@"type"])}];
    }
    id ts=d[@"updatedAt"] ?: @(NSDate.date.timeIntervalSince1970);
    if (![ts isKindOfClass:NSNumber.class] || !isfinite([ts doubleValue]) || [ts doubleValue]<0 || [ts doubleValue]>253402300799.0) return nil;
    return @{@"id":sid,@"title":title.length?title:sid,@"cwd":String(d[@"cwd"] ?: old[@"cwd"]),@"updatedAt":ts,@"messages":[msgs copy]};
}
@implementation NCodeHistory {
    NSURL *_dir, *_file;
    NSMutableDictionary *_sessions;
    NSError *_loadError;
}
- (NSError *)loadError {return _loadError;}
- (instancetype)init {
    NSURL *base=[[NSFileManager defaultManager] URLsForDirectory:NSApplicationSupportDirectory inDomains:NSUserDomainMask].firstObject;
    return [self initWithDirectory:[base URLByAppendingPathComponent:@"Codex NCode" isDirectory:YES]];
}
- (instancetype)initWithDirectory:(NSURL *)directory {
    if ((self=[super init])) {
        _dir=[directory copy]; _file=[directory URLByAppendingPathComponent:@"history-v1.json"]; _sessions=[NSMutableDictionary new];
        NSError *e=nil; NSData *data=[NSData dataWithContentsOfURL:_file options:0 error:&e];
        if (!data) { if (!(e.code==NSFileReadNoSuchFileError && [e.domain isEqual:NSCocoaErrorDomain])) _loadError=e; return self; }
        NSDictionary *rows=[NSJSONSerialization JSONObjectWithData:data options:0 error:&e];
        if (![rows isKindOfClass:NSDictionary.class] || ![rows[@"version"] isEqual:@1] || ![rows[@"sessions"] isKindOfClass:NSArray.class]) _loadError=e ?: HistoryError(@"Invalid history format. Original file was not changed.");
        else for (id row in rows[@"sessions"]) { NSDictionary *r=Clean(row,nil); if (!r || _sessions[r[@"id"]]) { _loadError=HistoryError(@"Invalid history record. Original file was not changed."); break; } _sessions[r[@"id"]]=r; }
    }
    return self;
}
- (NSDictionary *)sessionForID:(NSString *)identifier { return identifier ? _sessions[identifier] : nil; }
- (NSArray *)sessionsMatching:(NSString *)query {
    NSString *q=Trim(query ?: @""); NSMutableArray *hits=[NSMutableArray new];
    for(NSDictionary *s in _sessions.allValues) {
        BOOL hit=!q.length || [s[@"title"] localizedCaseInsensitiveContainsString:q] || [s[@"cwd"] localizedCaseInsensitiveContainsString:q];
        if(!hit) for (NSDictionary *m in s[@"messages"]) if ([m[@"text"] localizedCaseInsensitiveContainsString:q]) { hit=YES; break; }
        if(hit) [hits addObject:s];
    }
    return [hits sortedArrayUsingComparator:^NSComparisonResult(NSDictionary *a, NSDictionary *b){
        NSComparisonResult t=[b[@"updatedAt"] compare:a[@"updatedAt"]]; return t==NSOrderedSame ? [a[@"id"] compare:b[@"id"]] : t;
    }];
}
- (NSArray *)groupsMatching:(NSString *)query language:(NSString *)language {
    NSDateFormatter *f=[NSDateFormatter new]; f.locale=[NSLocale localeWithLocaleIdentifier:[language isEqual:@"en"]?@"en_US":@"ru_RU"];
    f.dateStyle=NSDateFormatterLongStyle; NSMutableArray *g=[NSMutableArray new]; NSMutableArray *group=nil; NSString *last=nil;
    for(NSDictionary *s in [self sessionsMatching:query]) {
        NSDate *d=[NSDate dateWithTimeIntervalSince1970:[s[@"updatedAt"] doubleValue]]; NSString *name=[f stringFromDate:d];
        if(![last isEqual:name]) {group=[NSMutableArray new]; [g addObject:@{@"title":name,@"sessions":group}]; last=name;} [group addObject:s];
    }
    return g;
}
- (BOOL)upsertSession:(NSDictionary *)session error:(NSError **)error {
    if (![session isKindOfClass:NSDictionary.class]) return Fail(error,HistoryError(@"Invalid session."));
    return [self upsertSessions:@[session] error:error];
}
- (BOOL)upsertSessions:(NSArray *)sessions error:(NSError **)error {
    if (_loadError) return Fail(error,_loadError);
    NSMutableDictionary *next=[_sessions mutableCopy]; BOOL changed=NO;
    for (id session in sessions) {
        if (![session isKindOfClass:NSDictionary.class]) return Fail(error,HistoryError(@"Invalid session."));
        NSDictionary *old=next[String(session[@"id"])], *r=Clean(session,old);
        if (!r) return Fail(error,HistoryError(@"Invalid session fields."));
        if (![old isEqual:r]) { next[r[@"id"]]=r; changed=YES; }
    }
    if (!changed) return YES;
    NSData *data=[NSJSONSerialization dataWithJSONObject:@{@"version":@1,@"sessions":next.allValues} options:0 error:error];
    if(!data) return NO;
    if(![NSFileManager.defaultManager createDirectoryAtURL:_dir withIntermediateDirectories:YES attributes:@{NSFilePosixPermissions:@0700} error:error]) return NO;
    if(![data writeToURL:_file options:NSDataWritingAtomic error:error]) return NO;
    _sessions=next; return [NSFileManager.defaultManager setAttributes:@{NSFilePosixPermissions:@0600} ofItemAtPath:_file.path error:error];
}
- (BOOL)renameSession:(NSString *)identifier title:(NSString *)title error:(NSError **)error {
    if(![self sessionForID:identifier] || !Trim(String(title)).length) return Fail(error,HistoryError(@"Session or title is missing."));
    return [self upsertSession:@{@"id":identifier,@"title":title} error:error];
}
@end
