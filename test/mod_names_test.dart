import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pcl_pw/core/mod_names.dart';
import 'package:pcl_pw/core/modrinth.dart';
import 'package:pcl_pw/l10n/l10n.dart';
import 'package:pcl_pw/pages/resources.dart';

/// 假的 Modrinth：按 facets 筛选 [projects]，行为与真实接口一致（limit=0 当成 1）
class _FakeModrinth extends HttpOverrides {
  late HttpServer server;

  /// 收到的搜索参数
  final requests = <Map<String, String>>[];

  /// 项目 ID、支持的版本、加载器、类型；[text] 是能被搜到的文字
  final projects = <({String id, String version, String loader, String type, String text})>[];

  Future<void> start() async {
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((req) async {
      final q = req.uri.queryParameters;
      requests.add(q);
      final facets = (jsonDecode(q['facets']!) as List).map((e) => (e as List).cast<String>());
      final found = [
        for (final p in projects)
          if (p.text.contains(q['query'] ?? '') &&
              facets.every(
                (any) => any.any(
                  (f) =>
                      {
                        'project_type:${p.type}',
                        'versions:${p.version}',
                        'categories:${p.loader}',
                        'project_id:${p.id}',
                      }.contains(f) ||
                      f.startsWith('project_id!=') && f != 'project_id!=${p.id}',
                ),
              ))
            p,
      ];
      final offset = int.parse(q['offset']!);
      final limit = int.parse(q['limit']!).clamp(1, 100);
      req.response.headers.contentType = ContentType.json;
      req.response.write(
        jsonEncode({
          'hits': [
            for (final p in found.skip(offset).take(limit)) {'project_id': p.id, 'slug': p.id, 'title': p.id},
          ],
          'total_hits': found.length,
        }),
      );
      await req.response.close();
    });
  }

  @override
  HttpClient createHttpClient(SecurityContext? context) => super.createHttpClient(context)
    ..findProxy = ((_) => 'DIRECT')
    ..connectionFactory = (uri, proxyHost, proxyPort) => Socket.startConnect(InternetAddress.loopbackIPv4, server.port);
}

const _table = '''
{"format": 1, "updated": 100, "mods": [
  ["create", "create", "机械动力", "機械動力", []],
  ["deco", "create-deco", "机械动力：装饰", "機械動力：裝飾", []],
  ["extra", "sodium-extra", "钠扩展", "鈉擴展", []],
  ["sodium", "sodium", "钠", "鈉", []],
  ["ae2", "ae2", "应用能源 2", "應用能源 2", ["AE2 能源"]],
  ["physics", "physicsmod", "物理模组", null, []],
  ["we", "worldedit", "创世神", null, ["小木斧"]]
]}
''';

void main() {
  List<String> ids(String query) => [for (final m in ModNames.parse(_table).match(query)) m.mod.id];

  group('查表', () {
    test('完全一致的排在最前，其余按开头、包含排', () {
      expect(ids('钠'), ['sodium', 'extra']);
      expect(ids('机械动力'), ['create', 'deco']);
      expect(ids('动力'), ['create', 'deco']);
    });

    test('别名和繁体', () {
      expect(ids('小木斧'), ['we']);
      expect(ids('機械動力'), ['create', 'deco']);
    });

    test('忽略空格、标点和结尾的「模组」', () {
      expect(ids(' 应用能源2 '), ['ae2']);
      expect(ids('机械动力:装饰'), ['deco']);
      expect(ids('钠模组'), ['sodium', 'extra']);
      expect(ids('物理模组'), ['physics']);
    });

    test('没命中、不含中文都为空', () {
      expect(ids('不存在的东西'), isEmpty);
      expect(ids('sodium'), isEmpty);
      expect(ids('ae2'), isEmpty);
      expect(ids(''), isEmpty);
      expect(ids('，。'), isEmpty);
    });
  });

  group('更新', () {
    setUp(() => ModNames.current = ModNames.parse(_table));
    tearDown(() => ModNames.current = ModNames(const []));

    String table({int format = 1, int updated = 200}) =>
        '{"format": $format, "updated": $updated, "mods": [["x", "x", "新名字", null, []]]}';

    test('有更新的就换上', () async {
      expect(await ModNames.update(() async => table()), isTrue);
      expect(ModNames.current.nameOf('x'), '新名字');
    });

    test('取不到、内容不对、格式不认识或不比内置的新时，继续用内置的', () async {
      for (final fetch in <Future<String> Function()>[
        () async => throw const SocketException('offline'),
        () async => '<html>',
        () async => '{"format": 1}',
        () async => table(format: 2),
        () async => table(updated: 100),
      ]) {
        expect(await ModNames.update(fetch), isFalse);
        expect(ModNames.current.nameOf('sodium'), '钠');
      }
    });
  });

  group('搜索', () {
    late _FakeModrinth api;

    setUpAll(() async {
      api = _FakeModrinth();
      HttpOverrides.global = null;
      await api.start();
      HttpOverrides.global = api;
    });
    tearDownAll(() async {
      HttpOverrides.global = null;
      await api.server.close(force: true);
    });
    setUp(() {
      ModNames.current = ModNames.parse(_table);
      api.requests.clear();
      api.projects.clear();
    });
    tearDown(() => ModNames.current = ModNames(const []));

    void add(String id, {String version = '1.20.1', String loader = 'fabric', String type = 'mod', String text = ''}) =>
        api.projects.add((id: id, version: version, loader: loader, type: type, text: text));

    test('命中的排在最前，后面是 Modrinth 自己的结果，不重复', () async {
      add('other', text: '机械动力 汉化');
      add('deco');
      add('create', text: '机械动力');
      final r = await Modrinth.search(type: ResourceType.mod, query: '机械动力');
      expect(r.hits.map((h) => h.id), ['create', 'deco', 'other']);
      expect(r.total, 3);
    });

    test('别名也能搜到', () async {
      add('we');
      final r = await Modrinth.search(type: ResourceType.mod, query: '小木斧');
      expect(r.hits.single.id, 'we');
    });

    test('遵守游戏版本、加载器和资源类型', () async {
      add('create', loader: 'forge');
      add('deco', version: '1.21.1');
      add('other', type: 'modpack', text: '机械动力');
      Future<List<String>> search(ResourceType type, {String? version, String? loader}) async => [
        for (final h in (await Modrinth.search(type: type, query: '机械动力', gameVersion: version, loader: loader)).hits)
          h.id,
      ];
      expect(await search(ResourceType.mod, version: '1.20.1'), ['create']);
      expect(await search(ResourceType.mod, loader: 'fabric'), ['deco']);
      expect(await search(ResourceType.mod, version: '1.20.1', loader: 'fabric'), isEmpty);
      expect(await search(ResourceType.modpack), ['other']);
    });

    test('其他排序沿用 Modrinth 的顺序，命中的仍在前面', () async {
      add('other', text: '机械动力');
      add('deco');
      add('create');
      final r = await Modrinth.search(type: ResourceType.mod, query: '机械动力', sort: 'downloads');
      expect(r.hits.map((h) => h.id), ['deco', 'create', 'other']);
      expect(api.requests.map((q) => q['index']), everyElement('downloads'));
    });

    Future<void> checkPaging(int named, int others) async {
      ModNames.current = ModNames([
        for (var i = 0; i < named; i++) ModName(id: 'n$i', slug: 'n$i', hans: '名字${'长' * i}'),
      ]);
      for (var i = 0; i < others; i++) {
        add('o$i', text: '名字');
      }
      // 命中的项目本身也能被 Modrinth 搜到时不能重复
      for (var i = 0; i < named; i++) {
        add('n$i', text: '名字');
      }
      final got = <String>[];
      while (true) {
        final r = await Modrinth.search(type: ResourceType.mod, query: '名字', offset: got.length);
        expect(r.total, named + others);
        expect(r.hits.length, lessThanOrEqualTo(Modrinth.searchPageSize));
        got.addAll(r.hits.map((h) => h.id));
        if (got.length >= r.total) break;
        expect(r.hits, isNotEmpty);
      }
      expect(got, [for (var i = 0; i < named; i++) 'n$i', for (var i = 0; i < others; i++) 'o$i']);
    }

    test('翻页不重复、不遗漏', () => checkPaging(3, 45));
    test('命中的正好一页', () => checkPaging(20, 5));
    test('命中的超过一页', () => checkPaging(27, 30));
    test('命中的达到上限', () => checkPaging(ModNames.maxMatches, 5));

    test('没命中的中文和英文搜索只发一次请求，参数和原来一样', () async {
      add('sodium', text: 'sodium 没有收录');
      for (final query in ['没有收录', 'sodium']) {
        api.requests.clear();
        final r = await Modrinth.search(
          type: ResourceType.mod,
          query: query,
          gameVersion: '1.20.1',
          loader: 'fabric',
          offset: 0,
        );
        expect(r.hits.single.id, 'sodium');
        expect(api.requests, [
          {
            'query': query,
            'facets': '[["project_type:mod"],["versions:1.20.1"],["categories:fabric"]]',
            'index': 'relevance',
            'offset': '0',
            'limit': '20',
          },
        ]);
      }
    });
  });

  group('显示', () {
    tearDown(() => ModNames.current = ModNames(const []));

    ResourceHit hit(String id, String title) => ResourceHit.fromJson({'id': id, 'slug': id, 'title': title});

    Future<String> titleIn(WidgetTester tester, AppLanguage language, ResourceHit hit) async {
      late String title;
      await tester.pumpWidget(
        MaterialApp(
          locale: language.locale,
          supportedLocales: AppL10n.supportedLocales,
          localizationsDelegates: AppL10n.delegates,
          localeListResolutionCallback: AppL10n.resolve,
          home: Builder(
            builder: (context) {
              title = resourceTitle(context, hit);
              return const SizedBox();
            },
          ),
        ),
      );
      await tester.pumpAndSettle();
      return title;
    }

    testWidgets('中文界面显示中文名和原名，其他语言只显示原名', (tester) async {
      ModNames.current = ModNames.parse(_table);
      final sodium = hit('sodium', 'Sodium');
      expect(await titleIn(tester, AppLanguage.zhHans, sodium), '钠 (Sodium)');
      expect(await titleIn(tester, AppLanguage.zhHant, sodium), '鈉 (Sodium)');
      expect(await titleIn(tester, AppLanguage.enUS, sodium), 'Sodium');
      expect(await titleIn(tester, AppLanguage.zhHans, hit('unknown', 'Unknown')), 'Unknown');
    });
  });

  group('随安装包打包的表', () {
    TestWidgetsFlutterBinding.ensureInitialized();

    test('能读出来，没有重复，每个名字都能搜到自己', () async {
      await ModNames.load();
      final names = ModNames.current;
      addTearDown(() => ModNames.current = ModNames(const []));
      expect(names.entries.length, greaterThan(200));
      expect(names.entries.map((e) => e.id).toSet().length, names.entries.length);
      expect(names.entries.map((e) => e.slug).toSet().length, names.entries.length);
      for (final e in names.entries) {
        for (final name in [e.hans, ?e.hant, ...e.aliases]) {
          expect(ModNames.hasChinese(name), isTrue, reason: '${e.slug}: $name');
          expect(names.match(name).map((m) => m.mod), contains(e), reason: '${e.slug}: $name');
        }
      }
      expect(names.match('钠').first.mod.slug, 'sodium');
      expect(names.match('机械动力').first.mod.slug, 'create');
    });
  });
}
