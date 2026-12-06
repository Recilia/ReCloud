#import <Foundation/Foundation.h>

// NSHTTPURLResponse is exported by Foundation on iOS 6 but by CFNetwork from
// the iOS 7 SDK onwards. The iOS 9.3 SDK therefore links the armv7 slice
// against CFNetwork, and iOS 6.1 has no such class there, so dyld aborts before
// main():
//   Symbol not found: _OBJC_CLASS_$_NSHTTPURLResponse
//   Expected in: /System/Library/Frameworks/CFNetwork.framework/CFNetwork
// Looking the class up by name keeps the reference out of the binary's bind
// table; the ObjC runtime still has the class because Foundation is loaded.

// The response as NSHTTPURLResponse, or nil when it is not an HTTP response.
static inline NSHTTPURLResponse *LTHTTPResponse(NSURLResponse *response) {
    Class httpResponseClass = NSClassFromString(@"NSHTTPURLResponse");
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
