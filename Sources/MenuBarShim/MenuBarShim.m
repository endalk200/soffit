#import "MenuBarShim.h"

#import <dlfcn.h>
#import <objc/message.h>

static const char *const kFrameworkPath =
    "/System/Library/PrivateFrameworks/MenuBarClientCore.framework/MenuBarClientCore";

static SEL ConfigurationInit(void) {
  return NSSelectorFromString(@"initWithAllowedSystemItems:allowedBundleIdentifiers:");
}

static SEL Activate(void) {
  return NSSelectorFromString(@"activateWithConfiguration:completionHandler:");
}

static SEL Invalidate(void) { return NSSelectorFromString(@"invalidate"); }

static NSError *ErrorFromException(NSException *exception) {
  NSString *reason =
      [NSString stringWithFormat:@"%@: %@", exception.name, exception.reason ?: @"no reason"];
  return [NSError errorWithDomain:@"dev.soffit.MenuBarShim"
                             code:1
                         userInfo:@{NSLocalizedDescriptionKey : reason}];
}

@implementation SFTRestriction {
  id _configuration;
  id _assertion;
}

+ (BOOL)isSupported {
  if (!dlopen(kFrameworkPath, RTLD_NOW | RTLD_LOCAL)) return NO;
  Class configuration = NSClassFromString(@"MBAssessmentModeConfiguration");
  Class assertion = NSClassFromString(@"MBAssessmentModeAssertion");
  return [configuration instancesRespondToSelector:ConfigurationInit()] &&
         [assertion instancesRespondToSelector:Activate()] &&
         [assertion instancesRespondToSelector:Invalidate()];
}

- (nullable instancetype)initWithAllowedSystemItems:(NSArray<NSNumber *> *)systemItems
                           allowedBundleIdentifiers:(NSArray<NSString *> *)bundleIdentifiers {
  self = [super init];
  if (!self || !SFTRestriction.isSupported) return nil;
  @try {
    // Both lists must be arrays. The framework indexes into them.
    _configuration = ((id(*)(id, SEL, NSArray *, NSArray *))objc_msgSend)(
        [NSClassFromString(@"MBAssessmentModeConfiguration") alloc], ConfigurationInit(),
        [systemItems copy], [bundleIdentifiers copy]);
    _assertion = [[NSClassFromString(@"MBAssessmentModeAssertion") alloc] init];
  } @catch (NSException *exception) {
    NSLog(@"Soffit could not create a menu bar restriction: %@", exception);
    return nil;
  }
  return _configuration && _assertion ? self : nil;
}

- (void)activateWithCompletion:(void(NS_SWIFT_SENDABLE ^)(NSError *_Nullable error))completion {
  // macOS calls back on a private queue.
  void (^finish)(NSError *) = ^(NSError *error) {
    dispatch_async(dispatch_get_main_queue(), ^{
      completion(error);
    });
  };
  @try {
    ((void (*)(id, SEL, id, void (^)(NSError *)))objc_msgSend)(_assertion, Activate(),
                                                               _configuration, finish);
  } @catch (NSException *exception) {
    finish(ErrorFromException(exception));
  }
}

- (void)invalidate {
  @try {
    ((void (*)(id, SEL))objc_msgSend)(_assertion, Invalidate());
  } @catch (NSException *exception) {
    NSLog(@"Soffit could not lift a menu bar restriction: %@", exception);
  }
}

@end
