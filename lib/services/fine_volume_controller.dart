import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 端末の音量ボタンの1段より細かい音量調整の値を保持し、永続化するコントローラ。
///
/// 端末の音量には触れず、アプリの出力だけを [stepDb] 刻みで下げる。実際の音量は
/// 「端末の音量 × [gain]」になる。耳に均等に聞こえるよう dB で刻む。
class FineVolumeController extends ChangeNotifier {
  FineVolumeController._();

  static final FineVolumeController instance = FineVolumeController._();

  static const String _kSteps = 'fine_volume_steps';

  /// 1段の大きさと、下げられる段数(0.5 dB × 40 = 最大 20 dB)。
  static const double stepDb = 0.5;
  static const int maxSteps = 40;

  int _steps = 0;

  /// 端末の音量から何段下げているか。0 なら端末の音量のまま。
  int get steps => _steps;

  /// プレイヤーに渡す音量(0〜1)。
  double get gain => math.pow(10, -_steps * stepDb / 20).toDouble();

  String get label => labelFor(_steps);

  static String labelFor(int steps) =>
      steps == 0 ? '±0 dB' : '−${(steps * stepDb).toStringAsFixed(1)} dB';

  /// 起動時に保存済みの設定を読み込む。
  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    _steps = (prefs.getInt(_kSteps) ?? 0).clamp(0, maxSteps);
    notifyListeners();
  }

  Future<void> setSteps(int value) async {
    final int steps = value.clamp(0, maxSteps);
    if (_steps == steps) return;
    _steps = steps;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_kSteps, steps);
  }
}
