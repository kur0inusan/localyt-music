import 'package:flutter_test/flutter_test.dart';
import 'package:localyt_music/services/download_exception.dart';
import 'package:localyt_music/services/yt_dl_service.dart';

DownloadException errorOf(Map<String, Object?> event) =>
    DownloadEvent.fromPlatform({'type': 'error', ...event}).error!;

void main() {
  test('原因ごとに違う文言になる', () {
    final Set<String> titles = {
      for (final code in [
        'storage_full',
        'storage_permission',
        'network',
        'not_found',
        'processing',
      ])
        errorOf({'reason': code, 'total': 0, 'counts': {}}).title,
    };
    expect(titles, hasLength(5));
  });

  test('一部の曲だけ失敗したときは曲数と内訳を出す', () {
    final DownloadException error = errorOf({
      'reason': 'not_found',
      'message': 'Private video',
      'total': 10,
      'counts': {'not_found': 2, 'storage_full': 1},
    });
    expect(error.title, '10曲中3曲を保存できませんでした');
    expect(error.detail, contains('・見つからないか、公開されていません: 2曲'));
    expect(error.detail, contains('・空き容量が足りません: 1曲'));
    expect(error.detail, contains('プレイリストを更新すると'));
    expect(error.detail, isNot(contains('Private video')));
  });

  test('原因が分からないときは処理の問題とし、元の文言を添える', () {
    final DownloadException error = errorOf({'message': 'something odd'});
    expect(error.reason, DownloadFailureReason.processing);
    expect(error.detail, contains('something odd'));
  });
}
