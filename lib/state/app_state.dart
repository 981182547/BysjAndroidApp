import 'package:flutter/foundation.dart';

import '../models/freight_data.dart';
import '../net/bemfa_client.dart';

class AppState extends ChangeNotifier {
  static const defaultHost = 'bemfa.com';
  static const defaultPort = 8344;
  static const defaultUid = 'db874206fa6a473f9cda02044538d5c0';
  static const defaultTopic = 'gaotiechexiang';

  final String host = defaultHost;
  final int port = defaultPort;
  final String uid = defaultUid;
  final String topic = defaultTopic;

  CloudConnState connState = CloudConnState.disconnected;
  FreightTelemetry telemetry = const FreightTelemetry();
  ThresholdConfig thresholds = ThresholdConfig();

  // 历史报警记录（仅当出现新报警时记录）
  final List<String> alarmHistory = [];
  int _lastAlarmBits = 0;

  BemfaClient? client;

  AppState();

  void setConnState(CloudConnState s) {
    if (connState == s) return;
    connState = s;
    notifyListeners();
  }

  void onCloudPayload(String payload) {
    final tel = FreightTelemetry.tryParse(payload);
    if (tel != null) {
      telemetry = tel;
      final newAlarms = tel.alarmBits & (~_lastAlarmBits);
      if (newAlarms != 0 && tel.activeAlarmNames.isNotEmpty) {
        final now = DateTime.now();
        final ts = '${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')} '
            '${now.hour.toString().padLeft(2, '0')}:'
            '${now.minute.toString().padLeft(2, '0')}:'
            '${now.second.toString().padLeft(2, '0')}';
        alarmHistory.insert(0, '$ts  ${tel.activeAlarmNames.join("、")}');
        if (alarmHistory.length > 50) {
          alarmHistory.removeRange(50, alarmHistory.length);
        }
      }
      _lastAlarmBits = tel.alarmBits;
      notifyListeners();
      return;
    }

    final th = ThresholdConfig.tryParse(payload);
    if (th != null) {
      thresholds = th;
      notifyListeners();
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
