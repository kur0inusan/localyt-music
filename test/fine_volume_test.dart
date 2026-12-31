import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:localyt_music/services/audio_player_service.dart';
import 'package:localyt_music/services/fine_volume_controller.dart';
import 'package:localyt_music/theme/app_palette.dart';
import 'package:localyt_music/theme/app_theme.dart';
import 'package:localyt_music/widgets/fine_volume_sheet.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final FineVolumeController volume = FineVolumeController.instance;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await volume.load();
  });

  test('0.5 dB刻みで音量が下がり、範囲外の値は収める', () async {
    expect(volume.gain, 1);
    await volume.setSteps(12);
    expect(volume.gain, closeTo(0.501, 0.001));
    await volume.setSteps(999);
    expect(volume.gain, closeTo(0.1, 0.0001));
    await volume.setSteps(-1);
    expect(volume.gain, 1);
  });

  test('保存した値を読み込む', () async {
    await volume.setSteps(7);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getInt('fine_volume_steps'), 7);
    SharedPreferences.setMockInitialValues({'fine_volume_steps': 3});
    await volume.load();
    expect(volume.label, '−1.5 dB');
  });

  test('割り込みの後に音量が上げられても、微調整の値へ戻す', () async {
    final player = AudioPlayerService.instance.player;
    await volume.setSteps(20);
    await player.setVolume(player.volume * 2);
    await pumpEventQueue();
    expect(player.volume, volume.gain);
  });

  testWidgets('シートの操作がプレイヤーの音量に反映される', (tester) async {
    final player = AudioPlayerService.instance.player;
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(AppPalette.modernDark),
        home: const Scaffold(body: Center(child: FineVolumeButton())),
      ),
    );
    await tester.tap(find.byType(FineVolumeButton));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('少し小さく'));
    await tester.pumpAndSettle();
    expect(find.text('−0.5 dB'), findsOneWidget);
    expect(player.volume, closeTo(0.944, 0.001));

    await tester.drag(find.byType(Slider), const Offset(-1000, 0));
    await tester.pumpAndSettle();
    expect(player.volume, closeTo(0.1, 0.0001));

    await tester.tap(find.text('端末の音量に戻す'));
    await tester.pumpAndSettle();
    expect(player.volume, 1);
  });
}
