import 'dart:convert';
import 'dart:developer' as developer;
import 'dart:io';

import 'package:localyt_music/models/song.dart';
import 'package:localyt_music/services/selection_playlists.dart';
import 'package:localyt_music/utils/json_file.dart';
import 'package:path/path.dart' as p;

/// 手で並べた曲順。
class SongOrder {
  const SongOrder({this.active = false, this.paths = const []});

  /// この順で表示するか。自動の並び順に切り替えても、曲順は消さずに残す。
  final bool active;

  /// 並べた順の曲のパス。
  final List<String> paths;

  /// [songs] を並べた順にする。並べた後に増えた曲は、[songs] での順のまま末尾に置く。
  List<Song> apply(List<Song> songs) {
    final Map<String, Song> remaining = {
      for (final Song song in songs) song.path: song,
    };
    return [
      for (final String path in paths) ?remaining.remove(path),
      ...remaining.values,
    ];
  }
}

/// 手で並べた曲順を、プレイリストのフォルダに読み書きする。
///
/// フォルダの中に置くので、名前の変更・削除・アプリの入れ直しに自然に付いてくる。
/// セレクトの曲順は selection.json の並びをそのまま使い、ここには使うかどうかだけ置く。
class SongOrders {
  const SongOrders(this.root);

  static const String fileName = '.song_order.json';

  final String root;

  File _file(String playlistName) => File(p.join(root, playlistName, fileName));

  Future<SongOrder> load(String playlistName) async {
    try {
      final File file = _file(playlistName);
      if (!await file.exists()) return _withSelection(playlistName, false, []);
      final Object? json = jsonDecode(await file.readAsString());
      if (json is! Map) return const SongOrder();
      final Object? songs = json['songs'];
      return await _withSelection(playlistName, json['active'] == true, [
        if (songs is List)
          for (final String relative in songs.whereType<String>())
            p.normalize(p.join(root, playlistName, relative)),
      ]);
    } catch (e, stackTrace) {
      // 読めなくても曲は表示できるので、自動の並び順で出す
      developer.log(
        'Failed to read song order',
        error: e,
        stackTrace: stackTrace,
      );
      return const SongOrder();
    }
  }

  Future<SongOrder> _withSelection(
    String playlistName,
    bool active,
    List<String> paths,
  ) async {
    final SelectionPlaylists selections = SelectionPlaylists(root);
    return SongOrder(
      active: active,
      paths: await selections.isSelection(playlistName)
          ? await selections.readPaths(playlistName)
          : paths,
    );
  }

  Future<void> save(String playlistName, SongOrder order) async {
    final SelectionPlaylists selections = SelectionPlaylists(root);
    final bool isSelection = await selections.isSelection(playlistName);
    if (isSelection) {
      // 今は見つからない曲も、戻ってきたときのために残す
      final List<String> saved = await selections.readPaths(playlistName);
      final Set<String> known = saved.toSet();
      await selections.save(playlistName, [
        ...order.paths.where(known.contains),
        ...saved,
      ]);
    }
    await writeJsonFile(_file(playlistName), {
      'active': order.active,
      if (!isSelection)
        'songs': [
          for (final String path in order.paths)
            p.relative(path, from: p.join(root, playlistName)),
        ],
    });
  }
}
