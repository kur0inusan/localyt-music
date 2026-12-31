package com.kuroinusan.localyt_music

/// ダウンロードに失敗した原因。code は Dart 側の DownloadFailureReason と対応する。
/// 並びは、同じ曲数だけ失敗したときにどれを主な原因とするかの優先順。
enum class DownloadFailure(val code: String, val label: String) {
    STORAGE_FULL("storage_full", "空き容量が足りません"),
    STORAGE_PERMISSION("storage_permission", "ストレージに書き込む権限がありません"),
    NETWORK("network", "通信できませんでした"),
    NOT_FOUND("not_found", "見つからないか、公開されていません"),
    PROCESSING("processing", "処理中に問題が発生しました");

    companion object {
        private val STORAGE_FULL_TEXTS = listOf(
            "no space left", "enospc", "disk quota exceeded"
        )
        private val PERMISSION_TEXTS = listOf(
            "permission denied", "operation not permitted", "eacces", "eperm",
            "read-only file system"
        )

        /// YouTube側の一時的な制限。「Video unavailable」を伴うことがあるため、
        /// 非公開・削除の判定より先に見る。
        private val RATE_LIMIT_TEXTS = listOf(
            "not a bot", "try again later", "rate-limited", "http error 429"
        )

        /// yt-dlp と YouTube の文言。"is not available" だけで判定すると
        /// 形式が選べないとき("Requested format is not available")まで含んでしまう。
        private val NOT_FOUND_TEXTS = listOf(
            "does not exist", "is private", "private video", "video unavailable",
            "video is unavailable", "video is not available", "video is no longer available",
            "has been removed", "has been terminated", "not made this video available",
            "is unviewable", "members-only", "available to this channel's members",
            "confirm your age", "only available for registered users", "looks truncated"
        )
        private val NETWORK_TEXTS = listOf(
            "failed to resolve", "name resolution", "no address associated",
            "getaddrinfo", "network is unreachable", "no route to host", "timed out",
            "connection reset", "connection refused", "connection aborted",
            "unable to download webpage", "unable to download api page",
            "unable to download video data"
        )

        /// 保存先への書き込みに関する原因だけを探す。曲名を含みうる文字列
        /// (FFmpegの出力など)は、これだけで判定する。
        fun storageCauseOf(text: String): DownloadFailure? {
            val lower = text.lowercase()
            return when {
                STORAGE_FULL_TEXTS.any { it in lower } -> STORAGE_FULL
                PERMISSION_TEXTS.any { it in lower } -> STORAGE_PERMISSION
                else -> null
            }
        }

        fun of(text: String): DownloadFailure {
            storageCauseOf(text)?.let { return it }
            val lower = text.lowercase().replace('’', '\'')
            return when {
                RATE_LIMIT_TEXTS.any { it in lower } -> PROCESSING
                NOT_FOUND_TEXTS.any { it in lower } -> NOT_FOUND
                // サーバーまでは届いているので、通信の問題ではない
                "http error" in lower -> PROCESSING
                NETWORK_TEXTS.any { it in lower } -> NETWORK
                else -> PROCESSING
            }
        }

        fun of(error: Throwable): DownloadFailure {
            if (error is DownloadFailedException) return error.failure
            val causes = generateSequence(error) { it.cause }.take(10)
            val found = of(causes.mapNotNull { it.message }.joinToString("\n"))
            if (found != PROCESSING) return found
            // 別の形式で再試行した場合は、最初の失敗に原因が出ていることがある
            return error.suppressed.map { of(it) }.firstOrNull { it != PROCESSING } ?: PROCESSING
        }
    }
}

/// 原因が分かっている失敗。一部の曲だけ失敗したときは counts に原因ごとの曲数が入る。
class DownloadFailedException(
    val failure: DownloadFailure,
    message: String,
    val total: Int = 0,
    val counts: Map<DownloadFailure, Int> = emptyMap(),
    cause: Throwable? = null
) : Exception(message, cause)
