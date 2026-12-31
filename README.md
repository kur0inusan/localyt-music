# localyt_music

YouTubeのプレイリストをダウンロードし、ローカル環境で音楽として再生するためのFlutterアプリです。
Flutter（Dart）によるUIと、ネイティブAndroid（Kotlin）によるYouTube-DL／FFmpeg連携で構成されています。

## 主な機能

- youtube-dl-android を利用したYouTubeプレイリストのダウンロード
- FFmpegによる動画ファイルからMP3への変換
- just_audio によるバックグラウンド再生対応の音楽プレイヤー
- プレイリストのローカル管理（保存・一覧表示）
- 保存済みの曲を選んで作るプレイリスト（セレクト）。曲はコピーせず、パスだけを `selection.json` に保存
- 曲順の並べ替え（タイトル順などの自動と、ドラッグでの手動）。手動の曲順は各プレイリストの `.song_order.json` に保存
- 端末の音量の段階より細かい音量調整（0.5 dB刻み）

## 構成
- 主な依存ライブラリ
  - `youtube-dl-android` v0.18.1: 動画ダウンロード
  - `ffmpeg-kit` v6.1.1: 音声変換
  - `smart-exception-java`: 例外処理

## セットアップ

```bash
flutter pub get
```

## 開発・実行

```bash
flutter analyze
flutter run
flutter run --release
```

## 端末のアプリを更新する（再生履歴を残す）

再生履歴や設定はアプリ専用領域にあり、アンインストールすると消えます。更新は次の手順で上書きします。

```bash
flutter build apk --release --no-tree-shake-icons
adb install -r build/app/outputs/flutter-apk/app-release.apk
```

- `--no-tree-shake-icons` は必ず付けてください。付けないと、使っていないアイコンを削る処理で Material Symbols のフォントが壊れ、再生ボタンなど一部のアイコンが表示されません（APKは約16MB大きくなります）。
- `flutter install` は使わないでください。先にアプリをアンインストールするため、履歴が消えます。
- `flutter run` は通常は上書きですが、インストールに失敗すると（署名が違う場合など）自動でアンインストールして入れ直すため、履歴が消えます。`adb install -r` なら失敗して止まるだけで、履歴は残ります。
- 上書きするには、毎回同じ鍵で署名する必要があります。`android/key.properties` が無いPCでは、そのPCの `~/.android/debug.keystore` で署名されます。複数のPCでビルドする場合は、同じ鍵を使ってください。鍵は必ずバックアップし、git には入れないでください。

## テスト

```bash
flutter test
```

ダウンロード機能のテストは `TestDownloadScreen` を利用します（`main.dart` でコメントアウトを解除）。

## ストレージとパーミッション

- 保存先: `/storage/emulated/0/Download/localyt_music/{playlist_name}/`
- プレイリストURLはSharedPreferencesに保存（キー = プレイリスト名）
- 必要な権限（AndroidManifest.xml）
  - `INTERNET`: コンテンツのダウンロード
  - `WRITE_EXTERNAL_STORAGE`: ファイルの保存
  - `WAKE_LOCK`, `FOREGROUND_SERVICE`, `POST_NOTIFICATIONS`: バックグラウンド再生
  - `FOREGROUND_SERVICE_MEDIA_PLAYBACK`: 音声再生サービス

## 著作権に関する注意

本アプリはYouTube動画のダウンロード・MP3変換機能を含みますが、これは**個人の私的利用を目的としたもの**です。

- ダウンロードしたコンテンツの著作権は、各コンテンツの権利者に帰属します。
- 著作権者の許諾を得ていない音楽・動画のダウンロードや、ダウンロードしたコンテンツの複製・配布・公開・商用利用は、著作権法その他の法令に違反する可能性があります。
- YouTubeの利用規約（Terms of Service）では、明示的に許可された場合を除き、動画・音楽のダウンロードを禁止しています。本アプリの利用にあたっては、利用者ご自身がYouTubeの利用規約を確認し、遵守してください。
- 本アプリの利用により生じたいかなる法的責任についても、開発者は一切の責任を負いません。利用は自己責任で行ってください。
- 本アプリは個人の学習・検証目的で開発されたものであり、Google LLCおよびYouTubeとは無関係です。「YouTube」は Google LLC の商標です。

## 注意
youtubeからのダウンロードはyoutube-dl-androidに依存しています。今後ダウンロード機能が動作しなくなる可能性があります