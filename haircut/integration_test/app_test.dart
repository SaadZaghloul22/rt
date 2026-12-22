import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:haircut/data/state.dart';
import 'package:haircut/main.dart' as app;
import 'package:haircut/screens/measure_screen.dart';
import 'package:haircut/services/face_reader.dart';
import 'package:haircut/kit/kit.dart';
import 'package:integration_test/integration_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'sample_photo.dart';

/// On the emulator: the on-device detector finds a face in a photo, and the lines land on it.
void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  Future<void> settle(WidgetTester t, [int ms = 1200]) async {
    for (var i = 0; i < ms ~/ 100; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
  }

  testWidgets('detects a face and measures it', (t) async {
    app.main();
    await settle(t, 4000);
    await binding.convertFlutterSurfaceToImage();
    await settle(t, 500);
    await binding.takeScreenshot('01_home');

    final bytes = base64Decode(samplePhoto.replaceAll('\n', ''));
    final file = File('${Directory.systemTemp.path}/sample.jpg')..writeAsBytesSync(bytes);
    final image = (await (await ui.instantiateImageCodec(bytes)).getNextFrame()).image;
    final size = Size(image.width.toDouble(), image.height.toDouble());
    final found = await MlFaceReader().read(file.path, size);
    expect(found.detected, isTrue, reason: 'the detector must run and find the face');
    final l = found.lines;
    debugPrint('LINES top=${l.top} chin=${l.chin} forehead=${l.foreheadL}-${l.foreheadR} cheeks=${l.cheekL}-${l.cheekR} jaw=${l.jawL}-${l.jawR}');
    expect(l.chin - l.top, inInclusiveRange(.2, .8));
    expect(l.cheekR - l.cheekL, inInclusiveRange(.2, .7));

    // A photo without a face must fall back to hand-placed lines, not fail.
    final recorder = ui.PictureRecorder();
    Canvas(recorder).drawRect(const Rect.fromLTWH(0, 0, 300, 300), Paint()..color = Colors.teal);
    final blank = await (await recorder.endRecording().toImage(300, 300)).toByteData(format: ui.ImageByteFormat.png);
    final empty = File('${Directory.systemTemp.path}/blank.png')..writeAsBytesSync(blank!.buffer.asUint8List());
    expect((await MlFaceReader().read(empty.path, const Size(300, 300))).detected, isFalse);

    final look = LookState(await SharedPreferences.getInstance());
    await t.pumpWidget(KitApp(
      info: app.appInfo,
      checkUpdates: false,
      home: MeasureScreen(photo: MemoryImage(bytes), size: size, found: found, person: look.person),
    ));
    await settle(t, 1500);
    expect(find.byKey(const Key('guess')), findsOneWidget);
  });
}
