//
//  FDSandbox.h
//  Swiss Knife — Force Duo integration
//
//  Sandbox-access seam for the Force Duo engine (FDEngine). Unlike the stand-alone
//  ForceDuoApp, this port does NOT bundle its own copies of worse_query / hotd0g:
//  it reuses the ones Swiss Knife already ships (Exploits/WorseQuery, Exploits/Hotd0g),
//  and additionally tries a plain open first for privileged (no-sandbox) installs.
//

#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

/// The App Group this build was actually signed with, read from the process's own
/// `com.apple.security.application-groups` entitlement (signers may rewrite the ID).
/// Returns nil when no usable group is present — worse_query is then skipped and
/// Force Duo relies on the direct / hotd0g routes.
NSString *_Nullable FDResolvedAppGroup(void);

/// Every App Group in this process's entitlements (may be empty).
NSArray<NSString *> *FDEntitledAppGroups(void);

/// Opens access to `path` for the Force Duo engine. Tries, in order:
///   1. a plain open (works on TrollStore / properly-signed, unsandboxed installs),
///   2. hotd0g (iOS 15.0 – 27.3 RC, no App Group; reaches /var/mobile/Containers & Media),
///   3. worse_query through the resolved App Group (iOS 26 – 27.3 beta 1).
/// Returns a handle >= 0 on success; give it back with FDReleaseGrant().
int64_t FDGrantAccess(NSString *path, NSString *_Nullable *_Nullable method);
void FDReleaseGrant(int64_t handle);

/// Returned for direct / hotd0g grants: the scope lives until the app exits and has
/// nothing to release.
static const int64_t FDPersistentGrant = INT64_MAX;

NS_ASSUME_NONNULL_END
