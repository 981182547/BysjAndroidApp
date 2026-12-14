/// 高铁货运车厢遥测数据与阈值模型（与 STM32 comm_proto.c 协议一一对应）
class FreightTelemetry {
  final double temp;
  final double humi;
  final int smokePpm;
  final int coPpm;
  final int weightG;
  final int doorState;  // 0=开门(0°), 1=未关严(45°), 2=关严锁闭(90°)
  final int mode;       // 0=AUTO, 1=MANUAL, 2=SETTING
  final int devBits;    // bit0=FAN, bit1=BEEP, bit2=LED, bit3=POWER
  final int alarmBits;  // bit0=高温,1=低温,2=高湿,3=烟雾,4=CO,5=超载,6=车门未关严,7=安全联锁
  final int faultBits;  // bit0=DHT11,1=MQ2,2=MQ7,3=HX711,4=ESP
  final DateTime? updatedAt;

  const FreightTelemetry({
    this.temp = 0.0,
    this.humi = 0.0,
    this.smokePpm = 0,
    this.coPpm = 0,
    this.weightG = 0,
    this.doorState = 2,
    this.mode = 0,
    this.devBits = 0x08,
    this.alarmBits = 0,
    this.faultBits = 0,
    this.updatedAt,
  });

  bool get fanOn => (devBits & (1 << 0)) != 0;
  bool get buzzerOn => (devBits & (1 << 1)) != 0;
  bool get warnLedOn => (devBits & (1 << 2)) != 0;
  bool get powerOn => (devBits & (1 << 3)) != 0;

  bool get hasAlarm => alarmBits != 0;
  bool get hasFault => faultBits != 0;
  bool get isAuto => mode == 0;
  bool get isManual => mode == 1;

  String get modeText => switch (mode) {
        0 => '自动模式',
        1 => '手动检修',
        2 => '本地设置',
        _ => '未知',
      };

  String get doorText => switch (doorState) {
        0 => '已打开 (0°)',
        1 => '未关严 (45°)',
        2 => '已锁闭 (90°)',
        _ => '未知',
      };

  List<String> get activeAlarmNames {
    final list = <String>[];
    if ((alarmBits & (1 << 0)) != 0) list.add('高温报警');
    if ((alarmBits & (1 << 1)) != 0) list.add('低温报警');
    if ((alarmBits & (1 << 2)) != 0) list.add('高湿报警');
    if ((alarmBits & (1 << 3)) != 0) list.add('烟雾超标');
    if ((alarmBits & (1 << 4)) != 0) list.add('一氧化碳超标');
    if ((alarmBits & (1 << 5)) != 0) list.add('货物超载');
    if ((alarmBits & (1 << 6)) != 0) list.add('车门未关严');
    if ((alarmBits & (1 << 7)) != 0) list.add('安全联锁触发');
    return list;
  }

  List<String> get activeFaultNames {
    final list = <String>[];
    if ((faultBits & (1 << 0)) != 0) list.add('DHT11 异常');
    if ((faultBits & (1 << 1)) != 0) list.add('MQ-2 异常');
    if ((faultBits & (1 << 2)) != 0) list.add('MQ-7 异常');
    if ((faultBits & (1 << 3)) != 0) list.add('HX711 异常');
    if ((faultBits & (1 << 4)) != 0) list.add('通信链路异常');
    return list;
  }

  /// 解析 STM32 上报的遥测字符串：
  /// #T=25.6#H=52.0#S=120#C=15#W=350#D=2#M=0#DV=8#A=0#F=0
  static FreightTelemetry? tryParse(String msg) {
    if (!msg.startsWith('#T=')) return null;
    final map = <String, String>{};
    for (final part in msg.split('#')) {
      if (part.isEmpty) continue;
      final idx = part.indexOf('=');
      if (idx > 0) {
        map[part.substring(0, idx)] = part.substring(idx + 1);
      }
    }
    if (!map.containsKey('T')) return null;

    return FreightTelemetry(
      temp: double.tryParse(map['T'] ?? '') ?? 0.0,
      humi: double.tryParse(map['H'] ?? '') ?? 0.0,
      smokePpm: int.tryParse(map['S'] ?? '') ?? 0,
      coPpm: int.tryParse(map['C'] ?? '') ?? 0,
      weightG: int.tryParse(map['W'] ?? '') ?? 0,
      doorState: int.tryParse(map['D'] ?? '') ?? 2,
      mode: int.tryParse(map['M'] ?? '') ?? 0,
      devBits: int.tryParse(map['DV'] ?? '') ?? 8,
      alarmBits: int.tryParse(map['A'] ?? '') ?? 0,
      faultBits: int.tryParse(map['F'] ?? '') ?? 0,
      updatedAt: DateTime.now(),
    );
  }
}

class ThresholdConfig {
  double tempMax;
  double tempMin;
  double humiMax;
  int smokeMax;
  int coMax;
  int weightMaxG;
  int alarmDelayS;
  int recoverDelayS;

  ThresholdConfig({
    this.tempMax = 35.0,
    this.tempMin = 5.0,
    this.humiMax = 80.0,
    this.smokeMax = 300,
    this.coMax = 50,
    this.weightMaxG = 1000,
    this.alarmDelayS = 3,
    this.recoverDelayS = 5,
  });

  ThresholdConfig copy() => ThresholdConfig(
        tempMax: tempMax,
        tempMin: tempMin,
        humiMax: humiMax,
        smokeMax: smokeMax,
        coMax: coMax,
        weightMaxG: weightMaxG,
        alarmDelayS: alarmDelayS,
        recoverDelayS: recoverDelayS,
      );

  /// 生成下发给 STM32 的指令字符串
  String toCommand() =>
      'set=${tempMax.toStringAsFixed(1)},${tempMin.toStringAsFixed(1)},'
      '${humiMax.toStringAsFixed(1)},$smokeMax,$coMax,$weightMaxG,'
      '$alarmDelayS,$recoverDelayS';

  /// 解析 STM32 同步上来的 #TH=35.0,5.0,80.0,300,50,1000,3,5
  static ThresholdConfig? tryParse(String msg) {
    if (!msg.startsWith('#TH=')) return null;
    final parts = msg.substring(4).split(',');
    if (parts.length != 8) return null;
    return ThresholdConfig(
      tempMax: double.tryParse(parts[0]) ?? 35.0,
      tempMin: double.tryParse(parts[1]) ?? 5.0,
      humiMax: double.tryParse(parts[2]) ?? 80.0,
      smokeMax: int.tryParse(parts[3]) ?? 300,
      coMax: int.tryParse(parts[4]) ?? 50,
      weightMaxG: int.tryParse(parts[5]) ?? 1000,
      alarmDelayS: int.tryParse(parts[6]) ?? 3,
      recoverDelayS: int.tryParse(parts[7]) ?? 5,
    );
  }
}
