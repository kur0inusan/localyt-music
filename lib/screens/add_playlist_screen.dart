import 'dart:async';
import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:localyt_music/services/download_exception.dart';
import 'package:localyt_music/services/file_service.dart';
import 'package:localyt_music/services/library_events.dart';
import 'package:localyt_music/services/yt_dl_service.dart';
import 'package:localyt_music/utils/playlist_name.dart';
import 'package:localyt_music/widgets/network_warning.dart';

class AddPlaylistScreen extends StatefulWidget {
  const AddPlaylistScreen({super.key});
  @override
  State<AddPlaylistScreen> createState() => _AddPlaylistScreenState();
}

class _AddPlaylistScreenState extends State<AddPlaylistScreen> {
  final _formKey = GlobalKey<FormState>();
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _urlController = TextEditingController();
  final PlaylistsManager _playlistManager = PlaylistsManager();

  double _progress = 0.0;
  bool _isDownloading = false;
  String _statusText = 'Ready';
  DownloadException? _error;
  StreamSubscription? _progressSubscription;

  @override
  void initState() {
    super.initState();
    // Subscribe to download progress stream
    _progressSubscription = YTDLService.progressStream.listen(
      (progress) {
        if (!mounted) return;
        // エラー(負の値)は、原因と一緒に startDownload の例外で受け取る
        if (progress < 0) return;
        setState(() {
          _progress = progress;
          if (progress >= 100.0) {
            _isDownloading = false;
            _statusText = 'ダウンロード完了';
          } else {
            _statusText = 'ダウンロード中... ${progress.toStringAsFixed(1)}%';
          }
        });
      },
      onError: (error) {
        if (!mounted) return;
        setState(() {
          _isDownloading = false;
          _statusText = 'エラー';
        });
        _showSnackBar('エラー: $error');
      },
    );
  }

  @override
  void dispose() {
    _progressSubscription?.cancel();
    _nameController.dispose();
    _urlController.dispose();
    super.dispose();
  }

  void _showSnackBar(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  // Basic URL validation (checking for youtube link)
  String? _validateUrl(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'プレイリストのURLを入力してください';
    }
    if (!value.contains('youtube.com') && !value.contains('youtu.be')) {
      return 'Youtubeのリンクを入力してください';
    }
    if (!value.contains('list=')) {
      return 'プレイリストのURLを入力してください';
    }
    return null;
  }

  void _startDownloadAndSave() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    if (_isDownloading) return;

    final String playlistName = _nameController.text.trim();
    final String url = _urlController.text.trim();

    if (await _playlistManager.playlistNameExists(playlistName)) {
      _showSnackBar('既に存在するプレイリスト名です');
      return;
    }

    // Wi-Fi以外の回線では通信量の警告を出し、続行するか確認する
    if (!mounted) return;
    final bool proceed = await confirmProceedOnCurrentNetwork(context);
    if (!proceed) return;

    // URLはダウンロード開始時点で保存する。ダウンロードはバックグラウンドの
    // フォアグラウンドサービスで継続するため、この画面を閉じても同期用の
    // URL情報が残るようにしておく。
    await _playlistManager.savePlaylistURL(playlistName, url);

    setState(() {
      _isDownloading = true;
      _error = null;
      _progress = 0.0;
      _statusText = 'ダウンロードを開始します...';
    });

    try {
      // ダウンロードの実体はネイティブのサービスに委譲される。
      // このFutureは実際の完了イベントを受け取るまで待機する。
      await YTDLService.startDownload(url, playlistName);
      // この画面を閉じた後に完了しても、ホームとライブラリには反映する
      LibraryEvents.instance.notifyChanged();
      if (mounted) {
        _showSnackBar('ダウンロードが完了しました');
        Navigator.pop(context, true);
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isDownloading = false;
          _progress = 0.0;
          _error = e is DownloadException
              ? e
              : DownloadException(
                  DownloadFailureReason.processing,
                  rawMessage: '$e',
                );
        });
      }
      // サービス開始前の失敗なら保存情報を取り消す。ダウンロード途中で
      // フォルダが作られている場合は、再試行できるようURLを残しておく。
      if (!await _playlistManager.playlistExists(playlistName)) {
        await _playlistManager.deletePlaylistURL(playlistName);
      } else {
        // 一部の曲は保存できているので、ホームとライブラリに反映する
        LibraryEvents.instance.notifyChanged();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      // ダウンロードはバックグラウンドで継続するため、いつでも画面を離れてよい
      canPop: true,
      child: Scaffold(
        appBar: AppBar(title: const Text('プレイリストを追加')),
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(20.0),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SizedBox(height: 10),
                Text(
                  'YouTubeのプレイリストを端末にダウンロードします',
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                    fontSize: 13,
                  ),
                ),
                const SizedBox(height: 30),

                TextFormField(
                  controller: _nameController,
                  enabled: !_isDownloading,
                  decoration: const InputDecoration(
                    labelText: 'プレイリスト名 (表示名)',
                    hintText: '勉強用',
                    prefixIcon: Icon(Symbols.folder_rounded),
                  ),
                  validator: validatePlaylistName,
                ),
                const SizedBox(height: 20),

                TextFormField(
                  controller: _urlController,
                  enabled: !_isDownloading,
                  decoration: const InputDecoration(
                    labelText: 'プレイリストURL',
                    hintText: 'https://www.youtube.com/playlist?list=...',
                    prefixIcon: Icon(Symbols.link_rounded),
                  ),
                  validator: _validateUrl,
                ),
                const SizedBox(height: 30),

                if (_isDownloading || _progress > 0.0) ...[
                  LinearProgressIndicator(value: _progress / 100.0),
                  const SizedBox(height: 12),
                  Text(
                    _statusText,
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 20),
                ],

                if (_error case final DownloadException error) ...[
                  _DownloadErrorCard(error: error),
                  const SizedBox(height: 20),
                ],

                FilledButton.icon(
                  onPressed: _isDownloading ? null : _startDownloadAndSave,
                  icon: _isDownloading
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Symbols.download_rounded),
                  label: Text(_isDownloading ? 'ダウンロード中...' : 'ダウンロードして追加する'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// 失敗の原因と対処。読み終える前に消えないよう、スナックバーではなく画面に出す。
class _DownloadErrorCard extends StatelessWidget {
  const _DownloadErrorCard({required this.error});

  final DownloadException error;

  @override
  Widget build(BuildContext context) {
    final ColorScheme colors = Theme.of(context).colorScheme;
    return Semantics(
      liveRegion: true,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: colors.errorContainer,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              error.title,
              style: TextStyle(
                color: colors.onErrorContainer,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              error.detail,
              style: TextStyle(color: colors.onErrorContainer, fontSize: 13),
            ),
          ],
        ),
      ),
    );
  }
}
