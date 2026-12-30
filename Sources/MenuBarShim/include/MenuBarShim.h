#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

/// One restriction on the menu bar, held through Apple's private
/// `MenuBarClientCore` framework.
///
/// This is Objective-C because the framework reports some misuse by raising
/// an `NSException`, which Swift cannot catch.
@interface SFTRestriction : NSObject

/// Whether this macOS still has every private class and selector used here.
@property(class, readonly) BOOL isSupported;

/// Returns nil if the framework is missing or refuses the lists.
- (nullable instancetype)initWithAllowedSystemItems:(NSArray<NSNumber *> *)systemItems
                           allowedBundleIdentifiers:(NSArray<NSString *> *)bundleIdentifiers
    NS_DESIGNATED_INITIALIZER;
- (instancetype)init NS_UNAVAILABLE;

/// Asks macOS to apply the restriction. Calls `completion` on the main queue.
- (void)activateWithCompletion:(void(NS_SWIFT_SENDABLE ^)(NSError *_Nullable error))completion
    NS_SWIFT_DISABLE_ASYNC;

/// Lifts the restriction, or cancels it if macOS has not applied it yet.
/// Calling this more than once is safe. macOS also lifts the restriction when
/// the process exits.
- (void)invalidate;

@end

NS_ASSUME_NONNULL_END
