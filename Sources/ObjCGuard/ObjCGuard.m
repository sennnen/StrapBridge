#import "ObjCGuard.h"

#if __has_include(<HealthKit/HealthKit.h>)
NSString *SBRequestHealthAccess(HKHealthStore *store, NSSet<HKSampleType *> *share,
                                NSSet<HKObjectType *> *read,
                                void (^completion)(BOOL, NSError *)) {
  @try {
    [store requestAuthorizationToShareTypes:share readTypes:read completion:completion];
    return nil;
  } @catch (NSException *exception) {
    return exception.reason ?: exception.name;
  }
}
#endif
