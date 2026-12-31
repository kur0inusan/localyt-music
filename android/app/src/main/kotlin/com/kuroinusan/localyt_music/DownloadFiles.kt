package com.kuroinusan.localyt_music

import java.io.File
import java.io.IOException

/// プレイリストのフォルダに yt-dlp が置くファイルの扱い。
object DownloadFiles {
    private val NON_MEDIA_EXTENSIONS =
        setOf("txt", "mp3", "jpg", "jpeg", "png", "webp", "json", "ytdl")

    /// ダウンロードは終わったが、まだMP3に変換していないファイル。
    /// 途中までしか取れていないもの(.part, .part-Frag1 など)は含めない。
    fun unconverted(playlistDir: File): List<File> =
        playlistDir.listFiles { file ->
            val ext = file.extension.lowercase()
            file.isFile && !file.name.startsWith(".") &&
                ext !in NON_MEDIA_EXTENSIONS && !ext.startsWith("part")
        }?.sortedBy { it.name }.orEmpty()

    fun infoFileOf(media: File): File =
        File(media.parentFile, "${media.nameWithoutExtension}.info.json")

    /// 取得済みの記録から1曲を消し、次の更新で取り直せるようにする。
    /// 途中で失敗しても元の記録を失わないよう、別ファイルに書いてから置き換える。
    /// 記録に残っていない状態にできたら true。
    fun removeFromArchive(archive: File, archiveId: String): Boolean {
        // 万一残っても変換待ちの曲と間違えないよう .txt にする
        val temp = File(archive.parentFile, "${archive.nameWithoutExtension}.tmp.txt")
        return try {
            if (!archive.exists()) return true
            val lines = archive.readLines()
            val kept = lines.filter { it.trim() != archiveId }
            if (kept.size == lines.size) return true
            temp.writeText(kept.joinToString("") { "$it\n" })
            temp.renameTo(archive)
        } catch (e: IOException) {
            false
        } finally {
            temp.delete()
        }
    }
}
