package com.kuroinusan.localyt_music

import java.io.File
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Rule
import org.junit.Test
import org.junit.rules.TemporaryFolder

class DownloadFilesTest {
    @get:Rule
    val folder = TemporaryFolder()

    @Test
    fun findsOnlyFinishedDownloads() {
        listOf(
            "a.webm", "b.m4a", "c.webm.part", "d.webm.part-Frag3", "e.webm.ytdl", "f.mp3",
            "f.jpeg", "a.info.json", "downloaded.txt", ".nomedia"
        ).forEach { folder.newFile(it) }
        folder.newFolder("dir")
        assertEquals(
            listOf("a.webm", "b.m4a"),
            DownloadFiles.unconverted(folder.root).map { it.name }
        )
    }

    @Test
    fun removesOnlyTheGivenSong() {
        val archive = folder.newFile("downloaded.txt")
        archive.writeText("youtube aaa\nyoutube aaab\nyoutube bbb\n")
        assertTrue(DownloadFiles.removeFromArchive(archive, "youtube aaa"))
        assertEquals("youtube aaab\nyoutube bbb\n", archive.readText())
        assertEquals(listOf("downloaded.txt"), folder.root.list()!!.toList())
    }

    @Test
    fun keepsTheArchiveWhenItCannotBeRewritten() {
        val archive = folder.newFile("downloaded.txt")
        archive.writeText("youtube aaa\n")
        // 一時ファイルの場所をフォルダで塞ぎ、書き込みを失敗させる
        File(folder.newFolder("downloaded.tmp.txt"), "x").writeText("")
        assertFalse(DownloadFiles.removeFromArchive(archive, "youtube aaa"))
        assertEquals("youtube aaa\n", archive.readText())
    }

    @Test
    fun missingArchiveOrSongIsFine() {
        assertTrue(DownloadFiles.removeFromArchive(File(folder.root, "none.txt"), "youtube a"))
        val archive = folder.newFile("downloaded.txt")
        assertTrue(DownloadFiles.removeFromArchive(archive, "youtube a"))
    }
}
