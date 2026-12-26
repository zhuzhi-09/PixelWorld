import 'dart:async';
import 'dart:convert';
import 'dart:io';

import '../../app_info.dart';
import '../i18n/strings.dart';
import '../net_proxy.dart';

final _client = HttpClient()
  ..userAgent = '${AppInfo.name}/${AppInfo.version}'
  ..connectionTimeout = const Duration(seconds: 20)
  ..findProxy = SystemProxy.find;

/// 连不上服务器（断网、域名解析失败、超时、安全连接失败等），区别于服务器明确拒绝。
/// 属于 [IOException]：断网时照常启动外置登录账户等处理靠它判断
class NetworkException implements IOException {
  const NetworkException(this.host, this.reason);

  final String host;
  final String reason;

  /// 网络问题转成 [NetworkException]；其他错误返回 null
  static NetworkException? from(String host, Object e) => switch (e) {
    SocketException() => NetworkException(host, e.osError?.message ?? e.message),
    TimeoutException() => NetworkException(host, tr.networkCheckTimedOut),
    TlsException() => NetworkException(host, tr.networkCheckSecureConnectionFailed),
    RedirectException() => null,
    HttpException() => NetworkException(host, e.message),
    _ => null,
  };

  @override
  String toString() => tr.httpJsonCantReachHost(host, reason);
}

class JsonResponse {
  JsonResponse(this.status, this.url, this.headers, this.body);

  final int status;

  /// 跟随重定向后的最终地址
  final Uri url;
  final HttpHeaders headers;
  final String body;

  bool get ok => status >= 200 && status < 300;

  /// 响应体中的 JSON 对象；不是对象时为空表
  late final Map<String, dynamic> map = () {
    try {
      final v = jsonDecode(body);
      if (v is Map<String, dynamic>) return v;
    } catch (_) {}
    return <String, dynamic>{};
  }();
}

/// 重试前等待的时间
const _retryDelays = [Duration(seconds: 1), Duration(seconds: 3)];

/// 超过这个时间就不再重试，免得网络完全不通时等太久
const _retryWithin = Duration(seconds: 30);

/// 发送请求：[json] 为 JSON 请求体，[form] 为表单请求体，[bearer] 为 OAuth 访问令牌。GET 自动跟随重定向。
///
/// 连不上时抛出 [NetworkException]。[retry]：连不上时自动重试几次，只用于重复发送没有副作用的请求
/// （例如刷新后旧令牌立即失效的接口就不能重试）；[cancelled] 返回 true 后不再重试
Future<JsonResponse> requestJson(
  String method,
  String url, {
  Object? json,
  Map<String, String>? form,
  String? bearer,
  bool retry = false,
  bool Function()? cancelled,
}) async {
  await SystemProxy.refresh(Uri.parse(url));
  final sw = Stopwatch()..start();
  for (var i = 0; ; i++) {
    try {
      return await _send(method, url, json: json, form: form, bearer: bearer);
    } on Exception catch (e) {
      final error = NetworkException.from(Uri.parse(url).host, e);
      if (error == null) rethrow;
      if (!retry || i >= _retryDelays.length || sw.elapsed > _retryWithin) throw error;
      await Future<void>.delayed(_retryDelays[i]);
      if (cancelled?.call() ?? false) throw error;
    }
  }
}

Future<JsonResponse> _send(String method, String url, {Object? json, Map<String, String>? form, String? bearer}) async {
  var uri = Uri.parse(url);
  final req = await _client.openUrl(method, uri);
  req.headers.set(HttpHeaders.acceptHeader, 'application/json');
  if (bearer != null) req.headers.set(HttpHeaders.authorizationHeader, 'Bearer $bearer');
  if (form != null) {
    req.headers.contentType = ContentType('application', 'x-www-form-urlencoded', charset: 'utf-8');
    req.write(Uri(queryParameters: form).query);
  } else if (json != null) {
    req.headers.contentType = ContentType.json;
    req.write(jsonEncode(json));
  }
  final res = await req.close().timeout(const Duration(seconds: 30));
  final body = await res.transform(utf8.decoder).join().timeout(const Duration(seconds: 30));
  for (final r in res.redirects) {
    uri = uri.resolveUri(r.location);
  }
  return JsonResponse(res.statusCode, uri, res.headers, body);
}
