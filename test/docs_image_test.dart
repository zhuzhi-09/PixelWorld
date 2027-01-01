import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pcl_pw/core/paths.dart';
import 'package:pcl_pw/pages/docs_page.dart';

void main() {
  late Directory dir;
  setUpAll(() async {
    dir = await Directory.systemTemp.createTemp('pw-docs-image-');
    Paths.appData = dir.path;
  });
  tearDownAll(() => dir.delete(recursive: true));

  // 测试环境里所有网络请求都返回 400，只能读缓存
  for (final (title, svg) in [('损坏', '<svg><path d="M0 0h'), ('读取不到', null)]) {
    testWidgets('文档图片$title时显示替代文字', (tester) async {
      final name = svg == null ? 'none.svg' : 'broken.svg';
      await tester.runAsync(() async {
        if (svg != null) {
          final cache = File('${dir.path}/docs-cache/$name');
          await cache.create(recursive: true);
          await cache.writeAsString(svg);
        }
        await tester.pumpWidget(
          MaterialApp(
            home: DocImage(name: name, alt: '二维码'),
          ),
        );
        for (var i = 0; i < 20 && find.text('二维码').evaluate().isEmpty; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 100));
          await tester.pump();
        }
      });
      expect(find.text('二维码'), findsOneWidget);
    });
  }
}
