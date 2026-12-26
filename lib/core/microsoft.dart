import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:path/path.dart' as p;

import 'accounts.dart';
import 'auth/auth.dart';
import 'auth/http_json.dart';
import 'auth/oauth.dart';
import 'i18n/strings.dart';
import 'paths.dart';
import 'safe_write.dart';

const _msAuth = 'https://login.microsoftonline.com/consumers/oauth2/v2.0';
const _scope = 'XboxLive.signin offline_access';

OAuthClient _oauth(String clientId) =>
    OAuthClient(clientId: clientId.trim(), deviceEndpoint: '$_msAuth/devicecode', tokenEndpoint: '$_msAuth/token');

/// 这里的请求都是用已有的令牌换取新令牌或查询，重复发送没有影响，连不上时自动重试
Future<(int, Map<String, dynamic>)> _request(
  String method,
  String url, {
  Object? json,
  String? bearer,
  bool Function()? cancelled,
}) async {
  final r = await requestJson(method, url, json: json, bearer: bearer, retry: true, cancelled: cancelled);
  if (cancelled?.call() ?? false) throw const LoginCancelled();
  return (r.status, r.map);
}

/// Xbox 的错误码转为可读的说明
Never _xboxError(int status, Map<String, dynamic> data, String url) {
  switch (data['XErr']) {
    case 2148916233:
      throw Exception(tr.microsoftMicrosoftAccountDoesntHave);
    case 2148916238:
      throw Exception(tr.microsoftUnderageAccountsNeedJoin);
  }
  final reason = '${data['errorMessage'] ?? data['error_description'] ?? data['Message'] ?? data['error'] ?? ''}'
      .trim();
  if (reason.contains('Invalid app registration')) {
    throw Exception(tr.microsoftMinecraftRejectedAzureApp(status));
  }
  throw Exception(tr.microsoftRequestFailed(status, url, reason.isEmpty ? '' : '\n$reason'));
}

Future<Map<String, dynamic>> _postJson(String url, Object body, bool Function()? cancelled) async {
  final (status, data) = await _request('POST', url, json: body, cancelled: cancelled);
  if (status >= 400) _xboxError(status, data, url);
  return data;
}

/// 用微软令牌换取 Minecraft 令牌与档案
Future<Account> _minecraftFromMs(String msAccess, String msRefresh, [bool Function()? cancelled]) async {
  final xbl = await _postJson('https://user.auth.xboxlive.com/user/authenticate', {
    'Properties': {'AuthMethod': 'RPS', 'SiteName': 'user.auth.xboxlive.com', 'RpsTicket': 'd=$msAccess'},
    'RelyingParty': 'http://auth.xboxlive.com',
    'TokenType': 'JWT',
  }, cancelled);
  final xsts = await _postJson('https://xsts.auth.xboxlive.com/xsts/authorize', {
    'Properties': {
      'SandboxId': 'RETAIL',
      'UserTokens': [xbl['Token']],
    },
    'RelyingParty': 'rp://api.minecraftservices.com/',
    'TokenType': 'JWT',
  }, cancelled);
  final uhs = (((xbl['DisplayClaims'] as Map)['xui'] as List).first as Map)['uhs'];
  final mc = await _postJson('https://api.minecraftservices.com/authentication/login_with_xbox', {
    'identityToken': 'XBL3.0 x=$uhs;${xsts['Token']}',
  }, cancelled);
  final mcToken = '${mc['access_token']}';
  final (status, profile) = await _request(
    'GET',
    'https://api.minecraftservices.com/minecraft/profile',
    bearer: mcToken,
    cancelled: cancelled,
  );
  if (status == 404) throw Exception(tr.microsoftAccountDoesntOwnMinecraft);
  if (status >= 400) {
    final reason = '${profile['errorMessage'] ?? profile['error'] ?? ''}'.trim();
    throw Exception(tr.microsoftCouldntGetProfile(status, reason.isEmpty ? '' : '${tr.commonColon}$reason'));
  }
  return Account(
    id: newId(),
    type: AccountType.microsoft,
    name: '${profile['name']}',
    uuid: '${profile['id']}',
    accessToken: mcToken,
    refreshToken: msRefresh,
    expiresAt: DateTime.now().millisecondsSinceEpoch + ((mc['expires_in'] as num?)?.toInt() ?? 86400) * 1000,
  );
}

/// 微软账户的设备代码登录。用户在浏览器中输入代码，这里轮询直到完成。
///
/// 取得的代码会保存下来（[PendingMicrosoftLogin]）：安卓上用户去浏览器授权时启动器可能被系统杀掉，
/// 重新打开后用 [resume] 接着等同一个代码，不用重新登录
///
/// 用户授权之后还要连 Xbox 和 Minecraft 换取令牌：这几步断网时保留授权结果，
/// 再次 [execute] 会接着换，不用重新去浏览器授权（[canResume]）
class MicrosoftLogin implements ResumableLogin {
  MicrosoftLogin(
    this.clientId,
    this.onCode, {
    this.resume,
    @visibleForTesting OAuthClient? oauth,
    @visibleForTesting Future<Account> Function(String msAccess, String msRefresh, bool Function() cancelled)? exchange,
  }) : _client = oauth ?? _oauth(clientId),
       _exchange = exchange ?? _minecraftFromMs;

  final String clientId;
  final void Function(DeviceCode) onCode;

  /// 启动器上次退出前还没完成的登录
  final PendingDeviceCode? resume;
  final OAuthClient _client;
  final Future<Account> Function(String msAccess, String msRefresh, bool Function() cancelled) _exchange;
  bool _cancelled = false;

  /// 已经授权、但因为断网还没换到 Minecraft 令牌（只放在内存里，只属于这一次登录）
  OAuthToken? _authorized;

  @override
  bool get canResume {
    final t = _authorized;
    return !_cancelled && t != null && t.expiresAt > DateTime.now().millisecondsSinceEpoch + 60000;
  }

  @override
  void cancel() {
    _cancelled = true;
    _authorized = null;
  }

  @override
  Future<Account> execute() async {
    if (clientId.trim().isEmpty) throw Exception(tr.microsoftSetAzureAppClient);
    Future<void>? saving;
    try {
      final t =
          (canResume ? _authorized : null) ??
          await _client.deviceLogin(
            _scope,
            onCode,
            cancelled: () => _cancelled,
            resume: resume,
            onPending: (c) => saving = PendingMicrosoftLogin.save(clientId, c),
          );
      try {
        final acc = await _exchange(t.accessToken, '${t.refreshToken}', () => _cancelled);
        // 对话框已经关掉的登录不再添加账户
        if (_cancelled) throw const LoginCancelled();
        _authorized = null;
        return acc;
      } on NetworkException {
        if (_cancelled) throw const LoginCancelled();
        _authorized = t;
        rethrow;
      } catch (_) {
        _authorized = null;
        rethrow;
      }
    } finally {
      // 成功、失败或取消后这个代码都用不上了
      await saving;
      await PendingMicrosoftLogin.clear();
    }
  }
}

/// 进行中的微软登录，保存在配置目录。代码大约 15 分钟后过期
abstract final class PendingMicrosoftLogin {
  static File get _file => File(p.join(Paths.configDir, 'pending-microsoft-login.json'));

  static Future<void> save(String clientId, PendingDeviceCode code) async {
    try {
      await writeFileSafely(_file, utf8.encode(jsonEncode({...code.toJson(), 'clientId': clientId.trim()})));
    } catch (_) {
      // 保存不了只是不能在启动器被杀后接着登录，不影响这次登录
    }
  }

  static Future<void> clear() async {
    try {
      final f = _file;
      if (await f.exists()) await f.delete();
    } catch (_) {}
  }

  /// 上次退出前还没完成、也还没过期的登录；Client ID 已经换了的不算
  static Future<PendingDeviceCode?> load(String clientId) async {
    try {
      final f = _file;
      if (!await f.exists()) return null;
      final j = jsonDecode(await f.readAsString());
      final code = j is Map<String, dynamic> && j['clientId'] == clientId.trim() ? PendingDeviceCode.fromJson(j) : null;
      // 留一分钟余量：快过期的代码接着等也来不及
      if (code == null || code.expiresAt - DateTime.now().millisecondsSinceEpoch < 60000) {
        await clear();
        return null;
      }
      return code;
    } catch (_) {
      return null;
    }
  }
}

/// 微软账户启动前的处理：令牌快过期时刷新
class MicrosoftAuth implements AccountAuth {
  const MicrosoftAuth(this.clientId);

  final String clientId;

  @override
  Future<AuthSession> prepare(Account acc, AuthPrompts prompts) async =>
      (account: await refreshIfNeeded(acc, clientId), jvmArgs: const <String>[]);
}

/// 启动前刷新即将过期的微软账户
Future<Account> refreshIfNeeded(Account acc, String clientId) async {
  final expiresAt = acc.expiresAt ?? 0;
  if (acc.type != AccountType.microsoft || expiresAt > DateTime.now().millisecondsSinceEpoch + 5 * 60000) return acc;
  // 从 PCL-CE 导入的令牌无法用本启动器的 Client ID 刷新
  if (acc.importedLegacy) {
    final expired = Exception(tr.microsoftSignAccountHasExpired(acc.name));
    if (acc.expiresAt != null) throw expired;
    // 没有记录过期时间：向档案接口确认令牌是否仍然有效；网络问题时照常启动
    final int status;
    try {
      (status, _) = await _request(
        'GET',
        'https://api.minecraftservices.com/minecraft/profile',
        bearer: acc.accessToken,
      );
    } catch (_) {
      return acc;
    }
    if (status == 401 || status == 403) throw expired;
    return acc;
  }
  if (clientId.trim().isEmpty || acc.refreshToken == null) throw Exception(tr.microsoftMicrosoftAccountHasExpired);
  final t = await _oauth(clientId).refresh(acc.refreshToken!, scope: _scope);
  if (t == null) throw Exception(tr.microsoftMicrosoftAccountHasExpired);
  return (await _minecraftFromMs(t.accessToken, t.refreshToken ?? acc.refreshToken!)).copyWith(id: acc.id);
}
