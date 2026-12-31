import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:localyt_music/models/song.dart';
import 'package:localyt_music/screens/selection_edit_screen.dart';
import 'package:localyt_music/services/file_service.dart';
import 'package:localyt_music/theme/app_palette.dart';
import 'package:localyt_music/theme/app_theme.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory root;
  final PlaylistsManager manager = PlaylistsManager();

  String songPath(String playlist, String title) =>
      p.join(root.path, playlist, '$title.mp3');

  Future<List<String>> pathsOf(String name) async => [
    for (final Song song in await PlaylistManager(
      name,
    ).getSongsWithoutMetadata())
      song.path,
  ];

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    root = Directory.systemTemp.createTempSync('selection_test');
    PlaylistsManager.root = root.path;
    PlaylistManager.forgetAllCachedSongs();
    for (final (String playlist, String title) in [
      ('Rock', 'a'),
      ('Rock', 'b'),
      ('Pop', 'c'),
    ]) {
      File(songPath(playlist, title))
        ..createSync(recursive: true)
        ..writeAsStringSync('mp3');
    }
    File(p.join(root.path, 'Rock', 'a.jpg')).writeAsStringSync('jpg');
  });

  tearDown(() {
    PlaylistsManager.root = PlaylistsManager.storagePath;
    root.deleteSync(recursive: true);
  });

  test('曲をコピーせず、選んだ順に元のファイルを参照する', () async {
    final String c = songPath('Pop', 'c');
    final String a = songPath('Rock', 'a');
    await manager.selections.create('Mix', [c, a, c]);

    final List<Song> songs = await PlaylistManager(
      'Mix',
    ).getSongsWithoutMetadata();
    expect(songs.map((s) => s.path), [c, a]);
    expect(songs.map((s) => s.album), ['Pop', 'Rock']);
    expect(songs.last.thumbnailPath, p.join(root.path, 'Rock', 'a.jpg'));
    expect(
      Directory(
        p.join(root.path, 'Mix'),
      ).listSync().map((e) => p.basename(e.path)),
      ['selection.json'],
    );

    final LibrarySnapshot snapshot = await LibrarySnapshot.load();
    expect(
      {for (final e in snapshot.playlists) e.name: (e.songs, e.isSelection)},
      {'Mix': (2, true), 'Pop': (1, false), 'Rock': (2, false)},
    );
  });

  test('同じ名前のプレイリストは上書きしない', () async {
    await expectLater(
      manager.selections.create('Rock', [songPath('Pop', 'c')]),
      throwsA(isA<FileSystemException>()),
    );
    expect(await manager.selections.isSelection('Rock'), isFalse);
  });

  test('参照元やセレクトの名前を変えても曲が残る', () async {
    await manager.selections.create('Mix', [
      songPath('Rock', 'a'),
      songPath('Pop', 'c'),
    ]);
    await manager.renamePlaylist('Rock', 'ロック');
    await manager.renamePlaylist('Mix', 'Best');
    expect(await pathsOf('Best'), [songPath('ロック', 'a'), songPath('Pop', 'c')]);
  });

  test('セレクトを消しても元の曲は残り、元を消すとセレクトから外れる', () async {
    await manager.selections.create('Mix', [
      songPath('Rock', 'a'),
      songPath('Pop', 'c'),
    ]);
    await manager.selections.create('Temp', [songPath('Rock', 'b')]);
    await manager.deletePlaylist('Temp');
    expect(File(songPath('Rock', 'b')).existsSync(), isTrue);

    await manager.deletePlaylist('Pop');
    expect(await pathsOf('Mix'), [songPath('Rock', 'a')]);
  });

  test('壊れた一覧や保存先の外を指すパスを使わない', () async {
    final File file = File(p.join(root.path, 'Mix', 'selection.json'))
      ..createSync(recursive: true)
      ..writeAsStringSync('{"songs":["../x.mp3","/etc/y.mp3","Rock/a.mp3"]}');
    expect(await manager.selections.readPaths('Mix'), [songPath('Rock', 'a')]);

    file.writeAsStringSync('{');
    await expectLater(
      manager.selections.readPaths('Mix'),
      throwsFormatException,
    );
    expect(await pathsOf('Mix'), isEmpty);
  });

  /// 実際のファイルの読み書きを待ちながら、[finder] が出る(消える)まで進める。
  Future<void> pumpUntil(WidgetTester tester, bool Function() done) async {
    for (int i = 0; i < 100 && !done(); i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(done(), isTrue);
  }

  Future<void> openEditor(WidgetTester tester, {String? name}) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(AppPalette.modernDark),
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute<bool>(
                builder: (_) => SelectionEditScreen(playlistName: name),
              ),
            ),
            child: const Text('open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await pumpUntil(tester, () => find.byType(TextField).evaluate().isNotEmpty);
    await tester.pump(const Duration(seconds: 1));
  }

  testWidgets('曲を選んで作成し、あとから選び直せる', (tester) async {
    await openEditor(tester);
    await tester.tap(find.text('c'));
    await tester.enterText(find.byType(TextField).last, 'B');
    await tester.pump();
    expect(find.text('a'), findsNothing);
    await tester.tap(find.text('b'));
    await tester.pump();
    await tester.enterText(find.byType(TextField).first, 'Mix');
    await tester.tap(find.text('2曲で作成'));
    await pumpUntil(
      tester,
      () => find.byType(SelectionEditScreen).evaluate().isEmpty,
    );
    expect(await tester.runAsync(() => manager.selections.readPaths('Mix')), [
      songPath('Pop', 'c'),
      songPath('Rock', 'b'),
    ]);

    // 今は無い曲の参照は、選び直しても失わない
    await tester.runAsync(
      () => manager.selections.save('Mix', [
        songPath('Pop', 'c'),
        songPath('Gone', 'x'),
      ]),
    );
    await openEditor(tester, name: 'Mix');
    expect(find.text('1曲を保存'), findsOneWidget);
    await tester.tap(find.text('a'));
    await tester.pump();
    await tester.tap(find.text('2曲を保存'));
    await pumpUntil(
      tester,
      () => find.byType(SelectionEditScreen).evaluate().isEmpty,
    );
    expect(await tester.runAsync(() => manager.selections.readPaths('Mix')), [
      songPath('Pop', 'c'),
      songPath('Rock', 'a'),
      songPath('Gone', 'x'),
    ]);
  });
}
