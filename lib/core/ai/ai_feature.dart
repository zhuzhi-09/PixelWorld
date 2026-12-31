import 'dart:async';

import 'ai_chat.dart';
import '../config.dart';

/// 应用内 AI 功能的总开关与生命周期管理。
///
/// 统一收口「禁用全部 AI 功能」的状态判断与副作用，避免各模块散落判断或手动启停后台服务：
/// - 界面与业务层只读 [enabled] / [disabled] 与有效子开关（[toolsEnabled]、[hudAiEnabled] 等）；
/// - 开启禁用时自动停止全部进行中的 AI 对话、断开外部 MCP 服务并关闭游戏内 AI 桥；
/// - 恢复启用时按需重新启动后台服务，原有 AI 配置与对话记录保持不变。
class AiFeature {
  AiFeature(this._config, this._chats, {this.onEnable, this.onDisable}) : _disabled = _config.aiDisabled {
    _config.addListener(_sync);
  }

  final LauncherConfig _config;
  final ChatStore _chats;
  final Future<void> Function()? onEnable;
  final Future<void> Function()? onDisable;

  bool _disabled;

  /// 设置中的开关状态：为 true 时禁用软件内全部 AI 功能并隐藏入口
  bool get disabled => _config.aiDisabled;

  /// AI 功能当前是否可用
  bool get enabled => !disabled;

  /// 有效的子功能状态（总开关关闭时一律为 false，不修改用户原先保存的子开关值）
  bool get toolsEnabled => enabled && _config.aiTools;
  bool get hudAiEnabled => enabled && _config.gameHudAi;
  bool get hudAiLogEnabled => hudAiEnabled && _config.gameHudAiLog;

  Future<void> setDisabled(bool value) => _config.update({LauncherConfig.aiDisabledKey: value});

  /// 启动时按当前开关状态同步后台服务（例如安卓的游戏内 AI 桥）
  void syncServices() {
    if (!enabled) return;
    final task = onEnable?.call();
    if (task != null) unawaited(task);
  }

  void _sync() {
    final next = _config.aiDisabled;
    if (next == _disabled) return;
    _disabled = next;
    if (next) {
      _chats.stopAll();
      final hub = _chats.hub;
      if (hub != null) unawaited(hub.closeAll());
      final task = onDisable?.call();
      if (task != null) unawaited(task);
    } else {
      final task = onEnable?.call();
      if (task != null) unawaited(task);
    }
  }

  void dispose() => _config.removeListener(_sync);
}
