// 从别的启动器（PCL.Mac、官方启动器等）复制过来的实例：前置原版不在、前置 JSON 的 id 被改成实例名、
// 原版实例改名时 id 跟着改、版本文件夹损坏。这些实例都要出现在列表里，而不是悄悄消失（#133）
import 'dart:convert';
import 'dart:io';

import 'package:archive/archive_io.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:pcl_pw/core/download.dart';
import 'package:pcl_pw/core/i18n/strings.dart';
import 'package:pcl_pw/core/install.dart';
import 'package:pcl_pw/core/instance.dart';
import 'package:pcl_pw/core/paths.dart';
import 'package:pcl_pw/core/task.dart';

/// 只回应版本清单和版本 JSON 的假下载器，记录请求过的地址
class _FakeDownloader extends Downloader {
  _FakeDownloader() : super(concurrency: 1);

  final fetched = <String>[];
  final downloaded = <String>[];

  @override
  Future<void> downloadAll(
    List<DownloadItem> items,
    void Function(int done, int total) onProgress, {
    void Function(int done, int total)? onBytes,
    bool Function()? cancelled,
  }) async => downloaded.addAll(items.map((i) => i.path));

  @override
  Future<dynamic> fetchJson(String url) async {
    fetched.add(url);
    if (url.endsWith('version_manifest_v2.json')) {
      return {
        'latest': {'release': '1.17.1', 'snapshot': '1.17.1'},
        'versions': [
          {
            'id': '1.17.1',
            'type': 'release',
            'url': 'https://example.invalid/1.17.1.json',
            'releaseTime': '2021-07-06T12:01:34+00:00',
          },
        ],
      };
    }
    if (url == 'https://example.invalid/1.17.1.json') return _vanilla('1.17.1');
    throw Exception('unexpected $url');
  }
}

Map<String, dynamic> _vanilla(String id) => {
  'id': id,
  'type': 'release',
  'releaseTime': '2021-07-06T12:01:34+00:00',
  'mainClass': 'net.minecraft.client.main.Main',
  'downloads': {
    'client': {'url': 'https://example.invalid/client.jar', 'sha1': 'x', 'size': 1},
  },
  'libraries': [
    {'name': 'org.lwjgl:lwjgl:3.2.2'},
  ],
};

Map<String, dynamic> _fabric(String id, String parent) => {
  'id': id,
  'inheritsFrom': parent,
  'type': 'release',
  'releaseTime': '2021-07-06T12:01:34+00:00',
  'mainClass': 'net.fabricmc.loader.impl.launch.knot.KnotClient',
  'libraries': [
    {'name': 'net.fabricmc:fabric-loader:0.16.0'},
  ],
};

void main() {
  late Directory tmp;
  late GamePaths g;

  void version(String folder, Map<String, dynamic> json) {
    Directory(g.versionDir(folder)).createSync(recursive: true);
    File(g.versionJson(folder)).writeAsStringSync(jsonEncode(json));
  }

  setUp(() {
    tmp = Directory.systemTemp.createTempSync('pclpw-missing-parent');
    g = GamePaths(p.join(tmp.path, '.minecraft'));
  });

  tearDown(() => tmp.deleteSync(recursive: true));

  test('前置原版不在的 Fabric 实例照样列出，游戏版本按 inheritsFrom', () async {
    version('1.17.1-Fabric', _fabric('1.17.1-Fabric', '1.17.1'));
    final list = await installedVersions(g);
    expect(list.map((v) => v.id), ['1.17.1-Fabric']);
    final info = list.single;
    expect(info.loader, Loader.fabric);
    expect(info.gameVersion, '1.17.1');
    expect(info.missingParent, '1.17.1');
  });

  test('前置原版在时 missingParent 为空', () async {
    version('1.17.1', _vanilla('1.17.1'));
    version('1.17.1-Fabric', _fabric('1.17.1-Fabric', '1.17.1'));
    final info = await analyzeInstance(g, '1.17.1-Fabric');
    expect(info.missingParent, isNull);
    expect(info.gameVersion, '1.17.1');
  });

  test('启动前补下载缺少的前置原版 JSON', () async {
    version('1.17.1-Fabric', _fabric('1.17.1-Fabric', '1.17.1'));
    final dl = _FakeDownloader();
    await ensureParentVersions(g, '1.17.1-Fabric', dl, TaskProgress('t'));
    final saved = jsonDecode(File(g.versionJson('1.17.1')).readAsStringSync()) as Map<String, dynamic>;
    expect(saved['id'], '1.17.1');
    expect(saved['mainClass'], 'net.minecraft.client.main.Main');
    expect(File('${g.versionJson('1.17.1')}.tmp').existsSync(), isFalse);
    expect(dl.fetched, contains('https://example.invalid/1.17.1.json'));
    final info = await analyzeInstance(g, '1.17.1-Fabric');
    expect(info.missingParent, isNull);
    expect(info.gameVersion, '1.17.1');
    // 已经补齐时不再请求
    dl.fetched.clear();
    await ensureParentVersions(g, '1.17.1-Fabric', dl, TaskProgress('t'));
    expect(dl.fetched, isEmpty);
  });

  test('启动前补全文件时先补下载前置原版，再按原版的信息下载游戏 jar', () async {
    version('1.17.1-Fabric', _fabric('1.17.1-Fabric', '1.17.1'));
    final dl = _FakeDownloader();
    final v = await ensureVersionFiles(g, '1.17.1-Fabric', dl, TaskProgress('t'), resourcesDir: () => tmp.path);
    expect(File(g.versionJson('1.17.1')).existsSync(), isTrue);
    expect(v.mainClass, 'net.fabricmc.loader.impl.launch.knot.KnotClient');
    expect(dl.downloaded, contains(g.versionJar('1.17.1')));
  });

  test('PCL.Mac：前置版本 JSON 的 id 被改成实例名时，游戏版本用前置的文件夹名', () async {
    version('1.17.1', _vanilla('我的模组服'));
    version('我的模组服', _fabric('我的模组服', '1.17.1'));
    expect((await analyzeInstance(g, '我的模组服')).gameVersion, '1.17.1');
  });

  test('原版实例改名成数字开头的名字（像 2024生存）也读 jar 里的版本号', () async {
    version('2024生存', _vanilla('2024生存'));
    final archive = Archive()..addFile(ArchiveFile.string('version.json', jsonEncode({'id': '1.21.1'})));
    File(g.versionJar('2024生存')).writeAsBytesSync(ZipEncoder().encode(archive));
    expect((await analyzeInstance(g, '2024生存')).gameVersion, '1.21.1');
  });

  test('原版实例改名后 id 也跟着改了：从游戏 jar 的 version.json 读版本号', () async {
    version('生存', _vanilla('生存'));
    final archive = Archive()..addFile(ArchiveFile.string('version.json', jsonEncode({'id': '1.21.1'})));
    File(g.versionJar('生存')).writeAsBytesSync(ZipEncoder().encode(archive));
    expect((await analyzeInstance(g, '生存')).gameVersion, '1.21.1');
  });

  test('认不出的文件夹列在 broken 里并写明原因，空文件夹不算', () async {
    version('1.17.1', _vanilla('1.17.1'));
    Directory(g.versionDir('坏的')).createSync(recursive: true);
    File(g.versionJson('坏的')).writeAsStringSync('{not json');
    Directory(g.versionDir('没有 JSON')).createSync(recursive: true);
    File(p.join(g.versionDir('没有 JSON'), 'a.jar')).writeAsStringSync('jar');
    Directory(g.versionDir('空的')).createSync(recursive: true);
    File(p.join(g.versionDir('空的'), '.DS_Store')).writeAsStringSync('');
    final scan = await scanInstances(g);
    expect(scan.ok.map((v) => v.id), ['1.17.1']);
    final reasons = {for (final b in scan.broken) b.id: b.reason};
    expect(reasons.keys, unorderedEquals(['坏的', '没有 JSON']));
    expect(reasons['坏的'], tr.versionsBadVersionJson);
    expect(reasons['没有 JSON'], tr.versionsNoVersionJson('没有 JSON.json'));
  });
}
