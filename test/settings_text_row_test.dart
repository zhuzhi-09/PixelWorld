import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:pcl_pw/app_scope.dart';
import 'package:pcl_pw/app_state.dart';
import 'package:pcl_pw/core/config.dart';
import 'package:pcl_pw/core/paths.dart';
import 'package:pcl_pw/l10n/l10n.dart';
import 'package:pcl_pw/pages/settings_sections.dart';

class _State extends ChangeNotifier implements AppState {
  _State(this.config);

  @override
  final LauncherConfig config;

  @override
  ({double allocated, double free, double total}) memoryPreview() => (allocated: 2, free: 4, total: 8);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  late Directory dir;
  setUpAll(() async {
    dir = await Directory.systemTemp.createTemp('pw-textrow-');
    Paths.appData = p.join(dir.path, 'data');
    Paths.configDir = dir.path;
  });
  tearDownAll(() => dir.delete(recursive: true));

  testWidgets('输入后没点别处就离开设置页，内容也会保存', (tester) async {
    tester.view.physicalSize = const Size(1200, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final cfg = LauncherConfig.load();
    Widget app(Widget body) => AppScope(
      state: _State(cfg),
      child: MaterialApp(
        locale: const Locale('zh'),
        supportedLocales: AppL10n.supportedLocales,
        localizationsDelegates: AppL10n.delegates,
        home: Scaffold(body: body),
      ),
    );
    await tester.pumpWidget(app(const LaunchSection()));
    expect(find.text('--demo'), findsNothing);
    await tester.enterText(find.widgetWithText(TextField, 'Pixel World'), 'PW');
    expect(cfg.versionType, 'Pixel World', reason: '还没离开输入框');
    await tester.runAsync(() async {
      await tester.pumpWidget(app(const SizedBox()));
      await Future<void>.delayed(const Duration(milliseconds: 50));
    });
    expect(cfg.versionType, 'PW');
  });
}
