package org.recloud.music

import java.io.IOException
import kotlinx.serialization.json.jsonObject
import org.junit.Assert.*
import org.junit.Test
import org.recloud.music.data.codec
import org.recloud.music.network.selectAudioStream

class YouTubeAudioTest {
    private fun resolve(status: String, adaptive: String, combined: String): String {
        val response = """{"playabilityStatus":{"status":"$status"},"streamingData":{"adaptiveFormats":[$adaptive],"formats":[$combined]}}"""
        return selectAudioStream(codec.parseToJsonElement(response).jsonObject)
    }

    @Test fun audioIsPreferredAndCombinedMp4IsAvailableAsFallback() {
        val audio = """{"mimeType":"audio/webm","url":"https://media.googlevideo.com/audio"}"""
        val video = """{"mimeType":"video/mp4","url":"https://media.googlevideo.com/video"}"""
        assertEquals("https://media.googlevideo.com/audio", resolve("OK", audio, video))
        assertEquals("https://media.googlevideo.com/video", resolve("OK", "", video))
    }

    @Test fun unavailableOrMissingStreamsFailWithoutSelectingUnrelatedUrls() {
        val invalid = """{"mimeType":"audio/mp4","url":"https://other.example/audio"}"""
        assertTrue(runCatching { resolve("OK", invalid, "") }.exceptionOrNull() is IOException)
        assertTrue(runCatching { resolve("LOGIN_REQUIRED", "", "") }.exceptionOrNull() is IOException)
    }
}
