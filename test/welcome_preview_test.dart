import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zentry_mobile/design.dart';

void main() {
  testWidgets('Render the Figma welcome layout at its reference width', (tester) async {
    tester.view.physicalSize = const Size(440, 956);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final key = GlobalKey();
    await tester.pumpWidget(RepaintBoundary(key:key, child: MaterialApp(theme:zentryTheme(),
      home:WelcomePage(onAccount:(_){},onHelp:(){}))));
    await tester.pumpAndSettle();
    expect(find.text('Create your account'), findsOneWidget);
    final boundary = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    await tester.runAsync(() async {
      final image = await boundary.toImage();
      final bytes = await image.toByteData(format:ui.ImageByteFormat.png);
      await Directory('screenshots').create(recursive:true);
      await File('screenshots/welcome.png').writeAsBytes(bytes!.buffer.asUint8List());
      image.dispose();
    });
  });
}
