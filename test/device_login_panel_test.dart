import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pcl_pw/core/accounts.dart';
import 'package:pcl_pw/core/auth/auth.dart';
import 'package:pcl_pw/core/auth/http_json.dart';
import 'package:pcl_pw/l10n/l10n.dart';
import 'package:pcl_pw/widgets/device_login_dialog.dart';

/// 第一次执行时断网，之后成功
class _FlakyLogin implements ResumableLogin {
  _FlakyLogin({required this.canResume});

  @override
  final bool canResume;
  var runs = 0;

  @override
  void cancel() {}

  @override
  Future<Account> execute() async {
    if (++runs == 1) throw const NetworkException('user.auth.xboxlive.com', 'x');
    return Account(id: '1', type: AccountType.microsoft, name: 'Steve', uuid: 'u', accessToken: 'mc');
  }
}

void main() {
  Future<(List<_FlakyLogin>, List<Account>)> failOnce(WidgetTester tester, {required bool canResume}) async {
    final created = <_FlakyLogin>[];
    final done = <Account>[];
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('zh'),
        supportedLocales: AppL10n.supportedLocales,
        localizationsDelegates: AppL10n.delegates,
        home: Scaffold(
          body: DeviceLoginPanel(
            autoStart: true,
            create: (_) {
              final login = _FlakyLogin(canResume: canResume);
              created.add(login);
              return login;
            },
            run: (c) => c.execute(),
            onDone: done.add,
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();
    expect(find.textContaining('user.auth.xboxlive.com'), findsOneWidget);
    return (created, done);
  }

  Future<void> leaveAndReturn(WidgetTester tester) async {
    for (final s in [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(s);
    }
    await tester.pump();
    await tester.pump();
  }

  testWidgets('已经授权、在后台断网的登录：切回启动器自动接着完成', (tester) async {
    final (created, done) = await failOnce(tester, canResume: true);
    await leaveAndReturn(tester);
    expect(done.single.name, 'Steve');
    expect(created, hasLength(1), reason: '接着用同一个登录');
  });

  testWidgets('还没授权的登录失败后，切回启动器不会自动重新开始', (tester) async {
    final (created, done) = await failOnce(tester, canResume: false);
    await leaveAndReturn(tester);
    expect(done, isEmpty);
    expect(created.single.runs, 1);
  });
}
