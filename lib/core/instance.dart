import 'dart:convert';
import 'dart:io';

import 'package:archive/archive_io.dart';
import 'package:path/path.dart' as p;

import 'i18n/strings.dart';
import 'instance_config.dart';
import 'paths.dart';
import 'version.dart';

/// 加载器与附加组件
enum Loader { vanilla, fabric, legacyfabric, quilt, forge, neoforge, cleanroom, liteloader, optifine, labymod, unknown }

const _modable = {
  Loader.fabric,
  Loader.legacyfabric,
  Loader.quilt,
  Loader.forge,
  Loader.liteloader,
  Loader.neoforge,
  Loader.cleanroom,
};

/// 对应 PCL-CE 的 McInstance 中与分类相关的信息
class InstanceInfo {
  InstanceInfo({
    required this.id,
    required this.type,
    required this.releaseTime,
    required this.loader,
    required this.addons,
    required this.gameVersion,
    required this.nonRelease,
    required this.isolation,
    this.missingParent,
  });

  final String id;
  final String type;
  final String? releaseTime;
  final Loader loader;

  /// 同时安装的附加组件，例如 Forge + OptiFine
  final List<Loader> addons;

  /// 对应的原版版本号
  final String gameVersion;

  /// 是否为非正式版（快照、远古版、愚人节版本）
  final bool nonRelease;

  /// 版本隔离：已决定的结果；null 表示首次启动时按全局策略决定
  final bool? isolation;

  /// 继承的前置版本（通常是原版）不在，启动时自动下载；null 表示完整
  final String? missingParent;

  /// 可安装 Mod（PCL 的 Modable）
  bool get modable => addons.any(_modable.contains);
  bool get optifine => addons.contains(Loader.optifine);
}

List<Loader> _detectAddons(VersionJson v) {
  final main = v.mainClass;
  final libs = v.libraries.map((l) => '${l['name']}'.toLowerCase()).toList();
  bool has(String prefix) => libs.any((n) => n.startsWith(prefix));
  final out = <Loader>[];
  // LabyMod 的依赖库里也有 net.neoforged 等，先判断它，避免被识别成 NeoForge
  if (has('net.labymod:labymod') || main.toLowerCase().contains('labymod')) {
    return [Loader.labymod, if (has('optifine:optifine')) Loader.optifine];
  }
  if (has('com.cleanroommc:cleanroom')) {
    out.add(Loader.cleanroom);
  } else if (has('net.neoforged')) {
    out.add(Loader.neoforge);
  } else if (has('net.minecraftforge:forge') || has('net.minecraftforge:fmlloader') || main.contains('cpw.mods')) {
    out.add(Loader.forge);
  }
  if (has('org.quiltmc:quilt-loader')) {
    out.add(Loader.quilt);
  } else if (has('net.legacyfabric')) {
    out.add(Loader.legacyfabric);
  } else if (has('net.fabricmc:fabric-loader')) {
    out.add(Loader.fabric);
  }
  if (has('com.mumfrey:liteloader')) out.add(Loader.liteloader);
  if (has('optifine:optifine')) out.add(Loader.optifine);
  return out;
}

/// 沿 inheritsFrom 找到原版版本号
Future<String> _rootVersionId(GamePaths g, String id, [List<String> below = const []]) async {
  final v = await readVersionJson(g, id);
  if (v.inheritsFrom != null && below.length < 8) return _rootVersionId(g, v.inheritsFrom!, [...below, id]);
  final client = v.clientVersion;
  if (client != null) return client;
  // PCL.Mac 把实例自己的 JSON 复制成前置版本，里面的 id 还是继承它的实例名。
  // 这时前置版本的文件夹名才是版本号（加载器按 inheritsFrom 的版本号找它）
  if (below.contains(v.id)) return id;
  // 原版实例的 id 不像版本号时（PCL.Mac 改名时会把 id 一起改掉），看游戏 jar 里自带的 version.json
  if (!_looksLikeVersion.hasMatch(v.id)) return await _jarVersionId(g.versionJar(v.folder)) ?? v.id;
  return v.id;
}

/// 整个 id 是正式版、预览版、快照或远古版本的版本号（1.20.1、26.2、1.20-pre1、26.3-snapshot-7、22w13a、
/// b1.7.3、c0.30_01c、rd-132211、inf-20100618）。不匹配的（包括愚人节版本）再看 jar 里的 version.json，只是多读一次
final _looksLikeVersion = RegExp(
  r'^(\d+\.\d+(\.\d+)?(-(pre|rc|snapshot-?)\d+| Pre-Release \d+)?|\d\dw\d\d[a-z]|[abc]\d[\w.]*|rd-\d+|inf-\d+)$',
);

/// 游戏 jar 里的 version.json 记录的版本号（1.14 起才有）。只解压这一个文件，过大的不读
Future<String?> _jarVersionId(String jar) async {
  if (!File(jar).existsSync()) return null;
  final input = InputFileStream(jar);
  try {
    final entry = ZipDecoder().decodeStream(input).findFile('version.json');
    if (entry == null || entry.size > 64 * 1024) return null;
    final id = (jsonDecode(utf8.decode(entry.content)) as Map<String, dynamic>)['id'];
    return id is String && id.isNotEmpty ? id : null;
  } catch (_) {
    return null;
  } finally {
    await input.close();
  }
}

/// 已知的愚人节版本（不区分大小写的前缀）
const _knownFools = [
  '2.0',
  '15w14a',
  '1.rv-pre1',
  '3d shareware',
  '20w14infinite',
  '20w14∞',
  '22w13oneblockatatime',
  '23w13a_or_b',
  '24w14potato',
  '25w14craftmine',
];

/// 愚人节版本：已知名单，或在 4 月 1 日前后发布、且版本号不符合常规快照格式的快照
bool isAprilFools(String id, String? releaseTime) {
  final lower = id.toLowerCase();
  if (_knownFools.any(lower.startsWith)) return true;
  final t = releaseTime == null ? null : DateTime.tryParse(releaseTime)?.toUtc();
  if (t == null) return false;
  final near = (t.month == 3 && t.day == 31) || (t.month == 4 && t.day <= 2);
  final regular =
      RegExp(r'^\d{2}w\d{2}[a-z]$').hasMatch(lower) ||
      RegExp(r'-(pre|rc|snapshot)').hasMatch(lower) ||
      RegExp(r'^[\d.]+$').hasMatch(lower);
  return near && !regular;
}

/// 愚人节 / 远古 / 快照均视为非正式版
bool _isNonRelease(VersionJson v, String vanilla, String name) {
  final type = v.type ?? '';
  if (type == 'fool' || isAprilFools(vanilla, v.releaseTime)) return true;
  if (type.startsWith('old_')) return true;
  if (type == 'snapshot' || type == 'pending') return true;
  if (RegExp('combat', caseSensitive: false).hasMatch(name)) return true;
  final lower = vanilla.toLowerCase();
  return ['w', 'snapshot', 'rc', 'pre', 'experimental', '-'].any(lower.contains);
}

Future<InstanceInfo> analyzeInstance(GamePaths g, String id) async {
  final self = await readVersionJson(g, id);
  // 前置版本不在时只看自己的 JSON（加载器的库都写在这里），游戏版本按 inheritsFrom，启动时再补下载
  final missing = await missingParent(g, id);
  final v = missing == null ? await resolveVersion(g, id) : self;
  final addons = _detectAddons(v);
  final gameVersion = missing ?? await _rootVersionId(g, id).catchError((_) => id);
  final loader = addons.firstWhere(
    (a) => _modable.contains(a) || a == Loader.labymod,
    orElse: () => addons.isNotEmpty ? addons.first : (self.inheritsFrom != null ? Loader.unknown : Loader.vanilla),
  );
  return InstanceInfo(
    id: id,
    type: self.type ?? 'release',
    releaseTime: self.releaseTime ?? v.releaseTime,
    loader: loader,
    addons: addons,
    gameVersion: gameVersion,
    nonRelease: _isNonRelease(v, gameVersion, id),
    isolation: readInstanceSettings(g.versionDir(id)).isolation,
    missingParent: missing,
  );
}

bool _hasContent(String dir, {required bool files}) {
  try {
    return Directory(dir).listSync().any((e) => files ? e is File : e is Directory);
  } catch (_) {
    return false;
  }
}

/// 按 PCL-CE 的规则决定版本隔离（McInstance.PathIndie）
bool shouldIsolate(GamePaths g, InstanceInfo info, int isolationMode) {
  final dir = g.versionDir(info.id);
  // 版本文件夹里已有 mods 或存档，说明之前就是隔离使用的
  if (_hasContent(p.join(dir, 'mods'), files: true) || _hasContent(p.join(dir, 'saves'), files: false)) return true;
  final labyOrModable = info.addons.contains(Loader.labymod) || info.modable;
  return switch (isolationMode) {
    0 => false,
    1 => labyOrModable,
    2 => info.nonRelease,
    3 => labyOrModable || info.nonRelease,
    _ => true,
  };
}

/// 实际运行目录；首次使用时把隔离结果写入实例配置，之后不再随全局设置变化（与 PCL-CE 一致）
Future<String> gameDirFor(GamePaths g, InstanceInfo info, int isolationMode, {bool persist = false}) async {
  var isolate = info.isolation;
  if (isolate == null) {
    isolate = shouldIsolate(g, info, isolationMode);
    if (persist) await writeInstanceRaw(g.versionDir(info.id), {'VersionArgumentIndieV2': isolate});
  }
  return isolate ? g.versionDir(info.id) : g.root;
}

/// 认不出的实例文件夹和原因（列在实例列表最后，不再悄悄消失）
class BrokenInstance {
  const BrokenInstance(this.id, this.reason);
  final String id;
  final String reason;
}

/// 系统自动生成的文件，只有这些的文件夹算空文件夹
const _osJunk = {'.ds_store', 'thumbs.db', 'desktop.ini'};

/// 列出当前文件夹中的实例：认出来的按发布时间从新到旧排序，认不出的按名称排序并附上原因
Future<({List<InstanceInfo> ok, List<BrokenInstance> broken})> scanInstances(GamePaths g) async {
  final dir = Directory(g.versions);
  if (!dir.existsSync()) return (ok: <InstanceInfo>[], broken: <BrokenInstance>[]);
  final ok = <InstanceInfo>[];
  final broken = <BrokenInstance>[];
  for (final e in dir.listSync().whereType<Directory>()) {
    final id = p.basename(e.path);
    if (!File(g.versionJson(id)).existsSync()) {
      // 空文件夹（下载中断、删剩下的）不算实例；读不了或扫描时被删掉的也跳过，不影响其他实例
      try {
        final empty = e.listSync().every((f) => _osJunk.contains(p.basename(f.path).toLowerCase()));
        if (!empty) broken.add(BrokenInstance(id, tr.versionsNoVersionJson('$id.json')));
      } on FileSystemException {
        // 跳过
      }
      continue;
    }
    try {
      ok.add(await analyzeInstance(g, id));
    } on FormatException {
      broken.add(BrokenInstance(id, tr.versionsBadVersionJson));
    } catch (e) {
      broken.add(BrokenInstance(id, '$e'.replaceFirst(RegExp(r'^\w*(Exception|Error): '), '')));
    }
  }
  ok.sort((a, b) => (b.releaseTime ?? '').compareTo(a.releaseTime ?? ''));
  broken.sort((a, b) => a.id.compareTo(b.id));
  return (ok: ok, broken: broken);
}

/// 列出当前文件夹中认得出的实例，按发布时间从新到旧排序
Future<List<InstanceInfo>> installedVersions(GamePaths g) async => (await scanInstances(g)).ok;
