import 'dart:convert';
import 'dart:io';

import 'package:archive/archive_io.dart';
import 'package:crypto/crypto.dart';
import 'package:path/path.dart' as p;

/// mods 文件夹里的一个模组：文件名、SHA-1 和它声明的模组 ID
class InstalledMod {
  InstalledMod(this.fileName, this.sha1, this.modIds);

  final String fileName;
  final String sha1;
  final Set<String> modIds;
}

final _tomlModId = RegExp(r'''^\s*modId\s*=\s*["']([^"']+)["']''', multiLine: true);

/// 从模组 jar 里读出模组 ID：fabric.mod.json / quilt.mod.json / META-INF/(neoforge.)mods.toml，
/// 连同 provides 里声明的别名。读不出时返回空集合
Set<String> modIdsFromArchive(Archive zip) {
  final ids = <String>{};
  String? text(String name) {
    final f = zip.findFile(name);
    if (f == null || !f.isFile || f.size > 1024 * 1024) return null;
    try {
      return utf8.decode(f.content, allowMalformed: true);
    } catch (_) {
      return null;
    }
  }

  void addAll(Object? v) {
    if (v is String && v.isNotEmpty) ids.add(v.toLowerCase());
    if (v is List) {
      for (final e in v) {
        // Quilt 的 provides 可以是 {id, version}
        addAll(e is Map ? e['id'] : e);
      }
    }
  }

  final fabric = text('fabric.mod.json');
  if (fabric != null) {
    try {
      // 有的模组在 JSON 里带了控制字符（换行），宽松处理
      final j = jsonDecode(fabric.replaceAll(RegExp(r'[\r\n\t]'), ' ')) as Map<String, dynamic>;
      addAll(j['id']);
      addAll(j['provides']);
    } catch (_) {}
  }
  final quilt = text('quilt.mod.json');
  if (quilt != null) {
    try {
      final q = (jsonDecode(quilt) as Map<String, dynamic>)['quilt_loader'] as Map<String, dynamic>?;
      addAll(q?['id']);
      addAll(q?['provides']);
    } catch (_) {}
  }
  for (final name in const ['META-INF/mods.toml', 'META-INF/neoforge.mods.toml']) {
    final toml = text(name);
    if (toml == null) continue;
    for (final m in _tomlModId.allMatches(toml)) {
      addAll(m.group(1));
    }
  }
  return ids;
}

/// 列出文件夹里的模组（含 .disabled），算 SHA-1 并读模组 ID。读不了的文件跳过
Future<List<InstalledMod>> scanInstalledMods(String dir) async {
  final d = Directory(dir);
  if (!d.existsSync()) return [];
  final out = <InstalledMod>[];
  for (final e in d.listSync()) {
    if (e is! File) continue;
    final name = p.basename(e.path);
    final lower = name.toLowerCase();
    if (!lower.endsWith('.jar') && !lower.endsWith('.jar.disabled')) continue;
    try {
      final hash = (await sha1.bind(e.openRead()).first).toString();
      var ids = <String>{};
      final input = InputFileStream(e.path);
      try {
        ids = modIdsFromArchive(ZipDecoder().decodeStream(input));
      } catch (_) {
        // 不是有效的 zip，只按哈希判断
      } finally {
        await input.close();
      }
      out.add(InstalledMod(name, hash, ids));
    } catch (_) {
      // 文件被占用等，跳过
    }
  }
  return out;
}

/// 根据 Modrinth 项目的 slug 和标题猜测模组 ID（大多数模组两者一致，如 malilib、fabric-api）
Set<String> guessModIds(String slug, String title) {
  final out = <String>{};
  for (final s in [slug, title]) {
    final v = s.trim().toLowerCase();
    if (v.isEmpty) continue;
    out
      ..add(v)
      ..add(v.replaceAll('-', '_'))
      ..add(v.replaceAll(RegExp(r'[-_\s]'), ''));
  }
  out.remove('');
  return out;
}
