import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:pcl_pw/core/download.dart';
import 'package:pcl_pw/core/loaders.dart';

/// 加载器「不支持这个版本」和「连不上」要分开（#146）：
/// Fabric 元数据对 1.8.9 回 400 []，Quilt 和 BMCLAPI 回 404，这些都是不支持
void main() {
  late HttpServer server;
  setUpAll(() async {
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((req) async {
      req.response.statusCode = switch (req.uri.path) {
        '/400' => 400,
        '/404' => 404,
        _ => 500,
      };
      req.response.write('[]');
      await req.response.close();
    });
  });
  tearDownAll(() => server.close(force: true));

  Future<Object> errorOf(String url) async {
    try {
      await Downloader(useMirror: false, concurrency: 1).fetchJson(url);
    } catch (e) {
      return e;
    }
    fail('应该抛出异常');
  }

  test('400 / 404 视为不支持', () async {
    expect(isNotFoundError(await errorOf('http://127.0.0.1:${server.port}/400')), isTrue);
    expect(isNotFoundError(await errorOf('http://127.0.0.1:${server.port}/404')), isTrue);
  });

  test('服务器出错、连不上仍是获取失败', () async {
    expect(isNotFoundError(await errorOf('http://127.0.0.1:${server.port}/500')), isFalse);
    final closed = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
    final port = closed.port;
    await closed.close();
    expect(isNotFoundError(await errorOf('http://127.0.0.1:$port/x')), isFalse);
    expect(isNotFoundError(const HttpException('HTTP 4000 x')), isFalse);
    expect(isNotFoundError(Exception('HTTP 404 x')), isFalse);
  });
}
