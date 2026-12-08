#import "LTAuth.h"
#import "LTHTTPCompat.h"
#import <CommonCrypto/CommonDigest.h>

NSString *const LTAuthDidChangeNotification = @"LTAuthDidChangeNotification";

static NSString *const kLTAuthCookieHeader = @"LTAuthCookieHeader";
static NSString *const kLTAuthAccountName = @"LTAuthAccountName";

// Cookies worth carrying on authenticated InnerTube requests.
static NSArray *LTAuthCookieWhitelist(void) {
    static NSArray *names = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        names = @[ @"SID",
                   @"HSID",
                   @"SSID",
                   @"APISID",
                   @"SAPISID",
                   @"__Secure-1PAPISID",
                   @"__Secure-3PAPISID",
                   @"__Secure-1PSID",
                   @"__Secure-3PSID",
                   @"__Secure-1PSIDTS",
                   @"__Secure-3PSIDTS",
                   @"__Secure-1PSIDCC",
                   @"__Secure-3PSIDCC",
                   @"SIDCC",
                   @"LOGIN_INFO",
                   @"VISITOR_INFO1_LIVE",
                   @"YSC" ];
    });
    return names;
}

// One "<SCHEME> <time>_<digest>" pair. The digest is SHA-1 of
// "<time> <SAPISID> <origin>", with SAPISID before the origin. The old
// "<time> <origin> <SAPISID>" order is now treated as signed out by YouTube,
// which made a perfectly valid pasted cookie report "no account".
static NSString *LTAuthAuthorizationPair(NSString *scheme, NSString *sapisid,
                                         NSString *origin, long long seconds) {
    if (!sapisid.length || !origin.length) return nil;

    NSString *payload = [NSString stringWithFormat:@"%lld %@ %@", seconds, sapisid, origin];

    unsigned char digest[CC_SHA1_DIGEST_LENGTH];
    NSData *data = [payload dataUsingEncoding:NSUTF8StringEncoding];
    CC_SHA1([data bytes], (CC_LONG)[data length], digest);

    NSMutableString *hex = [NSMutableString stringWithCapacity:CC_SHA1_DIGEST_LENGTH * 2];
    for (NSUInteger i = 0; i < CC_SHA1_DIGEST_LENGTH; i++) {
        [hex appendFormat:@"%02x", digest[i]];
    }
    return [NSString stringWithFormat:@"%@ %lld_%@", scheme, seconds, hex];
}

// The Authorization header for one cookie header and origin. The current web
// client sends SAPISIDHASH plus the 1P/3P variants, so do the same when those
// cookies are present. Kept separate from the stored credentials so a candidate
// cookie can be tested before it is saved over a working sign-in.
static NSString *LTAuthAuthorizationHeader(NSString *sapisid, NSString *sapisid1,
                                           NSString *sapisid3, NSString *origin) {
    if (!origin.length) return nil;

    long long seconds = (long long)[[NSDate date] timeIntervalSince1970];
    NSMutableArray *pairs = [NSMutableArray array];
    NSString *pair = LTAuthAuthorizationPair(@"SAPISIDHASH", sapisid, origin, seconds);
    if (pair) [pairs addObject:pair];
    pair = LTAuthAuthorizationPair(@"SAPISID1PHASH", sapisid1, origin, seconds);
    if (pair) [pairs addObject:pair];
    pair = LTAuthAuthorizationPair(@"SAPISID3PHASH", sapisid3, origin, seconds);
    if (pair) [pairs addObject:pair];
    return pairs.count ? [pairs componentsJoinedByString:@" "] : nil;
}

static NSString *LTAuthTrimmed(NSString *text) {
    return [text stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
}

static BOOL LTAuthLooksLikeCookieName(NSString *name) {
    if (!name.length || name.length > 64) return NO;
    NSCharacterSet *allowed = [NSCharacterSet characterSetWithCharactersInString:
                               @"abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789_-."];
    NSCharacterSet *disallowed = [allowed invertedSet];
    return [name rangeOfCharacterFromSet:disallowed].location == NSNotFound;
}

static NSString *LTAuthUnquotedValue(NSString *value) {
    if (value.length >= 2) {
        unichar first = [value characterAtIndex:0];
        unichar last = [value characterAtIndex:(NSUInteger)(value.length - 1)];
        if ((first == '"' && last == '"') || (first == '\'' && last == '\'')) {
            return [value substringWithRange:NSMakeRange(1, (NSUInteger)(value.length - 2))];
        }
    }
    return value;
}

// One pasted line, which may be a "name=value; name=value" header, a quoted
// token, or one row of a browser's cookie table (Name<TAB>Value<TAB>Domain …).
// Returns the cookie pairs that line contributes, or nil when it carries none.
static NSString *LTAuthCookiePairsFromEntry(NSString *entry) {
    NSArray *columns = [entry componentsSeparatedByString:@"\t"];
    if (columns.count >= 2) {
        NSString *name = LTAuthTrimmed([columns objectAtIndex:0]);
        NSString *value = LTAuthTrimmed([columns objectAtIndex:1]);
        // Chrome/Edge/Firefox copy the table header too ("Name  Value  Domain …").
        if ([name caseInsensitiveCompare:@"Name"] == NSOrderedSame &&
            [value caseInsensitiveCompare:@"Value"] == NSOrderedSame) {
            return nil;
        }
        // A copied Network request-header row: "cookie<TAB>SID=…; HSID=…".
        if ([name caseInsensitiveCompare:@"cookie"] == NSOrderedSame) {
            return [value rangeOfString:@"="].location == NSNotFound ? nil : value;
        }
        if (LTAuthLooksLikeCookieName(name) && value.length) {
            value = LTAuthUnquotedValue(value);
            if (value.length) return [NSString stringWithFormat:@"%@=%@", name, value];
        }
        // Anything else in a table row (a notice, a URL, a header name) is not
        // a cookie; fall through only when the row itself looks like pairs.
    }
    if ([entry rangeOfString:@"="].location != NSNotFound) return entry;
    return nil;
}

static NSString *LTAuthCookieValueForName(NSString *cookieHeader, NSString *name) {
    if (!cookieHeader.length || !name.length) return nil;
    // Matches "name=value" separated by "; " (or surrounded by start/whitespace).
    NSString *pattern = [NSString stringWithFormat:@"(?:^|;[ ]*|\\s)(%@)=([^;\\r\\n]+)", name];
    NSRegularExpression *regex = [NSRegularExpression regularExpressionWithPattern:pattern
                                                                           options:0
                                                                             error:nil];
    NSTextCheckingResult *match = [regex firstMatchInString:cookieHeader
                                                    options:0
                                                      range:NSMakeRange(0, cookieHeader.length)];
    if (match.numberOfRanges < 3) return nil;
    // A pasted header often has "SAPISID=value ;" or a trailing space, and a
    // stray space in the value breaks the SAPISIDHASH digest for a cookie that
    // is otherwise correct.
    NSString *value = [cookieHeader substringWithRange:[match rangeAtIndex:2]];
    return [value stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
}

@implementation LTAuth

+ (instancetype)sharedAuth {
    static LTAuth *shared = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        shared = [[LTAuth alloc] init];
    });
    return shared;
}

- (BOOL)signedIn {
    return [self sapisid].length > 0;
}

- (NSString *)accountName {
    NSString *name = [[NSUserDefaults standardUserDefaults] stringForKey:kLTAuthAccountName];
    return name ?: @"";
}

- (NSString *)cookieHeader {
    return [[NSUserDefaults standardUserDefaults] stringForKey:kLTAuthCookieHeader] ?: @"";
}

- (NSString *)sapisid {
    NSString *header = [self cookieHeader];
    NSString *value = LTAuthCookieValueForName(header, @"SAPISID");
    if (!value.length) value = LTAuthCookieValueForName(header, @"__Secure-3PAPISID");
    if (!value.length) value = LTAuthCookieValueForName(header, @"__Secure-1PAPISID");
    return value;
}

- (void)notifyChange {
    [[NSNotificationCenter defaultCenter] postNotificationName:LTAuthDidChangeNotification
                                                        object:nil];
}

// One pasted line reduced to the part that belongs in a Cookie: header — the
// devtools "Cookie:" name is stripped, quotes and tabs are dropped elsewhere.
- (NSString *)cookieEntryFromPastedLine:(NSString *)line {
    NSCharacterSet *space = [NSCharacterSet whitespaceAndNewlineCharacterSet];
    NSString *entry = [line stringByTrimmingCharactersInSet:space];
    if (!entry.length) return nil;
    if ([[entry lowercaseString] hasPrefix:@"cookie:"]) {
        entry = [entry substringFromIndex:@"cookie:".length];
        entry = [entry stringByTrimmingCharactersInSet:space];
    }
    return entry;
}

// A paste arrives in whatever shape the user happened to copy: a bare SAPISID
// token, a "Cookie: …" header line, one cookie per line, or a quoted value.
// Sending any of those verbatim makes YouTube reject a cookie that is actually
// valid, which is exactly how a correct paste looked like a wrong one.
- (NSString *)normalizedCookieHeaderFromInput:(NSString *)input {
    if (!input.length) return nil;
    NSCharacterSet *space = [NSCharacterSet whitespaceAndNewlineCharacterSet];
    NSString *text = [input stringByTrimmingCharactersInSet:space];
    if (!text.length) return nil;

    // A value copied with its surrounding quotes.
    if (text.length >= 2) {
        unichar first = [text characterAtIndex:0];
        unichar last = [text characterAtIndex:(NSUInteger)(text.length - 1)];
        BOOL doubleQuoted = (first == '"' && last == '"');
        BOOL singleQuoted = (first == '\'' && last == '\'');
        if ((doubleQuoted || singleQuoted) && text.length > 2) {
            text = [text substringWithRange:NSMakeRange(1, (NSUInteger)(text.length - 2))];
            text = [text stringByTrimmingCharactersInSet:space];
        }
    }

    NSArray *lines = [text componentsSeparatedByCharactersInSet:
                      [NSCharacterSet newlineCharacterSet]];
    NSMutableArray *parts = [NSMutableArray array];
    for (NSString *line in lines) {
        NSString *entry = [self cookieEntryFromPastedLine:line];
        if (!entry.length) continue;
        NSString *pairs = LTAuthCookiePairsFromEntry(entry);
        if (pairs.length) [parts addObject:pairs];
    }
    if (parts.count) {
        // Several request headers, cookie rows or cookies pasted together: keep
        // every pair and join them into one Cookie: header.
        text = [parts componentsJoinedByString:@"; "];
    } else if (lines.count == 1) {
        // No "name=value" at all: keep the single value for the bare-token
        // handling below.
        NSString *entry = [self cookieEntryFromPastedLine:text];
        if (entry.length) text = entry;
    } else {
        return nil;
    }

    text = [text stringByReplacingOccurrencesOfString:@"\t" withString:@" "];
    text = [text stringByTrimmingCharactersInSet:space];
    while (text.length && [text hasSuffix:@";"]) {
        text = [[text substringToIndex:(NSUInteger)(text.length - 1)]
                stringByTrimmingCharactersInSet:space];
    }
    if (!text.length) return nil;

    if ([text rangeOfString:@"="].location == NSNotFound) {
        // A bare token: treat it as the SAPISID value and synthesize the cookie
        // pairs YouTube Music expects.
        text = [NSString stringWithFormat:@"SAPISID=%@; __Secure-3PAPISID=%@", text, text];
    }
    return text;
}

- (void)setCredentialsWithCookieHeader:(NSString *)cookieHeader
                           accountName:(NSString *)accountName {
    NSString *trimmed = [self normalizedCookieHeaderFromInput:cookieHeader];
    if (!trimmed.length) return;

    [[NSUserDefaults standardUserDefaults] setObject:trimmed forKey:kLTAuthCookieHeader];
    if (accountName.length) {
        [[NSUserDefaults standardUserDefaults] setObject:accountName forKey:kLTAuthAccountName];
    }
    [[NSUserDefaults standardUserDefaults] synchronize];
    [self notifyChange];
}

- (NSString *)cookieHeaderFromSharedStorage {
    // NSHTTPCookieStorage (and NSHTTPCookie) moved from Foundation to CFNetwork
    // with the iOS 7 SDK. Built against a newer SDK, a direct class reference is
    // a strong dyld import bound to CFNetwork, so on iOS 6 — where the class is
    // in Foundation — dyld aborts with "Symbol not found" before main() runs.
    // Look the class up by name so the import never exists; iOS 6 has it.
    Class storageClass = LTResolveNetworkClass(@"NSHTTPCookieStorage");
    id storage = [(id)storageClass sharedHTTPCookieStorage];
    if (![storage respondsToSelector:@selector(cookies)]) return nil;
    NSArray *cookies = [storage cookies];
    NSMutableArray *pairs = [NSMutableArray array];
    for (NSHTTPCookie *cookie in cookies) {
        NSString *name = cookie.name;
        NSString *value = cookie.value;
        if (![LTAuthCookieWhitelist() containsObject:name]) continue;
        if (!name.length || !value.length) continue;
        [pairs addObject:[NSString stringWithFormat:@"%@=%@", name, value]];
    }
    if (!pairs.count) return nil;
    // Sorted so the same cookie set always reads the same way; callers use
    // that to tell one candidate from the next without re-checking.
    NSArray *sorted = [pairs sortedArrayUsingSelector:@selector(compare:)];
    return [sorted componentsJoinedByString:@"; "];
}

- (BOOL)cookieHeaderHasSession:(NSString *)cookieHeader {
    if (!cookieHeader.length) return NO;
    if (LTAuthCookieValueForName(cookieHeader, @"SID").length) return YES;
    if (LTAuthCookieValueForName(cookieHeader, @"__Secure-1PSID").length) return YES;
    if (LTAuthCookieValueForName(cookieHeader, @"__Secure-3PSID").length) return YES;
    return NO;
}

- (NSString *)authorizationHeaderForOrigin:(NSString *)origin {
    NSString *header = [self cookieHeader];
    return LTAuthAuthorizationHeader([self sapisid],
                                     LTAuthCookieValueForName(header, @"__Secure-1PAPISID"),
                                     LTAuthCookieValueForName(header, @"__Secure-3PAPISID"),
                                     origin);
}

- (NSString *)authorizationHeaderForCookieHeader:(NSString *)cookieHeader
                                          origin:(NSString *)origin {
    if (!cookieHeader.length) return nil;
    // Same preference order as -sapisid.
    NSString *sapisid = LTAuthCookieValueForName(cookieHeader, @"SAPISID");
    if (!sapisid.length) sapisid = LTAuthCookieValueForName(cookieHeader, @"__Secure-3PAPISID");
    if (!sapisid.length) sapisid = LTAuthCookieValueForName(cookieHeader, @"__Secure-1PAPISID");
    return LTAuthAuthorizationHeader(sapisid,
                                     LTAuthCookieValueForName(cookieHeader, @"__Secure-1PAPISID"),
                                     LTAuthCookieValueForName(cookieHeader, @"__Secure-3PAPISID"),
                                     origin);
}

- (void)signOut {
    [[NSUserDefaults standardUserDefaults] removeObjectForKey:kLTAuthCookieHeader];
    [[NSUserDefaults standardUserDefaults] removeObjectForKey:kLTAuthAccountName];
    [[NSUserDefaults standardUserDefaults] synchronize];
    [self notifyChange];
}

@end
