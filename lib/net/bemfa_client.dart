import 'dart:async';
import 'dart:convert';
import 'dart:io';

enum CloudConnState { disconnected, connecting, connected }

/// 纯 Dart 巴法云 TCP 设备云客户端（bemfa.com:8344）
class BemfaClient {
  String host;
  int port;
  String uid;
  String topic;

  final void Function(CloudConnState state) onState;
  final void Function(String payload) onMessage;
  final void Function(String logLine) onLog;

  Socket? _socket;
  Timer? _pingTimer;
  Timer? _reconnectTimer;
  String _rxRemainder = '';
  bool _disposed = false;
  bool _manualDisconnect = false;

  BemfaClient({
    this.host = 'bemfa.com',
    this.port = 8344,
    required this.uid,
    required this.topic,
    required this.onState,
    required this.onMessage,
    required this.onLog,
  });

  void updateConfig({
    required String host,
    required int port,
    required String uid,
    required String topic,
  }) {
    this.host = host.trim();
    this.port = port;
    this.uid = uid.trim();
    this.topic = topic.trim();
    reconnectNow();
  }

  Future<void> connect() async {
    if (_disposed) return;
    _manualDisconnect = false;
    _reconnectTimer?.cancel();
    _cleanupSocket();

    onState(CloudConnState.connecting);
    onLog('正在连接 $host:$port (主题: $topic)...');

    try {
      final sock = await Socket.connect(
        host,
        port,
        timeout: const Duration(seconds: 8),
      );
      if (_disposed) {
        sock.destroy();
        return;
      }
      _socket = sock;
      _rxRemainder = '';

      sock.listen(
        _onData,
        onError: (Object err) {
          onLog('TCP 错误: $err');
          _handleDisconnect();
        },
        onDone: () {
          onLog('TCP 连接已关闭');
          _handleDisconnect();
        },
        cancelOnError: true,
      );

      // 订阅主题
      _rawSend('cmd=1&uid=$uid&topic=$topic\r\n');
      onState(CloudConnState.connected);
      onLog('已连接巴法云，订阅主题: $topic');

      // 每 30 秒心跳保活
      _pingTimer?.cancel();
      _pingTimer = Timer.periodic(const Duration(seconds: 30), (_) {
        _rawSend('ping\r\n');
      });

      // 上线后主动请求一次 STM32 阈值同步
      Future<void>.delayed(const Duration(milliseconds: 600), () {
        if (_socket != null) {
          publish('sync=1');
        }
      });
    } catch (e) {
      onLog('连接失败: $e');
      _handleDisconnect();
    }
  }

  void reconnectNow() {
    _manualDisconnect = false;
    connect();
  }

  void disconnect() {
    _manualDisconnect = true;
    _reconnectTimer?.cancel();
    _cleanupSocket();
    onState(CloudConnState.disconnected);
    onLog('已手动断开连接');
  }

  bool publish(String msg) {
    if (_socket == null) {
      onLog('发送失败：未连接巴法云');
      return false;
    }
    _rawSend('cmd=2&uid=$uid&topic=$topic&msg=$msg\r\n');
    onLog('TX -> $msg');
    return true;
  }

  void _rawSend(String text) {
    try {
      _socket?.write(text);
    } catch (e) {
      onLog('写入异常: $e');
      _handleDisconnect();
    }
  }

  void _onData(List<int> data) {
    final chunk = utf8.decode(data, allowMalformed: true);
    _rxRemainder += chunk;

    while (_rxRemainder.contains('\n')) {
      final idx = _rxRemainder.indexOf('\n');
      final line = _rxRemainder.substring(0, idx).trim();
      _rxRemainder = _rxRemainder.substring(idx + 1);
      if (line.isEmpty) continue;
      _parseLine(line);
    }
  }

  void _parseLine(String line) {
    if (line.startsWith('cmd=0') || line.startsWith('cmd=1&res=')) {
      return;
    }
    final msgIdx = line.indexOf('msg=');
    if (msgIdx >= 0) {
      var payload = line.substring(msgIdx + 4);
      final ampIdx = payload.indexOf('&');
      if (ampIdx >= 0) {
        payload = payload.substring(0, ampIdx);
      }
      if (payload.isNotEmpty) {
        onMessage(payload);
      }
    }
  }

  void _handleDisconnect() {
    _cleanupSocket();
    onState(CloudConnState.disconnected);
    if (!_disposed && !_manualDisconnect) {
      _reconnectTimer?.cancel();
      _reconnectTimer = Timer(const Duration(seconds: 4), () {
        if (!_disposed && !_manualDisconnect) {
          connect();
        }
      });
    }
  }

  void _cleanupSocket() {
    _pingTimer?.cancel();
    _pingTimer = null;
    try {
      _socket?.destroy();
    } catch (_) {}
    _socket = null;
  }

  void dispose() {
    _disposed = true;
    _reconnectTimer?.cancel();
    _cleanupSocket();
  }
}
