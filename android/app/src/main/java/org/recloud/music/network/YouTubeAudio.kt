package org.recloud.music.network

import java.io.IOException
import kotlinx.serialization.json.*
import okhttp3.HttpUrl.Companion.toHttpUrlOrNull
import okhttp3.MediaType.Companion.toMediaType
import okhttp3.OkHttpClient
import okhttp3.Request
import okhttp3.RequestBody.Companion.toRequestBody

/** Resolves a public recording when Media3 opens or seeks it. Signed URLs stay in memory. */
internal class YouTubeAudio(private val client: OkHttpClient) {
    companion object {
        private const val VERSION = "21.26.364"
        const val USER_AGENT = "com.google.android.youtube/$VERSION (Linux; U; Android 11) gzip"
    }

    suspend fun resolve(videoId: String): String {
        require(videoId.matches(Regex("[A-Za-z0-9_-]{11}")))
        val body = buildJsonObject {
            put("videoId", videoId)
            putJsonObject("context") {
                putJsonObject("client") {
                    put("clientName", "ANDROID")
                    put("clientVersion", VERSION)
                    put("androidSdkVersion", 30)
                }
            }
        }
        val request = Request.Builder()
            .url("https://www.youtube.com/youtubei/v1/player")
            .header("User-Agent", USER_AGENT)
            .header("Cache-Control", "no-store")
            .post(body.toString().toRequestBody("application/json".toMediaType()))
            .build()
        return selectAudioStream(client.json(request))
    }
}

internal fun selectAudioStream(response: JsonObject): String {
    if ((response["playabilityStatus"] as? JsonObject)?.field("status") != "OK")
        throw IOException("YouTube did not make this recording available.")
    val data = response["streamingData"] as? JsonObject
    fun formats(key: String, mimePrefix: String): List<JsonObject> =
        (data?.get(key) as? JsonArray).orEmpty().filterIsInstance<JsonObject>().filter {
            val url = it.field("url").toHttpUrlOrNull()
            it.field("mimeType").startsWith(mimePrefix) && url?.isHttps == true &&
                url.host.endsWith(".googlevideo.com")
        }
    val format = formats("adaptiveFormats", "audio/").maxByOrNull { it.field("bitrate").toLongOrNull() ?: 0 }
        ?: formats("formats", "video/mp4").minByOrNull { it.field("bitrate").toLongOrNull() ?: Long.MAX_VALUE }
        ?: throw IOException("No playable audio stream is available for this recording.")
    return format.field("url")
}
