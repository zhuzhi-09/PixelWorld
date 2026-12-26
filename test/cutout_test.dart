import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pcl_pw/platform.dart';

void main() {
  /// 横屏手机：1168 × 540，左右挖孔各为 [left]、[right]
  Future<void> pump(WidgetTester tester, Widget child, {double left = 0, double right = 0}) async {
    tester.view.physicalSize = const Size(1168, 540);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: MediaQuery(
          data: MediaQueryData(
            size: const Size(1168, 540),
            padding: EdgeInsets.only(left: left, right: right),
          ),
          child: child,
        ),
      ),
    );
  }

  testWidgets('挖孔在右边时界面也铺满整个屏幕，安全区交给里面处理', (tester) async {
    late EdgeInsets padding;
    await pump(
      tester,
      AppScale(
        scale: 1,
        mobile: true,
        child: Builder(
          builder: (context) {
            padding = MediaQuery.paddingOf(context);
            return const SizedBox.expand(key: Key('content'));
          },
        ),
      ),
      right: 78,
    );
    expect(tester.getRect(find.byKey(const Key('content'))), const Rect.fromLTWH(0, 0, 1168, 540));
    expect(padding.right, 78);
  });

  testWidgets('挖孔在左在右，自动缩放的比例一样', (tester) async {
    Future<double> width(double left, double right) async {
      late double w;
      await pump(
        tester,
        AppScale(
          scale: 0,
          mobile: true,
          child: Builder(
            builder: (context) {
              w = MediaQuery.sizeOf(context).width;
              return const SizedBox.expand();
            },
          ),
        ),
        left: left,
        right: right,
      );
      return w;
    }

    // 扣掉挖孔后可用宽度 968，按 1000 宽排版：比例 .968，界面按 1168 / .968 的宽度排版再缩小
    expect(await width(0, 200), moreOrLessEquals(1168 / .968, epsilon: .01));
    expect(await width(200, 0), await width(0, 200));
    expect(await width(0, 0), 1168, reason: '没有挖孔时宽度够用，不缩小');
  });

  testWidgets('全屏页面：底色铺满，内容让开左右挖孔', (tester) async {
    await pump(tester, const CutoutPage(child: SizedBox.expand(key: Key('content'))), left: 30, right: 78);
    expect(tester.getSize(find.byType(CutoutPage)), const Size(1168, 540));
    final fill = find.descendant(of: find.byType(CutoutPage), matching: find.byType(ColoredBox)).first;
    expect(tester.getSize(fill), const Size(1168, 540));
    expect(tester.widget<ColoredBox>(fill).color, Theme.of(tester.element(fill)).colorScheme.surface);
    expect(tester.getRect(find.byKey(const Key('content'))), const Rect.fromLTRB(30, 0, 1090, 540));
  });
}
