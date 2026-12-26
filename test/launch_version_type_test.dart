import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:pcl_pw/core/accounts.dart';
import 'package:pcl_pw/core/config.dart';
import 'package:pcl_pw/core/instance_config.dart';
import 'package:pcl_pw/core/java.dart';
import 'package:pcl_pw/core/launch.dart';
import 'package:pcl_pw/core/paths.dart';
import 'package:pcl_pw/core/version.dart';
import 'package:pcl_pw/theme.dart';

InstanceSettings _inst({String versionType = '', String gameArgs = ''}) => InstanceSettings(
  isolation: null,
  memoryMode: 'global',
  memoryTick: 15,
  memoryInitialTick: 0,
  jvmArgs: '',
  gameArgs: gameArgs,
  java: const JavaGlobal(),
  server: '',
  versionType: versionType,
  title: '',
  preLaunchCommand: '',
  preLaunchWait: true,
  classpathHead: '',
  renderer: '',
);

LaunchContext _ctx({
  required GamePaths g,
  required LauncherConfig cfg,
  required VersionJson v,
  InstanceSettings? inst,
}) => LaunchContext(
  g: g,
  cfg: cfg,
  v: v,
  id: v.id,
  acc: Account(
    id: '1',
    type: AccountType.offline,
    name: 'Steve',
    uuid: '00000000000000000000000000000000',
    accessToken: 't',
  ),
  java: JavaInfo(path: '/usr/bin/java', version: '21.0.1', major: 21, is64: true, managed: false),
  memory: (max: 2.0, initial: null),
  inst: inst ?? _inst(),
  nativesDir: p.join(g.root, 'natives'),
  gameDir: g.root,
  windowSize: (width: 854, height: 480),
  demo: false,
);

List<String> _versionTypeValues(List<String> args) {
  final out = <String>[];
  for (var i = 0; i < args.length; i++) {
    if (args[i] == '--versionType' && i + 1 < args.length) out.add(args[i + 1]);
  }
  return out;
}

void main() {
  late Directory dir;
  late GamePaths g;

  setUpAll(() async {
    dir = await Directory.systemTemp.createTemp('pw-vertype-');
    Paths.appData = p.join(dir.path, 'data');
    Paths.configDir = p.join(dir.path, 'config');
    g = GamePaths(p.join(dir.path, 'mc'));
  });

  tearDownAll(() => dir.delete(recursive: true));

  test('全局与实例 versionType 正确覆盖 JSON 中写死或重复的 --versionType', () async {
    final cfg = LauncherConfig.load();
    await cfg.update({'versionType': 'PW'});
    final v = VersionJson({
      'id': '26.2-Fabric',
      'mainClass': 'net.fabricmc.loader.impl.launch.knot.KnotClient',
      'arguments': {
        'game': ['--username', r'${auth_player_name}', '--versionType', 'release', '--versionType', r'${version_type}'],
        'jvm': <dynamic>[],
      },
      'libraries': <dynamic>[],
    });

    final args = buildArgs(_ctx(g: g, cfg: cfg, v: v));
    expect(_versionTypeValues(args), ['PW']);

    final instArgs = buildArgs(
      _ctx(
        g: g,
        cfg: cfg,
        v: v,
        inst: _inst(versionType: 'CustomInst'),
      ),
    );
    expect(_versionTypeValues(instArgs), ['CustomInst']);
  });

  test('versionType 留空或仅空格时移除所有 --versionType', () async {
    final cfg = LauncherConfig.load();
    await cfg.update({'versionType': '   '});
    final v = VersionJson({
      'id': '26.2',
      'mainClass': 'net.minecraft.client.main.Main',
      'arguments': {
        'game': ['--versionType', 'release', '--versionType', r'${version_type}'],
        'jvm': <dynamic>[],
      },
      'libraries': <dynamic>[],
    });

    final args = buildArgs(_ctx(g: g, cfg: cfg, v: v));
    expect(args.contains('--versionType'), isFalse);
    // 参数的值也要一起去掉，不能单独留在启动参数里
    expect(args, isNot(anyElement(anyOf('release', r'${version_type}', '', '   '))));
  });

  test('写成 --versionType=值 的也一起处理；实例里只有空格时用全局设置', () async {
    final cfg = LauncherConfig.load();
    final v = VersionJson({
      'id': '26.2',
      'mainClass': 'net.minecraft.client.main.Main',
      'arguments': {
        'game': ['--versionType=release'],
        'jvm': <dynamic>[],
      },
      'libraries': <dynamic>[],
    });
    List<String> types({String own = ''}) => [
      for (final a in buildArgs(
        _ctx(
          g: g,
          cfg: cfg,
          v: v,
          inst: _inst(versionType: own),
        ),
      ).indexed.where((e) => e.$2.startsWith('--versionType')))
        a.$2,
    ];
    await cfg.update({'versionType': ''});
    expect(types(), isEmpty);
    await cfg.update({'versionType': 'Pixel World'});
    expect(types(), ['--versionType']);
    final args = buildArgs(
      _ctx(
        g: g,
        cfg: cfg,
        v: v,
        inst: _inst(versionType: '  '),
      ),
    );
    expect(_versionTypeValues(args), ['Pixel World']);
  });

  test('1.13+ JSON 缺少 --versionType 时自动补上，旧版无 --versionType 时不强行追加', () async {
    final cfg = LauncherConfig.load();
    await cfg.update({'versionType': 'Pixel World'});

    final modern = VersionJson({
      'id': '1.21.4',
      'mainClass': 'net.minecraft.client.main.Main',
      'arguments': {
        'game': ['--username', r'${auth_player_name}'],
        'jvm': <dynamic>[],
      },
      'libraries': <dynamic>[],
    });
    expect(_versionTypeValues(buildArgs(_ctx(g: g, cfg: cfg, v: modern))), ['Pixel World']);

    final legacy = VersionJson({
      'id': '1.8.9',
      'mainClass': 'net.minecraft.client.main.Main',
      'minecraftArguments': r'--username ${auth_player_name}',
      'libraries': <dynamic>[],
    });
    expect(buildArgs(_ctx(g: g, cfg: cfg, v: legacy)).contains('--versionType'), isFalse);
  });

  test('用户自定义 gameArgs 中的 --versionType 不会被移除', () async {
    final cfg = LauncherConfig.load();
    await cfg.update({'versionType': ''});
    final v = VersionJson({
      'id': '1.21.4',
      'mainClass': 'net.minecraft.client.main.Main',
      'arguments': {
        'game': ['--versionType', r'${version_type}'],
        'jvm': <dynamic>[],
      },
      'libraries': <dynamic>[],
    });

    final args = buildArgs(
      _ctx(
        g: g,
        cfg: cfg,
        v: v,
        inst: _inst(gameArgs: '--versionType Manual'),
      ),
    );
    expect(_versionTypeValues(args), ['Manual']);
  });

  test('设置和游戏参数里都写了版本类型时，只用游戏参数里的', () async {
    final cfg = LauncherConfig.load();
    await cfg.update({'versionType': 'Pixel World'});
    final v = VersionJson({
      'id': '1.21.4',
      'mainClass': 'net.minecraft.client.main.Main',
      'arguments': {
        'game': ['--versionType', r'${version_type}'],
        'jvm': <dynamic>[],
      },
      'libraries': <dynamic>[],
    });
    for (final own in ['--versionType Manual', '--versionType=Manual']) {
      final args = buildArgs(
        _ctx(
          g: g,
          cfg: cfg,
          v: v,
          inst: _inst(gameArgs: own),
        ),
      );
      expect(args.where((a) => a.startsWith('--versionType')), hasLength(1));
      expect(args, isNot(contains('Pixel World')));
    }
  });

  test('浅色与暗色主题的输入框占位文字颜色与正文明显区分', () {
    for (final brightness in [Brightness.light, Brightness.dark]) {
      final theme = buildTheme(brightness);
      final hintColor = theme.inputDecorationTheme.hintStyle?.color;
      expect(hintColor, isNotNull);
      expect(hintColor!.a, lessThanOrEqualTo(0.6));
    }
  });
}
