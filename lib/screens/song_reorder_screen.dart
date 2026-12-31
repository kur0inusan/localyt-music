import 'package:flutter/material.dart';
import 'package:localyt_music/models/song.dart';
import 'package:localyt_music/theme/app_palette.dart';
import 'package:localyt_music/widgets/song_row.dart';
import 'package:material_symbols_icons/symbols.dart';

/// 曲をドラッグして並べ替える画面。保存を押したら並べた曲を返して閉じる。
class SongReorderScreen extends StatefulWidget {
  const SongReorderScreen({super.key, required this.songs});

  final List<Song> songs;

  @override
  State<SongReorderScreen> createState() => _SongReorderScreenState();
}

class _SongReorderScreenState extends State<SongReorderScreen> {
  late final List<Song> _songs = List<Song>.of(widget.songs);
  bool _changed = false;

  void _reorder(int oldIndex, int newIndex) {
    if (newIndex > oldIndex) newIndex -= 1;
    if (oldIndex == newIndex) return;
    setState(() {
      _songs.insert(newIndex, _songs.removeAt(oldIndex));
      _changed = true;
    });
  }

  Future<void> _confirmDiscard() async {
    final bool? discard = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('並べ替えを破棄しますか？'),
        content: const Text('変更した曲順は保存されていません。'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('続ける'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('破棄'),
          ),
        ],
      ),
    );
    if (discard == true && mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    return PopScope<List<Song>>(
      canPop: !_changed,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _confirmDiscard();
      },
      child: Scaffold(
        appBar: AppBar(
          title: const Text('曲を並べ替え'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, _songs),
              child: const Text('保存'),
            ),
            const SizedBox(width: 8),
          ],
        ),
        body: ReorderableListView.builder(
          padding: EdgeInsets.only(
            bottom: MediaQuery.paddingOf(context).bottom,
          ),
          buildDefaultDragHandles: false,
          itemExtent: SongRow.height,
          onReorder: _reorder,
          proxyDecorator: (child, index, animation) => Material(
            color: palette.surface,
            borderRadius: BorderRadius.circular(palette.radiusArtLarge),
            child: child,
          ),
          itemCount: _songs.length,
          itemBuilder: (context, index) => SongRow(
            key: ValueKey(_songs[index].path),
            song: _songs[index],
            trailing: ReorderableDragStartListener(
              index: index,
              child: SizedBox(
                width: 44,
                height: 44,
                child: Tooltip(
                  message: 'ドラッグして並べ替え',
                  child: Icon(
                    Symbols.drag_indicator_rounded,
                    color: palette.textFaint,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
