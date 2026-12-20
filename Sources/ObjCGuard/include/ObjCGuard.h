@import Foundation;
#if __has_include(<HealthKit/HealthKit.h>)
@import HealthKit;

NS_ASSUME_NONNULL_BEGIN
/// Asks for Health access. HealthKit raises an Objective-C exception, which Swift cannot catch, when a type is
/// closed to apps; this returns its reason instead of letting the app crash. Nil means the request was made.
NSString *_Nullable SBRequestHealthAccess(HKHealthStore *store, NSSet<HKSampleType *> *share,
                                          NSSet<HKObjectType *> *read,
                                          void (^completion)(BOOL, NSError *_Nullable));
NS_ASSUME_NONNULL_END
#endif
