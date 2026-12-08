import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:pcl_pw/core/mod_metadata.dart';
import 'package:pcl_pw/core/modrinth.dart';

Archive _zip(Map<String, String> files) {
  final a = Archive();
  for (final e in files.entries) {
    a.addFile(ArchiveFile.string(e.key, e.value));
  }
  return a;
}

void main() {
  test('读 fabric.mod.json 的 id 和 provides', () {
    final ids = modIdsFromArchive(
      _zip({
        'fabric.mod.json': jsonEncode({
          'id': 'MaLiLib',
          'provides': ['malilib_alias'],
        }),
      }),
    );
    expect(ids, {'malilib', 'malilib_alias'});
  });

  test('读 quilt.mod.json', () {
    final ids = modIdsFromArchive(
      _zip({
        'quilt.mod.json': jsonEncode({
          'quilt_loader': {
            'id': 'qsl',
            'provides': [
              {'id': 'quilted_fabric_api'},
            ],
          },
        }),
      }),
    );
    expect(ids, {'qsl', 'quilted_fabric_api'});
  });

  test('读 mods.toml 和 neoforge.mods.toml 里的多个 modId', () {
    final ids = modIdsFromArchive(
      _zip({
        'META-INF/mods.toml': '[[mods]]\nmodId="jei"\n[[mods]]\n  modId = \'jei_core\'\n[[dependencies.jei]]\n  modId="forge"\n  mandatory=true\n',
        'META-INF/neoforge.mods.toml': '[[mods]]\nmodId="cloth_config"\n',
      }),
    );
    expect(ids, {'jei', 'jei_core', 'cloth_config'});
  });

  test('没有元数据的 jar 返回空', () {
    expect(modIdsFromArchive(_zip({'a.class': 'x'})), isEmpty);
  });

  test('按 slug 和标题猜模组 ID', () {
    expect(guessModIds('malilib', 'MaLiLib'), contains('malilib'));
    expect(guessModIds('fabric-api', 'Fabric API'), containsAll(['fabric-api', 'fabric_api']));
    // slug 推不出、只能从标题推出的 ID
    expect(guessModIds('xyz123', 'Cloth Config'), contains('clothconfig'));
  });

  test('扫描 mods 文件夹：已禁用的不算装了，坏 jar 只记哈希', () async {
    final tmp = Directory.systemTemp.createTempSync('pclpw-mods');
    addTearDown(() => tmp.deleteSync(recursive: true));
    final bytes = ZipEncoder().encode(_zip({'fabric.mod.json': '{"id":"malilib"}'}));
    File(p.join(tmp.path, 'malilib.jar')).writeAsBytesSync(bytes);
    File(p.join(tmp.path, 'sodium.jar.disabled')).writeAsBytesSync(bytes);
    File(p.join(tmp.path, 'readme.txt')).writeAsStringSync('x');
    File(p.join(tmp.path, 'broken.jar')).writeAsStringSync('not a zip');
    final mods = await scanInstalledMods(tmp.path);
    expect(mods.map((m) => m.fileName).toSet(), {'malilib.jar', 'broken.jar'});
    final m = mods.firstWhere((m) => m.fileName == 'malilib.jar');
    expect(m.modIds, {'malilib'});
    expect(m.sha1, sha1.convert(bytes).toString());
  });

  test('前置选最新的兼容正式版，不依赖接口顺序', () {
    ResourceVersion v(String id, String type, String date) => ResourceVersion({
      'id': id,
      'version_type': type,
      'date_published': date,
      'files': [
        {'filename': '$id.jar', 'url': 'u', 'primary': true},
      ],
    });
    final best = pickLatest([
      v('old', 'release', '2023-01-01T00:00:00Z'),
      v('beta', 'beta', '2025-01-01T00:00:00Z'),
      v('new', 'release', '2024-06-01T00:00:00Z'),
    ]);
    expect(best?.id, 'new');
    expect(pickLatest([v('b', 'beta', '2024-01-01T00:00:00Z')])?.id, 'b');
    expect(pickLatest([]), isNull);
  });
}
