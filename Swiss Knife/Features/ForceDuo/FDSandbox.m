//
//  FDSandbox.m
//  Swiss Knife — Force Duo integration
//
//  Bridges FDEngine to the sandbox-escape primitives Swiss Knife already bundles:
//    - worse_query  (Exploits/WorseQuery/worse_query.{h,m}) by Taj C (forcequit), GPL-3.0
//    - hotd0g       (Exploits/Hotd0g/Hotd0gShim.{h,m})      by Simon Münch (lostfnm), GPL-3.0
//  plus a direct open for installs that already run unsandboxed (no-sandbox entitlement,
//  e.g. TrollStore or a proper platform signature).
//
//  No worse_query / hotd0g source is duplicated here, so there is no duplicate-symbol clash
//  with the copies the rest of Swiss Knife uses.
//

#import "FDSandbox.h"
#import "../../Exploits/WorseQuery/worse_query.h"
#import "../../Exploits/Hotd0g/Hotd0gShim.h"
#include <dlfcn.h>
#include <sys/stat.h>
#include <fcntl.h>
#include <unistd.h>

static NSString *const kDefaultGroup = @"group.com.swissknife";

#pragma mark - Entitlements

static id copyEntitlement(NSString *key) {
    void *security = dlopen("/System/Library/Frameworks/Security.framework/Security", RTLD_NOW);
    if (!security) return nil;
    typedef void *(*create_fn)(CFAllocatorRef);
    typedef CFTypeRef (*copy_fn)(void *, CFStringRef, CFErrorRef *);
    create_fn createTask = (create_fn)dlsym(security, "SecTaskCreateFromSelf");
    copy_fn copyValue = (copy_fn)dlsym(security, "SecTaskCopyValueForEntitlement");
    id value = nil;
    if (createTask && copyValue) {
        void *task = createTask(kCFAllocatorDefault);
        if (task) {
            CFTypeRef raw = copyValue(task, (__bridge CFStringRef)key, NULL);
            value = CFBridgingRelease(raw);
            CFRelease(task);
        }
    }
    dlclose(security);
    return value;
}

NSArray<NSString *> *FDEntitledAppGroups(void) {
    id value = copyEntitlement(@"com.apple.security.application-groups");
    NSMutableArray *groups = [NSMutableArray array];
    if ([value isKindOfClass:NSString.class]) [groups addObject:value];
    if ([value isKindOfClass:NSArray.class])
        for (id item in value) if ([item isKindOfClass:NSString.class]) [groups addObject:item];
    return groups;
}

NSString *FDResolvedAppGroup(void) {
    static NSString *resolved;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        NSMutableArray<NSString *> *ordered = [NSMutableArray array];
        NSArray<NSString *> *entitled = FDEntitledAppGroups();
        for (NSString *g in entitled) [ordered addObject:g];
        if (![ordered containsObject:kDefaultGroup]) [ordered addObject:kDefaultGroup];
        NSFileManager *files = NSFileManager.defaultManager;
        for (NSString *g in ordered) {
            if ([files containerURLForSecurityApplicationGroupIdentifier:g]) { resolved = g; break; }
        }
    });
    return resolved;
}

#pragma mark - Helpers

// Only a sandbox denial (EPERM) means the token did not help; EACCES is ordinary
// file permissions, which a token never changes.
static BOOL grantOpens(NSString *path) {
    int fd = open(path.fileSystemRepresentation, O_RDONLY | O_NOFOLLOW | O_NONBLOCK | O_CLOEXEC);
    if (fd >= 0) { close(fd); return YES; }
    return errno != EPERM;
}

/// "/var/..." and "/private/var/..." name the same place; hotd0g compares against the latter.
static NSString *fdCanonical(NSString *path) {
    NSString *clean = path.stringByStandardizingPath;
    NSArray<NSString *> *parts = clean.pathComponents;
    if (parts.count > 1 && [parts[1] isEqualToString:@"var"])
        clean = [@"/private" stringByAppendingPathComponent:clean];
    return clean;
}

static BOOL fdInside(NSString *path, NSString *tree) {
    return [path isEqualToString:tree] || [path hasPrefix:[tree stringByAppendingString:@"/"]];
}

/// The trees Swiss Knife's hotd0g (PhotosFileProvider traversal) can climb into.
static BOOL hotdogCanReach(NSString *path) {
    return fdInside(path, @"/private/var/mobile/Containers") ||
           fdInside(path, @"/private/var/mobile/Media") ||
           fdInside(path, @"/private/var/mobile/Library");
}

static BOOL dictOK(NSDictionary *reply) {
    return [reply isKindOfClass:NSDictionary.class] && [reply[@"ok"] boolValue];
}

static BOOL hotdogGrant(NSString *target) {
    static BOOL connected = NO, broken = NO;
    if (broken) return NO;
    if (!connected) {
        if (!dictOK(hd_connect())) { broken = YES; return NO; }
        connected = YES;
    }
    // Try the three routes the shim exposes; any one that makes the path open wins.
    if (dictOK(hd_photos_grant(target)) && grantOpens(target)) return YES;
    if (dictOK(hd_grant(target)) && grantOpens(target)) return YES;
    if (dictOK(hd_fid_grant(target)) && grantOpens(target)) return YES;
    return NO;
}

#pragma mark - Public

int64_t FDGrantAccess(NSString *path, NSString **method) {
    // A missing target needs no query at all.
    struct stat st;
    if (lstat(path.fileSystemRepresentation, &st) != 0 && errno == ENOENT) {
        if (method) *method = @"missing";
        return -255;
    }

    // 1) Direct: unsandboxed installs (no-sandbox / full-disk entitlement) already see the file.
    if (grantOpens(path)) {
        if (method) *method = @"direct";
        return FDPersistentGrant;
    }

    // 2) hotd0g: no App Group, works iOS 15.0 – 27.3 (RC) for the mobile container/media/library trees.
    NSString *target = fdCanonical(path);
    if (hotdogCanReach(target) && hotdogGrant(target)) {
        if (method) *method = @"hotd0g";
        return FDPersistentGrant;
    }

    // 3) worse_query: needs a usable App Group (iOS 26 – 27.3 beta 1).
    NSString *group = FDResolvedAppGroup();
    if (group) {
        for (int pass = 0; pass < 2; ++pass) {
            BOOL alt = pass == 1;
            int64_t handle = worse_query(path, group, alt, false);
            if (handle >= 0) {
                if (grantOpens(path)) {
                    if (method) *method = alt ? @"worse_query(alt)" : @"worse_query";
                    return handle;
                }
                worse_query_release(handle);
            }
        }
    }

    if (method) *method = @"denied";
    return -1;
}

void FDReleaseGrant(int64_t handle) {
    if (handle >= 0 && handle != FDPersistentGrant) worse_query_release(handle);
}
