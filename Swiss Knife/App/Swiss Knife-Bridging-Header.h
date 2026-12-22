





#ifndef SwissKnife_Bridging_Header_h
#define SwissKnife_Bridging_Header_h

@import UIKit;
#import <Foundation/Foundation.h>
#import <CoreFoundation/CoreFoundation.h>
#import <zlib.h>

typedef struct CF_BRIDGED_TYPE(id) __SecTask *SecTaskRef;

SecTaskRef _Nullable SecTaskCreateFromSelf(CFAllocatorRef _Nullable allocator) CF_RETURNS_RETAINED;

CFTypeRef _Nullable SecTaskCopyValueForEntitlement(SecTaskRef _Nonnull task, CFStringRef _Nonnull entitlement, CFErrorRef _Nullable * _Nullable error) CF_RETURNS_RETAINED;



#import "darksword.h"
#import "offsets.h"
#import "utils.h"
#import "vnode.h"
#import "apfs.h"
#import "vfs.h"
#import "sbx.h"
#import "rc.h"
#import "RemoteCall.h"
#import "decrypt.h"
#import "persistence.h"
#import "ota.h"
#import "screentime.h"
#import "IconServices.h"
#import "EscapeEngine.h"
#import "vm_unaligned_copy_switch_race.h"
#import "grant_full_disk_access.h"
#import "worse_query.h"
#import "pathleak.h"
#import "BQCore.h"
#import "../Exploits/Hotd0g/Hotd0gShim.h"
#import "../Exploits/KFD/KFDEngineBridge.h"
#import "../Exploits/Dopamine/DopamineBridge.h"
#import "../Exploits/BookRestore/BookRestoreBridge.h"
#import "../Features/ForceDuo/FDEngine.h"
#import "../Features/ForceDuo/FDSandbox.h"



@import AirliftFFI;
#import "GrappaHelper.h"
#import "SparseRestoreBridge.h"



// Sends a malformed legacy XPC message to a launchd service, crashing it so
// launchd respawns a fresh instance (helpers.m in Exploits/MacDirtyCow).
void xpc_crasher(char *service_name);

long findcachedataoff(const char *mgkey);
void SwissKnifeClearIconCache(void);

@interface UIDevice (Private)
+ (BOOL)_hasHomeButton;
@end

void test(NSString *path);



NS_ASSUME_NONNULL_BEGIN

@interface VarCleanBridge : NSObject

+ (NSDictionary *)loadRulesNamed:(NSString *)resourceName
                         inBundle:(NSBundle *)bundle
                            error:(NSError * _Nullable * _Nullable)error;

+ (BOOL)probePathExists:(NSString *)path
            isDirectory:(BOOL *)isDirectory
              isSymlink:(BOOL *)isSymlink;

@end

NS_ASSUME_NONNULL_END

#endif
