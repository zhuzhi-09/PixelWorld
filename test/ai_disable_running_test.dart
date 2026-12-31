import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:pcl_pw/core/ai/ai_chat.dart';
import 'package:pcl_pw/core/ai/ai_client.dart';
import 'package:pcl_pw/core/ai/ai_tools.dart';
import 'package:pcl_pw/core/ai/mcp_client.dart';
import 'package:pcl_pw/core/ai/mcp_hub.dart';
import 'package:pcl_pw/core/config.dart';
import 'package:pcl_pw/core/hud_bridge.dart';
import 'package:pcl_pw/core/paths.dart';

/// 只有一个工具的假工具服务，准备、执行和列出工具的时机由测试控制
class _FakeHub implements McpHub {
  _FakeHub({required this.prepare, required this.run, this.listed});

  final Future<void> Function() prepare;
  final Future<String> Function() run;
  final Future<void>? listed;
  final listing = Completer<void>();

  late final _tool = HubTool(
    server: BuiltinMcpServer('fake', '假服务', () => const []),
    spec: const AiTool('do_it', '', {'type': 'object', 'properties': <String, dynamic>{}}),
    kind: ToolKind.read,
    label: '做一件事',
    prepare: (_) async {
      await prepare();
      return ToolPlan('做一件事', run);
    },
  );

  @override
  Future<List<AiTool>> specs() async {
    listing.complete();
    await listed;
    return [_tool.spec];
  }

  @override
  Future<String?> promptExtra() async => null;

  @override
  HubTool? find(String name) => _tool;

  @override
  Future<HubOutcome> call(
    String name,
    Map<String, dynamic> args, {
    required ToolApprover approve,
    void Function(HubTool tool, ToolPlan plan)? onPlan,
    void Function()? onRun,
  }) => runHubTool(_tool, args, policy: McpPolicy.ask, approve: approve, onPlan: onPlan, onRun: onRun);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// 假的 MCP 连接：关闭时让没完成的调用以「服务进程已经退出」失败，和 jar 服务一样
class _FakeTransport extends McpTransport {
  final calling = Completer<void>();
  final _call = Completer<Map<String, dynamic>>();
  int calls = 0;
  bool closed = false;

  @override
  Future<Map<String, dynamic>> request(String method, Map<String, dynamic> params, {Duration? timeout}) async {
    if (method == 'tools/list') {
      return {
        'tools': [
          {'name': 'write'},
        ],
      };
    }
    if (method != 'tools/call') return {};
    calls++;
    if (!calling.isCompleted) calling.complete();
    return _call.future;
  }

  @override
  Future<void> notify(String method, Map<String, dynamic> params) async {}

  @override
  Future<void> close() async {
    closed = true;
    if (!_call.isCompleted && calling.isCompleted) _call.completeError(McpError('服务进程已经退出'));
  }
}

void main() {
  late Directory dir;
  late HttpServer server;
  late AiSettings ai;
  var requests = 0;

  /// 不为 null 时，接口等它完成后才回答一段文字（代替要求调用工具）
  Completer<String>? answer;

  setUpAll(() async {
    dir = await Directory.systemTemp.createTemp('pw-ai-running-');
    Paths.appData = p.join(dir.path, 'data');
    Paths.configDir = dir.path;
    await Directory(Paths.appData).create();
    // 假的 AI 接口：每次都要求调用工具
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((req) async {
      requests++;
      await req.drain<void>();
      req.response.headers.contentType = ContentType('text', 'event-stream');
      final text = await answer?.future;
      if (text != null) {
        final chunk = {
          'choices': [
            {
              'delta': {'content': text},
            },
          ],
        };
        req.response.add(utf8.encode('data: ${jsonEncode(chunk)}\n\ndata: [DONE]\n\n'));
        await req.response.close();
        return;
      }
      final delta = {
        'choices': [
          {
            'delta': {
              'tool_calls': [
                {
                  'index': 0,
                  'id': 'c1',
                  'function': {'name': 'do_it', 'arguments': '{}'},
                },
              ],
            },
            'finish_reason': 'tool_calls',
          },
        ],
      };
      req.response.write('data: ${jsonEncode(delta)}\n\ndata: [DONE]\n\n');
      await req.response.close();
    });
    ai = AiSettings(
      provider: AiProvider.openai,
      baseUrl: 'http://127.0.0.1:${server.port}/v1',
      model: 'test',
      apiKey: 'k',
    );
  });
  tearDownAll(() async {
    await server.close(force: true);
    await dir.delete(recursive: true);
  });
  setUp(() {
    requests = 0;
    answer = null;
  });

  Future<void> settle() => Future<void>.delayed(const Duration(milliseconds: 200));

  ({ChatStore chats, void Function(bool) setEnabled}) store(McpHub hub) {
    var enabled = true;
    final chats = ChatStore.load()
      ..hub = hub
      ..enabled = (() => enabled);
    return (
      chats: chats,
      setEnabled: (v) {
        enabled = v;
        if (!v) chats.stopAll();
      },
    );
  }

  test('执行到一半时关闭 AI：操作的结果会记下来，做完之前不能再提问', () async {
    final running = Completer<void>();
    final finish = Completer<String>();
    final t = store(
      _FakeHub(
        prepare: () async {},
        run: () {
          running.complete();
          return finish.future;
        },
      ),
    );
    final s = t.chats.send(null, '装模组', ai);
    await running.future;
    t.setEnabled(false);
    t.setEnabled(true);
    expect(t.chats.isBusy(s.id), isTrue);
    finish.complete('装好了');
    await settle();
    expect(s.resultOf('c1')?.status, ToolStatus.done);
    expect(s.resultOf('c1')?.content, '装好了');
    expect(t.chats.isBusy(s.id), isFalse);
    expect(requests, 1);
  });

  test('准备期间关闭 AI：不需要确认的操作也不会执行', () async {
    final preparing = Completer<void>();
    final prepared = Completer<void>();
    var ran = false;
    final t = store(
      _FakeHub(
        prepare: () {
          preparing.complete();
          return prepared.future;
        },
        run: () async {
          ran = true;
          return '';
        },
      ),
    );
    final s = t.chats.send(null, '查一下', ai);
    await preparing.future;
    t.setEnabled(false);
    prepared.complete();
    await settle();
    expect(ran, isFalse);
    expect(t.chats.isBusy(s.id), isFalse);
  });

  test('等待工具列表时关闭 AI：不再发出请求', () async {
    final listed = Completer<void>();
    final hub = _FakeHub(prepare: () async {}, run: () async => '', listed: listed.future);
    final t = store(hub);
    final s = t.chats.send(null, '你好', ai);
    await hub.listing.future;
    t.setEnabled(false);
    listed.complete();
    await settle();
    expect(requests, 0);
    expect(t.chats.streamingOf(s.id), isNull);
  });

  for (final toggled in [false, true]) {
    test(toggled ? '压缩期间关闭 AI 又马上打开：不保存摘要' : '没有关闭 AI 时，压缩照常保存摘要', () async {
      final t = store(_FakeHub(prepare: () async {}, run: () async => ''));
      final now = DateTime.now();
      final s = ChatSession(
        id: 'compact-$toggled',
        title: '旧对话',
        created: now,
        updated: now,
        messages: [
          for (var i = 0; i < 8; i++) ...[ChatMessage('user', '问题 $i'), ChatMessage('assistant', '回答 $i')],
        ],
      );
      t.chats.sessions.add(s);
      expect(t.chats.canCompact(s), isTrue);
      answer = Completer<String>();
      final done = t.chats.compact(s, ai);
      while (requests == 0) {
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
      if (toggled) {
        t.setEnabled(false);
        t.setEnabled(true);
      }
      answer!.complete('摘要');
      expect(await done, !toggled);
      expect(s.summary, toggled ? isNull : '摘要');
      expect(t.chats.errorOf(s.id), isNull);
      expect(t.chats.isCompacting(s.id), isFalse);
    });
  }

  test('主动关闭外部服务：正在进行的调用不重连、不重试', () async {
    final opened = <_FakeTransport>[];
    final s = ExternalMcpServer.withOpener(const McpServerConfig(id: 'jar', name: '服务', type: 'jar'), (_) async {
      final t = _FakeTransport();
      opened.add(t);
      return t;
    });
    final plan = await (await s.tools()).single.prepare({});
    final call = expectLater(plan.run(), throwsA(isA<McpError>()));
    await opened.single.calling.future;
    await s.close();
    await call;
    expect(opened, hasLength(1));
    expect(opened.single.calls, 1);
  });

  test('连接过程中关闭外部服务：连上后立即断开，之后可以重新连接', () async {
    final gate = Completer<void>();
    final opened = <_FakeTransport>[];
    final s = ExternalMcpServer.withOpener(const McpServerConfig(id: 'jar', name: '服务', type: 'jar'), (_) async {
      final t = _FakeTransport();
      opened.add(t);
      if (opened.length == 1) await gate.future;
      return t;
    });
    final first = expectLater(s.tools(), throwsA(isA<McpError>()));
    await s.close();
    final again = await s.tools();
    gate.complete();
    await first;
    expect(opened.first.closed, isTrue);
    expect(again, hasLength(1));
    expect(opened.last.closed, isFalse);
    expect(s.toolCount, 1);
    await s.close();
  });

  test('快速开关 AI 后，游戏内 AI 桥与最后的设置一致', () async {
    final cfg = LauncherConfig.load();
    final chats = ChatStore.load();
    final file = File(p.join(Paths.appData, 'hud_bridge.json'));
    await HudBridge.start(cfg, chats);

    // 关掉后马上打开
    unawaited(HudBridge.stop());
    await HudBridge.start(cfg, chats);
    final port = (jsonDecode(file.readAsStringSync()) as Map)['port'] as int;
    (await Socket.connect(InternetAddress.loopbackIPv4, port)).destroy();

    // 还在启动时就关掉
    await HudBridge.stop();
    unawaited(HudBridge.start(cfg, chats));
    await HudBridge.stop();
    expect(file.existsSync(), isFalse);
  });
}
