#import <Foundation/Foundation.h>
@interface NCodeHistory : NSObject
@property(readonly,nullable) NSError *loadError;
- (instancetype)initWithDirectory:(NSURL *)directory;
- (NSArray<NSDictionary *> *)sessionsMatching:(NSString *)query;
- (NSArray<NSDictionary *> *)groupsMatching:(NSString *)query language:(NSString *)language;
- (NSDictionary *)sessionForID:(NSString *)identifier;
- (BOOL)upsertSession:(NSDictionary *)session error:(NSError **)error;
- (BOOL)upsertSessions:(NSArray<NSDictionary *> *)sessions error:(NSError **)error;
- (BOOL)renameSession:(NSString *)identifier title:(NSString *)title error:(NSError **)error;
@end
