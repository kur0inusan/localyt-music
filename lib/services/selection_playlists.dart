import 'dart:convert';
import 'dart:developer' as developer;
import 'dart:io';

import 'package:path/path.dart' as p;

/// 保存済みの曲から選んで作るプレイリスト(セレクト)の、参照先の一覧を読み書きする。
///
/// 曲はコピーしない。`{root}/{プレイリスト名}/selection.json` に、曲のパスを
/// [root] からの相対パスで並べておく。普通のプレイリストと同じくフォルダなので、
/// 一覧・並べ替え・名前変更・削除は同じ仕組みで動き、削除しても元の曲は残る。
class SelectionPlaylists {
  const SelectionPlaylists(this.root);

  static const String fileName = 'selection.json';

  final String root;

  File _file(String playlistName) => File(p.join(root, playlistName, fileName));

  Future<bool> isSelection(String playlistName) => _file(playlistName).exists();

  /// 曲のパスを選んだ順に返す。もう無い曲のパスも含む。
  /// 読めなければ例外を投げる(空と取り違えて上書きしないように)。
  Future<List<String>> readPaths(String playlistName) async {
    final Object? json = jsonDecode(await _file(playlistName).readAsString());
    final Object? songs = json is Map ? json['songs'] : null;
    if (songs is! List) {
      throw const FormatException('プレイリストの内容を読み取れません');
    }
    final Set<String> paths = {};
    for (final String relative in songs.whereType<String>()) {
      final String path = p.normalize(p.join(root, relative));
      // 保存先の外を指すパスは使わない
      if (p.isWithin(root, path)) paths.add(path);
    }
    return paths.toList();
  }

  /// 新しく作る。同じ名前のフォルダがあれば例外を投げる。
  Future<void> create(String playlistName, List<String> paths) async {
    final Directory dir = _file(playlistName).parent;
    if (await dir.exists()) {
      throw FileSystemException('同じ名前のプレイリストが既に存在します', dir.path);
    }
    await dir.create(recursive: true);
    try {
      await save(playlistName, paths);
    } catch (_) {
      // 中身のないプレイリストを残さない(空のフォルダのときだけ消える)
      try {
        await dir.delete();
      } on FileSystemException {
        // 消せなくても、元の失敗を伝える
      }
      rethrow;
    }
  }

  Future<void> save(String playlistName, List<String> paths) async {
    final File file = _file(playlistName);
    final File temp = File('${file.path}.tmp');
    try {
      // 書き込みの途中で壊れないよう、一時ファイルに書いてから置き換える
      await temp.writeAsString(
        jsonEncode({
          'songs': [
            for (final String path in paths.toSet())
              p.relative(path, from: root),
          ],
        }),
        flush: true,
      );
      await temp.rename(file.path);
    } catch (_) {
      try {
        if (await temp.exists()) await temp.delete();
      } on FileSystemException {
        // 消せなくても、元の失敗を伝える
      }
      rethrow;
    }
  }

  /// 参照元のプレイリストの名前が変わったとき、全セレクトの参照先を直す。
  Future<void> replaceSource(String oldName, String newName) async {
    final String oldDir = p.join(root, oldName);
    final String newDir = p.join(root, newName);
    await for (final FileSystemEntity entity in Directory(root).list()) {
      if (entity is! Directory) continue;
      final String name = p.basename(entity.path);
      try {
        if (!await isSelection(name)) continue;
        final List<String> paths = await readPaths(name);
        if (!paths.any((path) => p.isWithin(oldDir, path))) continue;
        await save(name, [
          for (final String path in paths)
            p.isWithin(oldDir, path)
                ? p.join(newDir, p.relative(path, from: oldDir))
                : path,
        ]);
      } catch (e, stackTrace) {
        // 1つ直せなくても、残りのセレクトは直す
        developer.log(
          'Failed to update selection playlist: $name',
          error: e,
          stackTrace: stackTrace,
        );
      }
    }
  }
}
