#import <Foundation/Foundation.h>
NS_ASSUME_NONNULL_BEGIN
BOOL FBAvailable(void);
void FBApply(NSArray<NSString *> *identifiers, void (^result)(BOOL));
void FBRelease(void);
BOOL FBTrusted(void);
void FBRequestAccess(void);
BOOL FBPressSingleExtra(int pid);
NS_ASSUME_NONNULL_END
