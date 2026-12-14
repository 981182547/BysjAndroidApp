import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/freight_data.dart';
import '../net/bemfa_client.dart';

class AppState extends ChangeNotifier {
  static const defaultHost = 'bemfa.com';
  static const defaultPort = 8344;
  static const defaultUid = 'db874206fa6a473f9cda02044538d5c0';
  static const defaultTopic = 'gaotiechexiang';

  static const _kHost = 'bemfa_host';
  static const _kPort = 'bemfa_port';
  static const _kUid = 'bemfa_uid';
  static const _kTopic = 'bemfa_topic';

  final SharedPreferences _prefs;

  String host;
  int port;
  String uid;
  String topic;

  CloudConnState connState = CloudConnState.disconnected;
  FreightTelemetry telemetry = const FreightTelemetry();
  ThresholdConfig thresholds = ThresholdConfig();

  // 最近 30 点趋势缓冲
  final List<double> tempHistory = [];
  final List<double> smokeHistory = [];
  final List<double> coHistory = [];
  final List<double> weightHistory = [];

  // 通信与告警日志（最新在前，最多保留 80 条）
  final List<String> logs = [];

  BemfaClient? client;

  AppState._(
    this._prefs, {
    required this.host,
    required this.port,
    required this.uid,
    required this.topic,
  });

  static Future<AppState> create() async {
    final prefs = await SharedPreferences.getInstance();
    return AppState._(
      prefs,
      host: prefs.getString(_kHost) ?? defaultHost,
      port: prefs.getInt(_kPort) ?? defaultPort,
      uid: prefs.getString(_kUid) ?? defaultUid,
      topic: prefs.getString(_kTopic) ?? defaultTopic,
    );
  }

  Future<void> saveCloudConfig({
    required String newHost,
    required int newPort,
    required String newUid,
    required String newTopic,
  }) async {
    host = newHost.trim();
    port = newPort;
    uid = newUid.trim();
    topic = newTopic.trim();
    await _prefs.setString(_kHost, host);
    await _prefs.setInt(_kPort, port);
    await _prefs.setString(_kUid, uid);
    await _prefs.setString(_kTopic, topic);
    client?.updateConfig(host: host, port: port, uid: uid, topic: topic);
    notifyListeners();
  }

  void setConnState(CloudConnState s) {
    if (connState == s) return;
    connState = s;
    notifyListeners();
  }

  void addLog(String msg) {
    final now = DateTime.now();
    final ts = '${now.hour.toString().padLeft(2, '0')}:'
        '${now.minute.toString().padLeft(2, '0')}:'
        '${now.second.toString().padLeft(2, '0')}';
    logs.insert(0, '[$ts] $msg');
    if (logs.length > 80) {
      logs.removeRange(80, logs.length);
    }
    notifyListeners();
  }

  void onCloudPayload(String payload) {
    final tel = FreightTelemetry.tryParse(payload);
    if (tel != null) {
      telemetry = tel;
      _pushHistory(tempHistory, tel.temp);
      _pushHistory(smokeHistory, tel.smokePpm.toDouble());
      _pushHistory(coHistory, tel.coPpm.toDouble());
      _pushHistory(weightHistory, tel.weightG.toDouble());
      notifyListeners();
      return;
    }

    final th = ThresholdConfig.tryParse(payload);
    if (th != null) {
      thresholds = th;
      addLog('已同步设备阈值参数');
      notifyListeners();
      return;
    }

    addLog('RX <- $payload');
  }

  void _pushHistory(List<double> list, double v) {
    list.add(v);
    if (list.length > 30) {
      list.removeAt(0);
    }
  }

  bool sendCommand(String cmd) {
    return client?.publish(cmd) ?? false;
  }

  bool sendThresholds(ThresholdConfig cfg) {
    thresholds = cfg.copy();
    notifyListeners();
    return sendCommand(cfg.toCommand());
  }
}
