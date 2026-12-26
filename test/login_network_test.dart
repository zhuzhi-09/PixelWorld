import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:pcl_pw/core/accounts.dart';
import 'package:pcl_pw/core/auth/auth.dart';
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

  test('断网算 IOException：外置登录账户靠它判断并照常启动', () async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    final port = server.port;
    await server.close(force: true);
    await expectLater(requestJson('GET', 'http://127.0.0.1:$port/'), throwsA(isA<IOException>()));
  });

  test('等授权时一直断网，代码过期后报网络问题而不是登录超时', () async {
    final (server, _) = await _server(drops: 99);
    addTearDown(server.close);
    final client = OAuthClient(clientId: 'cid', tokenEndpoint: 'http://127.0.0.1:${server.port}/token');
    final pending = PendingDeviceCode(
      deviceCode: 'dev',
      code: DeviceCode(userCode: 'ABCD', verificationUri: 'https://e/x'),
      interval: 1,
      expiresAt: DateTime.now().millisecondsSinceEpoch + 800,
    );
    await expectLater(
      client.deviceLogin('scope', (_) {}, cancelled: () => false, resume: pending),
      throwsA(isA<NetworkException>()),
    );
  });

  group('授权之后断网', () {
    final account = Account(id: '1', type: AccountType.microsoft, name: 'Steve', uuid: 'u', accessToken: 'mc');

    Future<(MicrosoftLogin Function(Future<Account> Function(String, String, bool Function())), List<String>)>
    setup() async {
      final (server, seen) = await _server();
      addTearDown(server.close);
      final base = 'http://127.0.0.1:${server.port}';
      final oauth = OAuthClient(clientId: 'cid', deviceEndpoint: '$base/device', tokenEndpoint: '$base/token');
      return (
        (Future<Account> Function(String, String, bool Function()) exchange) =>
            MicrosoftLogin('cid', (_) {}, oauth: oauth, exchange: exchange),
        seen,
      );
    }

    test('重试时接着换令牌，不用重新授权；另一个登录不受影响', () async {
      final (create, seen) = await setup();
      var online = false;
      final tokens = <String>[];
      final login = create((a, r, _) async {
        if (!online) throw const NetworkException('user.auth.xboxlive.com', 'x');
        tokens.addAll([a, r]);
        return account;
      });
      expect(login.canResume, isFalse);
      await expectLater(login.execute(), throwsA(isA<NetworkException>()));
      expect(login.canResume, isTrue);
      expect(seen, ['/device', '/token']);

      final other = create((_, _, _) async => account);
      expect(other.canResume, isFalse);
      await other.execute();
      expect(seen, hasLength(4), reason: '另一个登录要自己授权');

      online = true;
      expect((await login.execute()).name, 'Steve');
      expect(tokens, ['at', 'rt']);
      expect(seen, hasLength(4), reason: '没有再申请代码');
      expect(login.canResume, isFalse);
    });

    test('关闭登录对话框后不保留授权', () async {
      final (create, _) = await setup();
      final login = create((_, _, _) async => throw const NetworkException('h', 'x'));
      await expectLater(login.execute(), throwsA(isA<NetworkException>()));
      login.cancel();
      expect(login.canResume, isFalse);
    });

    test('换令牌途中关闭对话框：不返回账户', () async {
      final (create, _) = await setup();
      late final MicrosoftLogin login;
      login = create((_, _, cancelled) async {
        login.cancel();
        expect(cancelled(), isTrue);
        return account;
      });
      await expectLater(login.execute(), throwsA(isA<LoginCancelled>()));
    });

    test('不是网络问题时不能接着登录', () async {
      final (create, _) = await setup();
      final login = create((_, _, _) async => throw Exception('没有购买'));
      await expectLater(login.execute(), throwsException);
      expect(login.canResume, isFalse);
    });
  });

  test('安卓选出的代理', () {
    expect(
      describeAndroidProxies([
        {'host': '192.168.1.2', 'port': 7890},
        {'host': 'fd00::1', 'port': 8080},
      ]),
      'PROXY 192.168.1.2:7890; PROXY [fd00::1]:8080; DIRECT',
    );
    expect(describeAndroidProxies(null), 'DIRECT');
    expect(describeAndroidProxies([]), 'DIRECT');
    expect(
      describeAndroidProxies([
        {'host': '', 'port': 0},
        {'host': 'localhost', 'port': -1},
      ]),
      'DIRECT',
    );
  });

  test('NO_PROXY 命中时不用系统代理', () {
    final ms = Uri.parse('https://login.microsoftonline.com/x');
    bool bypassed(Map<String, String> env) => SystemProxy.bypassedByEnvironment(ms, env);
    expect(bypassed({}), isFalse);
    expect(bypassed({'NO_PROXY': 'example.com'}), isFalse);
    expect(bypassed({'NO_PROXY': 'example.com, .microsoftonline.com'}), isTrue);
    expect(bypassed({'no_proxy': 'login.microsoftonline.com'}), isTrue);
  });
}
