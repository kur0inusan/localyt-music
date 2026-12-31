package com.kuroinusan.localyt_music

import java.io.IOException
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test

class DownloadFailureTest {
    private fun check(expected: DownloadFailure, vararg texts: String) {
        texts.forEach { assertEquals(it, expected, DownloadFailure.of(it)) }
    }

    @Test
    fun storage() {
        check(
            DownloadFailure.STORAGE_FULL,
            "ERROR: unable to write data: [Errno 28] No space left on device",
            "playlist_url.txt: write failed: ENOSPC (No space left on device)"
        )
        check(
            DownloadFailure.STORAGE_PERMISSION,
            "ERROR: unable to open for writing: [Errno 13] Permission denied: 'a.webm'",
            "playlist_url.txt: open failed: EACCES (Permission denied)"
        )
    }

    @Test
    fun notFoundOrPrivate() = check(
        DownloadFailure.NOT_FOUND,
        "ERROR: [youtube:tab] PLx: YouTube said: The playlist does not exist.",
        "ERROR: [youtube:tab] PLx: YouTube said: This playlist is private",
        "ERROR: [youtube] x: Private video. Sign in if you've been granted access to this video",
        "ERROR: [youtube] x: Video unavailable. This video has been removed by the uploader"
    )

    @Test
    fun network() = check(
        DownloadFailure.NETWORK,
        "ERROR: [youtube:tab] PLx: Unable to download API page: [Errno 7] No address associated with hostname",
        "ERROR: unable to download video data: The read operation timed out"
    )

    @Test
    fun processing() = check(
        DownloadFailure.PROCESSING,
        "ERROR: [youtube] x: Requested format is not available",
        "ERROR: [youtube] x: Sign in to confirm you’re not a bot",
        "ERROR: [youtube] x: Video unavailable. This content isn’t available, try again later",
        "ERROR: unable to download video data: HTTP Error 403: Forbidden",
        "instance not initialized"
    )

    @Test
    fun looksThroughCausesAndFirstAttempt() {
        val wrapped = RuntimeException("failed", IOException("ENOSPC"))
        assertEquals(DownloadFailure.STORAGE_FULL, DownloadFailure.of(wrapped))

        val retried = RuntimeException("Requested format is not available")
        retried.addSuppressed(RuntimeException("Private video"))
        assertEquals(DownloadFailure.NOT_FOUND, DownloadFailure.of(retried))
    }

    @Test
    fun ffmpegOutputIsOnlyCheckedForStorage() {
        assertNull(DownloadFailure.storageCauseOf("title : Private video / Timed out"))
    }
}
