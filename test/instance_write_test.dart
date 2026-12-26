import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:pcl_pw/core/instance_config.dart';

void main() {
  late Directory dir;
  setUp(() async => dir = await Directory.systemTemp.createTemp('pw-inst-'));
  tearDown(() => dir.delete(recursive: true));

  test('连续保存两项设置不会互相覆盖；等写完后读到的是最新设置', () async {
    await writeInstanceRaw(dir.path, {'VersionArgumentIndieV2': true});
    // 不等待：离开输入框保存一项，紧接着关闭页面又保存另一项
    final a = writeInstanceRaw(dir.path, {'VersionAdvanceGame': '--demo'});
    final b = writeInstanceRaw(dir.path, {'VersionAdvanceRun': 'echo hi'});
    await instanceWritesDone(dir.path);
    final s = readInstanceSettings(dir.path);
    expect(s.gameArgs, '--demo');
    expect(s.preLaunchCommand, 'echo hi');
    await Future.wait([a, b]);
  });

  test('前一次写入失败不影响后面的', () async {
    final file = File('${dir.path}/blocked')..writeAsStringSync('x');
    // 实例文件夹的位置是一个文件：写入一定失败
    final first = expectLater(
      writeInstanceRaw(file.path, {'VersionAdvanceGame': 'a'}),
      throwsA(isA<FileSystemException>()),
    );
    final second = expectLater(
      writeInstanceRaw(file.path, {'VersionAdvanceGame': 'b'}),
      throwsA(isA<FileSystemException>()),
    );
    await Future.wait([first, second]);
    await instanceWritesDone(file.path);
  });
}
