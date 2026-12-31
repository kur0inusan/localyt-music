/// ダウンロードに失敗した原因。[code] はネイティブ側の DownloadFailure などと対応する。
enum DownloadFailureReason {
  storageFull(
    'storage_full',
    '空き容量が足りません',
    '不要なファイルやアプリを削除して空き容量を増やしてから、もう一度お試しください。',
  ),
  storagePermission(
    'storage_permission',
    'ストレージに書き込む権限がありません',
    '端末の設定で、このアプリにファイルへのアクセスを許可してください。',
  ),
  network('network', '通信できませんでした', '電波やWi-Fiの状態を確認して、もう一度お試しください。'),
  notFound(
    'not_found',
    '見つからないか、公開されていません',
    'URLが正しいか、YouTubeで「公開」か「限定公開」になっているかを確認してください。',
  ),
  invalidUrl(
    'INVALID_URL',
    'URLが正しくありません',
    'https:// から始まる、YouTubeのプレイリストのURLを入力してください。',
  ),
  busy('DOWNLOAD_BUSY', '別のダウンロードが進行中です', '終わってから、もう一度お試しください。'),
  processing(
    'processing',
    '処理中に問題が発生しました',
    '時間をおいてもう一度お試しください。YouTube側の一時的な制限の場合もあります。',
  );

  const DownloadFailureReason(this.code, this.label, this.advice);

  final String code;
  final String label;
  final String advice;

  static DownloadFailureReason fromCode(Object? code) =>
      values.where((reason) => reason.code == code).firstOrNull ?? processing;
}

/// 原因の分かるダウンロードの失敗。そのまま画面に出せる文言を持つ。
class DownloadException implements Exception {
  const DownloadException(
    this.reason, {
    this.rawMessage = '',
    this.total = 0,
    this.counts = const {},
  });

  factory DownloadException.fromEvent(Map<Object?, Object?> event) {
    final Object? counts = event['counts'];
    return DownloadException(
      DownloadFailureReason.fromCode(event['reason']),
      rawMessage: event['message']?.toString() ?? '',
      total: (event['total'] as num?)?.toInt() ?? 0,
      counts: {
        if (counts is Map)
          for (final MapEntry<Object?, Object?> entry in counts.entries)
            DownloadFailureReason.fromCode(entry.key): (entry.value as num)
                .toInt(),
      },
    );
  }

  final DownloadFailureReason reason;

  /// yt-dlp などが出した元の文言。
  final String rawMessage;

  /// 一部の曲だけ失敗したときの、対象の曲数と原因ごとの失敗した曲数。
  final int total;
  final Map<DownloadFailureReason, int> counts;

  int get _failed => counts.values.fold(0, (sum, count) => sum + count);

  String get title =>
      counts.isEmpty ? reason.label : '$total曲中$_failed曲を保存できませんでした';

  String get detail => [
    if (counts.isNotEmpty)
      for (final MapEntry(:key, :value) in counts.entries)
        '・${key.label}: $value曲',
    reason.advice,
    if (counts.isNotEmpty) '原因が解消したあとにプレイリストを更新すると、保存できなかった曲を取り直せます。',
    // 原因を絞れないときだけ、調べる手がかりとして元の文言も出す
    if (reason == DownloadFailureReason.processing && rawMessage.isNotEmpty)
      '詳細: ${_shorten(rawMessage)}',
  ].join('\n');

  static String _shorten(String message) {
    final String line = message.trim().split('\n').last;
    return line.length <= 200 ? line : '${line.substring(0, 200)}…';
  }

  @override
  String toString() => '$title\n$detail';
}
