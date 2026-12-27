#import <Foundation/Foundation.h>

/// Own and call on the main thread. All handlers run on the main thread.
/// A successful launch is not a successful handshake; wait for ncode/ready.
/// ncode/closed ends a launch generation. UI should discard its IDs and pending prompts.
typedef void (^NCReply)(NSDictionary *result, NSError *error);
@interface NCodeEngine : NSObject
@property(nonatomic,copy) void (^eventHandler)(NSDictionary *message);
@property(nonatomic,copy) void (^errorHandler)(NSString *message);
@property(nonatomic,readonly,getter=isReady) BOOL ready;
+ (NSString *)discoverCodex;
- (BOOL)launchAtPath:(NSString *)path error:(NSError **)error;
- (void)request:(NSString *)method params:(NSDictionary *)params completion:(NCReply)completion;
- (void)notify:(NSString *)method params:(NSDictionary *)params;
- (void)respondToRequest:(id)requestID result:(NSDictionary *)result;
- (void)rejectRequest:(id)requestID reason:(NSString *)reason;
- (void)stop;
@end
