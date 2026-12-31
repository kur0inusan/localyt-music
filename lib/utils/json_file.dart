import 'dart:convert';
import 'dart:io';

/// JSONを書き込む。途中で壊れないよう、一時ファイルに書いてから置き換える。
Future<void> writeJsonFile(File file, Object json) async {
  final File temp = File('${file.path}.tmp');
  try {
    await temp.writeAsString(jsonEncode(json), flush: true);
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
