import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// 随安装包打包的模组中文名对照表，来源与更新方法见 assets/mod_names/README.md
const modNamesAsset = 'assets/mod_names/mod-names.json';

/// 对照表里的一个模组
class ModName {
  const ModName({required this.id, required this.slug, required this.hans, this.hant, this.aliases = const []});

  /// Modrinth 项目 ID（不会变，查找都用它）
  final String id;

  /// Modrinth 项目 slug（作者可以改，主要给人看）
  final String slug;

  /// 简体中文名
  final String hans;

  /// 繁体写法，和简体一样时为 null
  final String? hant;

  /// 其他叫法，只用于搜索
  final List<String> aliases;
}

/// 模组中文名对照表：用中文搜索 Modrinth、在中文界面显示中文名
class ModNames {
  ModNames(this.entries, {this.updated = 0}) : _byId = {for (final e in entries) e.id: e};

  final List<ModName> entries;

  /// 数据的更新时间（Unix 秒），用来判断哪一份更新
  final int updated;

  final Map<String, ModName> _byId;

  /// 能读的数据格式版本
  static const format = 1;

  /// 一次最多匹配多少个：Modrinth 一次请求最多返回 100 个，搜索时要一次取完
  static const maxMatches = 100;

  /// 当前使用的表；[load] 完成前为空表
  static ModNames get current => _current;
  static ModNames _current = ModNames(const []);

  @visibleForTesting
  static set current(ModNames names) => _current = names;

  /// 启动时读内置的表。读不到时保持空表：搜索和显示都和没有这份表时一样
  static Future<void> load() async {
    try {
      _current = parse(await rootBundle.loadString(modNamesAsset));
    } catch (e) {
      debugPrint('mod names: $e');
    }
  }

  /// 用 [fetch] 取到的表替换当前的表，返回是否换了。取不到、格式不认识或不比当前的新时，继续用当前的。
  /// 为以后从网上更新预留：发布地址还没定，目前没有地方调用
  static Future<bool> update(Future<String> Function() fetch) async {
    try {
      final next = parse(await fetch());
      if (next.updated <= _current.updated) return false;
      _current = next;
      return true;
    } catch (e) {
      debugPrint('mod names update: $e');
      return false;
    }
  }

  static ModNames parse(String json) {
    final data = jsonDecode(json) as Map<String, dynamic>;
    if (data['format'] != format) throw FormatException('unsupported mod names format: ${data['format']}');
    return ModNames([
      for (final m in (data['mods'] as List).cast<List<dynamic>>())
        ModName(
          id: m[0] as String,
          slug: m[1] as String,
          hans: m[2] as String,
          hant: m[3] as String?,
          aliases: (m[4] as List).cast<String>(),
        ),
    ], updated: data['updated'] as int);
  }

  static final _han = RegExp(r'\p{Script=Han}', unicode: true);

  static bool hasChinese(String text) => _han.hasMatch(text);

  /// 按项目 ID 查中文名
  String? nameOf(String id, {bool traditional = false}) {
    final e = _byId[id];
    return traditional ? e?.hant ?? e?.hans : e?.hans;
  }

  /// 只比较文字和数字，忽略大小写、空格和标点（「应用能源 2」和「应用能源2」一样）
  static String _normalize(String text) => text.toLowerCase().replaceAll(RegExp(r'[^\p{L}\p{N}]', unicode: true), '');

  /// 用中文搜索词查表，最匹配的在前。rank：0 中文名一致，1 别名一致，2 开头一致，3 包含。
  /// 搜索词不含中文或没有匹配时为空
  List<({ModName mod, int rank})> match(String query) {
    if (!hasChinese(query)) return const [];
    final q = _normalize(query);
    var found = _ranked(q);
    if (found.isEmpty) {
      // 「钠模组」按「钠」查；名字本身带「模组」的（物理模组）上面已经查到了
      final short = q.replaceFirst(RegExp(r'(模组|模組|mod)$'), '');
      if (short != q && hasChinese(short)) found = _ranked(short);
    }
    return found.take(maxMatches).toList();
  }

  List<({ModName mod, int rank})> _ranked(String q) {
    final byRank = [for (var i = 0; i < 4; i++) <({ModName mod, int rank})>[]];
    for (final e in entries) {
      final rank = _rank(e, q);
      if (rank != null) byRank[rank].add((mod: e, rank: rank));
    }
    return [for (final group in byRank) ...group];
  }

  static int? _rank(ModName e, String q) {
    final names = [e.hans, ?e.hant].map(_normalize).toList();
    final aliases = e.aliases.map(_normalize).toList();
    if (names.contains(q)) return 0;
    if (aliases.contains(q)) return 1;
    final all = [...names, ...aliases];
    if (all.any((n) => n.startsWith(q))) return 2;
    if (all.any((n) => n.contains(q))) return 3;
    return null;
  }
}
