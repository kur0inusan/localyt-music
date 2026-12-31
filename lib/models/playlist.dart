class Playlist {
  String name;
  int songs;

  /// 保存済みの曲から選んで作ったプレイリスト(曲は参照で、コピーは持たない)。
  final bool isSelection;

  Playlist(this.name, this.songs, {this.isSelection = false});
}
