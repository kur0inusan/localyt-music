import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:localyt_music/models/song.dart';
import 'package:localyt_music/services/file_service.dart';
import 'package:localyt_music/services/library_events.dart';
import 'package:localyt_music/theme/app_palette.dart';
import 'package:localyt_music/utils/display_title.dart';
import 'package:localyt_music/utils/playlist_name.dart';
import 'package:localyt_music/widgets/song_row.dart';

/// 保存済みの曲を選んで、セレクトのプレイリストを作る・曲を選び直す画面。
/// 曲はコピーせず、選んだ曲のパスだけを保存する。保存したら true を返して閉じる。
class SelectionEditScreen extends StatefulWidget {
  const SelectionEditScreen({super.key, this.playlistName});

  /// 曲を選び直すプレイリスト。null なら新しく作る。
  final String? playlistName;

  @override
  State<SelectionEditScreen> createState() => _SelectionEditScreenState();
}

class _SelectionEditScreenState extends State<SelectionEditScreen> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _searchController = TextEditingController();
  final PlaylistsManager _manager = PlaylistsManager();

  /// 元のプレイリストごとの曲。
  List<({String name, List<Song> songs})> _sources = [];

  /// 選んだ曲のパス(選んだ順)。
  final Set<String> _selected = {};

  /// 保存済みだが、今は見つからない曲のパス。戻ってきたときのために残す。
  final Set<String> _missing = {};
  bool _isLoading = true;
  bool _isSaving = false;
  String? _errorText;

  bool get _isNew => widget.playlistName == null;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final List<String> saved = _isNew
          ? const []
          : await _manager.selections.readPaths(widget.playlistName!);
      final List<({String name, List<Song> songs})> sources = [];
      for (final String name in await _manager.getPlaylistNames()) {
        if (await _manager.selections.isSelection(name)) continue;
        final List<Song> songs = await PlaylistManager(
          name,
        ).getPlaylistSongs(name);
        if (songs.isNotEmpty) sources.add((name: name, songs: songs));
      }
      if (!mounted) return;
      final Set<String> available = {
        for (final source in sources)
          for (final Song song in source.songs) song.path,
      };
      setState(() {
        _sources = sources;
        _selected.addAll(saved.where(available.contains));
        _missing.addAll(saved.where((path) => !available.contains(path)));
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorText = '曲を読み込めませんでした: $e';
        _isLoading = false;
      });
    }
  }

  void _toggle(Song song) {
    if (_isSaving) return;
    setState(() {
      if (!_selected.remove(song.path)) _selected.add(song.path);
    });
  }

  void _showSnackBar(String message) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _save() async {
    if (_isSaving) return;
    if (_isNew && !_formKey.currentState!.validate()) return;
    setState(() => _isSaving = true);

    final List<String> paths = [..._selected, ..._missing];
    try {
      if (_isNew) {
        final String name = _nameController.text.trim();
        if (await _manager.playlistNameExists(name)) {
          if (!mounted) return;
          setState(() => _isSaving = false);
          _showSnackBar('既に存在するプレイリスト名です');
          return;
        }
        await _manager.selections.create(name, paths);
      } else {
        await _manager.selections.save(widget.playlistName!, paths);
      }
      LibraryEvents.instance.notifyChanged();
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _isSaving = false);
      _showSnackBar('保存に失敗しました: $e');
    }
  }

  /// 検索に合う曲を、元のプレイリスト名の見出し([String])と交互に並べる。
  List<Object> _buildItems() {
    final String query = _searchController.text.trim().toLowerCase();
    final List<Object> items = [];
    for (final source in _sources) {
      final Iterable<Song> songs = query.isEmpty
          ? source.songs
          : source.songs.where(
              (song) =>
                  song.title.toLowerCase().contains(query) ||
                  song.artist.toLowerCase().contains(query),
            );
      if (songs.isEmpty) continue;
      items
        ..add(source.name)
        ..addAll(songs);
    }
    return items;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(_isNew ? 'セレクトを作成' : '曲を選ぶ')),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _errorText != null || _sources.isEmpty
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  _errorText ?? '保存済みの曲がありません',
                  textAlign: TextAlign.center,
                ),
              ),
            )
          : _buildEditor(AppPalette.of(context)),
    );
  }

  Widget _buildEditor(AppPalette palette) {
    final List<Object> items = _buildItems();
    return Column(
      children: [
        if (_isNew)
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
            child: Form(
              key: _formKey,
              child: TextFormField(
                controller: _nameController,
                enabled: !_isSaving,
                decoration: const InputDecoration(
                  labelText: 'プレイリスト名',
                  prefixIcon: Icon(Symbols.folder_rounded),
                ),
                validator: validatePlaylistName,
              ),
            ),
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
          child: TextField(
            controller: _searchController,
            decoration: const InputDecoration(
              hintText: '曲名・アーティストで絞り込み',
              prefixIcon: Icon(Symbols.search_rounded),
            ),
            onChanged: (_) => setState(() {}),
          ),
        ),
        Expanded(
          child: items.isEmpty
              ? Center(
                  child: Text(
                    '一致する曲がありません',
                    style: TextStyle(color: palette.textMuted),
                  ),
                )
              : ListView.builder(
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
                  itemCount: items.length,
                  itemBuilder: (context, index) => switch (items[index]) {
                    final Song song => _buildSong(song, palette),
                    final Object name => Padding(
                      padding: const EdgeInsets.fromLTRB(20, 16, 20, 6),
                      child: Text(
                        '$name',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12,
                          color: palette.textMuted,
                        ),
                      ),
                    ),
                  },
                ),
        ),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 10, 20, 12),
            child: SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: _isSaving || (_isNew && _selected.isEmpty)
                    ? null
                    : _save,
                child: Text(
                  _isNew
                      ? '${_selected.length}曲で作成'
                      : '${_selected.length}曲を保存',
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildSong(Song song, AppPalette palette) {
    final bool selected = _selected.contains(song.path);
    return Semantics(
      key: ValueKey(song.path),
      checked: selected,
      label: displayTitle(song),
      excludeSemantics: true,
      onTap: () => _toggle(song),
      child: SongRow(
        song: song,
        onTap: () => _toggle(song),
        trailing: Icon(
          selected
              ? Symbols.check_circle_rounded
              : Symbols.radio_button_unchecked_rounded,
          fill: selected ? 1 : 0,
          color: selected ? palette.accent : palette.textFaint,
        ),
      ),
    );
  }
}
