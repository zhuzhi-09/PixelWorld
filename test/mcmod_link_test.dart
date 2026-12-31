import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pcl_pw/app_scope.dart';
import 'package:pcl_pw/app_state.dart';
import 'package:pcl_pw/core/instance.dart';
import 'package:pcl_pw/core/mod_names.dart';
import 'package:pcl_pw/core/modrinth.dart';
import 'package:pcl_pw/l10n/l10n.dart';
import 'package:pcl_pw/pages/resources.dart';

class _State extends ChangeNotifier implements AppState {
  @override
  InstanceInfo? get selectedVersion => null;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  setUp(() => ModNames.current = ModNames(const [ModName(id: 'AANobbMI', slug: 'sodium', hans: '钠', hant: '鈉')]));
  tearDown(() => ModNames.current = ModNames(const []));

  test('只有中文搜索词没命中对照表时才提示去 MC 百科', () {
    expect(suggestMcmod(ResourceType.mod, '冷门模组'), isTrue);
    expect(suggestMcmod(ResourceType.mod, '钠'), isFalse);
    expect(suggestMcmod(ResourceType.mod, 'sodium'), isFalse);
    expect(suggestMcmod(ResourceType.mod, ''), isFalse);
    // 对照表里没有整合包，命中同名模组也要提示
    expect(suggestMcmod(ResourceType.modpack, '钠'), isTrue);
    expect(suggestMcmod(ResourceType.shader, '光影'), isFalse);
  });

  test('搜索词会编码，不会混进其他参数', () {
    expect(mcmodSearchUrl('机械动力').toString(), 'https://search.mcmod.cn/s?key=%E6%9C%BA%E6%A2%B0%E5%8A%A8%E5%8A%9B');
    final odd = mcmodSearchUrl('钠&a=1#b 100%');
    expect(odd.queryParameters, {'key': '钠&a=1#b 100%'});
    expect(odd.fragment, isEmpty);
  });

  // 测试环境里所有网络请求都返回 400，所以这里也顺带检查了连不上 Modrinth 时仍然有链接
  testWidgets('按搜索过的词显示，只在中文界面出现', (tester) async {
    Future<void> show(Locale locale) => tester.pumpWidget(
      AppScope(
        state: _State(),
        child: MaterialApp(
          key: ValueKey(locale),
          locale: locale,
          supportedLocales: AppL10n.supportedLocales,
          localizationsDelegates: AppL10n.delegates,
          home: const Scaffold(body: ResourceBrowser(type: ResourceType.mod)),
        ),
      ),
    );
    Future<void> search(String text) async {
      await tester.enterText(find.byType(TextField), text);
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pump(const Duration(seconds: 5));
    }

    await show(const Locale('zh'));
    await search('冷门模组');
    expect(find.text('在 MC 百科搜索「冷门模组」'), findsOneWidget);
    // 改了输入框还没搜索时，链接仍然对应上一次搜索
    await tester.enterText(find.byType(TextField), '别的');
    await tester.pump();
    expect(find.text('在 MC 百科搜索「冷门模组」'), findsOneWidget);
    // 重试的是失败的那次搜索；测试里没有浏览器，点链接会提示打不开
    await tester.tap(find.text('重试'));
    await tester.pump(const Duration(seconds: 5));
    expect(find.text('在 MC 百科搜索「冷门模组」'), findsOneWidget);
    await tester.tap(find.text('在 MC 百科搜索「冷门模组」'));
    // 插件没有实现，要等真实的平台通道回复
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.textContaining('打不开：https://search.mcmod.cn/'), findsOneWidget);
    await search('钠');
    expect(find.textContaining('在 MC 百科搜索'), findsNothing);

    await show(const Locale('en'));
    await search('冷门模组');
    expect(find.textContaining('mcmod'), findsNothing);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 30));
  });
}
