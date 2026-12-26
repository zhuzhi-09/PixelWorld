import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:pcl_pw/core/accounts.dart';
import 'package:pcl_pw/core/auth/http_json.dart';
import 'package:pcl_pw/core/auth/oauth.dart';
import 'package:pcl_pw/core/microsoft.dart';
import 'package:pcl_pw/core/net_proxy.dart';
import 'package:pcl_pw/core/paths.dart';

/// 本机假的登录服务：前 [drops] 个请求直接断开连接，之后正常回复
Future<(HttpServer, List<String>)> _server({int drops = 0}) async {
  final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
  final seen = <String>[];
  server.listen((req) async {
    await req.drain<void>();
    seen.add(req.uri.path);
    if (seen.length <= drops) {
      (await req.response.detachSocket(writeHeaders: false)).destroy();
      return;
    }
    req.response.headers.contentType = ContentType.json;
    req.response.write(
      jsonEncode(
        req.uri.path == '/device'
            ? {
                'device_code': 'dev',
                'user_code': 'ABCD',
                'verification_uri': 'https://example.com/device',
                'expires_in': 900,
                'interval': 0,
              }
            : {'access_token': 'at', 'refresh_token': 'rt', 'expires_in': 3600},
      ),
    );
    await req.response.close();
  });
  return (server, seen);
}

void main() {
  late Directory dir;
  setUpAll(() async {
    dir = await Directory.systemTemp.createTemp('pclpw_login_');
    Paths.configDir = dir.path;
    Paths.appData = p.join(dir.path, 'data');
  });
  tearDownAll(() => dir.delete(recursive: true));

  group('连不上时', () {
    test('可以重试的请求自动重试', () async {
      final (server, seen) = await _server(drops: 1);
      addTearDown(server.close);
      final r = await requestJson('POST', 'http://127.0.0.1:${server.port}/x', json: {}, retry: true);
      expect(r.ok, isTrue);
      expect(seen, hasLength(2));
    });

    test('默认不重试，报出主机名而不是原始的 SocketException', () async {
      final (server, seen) = await _server(drops: 9);
      addTearDown(server.close);
      await expectLater(
        requestJson('POST', 'http://127.0.0.1:${server.port}/x', json: {}),
        throwsA(
          isA<NetworkException>()
              .having((e) => e.host, 'host', '127.0.0.1')
              .having((e) => '$e', 'message', allOf(contains('连不上 127.0.0.1'), isNot(contains('Exception')))),
        ),
      );
      expect(seen, hasLength(1));
    });

    test('取消后不再重试', () async {
      final (server, seen) = await _server(drops: 9);
      addTearDown(server.close);
      await expectLater(
        requestJson('POST', 'http://127.0.0.1:${server.port}/x', json: {}, retry: true, cancelled: () => true),
        throwsA(isA<NetworkException>()),
      );
      expect(seen, hasLength(1));
    });

    test('只把网络问题当作连不上', () {
      expect(NetworkException.from('h', const SocketException('x')), isNotNull);
      expect(NetworkException.from('h', TimeoutException('x')), isNotNull);
      expect(NetworkException.from('h', const HandshakeException('x')), isNotNull);
      expect(NetworkException.from('h', const FormatException('x')), isNull);
      expect(NetworkException.from('h', const RedirectException('x', [])), isNull);
    });
  });

  group('授权之后断网', () {
    final account = Account(id: '1', type: AccountType.microsoft, name: 'Steve', uuid: 'u', accessToken: 'mc');

    Future<(MicrosoftLogin Function(Future<Account> Function(String, String)), List<String>)> setup() async {
      final (server, seen) = await _server();
      addTearDown(server.close);
      final base = 'http://127.0.0.1:${server.port}';
      final oauth = OAuthClient(clientId: 'cid', deviceEndpoint: '$base/device', tokenEndpoint: '$base/token');
      return (
        (Future<Account> Function(String, String) exchange) =>
            MicrosoftLogin('cid', (_) {}, oauth: oauth, exchange: exchange),
        seen,
      );
    }

    test('重试时接着换令牌，不用重新授权', () async {
      final (login, seen) = await setup();
      await expectLater(
        login((_, _) async => throw const NetworkException('user.auth.xboxlive.com', 'x')).execute(),
        throwsA(isA<NetworkException>()),
      );
      expect(seen, ['/device', '/token']);
      final tokens = <String>[];
      final acc = await login((a, r) async {
        tokens.addAll([a, r]);
        return account;
      }).execute();
      expect(acc.name, 'Steve');
      expect(tokens, ['at', 'rt']);
      expect(seen, ['/device', '/token'], reason: '没有再申请代码');
      // 用过一次就清掉：再登录是新的账户
      await login((_, _) async => account).execute();
      expect(seen, hasLength(4));
    });

    test('关闭登录对话框后不保留授权', () async {
      final (login, seen) = await setup();
      final first = login((_, _) async => throw const NetworkException('h', 'x'));
      await expectLater(first.execute(), throwsA(isA<NetworkException>()));
      first.cancel();
      await login((_, _) async => account).execute();
      expect(seen, hasLength(4));
    });

    test('不是网络问题时重新登录', () async {
      final (login, seen) = await setup();
      await expectLater(login((_, _) async => throw Exception('没有购买')).execute(), throwsException);
      await login((_, _) async => account).execute();
      expect(seen, hasLength(4));
    });
  });

  test('安卓的 WLAN 代理', () {
    final r = parseAndroidProxy({
      'host': '192.168.1.2',
      'port': 7890,
      'bypass': ['*.example.com'],
    })!;
    expect(r.https, '192.168.1.2:7890');
    expect(r.bypass, ['*.example.com']);
    expect(parseAndroidProxy({'host': '192.168.1.2', 'port': 7890, 'bypass': null})!.bypass, isEmpty);
    expect(parseAndroidProxy(null), isNull);
    expect(parseAndroidProxy({'host': '', 'port': 0}), isNull);
    expect(parseAndroidProxy({'host': 'localhost', 'port': -1}), isNull);
  });
}
