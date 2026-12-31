import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:localyt_music/models/song.dart';
import 'package:localyt_music/screens/song_reorder_screen.dart';
import 'package:localyt_music/services/file_service.dart';
import 'package:localyt_music/services/song_orders.dart';
import 'package:localyt_music/theme/app_palette.dart';
import 'package:localyt_music/theme/app_theme.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';

Song song(String path) => Song(p.basenameWithoutExtension(path), '', '', path);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('保存', () {
    late Directory root;
    final PlaylistsManager manager = PlaylistsManager();
    String path(String playlist, String title) =>
        p.join(root.path, playlist, '$title.mp3');

    setUp(() {
      SharedPreferences.setMockInitialValues({});
      root = Directory.systemTemp.createTempSync('song_orders_test');
      PlaylistsManager.root = root.path;
      PlaylistManager.forgetAllCachedSongs();
      for (final String title in ['a', 'b', 'c']) {
        File(path('Rock', title)).createSync(recursive: true);
      }
    });
    tearDown(() {
      PlaylistsManager.root = PlaylistsManager.storagePath;
      root.deleteSync(recursive: true);
    });

    test('名前を変えても曲順が残る', () async {
      await PlaylistManager.saveOrder(
        'Rock',
        SongOrder(active: true, paths: [path('Rock', 'c'), path('Rock', 'a')]),
      );
      await manager.renamePlaylist('Rock', 'Metal');
      expect(PlaylistManager.cachedOrder('Rock'), isNull);
      final SongOrder order = await PlaylistManager.loadOrder('Metal');
      expect(order.active, isTrue);
      expect(order.paths, [path('Metal', 'c'), path('Metal', 'a')]);
    });

    test('消えた曲は飛ばし、増えた曲は末尾に置く', () {
      const SongOrder order = SongOrder(paths: ['c', 'gone', 'a']);
      expect(
        order.apply([song('a'), song('b'), song('c')]).map((s) => s.path),
        ['c', 'a', 'b'],
      );
    });

    test('壊れたファイルなら自動の並び順に戻る', () async {
      File(
        p.join(root.path, 'Rock', SongOrders.fileName),
      ).writeAsStringSync('{');
      expect((await manager.songOrders.load('Rock')).active, isFalse);
    });

    test('セレクトは選んだ順を並べ替え、見つからない曲も残す', () async {
      final [a, b, gone] = [
        path('Rock', 'a'),
        path('Rock', 'b'),
        path('Rock', 'gone'),
      ];
      await manager.selections.create('Mix', [a, gone, b]);
      expect((await manager.songOrders.load('Mix')).active, isFalse);
      await manager.songOrders.save(
        'Mix',
        SongOrder(active: true, paths: [b, a]),
      );
      final SongOrder order = await manager.songOrders.load('Mix');
      expect(order.active, isTrue);
      expect(order.paths, [b, a, gone]);
      // 元のプレイリストの名前を変えても順番は変わらない
      await manager.renamePlaylist('Rock', 'Metal');
      expect((await manager.songOrders.load('Mix')).paths, [
        path('Metal', 'b'),
        path('Metal', 'a'),
        path('Metal', 'gone'),
      ]);
    });
  });

  group('並べ替え画面', () {
    late List<Song>? result;
    late bool closed;

    Future<void> openAndDrag(WidgetTester tester) async {
      result = null;
      closed = false;
      await tester.pumpWidget(
        MaterialApp(
          theme: buildAppTheme(AppPalette.modernDark),
          home: Builder(
            builder: (context) => TextButton(
              onPressed: () async {
                result = await Navigator.push<List<Song>>(
                  context,
                  MaterialPageRoute(
                    builder: (_) => SongReorderScreen(
                      songs: [song('a'), song('b'), song('c')],
                    ),
                  ),
                );
                closed = true;
              },
              child: const Text('open'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      final TestGesture drag = await tester.startGesture(
        tester.getCenter(find.byIcon(Symbols.drag_indicator_rounded).first),
      );
      await tester.pump(const Duration(milliseconds: 100));
      for (int i = 0; i < 5; i++) {
        await drag.moveBy(const Offset(0, 30));
        await tester.pump(const Duration(milliseconds: 50));
      }
      await drag.up();
      await tester.pumpAndSettle();
    }

    testWidgets('ドラッグした順を保存で返す', (tester) async {
      await openAndDrag(tester);
      await tester.tap(find.text('保存'));
      await tester.pumpAndSettle();
      expect(result?.map((s) => s.path), ['b', 'c', 'a']);
    });

    testWidgets('保存せずに戻るときは確認する', (tester) async {
      await openAndDrag(tester);
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(closed, isFalse);
      await tester.tap(find.text('破棄'));
      await tester.pumpAndSettle();
      expect(closed, isTrue);
      expect(result, isNull);
    });
  });
}
