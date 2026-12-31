/// プレイリスト名として使えるか調べ、使えなければ理由を返す。
/// 名前はそのままフォルダ名になる。
String? validatePlaylistName(String? value) {
  final String name = value?.trim() ?? '';
  if (name.isEmpty) {
    return 'プレイリスト名を入力してください';
  }
  if (RegExp(r'[\\/:*?"<>|]').hasMatch(name)) {
    return '名前にこれらの文字は使用できません: \\ / : * ? " < > |';
  }
  if (name.startsWith('.')) {
    return '名前の先頭に「.」は使用できません';
  }
  if (name.length > 30) {
    return '30文字以内にしてください';
  }
  return null;
}
