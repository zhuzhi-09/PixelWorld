import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:pcl_pw/app_scope.dart';
import 'package:pcl_pw/app_state.dart';
import 'package:pcl_pw/core/ai/ai_chat.dart';
import 'package:pcl_pw/core/ai/ai_client.dart';
import 'package:pcl_pw/core/ai/ai_feature.dart';
import 'package:pcl_pw/core/config.dart';
import 'package:pcl_pw/core/crash.dart';
import 'package:pcl_pw/core/hud_bridge.dart';
import 'package:pcl_pw/core/i18n/config_language_store.dart';
import 'package:pcl_pw/core/paths.dart';
import 'package:pcl_pw/l10n/l10n.dart';
import 'package:pcl_pw/pages/diagnose_page.dart';
import 'package:pcl_pw/pages/settings_page.dart';

class _TestAppState extends ChangeNotifier implements AppState {
  _TestAppState(this.config, {this.diagnosis}) : chats = ChatStore.load() {
    config.addListener(notifyListeners);
    ai = AiFeature(config, chats);
    chats
      ..enabled = (() => ai.enabled)
      ..toolsEnabled = (() => ai.toolsEnabled);
  }

  @override
  final LauncherConfig config;

  @override
  final ChatStore chats;

  @override
  late final AiFeature ai;

  @override
  late final language = ConfigLanguageStore(config);

  @override
  CrashReport? diagnosis;

  @override
  ({double allocated, double free, double total}) memoryPreview() => (allocated: 2, free: 4, total: 8);

  @override
  void dispose() {
    config.removeListener(notifyListeners);
    ai.dispose();
    super.dispose();
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  late Directory dir;
  setUpAll(() async {
    dir = await Directory.systemTemp.createTemp('pw-ai-feature-');
    Paths.appData = p.join(dir.path, 'data');
    Paths.configDir = dir.path;
  });
  tearDownAll(() => dir.delete(recursive: true));
  setUp(() {
    final cfg = File(p.join(dir.path, 'config.json'));
    if (cfg.existsSync()) cfg.deleteSync();
  });

  test('AiFeature 开关持久化、统一控制子功能并触发服务启停回调', () async {
    final cfg = LauncherConfig.load();
    final chats = ChatStore.load();
    var enabledCalls = 0;
    var disabledCalls = 0;
    final ai = AiFeature(
      cfg,
      chats,
      onEnable: () async => enabledCalls++,
      onDisable: () async => disabledCalls++,
    );
    addTearDown(ai.dispose);

    expect(ai.disabled, isFalse);
    expect(ai.enabled, isTrue);
    expect(ai.toolsEnabled, isTrue);
    expect(ai.hudAiEnabled, isTrue);
    expect(ai.hudAiLogEnabled, isTrue);

    ai.syncServices();
    expect(enabledCalls, 1);
    expect(disabledCalls, 0);

    // 关闭 AI：所有有效子开关变为 false，但原配置项保持不变，且触发 onDisable
    await ai.setDisabled(true);
    expect(ai.disabled, isTrue);
    expect(ai.enabled, isFalse);
    expect(ai.toolsEnabled, isFalse);
    expect(ai.hudAiEnabled, isFalse);
    expect(ai.hudAiLogEnabled, isFalse);
    expect(cfg.aiTools, isTrue);
    expect(cfg.gameHudAi, isTrue);
    expect(disabledCalls, 1);

    // 重复写入相同值不会重复触发回调
    await ai.setDisabled(true);
    expect(disabledCalls, 1);

    // 重新加载配置后仍为关闭状态，启动时不会拉起后台服务
    final reloaded = LauncherConfig.load();
    expect(reloaded.aiDisabled, isTrue);
    var reloadedEnableCalls = 0;
    final reloadedAi = AiFeature(reloaded, ChatStore.load(), onEnable: () async => reloadedEnableCalls++);
    addTearDown(reloadedAi.dispose);
    reloadedAi.syncServices();
    expect(reloadedEnableCalls, 0);

    // 恢复开启：子开关恢复为原有设置，且触发 onEnable
    await ai.setDisabled(false);
    expect(ai.enabled, isTrue);
    expect(ai.toolsEnabled, isTrue);
    expect(ai.hudAiEnabled, isTrue);
    expect(enabledCalls, 2);
  });

  test('禁用 AI 后 ChatStore 拒绝发起对话且 HudSession 拒绝请求', () async {
    final cfg = LauncherConfig.load();
    final chats = ChatStore.load();
    final ai = AiFeature(cfg, chats);
    addTearDown(ai.dispose);
    chats.enabled = () => ai.enabled;

    await ai.setDisabled(true);
    const dummy = AiSettings(
      provider: AiProvider.openai,
      baseUrl: 'https://example.com/v1',
      model: 'test',
      apiKey: 'k',
    );
    expect(() => chats.send(null, 'hello', dummy), throwsA(isA<AiException>()));
    expect(chats.sessions, isEmpty);

    final replies = <Map<String, dynamic>>[];
    final hud = HudSession(chats, () => dummy, replies.add, enabled: () => ai.enabled);
    await hud.handle({'id': 7, 'type': 'ask', 'text': 'hi'});
    await hud.handle({'id': 8, 'type': 'list'});
    expect(replies, hasLength(2));
    expect(replies[0]['type'], 'error');
    expect(replies[0]['id'], 7);
    expect(replies[1]['type'], 'error');
    expect(replies[1]['id'], 8);
  });

  testWidgets('在设置「其他」里切换关闭 AI 开关会立即隐藏并可恢复 AI 设置入口', (tester) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final state = _TestAppState(LauncherConfig.load());
    addTearDown(state.dispose);

    await tester.pumpWidget(
      AppScope(
        state: state,
        child: MaterialApp(
          locale: const Locale('zh'),
          supportedLocales: AppL10n.supportedLocales,
          localizationsDelegates: AppL10n.delegates,
          home: const Scaffold(body: SettingsPage()),
        ),
      ),
    );

    // 默认可见 AI 设置侧栏分组
    expect(find.text('模型与接口'), findsOneWidget);
    expect(find.text('工具与服务'), findsOneWidget);

    // 切到「其他」页并开启「关闭全部 AI 功能」
    await tester.tap(find.text('其他'));
    await tester.pumpAndSettle();
    expect(find.text('关闭全部 AI 功能'), findsOneWidget);

    await tester.tap(find.text('关闭全部 AI 功能'));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await tester.pumpAndSettle();
    expect(state.ai.disabled, isTrue);
    expect(find.text('模型与接口'), findsNothing);
    expect(find.text('工具与服务'), findsNothing);
    expect(find.text('工作区与联网'), findsNothing);
    // 开关本身仍在「其他」页里，随时可以关回
    expect(find.text('关闭全部 AI 功能'), findsOneWidget);

    // 再次点击恢复启用
    await tester.tap(find.text('关闭全部 AI 功能'));
    await tester.pumpAndSettle();
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    expect(state.ai.enabled, isTrue);
    expect(find.text('模型与接口'), findsOneWidget);
  });

  testWidgets('禁用 AI 后错误分析页隐藏 AI 分析区块', (tester) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final report = CrashReport(
      title: '1.21.4',
      environment: const ['Minecraft 1.21.4'],
      sources: const [],
      mods: const [],
    );
    final state = _TestAppState(LauncherConfig.load(), diagnosis: report);
    addTearDown(state.dispose);

    await tester.pumpWidget(
      AppScope(
        state: state,
        child: MaterialApp(
          locale: const Locale('zh'),
          supportedLocales: AppL10n.supportedLocales,
          localizationsDelegates: AppL10n.delegates,
          home: const Scaffold(body: DiagnosePage()),
        ),
      ),
    );
    expect(find.text('AI 分析'), findsWidgets);

    await state.config.update({LauncherConfig.aiDisabledKey: true}, persist: false);
    await tester.pumpAndSettle();
    expect(find.text('AI 分析'), findsNothing);
    expect(find.text('可以查看下面的日志摘录自行判断'), findsOneWidget);
  });
}
