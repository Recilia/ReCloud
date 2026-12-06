#import <Foundation/Foundation.h>
#import <dlfcn.h>

// NSHTTPURLResponse is exported by Foundation on iOS 6 but by CFNetwork from
// the iOS 7 SDK onwards. The iOS 9.3 SDK therefore links the armv7 slice
// against CFNetwork, and iOS 6.1 has no such class there, so dyld aborts before
// main():
//   Symbol not found: _OBJC_CLASS_$_NSHTTPURLResponse
//   Expected in: /System/Library/Frameworks/CFNetwork.framework/CFNetwork
// Looking the class up by name keeps the reference out of the binary's bind
// table; the ObjC runtime still has the class because Foundation is loaded.
//
// From iOS 7 these classes actually live in CFNetwork. Nothing links CFNetwork
// any more, so load it on first use; NSClassFromString only searches images
// that are already loaded. On iOS 6 the classes are in Foundation and the
// dlopen is harmless.
static inline Class LTResolveNetworkClass(NSString *name) {
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        dlopen("/System/Library/Frameworks/CFNetwork.framework/CFNetwork", RTLD_LAZY);
    });
    return NSClassFromString(name);
}

// The response as NSHTTPURLResponse, or nil when it is not an HTTP response.
static inline NSHTTPURLResponse *LTHTTPResponse(NSURLResponse *response) {
    Class httpResponseClass = LTResolveNetworkClass(@"NSHTTPURLResponse");
    if (httpResponseClass && [response isKindOfClass:httpResponseClass]) {
        return (NSHTTPURLResponse *)response;
    }
    return nil;
}

// HTTP status code, or 0 when the response is not an HTTP one.
static inline NSInteger LTHTTPStatusCode(NSURLResponse *response) {
    NSHTTPURLResponse *http = LTHTTPResponse(response);
    return http ? [http statusCode] : 0;
}

// NSMutableURLRequest and NSURLConnection moved from Foundation (iOS 6) to
// CFNetwork (iOS 7 SDK onwards) just like NSHTTPURLResponse. A direct class
// reference binds them to CFNetwork, which aborts the launch on iOS 6 with
// "Symbol not found: _OBJC_CLASS_$_NSURLConnection". These resolve the class
// at runtime, so they can be used as the message receiver:
//
//   [LTConnectionClass() sendAsynchronousRequest:request ...]
//   [[LTConnectionClass() alloc] initWithRequest:request ...]
static inline Class LTMutableURLRequestClass(void) {
    return LTResolveNetworkClass(@"NSMutableURLRequest");
}

static inline Class LTConnectionClass(void) {
    return LTResolveNetworkClass(@"NSURLConnection");
}

// NSNetServiceBrowser moved to CFNetwork in the iOS 7 SDK for the same reason.
static inline Class LTNetServiceBrowserClass(void) {
    return LTResolveNetworkClass(@"NSNetServiceBrowser");
}
