import 'package:flutter/material.dart';

import '../models/freight_data.dart';
import '../net/bemfa_client.dart';
import '../state/app_state.dart';
import '../theme.dart';
import '../widgets/trend_chart.dart';

class HomeScreen extends StatefulWidget {
  final AppState state;
  const HomeScreen({super.key, required this.state});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _tabIndex = 0;
  int _chartIdx = 0; // 0=温度, 1=烟雾, 2=CO, 3=称重

  late ThresholdConfig _editCfg;

  AppState get state => widget.state;

  @override
  void initState() {
    super.initState();
    _editCfg = state.thresholds.copy();
    state.addListener(_onStateChanged);
  }

  void _onStateChanged() {
    if (mounted) {
      setState(() {});
    }
  }

  @override
  void dispose() {
    state.removeListener(_onStateChanged);
    super.dispose();
  }

  void _toast(String msg) {
    final m = ScaffoldMessenger.maybeOf(context);
    if (m == null) return;
    m.clearSnackBars();
    m.showSnackBar(
      SnackBar(
        content: Text(msg, style: const TextStyle(fontSize: 13)),
        backgroundColor: AppColors.surfaceHi,
        behavior: SnackBarBehavior.floating,
        margin: const EdgeInsets.all(12),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('高铁货运车厢监测'),
        actions: [
          _buildConnPill(),
          const SizedBox(width: 12),
        ],
      ),
      body: IndexedStack(
        index: _tabIndex,
        children: [
          _buildMonitorTab(),
          _buildControlTab(),
          _buildSettingsTab(),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tabIndex,
        onDestinationSelected: (i) {
          setState(() {
            _tabIndex = i;
            if (i == 2) {
              _editCfg = state.thresholds.copy();
            }
          });
        },
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.dashboard_outlined),
            selectedIcon: Icon(Icons.dashboard),
            label: '监测总览',
          ),
          NavigationDestination(
            icon: Icon(Icons.tune_outlined),
            selectedIcon: Icon(Icons.tune),
            label: '远程控制',
          ),
          NavigationDestination(
            icon: Icon(Icons.settings_outlined),
            selectedIcon: Icon(Icons.settings),
            label: '阈值设置',
          ),
        ],
      ),
    );
  }

  Widget _buildConnPill() {
    final (color, label) = switch (state.connState) {
      CloudConnState.connected => (AppColors.online, '云端在线'),
      CloudConnState.connecting => (AppColors.warn, '连接中'),
      CloudConnState.disconnected => (AppColors.danger, '已断开'),
    };
    return InkWell(
      borderRadius: BorderRadius.circular(20),
      onTap: () {
        if (state.connState == CloudConnState.connected) {
          state.sendCommand('sync=1');
          _toast('已请求同步设备阈值');
        } else {
          state.client?.reconnectNow();
        }
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.15),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: color.withValues(alpha: 0.5)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 7,
              height: 7,
              decoration: BoxDecoration(color: color, shape: BoxShape.circle),
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                color: color,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ==================== Tab 1: 监测总览 ====================
  Widget _buildMonitorTab() {
    final t = state.telemetry;
    final th = state.thresholds;
    final alarms = t.activeAlarmNames;
    final faults = t.activeFaultNames;

    final updatedText = t.updatedAt == null
        ? '等待设备上报...'
        : '最近更新 ${t.updatedAt!.hour.toString().padLeft(2, '0')}:'
            '${t.updatedAt!.minute.toString().padLeft(2, '0')}:'
            '${t.updatedAt!.second.toString().padLeft(2, '0')}';

    return ListView(
      padding: const EdgeInsets.fromLTRB(14, 6, 14, 24),
      children: [
        // 顶部状态栏（模式 + 更新时间）
        Row(
          children: [
            _badge(t.modeText, t.isAuto ? AppColors.primary : AppColors.warn),
            const SizedBox(width: 8),
            _badge(
              t.doorText,
              t.doorState == 2 ? AppColors.online : AppColors.danger,
            ),
            const Spacer(),
            Text(
              updatedText,
              style: const TextStyle(fontSize: 11, color: AppColors.textLo),
            ),
          ],
        ),
        const SizedBox(height: 12),

        // 报警状态横幅
        if (alarms.isNotEmpty)
          Container(
            padding: const EdgeInsets.all(12),
            margin: const EdgeInsets.only(bottom: 12),
            decoration: BoxDecoration(
              color: AppColors.danger.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.danger.withValues(alpha: 0.7)),
            ),
            child: Row(
              children: [
                const Icon(Icons.warning_amber_rounded, color: AppColors.danger, size: 26),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        '车厢安全告警',
                        style: TextStyle(
                          color: AppColors.danger,
                          fontWeight: FontWeight.w700,
                          fontSize: 13,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        alarms.join(' · '),
                        style: const TextStyle(color: AppColors.textHi, fontSize: 12),
                      ),
                    ],
                  ),
                ),
                TextButton(
                  onPressed: () {
                    state.sendCommand('mute=1');
                    _toast('已发送本次消音指令');
                  },
                  child: const Text('消音', style: TextStyle(color: AppColors.danger)),
                ),
              ],
            ),
          )
        else
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            margin: const EdgeInsets.only(bottom: 12),
            decoration: BoxDecoration(
              color: AppColors.online.withValues(alpha: 0.10),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.online.withValues(alpha: 0.4)),
            ),
            child: const Row(
              children: [
                Icon(Icons.verified_user_outlined, color: AppColors.online, size: 20),
                SizedBox(width: 8),
                Text(
                  '车厢环境、载重及车门联锁状态正常',
                  style: TextStyle(color: AppColors.online, fontSize: 13, fontWeight: FontWeight.w600),
                ),
              ],
            ),
          ),

        // 传感器故障提示
        if (faults.isNotEmpty)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            margin: const EdgeInsets.only(bottom: 12),
            decoration: BoxDecoration(
              color: AppColors.warn.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.warn.withValues(alpha: 0.5)),
            ),
            child: Text(
              '硬件自检提示：${faults.join('、')}',
              style: const TextStyle(color: AppColors.warn, fontSize: 12),
            ),
          ),

        // 6 项指标卡片网格
        GridView.count(
          crossAxisCount: 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 10,
          crossAxisSpacing: 10,
          childAspectRatio: 1.55,
          children: [
            _metricCard(
              icon: Icons.thermostat,
              title: '车厢温度',
              value: '${t.temp.toStringAsFixed(1)} ℃',
              sub: '阈值 ${th.tempMin.toStringAsFixed(0)}~${th.tempMax.toStringAsFixed(0)} ℃',
              alert: (t.alarmBits & 0x03) != 0,
              accent: const Color(0xFF38BDF8),
            ),
            _metricCard(
              icon: Icons.water_drop_outlined,
              title: '车厢湿度',
              value: '${t.humi.toStringAsFixed(1)} %',
              sub: '上限 ${th.humiMax.toStringAsFixed(0)} %RH',
              alert: (t.alarmBits & 0x04) != 0,
              accent: const Color(0xFF60A5FA),
            ),
            _metricCard(
              icon: Icons.cloud_outlined,
              title: '烟雾浓度 (MQ-2)',
              value: '${t.smokePpm} ppm',
              sub: '上限 ${th.smokeMax} ppm',
              alert: (t.alarmBits & 0x08) != 0,
              accent: const Color(0xFFF59E0B),
            ),
            _metricCard(
              icon: Icons.air,
              title: '一氧化碳 (MQ-7)',
              value: '${t.coPpm} ppm',
              sub: '上限 ${th.coMax} ppm',
              alert: (t.alarmBits & 0x10) != 0,
              accent: const Color(0xFFA78BFA),
            ),
            _metricCard(
              icon: Icons.scale_outlined,
              title: '货物载重 (HX711)',
              value: '${t.weightG} g',
              sub: '上限 ${th.weightMaxG} g',
              alert: (t.alarmBits & 0x20) != 0,
              accent: AppColors.online,
            ),
            _metricCard(
              icon: Icons.door_sliding_outlined,
              title: '车门联锁舵机',
              value: t.doorState == 2 ? '已锁闭' : (t.doorState == 1 ? '未关严' : '已开启'),
              sub: t.doorState == 2 ? '90° 安全闭锁' : '需关闭车门',
              alert: (t.alarmBits & 0x40) != 0,
              accent: AppColors.primary,
            ),
          ],
        ),
        const SizedBox(height: 14),

        // 实时趋势切换 + 曲线
        Row(
          children: [
            _chartChip(0, '温度'),
            const SizedBox(width: 6),
            _chartChip(1, '烟雾'),
            const SizedBox(width: 6),
            _chartChip(2, 'CO'),
            const SizedBox(width: 6),
            _chartChip(3, '载重'),
          ],
        ),
        const SizedBox(height: 8),
        _buildSelectedTrendChart(),
        const SizedBox(height: 14),

        // 执行器实时状态汇总
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppColors.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                '执行机构实时状态',
                style: TextStyle(color: AppColors.textHi, fontSize: 13, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 10),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  _actuatorStatusItem('排风扇', t.fanOn, Icons.wind_power),
                  _actuatorStatusItem('主电源', t.powerOn, Icons.power_settings_new),
                  _actuatorStatusItem('蜂鸣器', t.buzzerOn, Icons.notifications_active_outlined),
                  _actuatorStatusItem('警示灯', t.warnLedOn, Icons.lightbulb_outline),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildSelectedTrendChart() {
    final th = state.thresholds;
    return switch (_chartIdx) {
      0 => TrendChartCard(
          title: '车厢温度趋势（最近30次）',
          unit: '℃',
          values: state.tempHistory,
          lineColor: const Color(0xFF38BDF8),
          threshold: th.tempMax,
        ),
      1 => TrendChartCard(
          title: 'MQ-2 烟雾浓度趋势',
          unit: 'ppm',
          values: state.smokeHistory,
          lineColor: const Color(0xFFF59E0B),
          threshold: th.smokeMax.toDouble(),
        ),
      2 => TrendChartCard(
          title: 'MQ-7 一氧化碳趋势',
          unit: 'ppm',
          values: state.coHistory,
          lineColor: const Color(0xFFA78BFA),
          threshold: th.coMax.toDouble(),
        ),
      _ => TrendChartCard(
          title: 'HX711 载重趋势',
          unit: 'g',
          values: state.weightHistory,
          lineColor: AppColors.online,
          threshold: th.weightMaxG.toDouble(),
        ),
    };
  }

  Widget _chartChip(int idx, String label) {
    final sel = _chartIdx == idx;
    return ChoiceChip(
      label: Text(label, style: const TextStyle(fontSize: 12)),
      selected: sel,
      onSelected: (_) => setState(() => _chartIdx = idx),
      selectedColor: AppColors.primary.withValues(alpha: 0.25),
      backgroundColor: AppColors.surface,
      side: BorderSide(color: sel ? AppColors.primary : AppColors.border),
      visualDensity: VisualDensity.compact,
    );
  }

  Widget _metricCard({
    required IconData icon,
    required String title,
    required String value,
    required String sub,
    required bool alert,
    required Color accent,
  }) {
    final borderColor = alert ? AppColors.danger : AppColors.border;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: alert ? AppColors.danger.withValues(alpha: 0.08) : AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: borderColor, width: alert ? 1.4 : 1.0),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            children: [
              Icon(icon, size: 16, color: alert ? AppColors.danger : accent),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  title,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: AppColors.textLo, fontSize: 12),
                ),
              ),
            ],
          ),
          Text(
            value,
            style: TextStyle(
              color: alert ? AppColors.danger : AppColors.textHi,
              fontSize: 20,
              fontWeight: FontWeight.w700,
            ),
          ),
          Text(
            sub,
            style: const TextStyle(color: AppColors.textLo, fontSize: 11),
          ),
        ],
      ),
    );
  }

  Widget _actuatorStatusItem(String name, bool on, IconData icon) {
    final color = on ? AppColors.online : AppColors.offline;
    return Column(
      children: [
        Container(
          width: 42,
          height: 42,
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.14),
            shape: BoxShape.circle,
            border: Border.all(color: color.withValues(alpha: 0.5)),
          ),
          child: Icon(icon, color: color, size: 20),
        ),
        const SizedBox(height: 6),
        Text(name, style: const TextStyle(color: AppColors.textLo, fontSize: 11)),
        Text(
          on ? '开启' : '关闭',
          style: TextStyle(color: color, fontSize: 11, fontWeight: FontWeight.w600),
        ),
      ],
    );
  }

  Widget _badge(String text, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withValues(alpha: 0.45)),
      ),
      child: Text(
        text,
        style: TextStyle(color: color, fontSize: 11, fontWeight: FontWeight.w600),
      ),
    );
  }

  // ==================== Tab 2: 远程控制 ====================
  Widget _buildControlTab() {
    final t = state.telemetry;
    return ListView(
      padding: const EdgeInsets.fromLTRB(14, 8, 14, 24),
      children: [
        // 工作模式切换
        _sectionCard(
          title: '车厢运行模式',
          subtitle: t.isManual
              ? '当前处于本地手动检修模式，远程单控受安全锁定保护'
              : '自动安全联锁生效中，同时支持远程测试与控制',
          child: Row(
            children: [
              Expanded(
                child: FilledButton.tonal(
                  style: FilledButton.styleFrom(
                    backgroundColor: t.isAuto
                        ? AppColors.primary.withValues(alpha: 0.25)
                        : AppColors.surfaceHi,
                    foregroundColor: t.isAuto ? AppColors.primary : AppColors.textLo,
                  ),
                  onPressed: () {
                    state.sendCommand('mode=auto');
                    _toast('已下发：切换自动模式');
                  },
                  child: const Text('AUTO 自动联锁'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: FilledButton.tonal(
                  style: FilledButton.styleFrom(
                    backgroundColor: t.isManual
                        ? AppColors.warn.withValues(alpha: 0.25)
                        : AppColors.surfaceHi,
                    foregroundColor: t.isManual ? AppColors.warn : AppColors.textLo,
                  ),
                  onPressed: () {
                    state.sendCommand('mode=manual');
                    _toast('已下发：切换手动模式');
                  },
                  child: const Text('MANUAL 手动模式'),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        // 车门模拟舵机三档控制
        _sectionCard(
          title: '车门状态控制',
          subtitle: '切换开门 / 未关严 / 锁闭状态',
          child: Row(
            children: [
              _doorBtn('开门 0°', 0, t.doorState == 0),
              const SizedBox(width: 8),
              _doorBtn('未关严 45°', 1, t.doorState == 1),
              const SizedBox(width: 8),
              _doorBtn('锁闭 90°', 2, t.doorState == 2),
            ],
          ),
        ),
        const SizedBox(height: 12),

        // 四路执行器独立开关
        _sectionCard(
          title: '执行器远程控制',
          subtitle: '有新安全报警时自动切回联锁保护',
          child: Column(
            children: [
              _switchRow(
                icon: Icons.wind_power,
                title: '排风扇',
                subtitle: '通风降温 / 排放有害气体',
                value: t.fanOn,
                onChanged: (v) => state.sendCommand('fan=${v ? 1 : 0}'),
              ),
              const Divider(height: 16),
              _switchRow(
                icon: Icons.power_settings_new,
                title: '主电源联锁继电器',
                subtitle: '车厢内部负载供电（火情/气体超标自动切断）',
                value: t.powerOn,
                onChanged: (v) => state.sendCommand('pwr=${v ? 1 : 0}'),
              ),
              const Divider(height: 16),
              _switchRow(
                icon: Icons.notifications_active_outlined,
                title: '蜂鸣器',
                subtitle: '声报警输出',
                value: t.buzzerOn,
                onChanged: (v) => state.sendCommand('beep=${v ? 1 : 0}'),
              ),
              const Divider(height: 16),
              _switchRow(
                icon: Icons.lightbulb_outline,
                title: '警示灯',
                subtitle: '光报警输出',
                value: t.warnLedOn,
                onChanged: (v) => state.sendCommand('led=${v ? 1 : 0}'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        // 快捷维护按钮
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                icon: const Icon(Icons.exposure_zero, size: 18),
                label: const Text('称重去皮'),
                onPressed: () {
                  state.sendCommand('tare=1');
                  _toast('已发送 HX711 去皮指令');
                },
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: OutlinedButton.icon(
                icon: const Icon(Icons.volume_off_outlined, size: 18),
                label: const Text('本次消音'),
                onPressed: () {
                  state.sendCommand('mute=1');
                  _toast('已发送消音指令');
                },
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _doorBtn(String label, int val, bool active) {
    return Expanded(
      child: FilledButton.tonal(
        style: FilledButton.styleFrom(
          padding: const EdgeInsets.symmetric(vertical: 12),
          backgroundColor: active
              ? (val == 2 ? AppColors.online : AppColors.danger).withValues(alpha: 0.22)
              : AppColors.surfaceHi,
          foregroundColor: active
              ? (val == 2 ? AppColors.online : AppColors.danger)
              : AppColors.textHi,
        ),
        onPressed: () {
          state.sendCommand('door=$val');
          _toast('已下发车门指令：$label');
        },
        child: Text(label, style: const TextStyle(fontSize: 12)),
      ),
    );
  }

  Widget _switchRow({
    required IconData icon,
    required String title,
    required String subtitle,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) {
    return Row(
      children: [
        Icon(icon, color: value ? AppColors.online : AppColors.textLo, size: 22),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: const TextStyle(color: AppColors.textHi, fontSize: 14)),
              Text(subtitle, style: const TextStyle(color: AppColors.textLo, fontSize: 11)),
            ],
          ),
        ),
        Switch(value: value, onChanged: onChanged),
      ],
    );
  }

  // ==================== Tab 3: 阈值设置 ====================
  Widget _buildSettingsTab() {
    return ListView(
      padding: const EdgeInsets.fromLTRB(14, 8, 14, 24),
      children: [
        _sectionCard(
          title: '报警阈值设置',
          subtitle: '拖动滑块后点击“下发到车厢”，掉电自动保存',
          child: Column(
            children: [
              _sliderItem(
                '温度上限',
                '${_editCfg.tempMax.toStringAsFixed(1)} ℃',
                _editCfg.tempMax,
                10,
                80,
                70,
                (v) => setState(() => _editCfg.tempMax = v),
              ),
              _sliderItem(
                '温度下限',
                '${_editCfg.tempMin.toStringAsFixed(1)} ℃',
                _editCfg.tempMin,
                -10,
                40,
                50,
                (v) => setState(() => _editCfg.tempMin = v),
              ),
              _sliderItem(
                '湿度上限',
                '${_editCfg.humiMax.toStringAsFixed(0)} %RH',
                _editCfg.humiMax,
                30,
                95,
                65,
                (v) => setState(() => _editCfg.humiMax = v.roundToDouble()),
              ),
              _sliderItem(
                '烟雾上限',
                '${_editCfg.smokeMax} ppm',
                _editCfg.smokeMax.toDouble(),
                50,
                2000,
                39,
                (v) => setState(() => _editCfg.smokeMax = v.round()),
              ),
              _sliderItem(
                '一氧化碳上限',
                '${_editCfg.coMax} ppm',
                _editCfg.coMax.toDouble(),
                10,
                500,
                49,
                (v) => setState(() => _editCfg.coMax = v.round()),
              ),
              _sliderItem(
                '载重上限',
                '${_editCfg.weightMaxG} g',
                _editCfg.weightMaxG.toDouble(),
                100,
                5000,
                49,
                (v) => setState(() => _editCfg.weightMaxG = v.round()),
              ),
              _sliderItem(
                '报警确认延时',
                '${_editCfg.alarmDelayS} s',
                _editCfg.alarmDelayS.toDouble(),
                1,
                15,
                14,
                (v) => setState(() => _editCfg.alarmDelayS = v.round()),
              ),
              _sliderItem(
                '恢复延时',
                '${_editCfg.recoverDelayS} s',
                _editCfg.recoverDelayS.toDouble(),
                1,
                20,
                19,
                (v) => setState(() => _editCfg.recoverDelayS = v.round()),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () {
                        state.sendCommand('sync=1');
                        _toast('已请求同步设备参数');
                      },
                      child: const Text('同步设备参数'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: FilledButton(
                      onPressed: () {
                        if (_editCfg.tempMin >= _editCfg.tempMax - 1) {
                          _toast('温度下限必须低于温度上限');
                          return;
                        }
                        if (state.sendThresholds(_editCfg)) {
                          _toast('阈值已下发到车厢并保存');
                        } else {
                          _toast('设备未在线，下发失败');
                        }
                      },
                      child: const Text('下发到车厢'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _sliderItem(
    String label,
    String valText,
    double value,
    double minVal,
    double maxVal,
    int divisions,
    ValueChanged<double> onChanged,
  ) {
    final clamped = value.clamp(minVal, maxVal);
    return Column(
      children: [
        Row(
          children: [
            Text(label, style: const TextStyle(color: AppColors.textHi, fontSize: 13)),
            const Spacer(),
            Text(
              valText,
              style: const TextStyle(
                color: AppColors.primary,
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
        Slider(
          value: clamped,
          min: minVal,
          max: maxVal,
          divisions: divisions,
          onChanged: onChanged,
        ),
      ],
    );
  }

  Widget _sectionCard({
    required String title,
    required String subtitle,
    required Widget child,
  }) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(color: AppColors.textHi, fontSize: 14, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 2),
          Text(
            subtitle,
            style: const TextStyle(color: AppColors.textLo, fontSize: 11),
          ),
          const SizedBox(height: 12),
          child,
        ],
      ),
    );
  }
}
