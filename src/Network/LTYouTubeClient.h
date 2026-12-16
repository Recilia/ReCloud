#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>
#import "LTModel.h"

extern NSString *const LTAPIKey;
extern NSString *const LTBrowserUserAgent;

@interface LTYouTubeClient : NSObject

+ (instancetype)sharedClient;


// Populated when a stream format is successfully selected by
// streamURLForVideo:completion:. Keys: videoId, clientName, itag,
// mimeType, bitrate (bps), audioSampleRate, muxed.
@property (nonatomic, copy) NSDictionary *lastFormatInfo;

// The client that minted the last stream URL, plus the User-Agent its context
// advertised. googlevideo expects the download to carry that same identity, so
// the player echoes the UA and uses the name to skip a client whose URL 403s.
@property (nonatomic, copy) NSString *lastStreamUserAgent;
@property (nonatomic, copy) NSString *lastStreamClientName;

- (void)searchWithQuery:(NSString *)query type:(NSString *)type
             completion:(void (^)(NSArray *items, NSError *error))completion;

- (void)searchVideosWithQuery:(NSString *)query
                   completion:(void (^)(NSArray *tracks, NSError *error))completion;

- (void)browseAlbum:(NSString *)browseId
         completion:(void (^)(NSDictionary *info, NSArray *tracks, NSError *error))completion;

- (void)browsePlaylist:(NSString *)browseId
            completion:(void (^)(NSDictionary *info, NSArray *tracks, NSError *error))completion;

- (void)browseArtist:(NSString *)browseId
          completion:(void (^)(NSDictionary *info, NSArray *topSongs, NSArray *albums, NSError *error))completion
          avatarURL:(void (^)(NSString *avatarURL))avatarBlock;

- (void)channelAvatarURLForBrowseId:(NSString *)browseId
                         completion:(void (^)(NSString *avatarURL))completion;

- (void)resolveArtistAvatarForName:(NSString *)name
                        completion:(void (^)(NSString *avatarURL))completion;


// Authenticated (Google account) content. Returns nil shelves/errors when
// not signed in — callers should check LTAuth first.
// Home shelves: NSArray of @{@"title": NSString, @"items": NSArray} where
// items are LTTrack or LTBrowseItem.

// Library playlists as LTBrowseItem (kind Playlist).
- (void)fetchLibraryPlaylistsWithCompletion:(void (^)(NSArray *items, NSError *error))completion;

// Account listening history as LTTrack.
- (void)fetchAccountHistoryWithCompletion:(void (^)(NSArray *tracks, NSError *error))completion;

// The account check, authenticated with a candidate cookie header instead of the
// stored one (nil uses the stored credentials). Nothing is saved by this call; a
// name back means the cookie works. `detail` reports what the account endpoint
// answered on one line: the HTTP status (or the transport error when there was
// no response), the logged_in flag and whether an account header came back, so a
// failed sign-in can be diagnosed without a console. Both callbacks run on the
// main queue; `detail` is never nil.
- (void)fetchAccountNameWithCookieHeader:(NSString *)cookieHeader
                             diagnostics:(void (^)(NSString *name, NSString *detail, NSError *error))completion;

// Mix/radio playlist ids (RD..., e.g. from home shelves) load through the
// "next" endpoint rather than browse.
- (void)fetchRadioTracksForPlaylistId:(NSString *)playlistId
                           completion:(void (^)(NSArray *tracks, NSError *error))completion;

- (void)streamURLForVideo:(NSString *)videoId
               completion:(void (^)(NSString *streamURL, BOOL muxedStream, NSInteger audioBitrateKbps, NSError *error))completion;

// Same, but skips one client whose previously minted URL the media server
// refused, so a retry does not request the same dead source again.
- (void)streamURLForVideo:(NSString *)videoId
          excludingClient:(NSString *)excludedClient
               completion:(void (^)(NSString *streamURL, BOOL muxedStream, NSInteger audioBitrateKbps, NSError *error))completion;

// Same, but skips every source in excludedSources. Entries are direct client
// names ("IOS_PRODUCER", ...) or bridge ids ("BRIDGE:invidious:host"). A track
// whose download failed from one source can walk every other ranked source
// before backing off.
- (void)streamURLForVideo:(NSString *)videoId
          excludingSources:(NSSet *)excludedSources
               completion:(void (^)(NSString *streamURL, BOOL muxedStream, NSInteger audioBitrateKbps, NSError *error))completion;

// A stream download that failed after its URL was handed out (HTTP 403/404/5xx,
// short body, decode failure) tells the client that this source is unhealthy:
// direct clients cool down as a group, and bridge servers are moved behind the
// other bridges. sourceId is lastStreamClientName.
- (void)noteStreamSourceFailed:(NSString *)sourceId;

- (void)trackMetadataForVideoId:(NSString *)videoId
                     completion:(void (^)(NSString *title, NSString *artist, NSTimeInterval duration, NSString *thumbnailURL, NSError *error))completion;

- (void)loadImageWithURL:(NSString *)urlString
              completion:(void (^)(UIImage *image))completion;

// Bounded on-disk artwork cache (32 MB / 400 images, oldest evicted first).
// `diskArtworkCacheSize` reports the current footprint in bytes and
// `clearDiskArtworkCache` empties it; both ignore playlist covers.
+ (unsigned long long)diskArtworkCacheSize;
+ (void)clearDiskArtworkCache;
+ (void)clearDiskArtworkCacheWithCompletion:(void (^)(void))completion;

- (void)fetchLyricsForVideo:(NSString *)videoId
                 completion:(void (^)(NSString *lyricsText, NSError *error))completion;

// Fetches YouTube Music lyrics for a video. Yields either timestamped lines
// (NSArray of @{"text", "start", "end"} in ms, "hasTimestamps"=YES) or a raw
// plain-text lyric blob ({"lyrics":..., "hasTimestamps"=NO}). "source" carries
// the attribution string ("Source: LyricFind"). Falls back gracefully.
- (void)fetchTimedLyricsForVideoId:(NSString *)videoId
                        completion:(void (^)(NSDictionary *result, NSError *error))completion;

- (NSString *)highResThumbnailURL:(NSString *)urlString;
// Smaller grade for list rows / strip tiles (~60pt cells): saves decode + RAM.
- (NSString *)listThumbnailURL:(NSString *)urlString;

- (NSString *)channelAvatarURL:(NSString *)urlString size:(NSInteger)size;

@end
