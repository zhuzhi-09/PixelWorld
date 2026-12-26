import 'dart:io';
import 'dart:math';

import 'package:flutter/material.dart';

/// 桌面端：有窗口管理、文件管理器，可以启动游戏
bool get isDesktop => Platform.isWindows || Platform.isMacOS || Platform.isLinux;

/// 使用系统原生窗口按钮：macOS 的红绿灯，Linux 使用桌面标题栏
bool get nativeWindowButtons => Platform.isMacOS || Platform.isLinux;

/// macOS 红绿灯按钮占用的标题栏左侧宽度
const macTrafficLightsWidth = 72.0;

/// 「自动」界面缩放：手机按大约 1000 × 440 的尺寸排版（大屏不放大），电脑上为 100%。
/// [size] 为没有缩放时的可用尺寸（逻辑像素）；[mobile] 默认看当前平台
double autoUiScale(Size size, {bool? mobile}) {
  // 桌面：窗口较小时整体缩到 0.9 倍，内容不至于挤在一起
  if (!(mobile ?? !isDesktop)) return size.width < 1200 || size.height < 760 ? .9 : 1;
  final s = min(size.width / 1000, size.height / 440);
  return s.clamp(.75, 1.0);
}

/// 界面缩放档位（设置里的选项）；0 表示自动
const uiScaleOptions = [0.0, .75, .8, .85, .9, .95, 1.0, 1.1, 1.25];

/// 整体缩放界面：[scale] 为 0 时按 [autoUiScale]。
///
/// 手机上左右的安全区（横屏时的挖孔）不在这里留白，而是保留在 MediaQuery.padding 里：
/// 主界面把背景铺满整个屏幕、内容让开挖孔，避免挖孔那一侧出现一条黑边；
/// 单独打开的全屏页面用 [CutoutPage] 包起来。
class AppScale extends StatelessWidget {
  const AppScale({super.key, required this.scale, required this.child, @visibleForTesting this.mobile});

  final double scale;
  final Widget child;

  /// 按手机排版；默认看当前平台
  final bool? mobile;

  @override
  Widget build(BuildContext context) {
    final mobile = this.mobile ?? !isDesktop;
    final content = LayoutBuilder(
      builder: (context, c) {
        // 背景铺到挖孔那一侧但内容让开，算「自动」比例时也扣掉，
        // 这样手机倒过来拿（挖孔在左或在右）界面大小一样
        final cutout = mobile ? MediaQuery.paddingOf(context).horizontal : 0.0;
        final s = scale > 0 ? scale : autoUiScale(Size(c.maxWidth - cutout, c.maxHeight), mobile: mobile);
        if ((s - 1).abs() < .001) return child;
        final mq = MediaQuery.of(context);
        final size = Size(c.maxWidth / s, c.maxHeight / s);
        return FittedBox(
          alignment: Alignment.topLeft,
          child: SizedBox.fromSize(
            size: size,
            child: MediaQuery(
              data: mq.copyWith(
                size: size,
                padding: mq.padding / s,
                viewPadding: mq.viewPadding / s,
                viewInsets: mq.viewInsets / s,
              ),
              child: child,
            ),
          ),
        );
      },
    );
    return mobile ? SafeArea(left: false, right: false, child: content) : content;
  }
}

/// 单独打开的全屏页面：底色铺满整个屏幕，内容让开左右的挖孔。电脑上没有挖孔，不起作用
class CutoutPage extends StatelessWidget {
  const CutoutPage({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: Theme.of(context).colorScheme.surface,
    child: SafeArea(top: false, bottom: false, child: child),
  );
}
