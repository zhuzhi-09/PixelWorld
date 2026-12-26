import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pcl_pw/app_state.dart';
import 'package:pcl_pw/core/instance.dart';
import 'package:pcl_pw/l10n/l10n.dart';
import 'package:pcl_pw/pages/home_page.dart';

class _State extends Fake implements AppState {
  @override
  final List<InstanceInfo> versions = [
    for (var i = 0; i < 30; i++)
      InstanceInfo(
        id: 'instance-$i',
        type: 'release',
        releaseTime: null,
        loader: Loader.vanilla,
        addons: const [],
        gameVersion: '1.20.$i',
        nonRelease: false,
        isolation: false,
      ),
  ];

  @override
  InstanceInfo? get selectedVersion => versions.first;
}

void main() {
  testWidgets('切换实例菜单展开时，文字不会画到背景外面', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('zh'),
        supportedLocales: AppL10n.supportedLocales,
        localizationsDelegates: AppL10n.delegates,
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => showInstanceMenu(context, _State(), () {}, at: const Offset(20, 20)),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pump();

    final item = find.byType(PopupMenuItem<String>);
    final menu = find.ancestor(of: item.first, matching: find.byType(Material)).first;
    // 逐帧看展开过程：文字已经开始淡入、但还在背景范围之外的那些帧，必须被菜单裁掉
    var overflowed = false;
    for (var i = 0; i < 30; i++) {
      await tester.pump(const Duration(milliseconds: 10));
      final bottom = tester.getRect(menu).bottom;
      for (final e in item.evaluate()) {
        final fade = tester.widget<FadeTransition>(
          find.ancestor(of: find.byWidget(e.widget), matching: find.byType(FadeTransition)).first,
        );
        if (fade.opacity.value > 0 && tester.getRect(find.byWidget(e.widget)).bottom > bottom + 1) overflowed = true;
      }
      expect(tester.widget<Material>(menu).clipBehavior, Clip.antiAlias);
    }
    expect(overflowed, isTrue, reason: '展开过程中确实有文字超出背景，靠裁剪挡住');
    await tester.pumpAndSettle();
  });
}
