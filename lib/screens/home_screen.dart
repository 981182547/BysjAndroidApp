import 'package:flutter/material.dart';

import '../models/freight_data.dart';
import '../net/bemfa_client.dart';
import '../state/app_state.dart';
import '../theme.dart';

class HomeScreen extends StatefulWidget {
  final AppState state;
  const HomeScreen({super.key, required this.state});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _tabIndex = 0;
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
          _buildThresholdTab(),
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
            label: '实时监测',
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
      CloudConnState.connected => (AppColors.online, '在线'),
      CloudConnState.connecting => (AppColors.warn, '连接中'),
      CloudConnState.disconnected => (AppColors.danger, '离线'),
    };
    return InkWell(
      borderRadius: BorderRadius.circular(20),
      onTap: () {
        if (state.connState != CloudConnState.connected) {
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

  // ==================== Tab 1: 实时数据 + 报警状态与历史报警 ====================
  Widget _buildMonitorTab() {
    final t = state.telemetry;
    final th = state.thresholds;
    final alarms = t.activeAlarmNames;

    return ListView(
      padding: const EdgeInsets.fromLTRB(14, 8, 14, 24),
      children: [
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
                const Icon(Icons.warning_amber_rounded, color: AppColors.danger, size: 24),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        '当前报警',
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
                  '车厢状态正常',
                  style: TextStyle(
                    color: AppColors.online,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),

        // 6 项实时监测数据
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
              title: '温度',
              value: '${t.temp.toStringAsFixed(1)} ℃',
              sub: '阈值 ${th.tempMin.toStringAsFixed(0)}~${th.tempMax.toStringAsFixed(0)} ℃',
              alert: (t.alarmBits & 0x03) != 0,
              accent: const Color(0xFF38BDF8),
            ),
            _metricCard(
              icon: Icons.water_drop_outlined,
              title: '湿度',
              value: '${t.humi.toStringAsFixed(1)} %',
              sub: '上限 ${th.humiMax.toStringAsFixed(0)} %RH',
              alert: (t.alarmBits & 0x04) != 0,
              accent: const Color(0xFF60A5FA),
            ),
            _metricCard(
              icon: Icons.cloud_outlined,
              title: '烟雾浓度',
              value: '${t.smokePpm} ppm',
              sub: '上限 ${th.smokeMax} ppm',
              alert: (t.alarmBits & 0x08) != 0,
              accent: const Color(0xFFF59E0B),
            ),
            _metricCard(
              icon: Icons.air,
              title: '一氧化碳',
              value: '${t.coPpm} ppm',
              sub: '上限 ${th.coMax} ppm',
              alert: (t.alarmBits & 0x10) != 0,
              accent: const Color(0xFFA78BFA),
            ),
            _metricCard(
              icon: Icons.scale_outlined,
              title: '货物重量',
              value: '${t.weightG} g',
              sub: '上限 ${th.weightMaxG} g',
              alert: (t.alarmBits & 0x20) != 0,
              accent: AppColors.online,
            ),
            _metricCard(
              icon: Icons.door_sliding_outlined,
              title: '车门状态',
              value: t.doorState == 2 ? '已关严' : (t.doorState == 1 ? '未关严' : '已开启'),
              sub: t.doorState == 2 ? '正常闭锁' : '车门异常',
              alert: (t.alarmBits & 0x40) != 0,
              accent: AppColors.primary,
            ),
          ],
        ),
        const SizedBox(height: 14),

        // 设备当前状态（排风扇 / 蜂鸣器 / 警示灯）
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
                '设备状态',
                style: TextStyle(color: AppColors.textHi, fontSize: 13, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 10),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  _actuatorStatusItem('排风扇', t.fanOn, Icons.wind_power),
                  _actuatorStatusItem('蜂鸣器', t.buzzerOn, Icons.notifications_active_outlined),
                  _actuatorStatusItem('警示灯', t.warnLedOn, Icons.lightbulb_outline),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // 历史报警记录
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
                '历史报警记录',
                style: TextStyle(color: AppColors.textHi, fontSize: 13, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 8),
              if (state.alarmHistory.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 12),
                  child: Center(
                    child: Text('暂无报警记录', style: TextStyle(color: AppColors.textLo, fontSize: 12)),
                  ),
                )
              else
                ...state.alarmHistory.take(10).map(
                      (item) => Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Text(
                          item,
                          style: const TextStyle(color: AppColors.textHi, fontSize: 12),
                        ),
                      ),
                    ),
            ],
          ),
        ),
      ],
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

  // ==================== Tab 2: 远程控制（仅排风扇 / 蜂鸣器 / 警示灯） ====================
  Widget _buildControlTab() {
    final t = state.telemetry;
    return ListView(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 24),
      children: [
        _sectionCard(
          title: '设备远程控制',
          child: Column(
            children: [
              _switchRow(
                icon: Icons.wind_power,
                title: '排风扇',
                value: t.fanOn,
                onChanged: (v) => state.sendCommand('fan=${v ? 1 : 0}'),
              ),
              const Divider(height: 20),
              _switchRow(
                icon: Icons.notifications_active_outlined,
                title: '蜂鸣器',
                value: t.buzzerOn,
                onChanged: (v) => state.sendCommand('beep=${v ? 1 : 0}'),
              ),
              const Divider(height: 20),
              _switchRow(
                icon: Icons.lightbulb_outline,
                title: '警示灯',
                value: t.warnLedOn,
                onChanged: (v) => state.sendCommand('led=${v ? 1 : 0}'),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _switchRow({
    required IconData icon,
    required String title,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) {
    return Row(
      children: [
        Icon(icon, color: value ? AppColors.online : AppColors.textLo, size: 22),
        const SizedBox(width: 12),
        Expanded(
          child: Text(title, style: const TextStyle(color: AppColors.textHi, fontSize: 15)),
        ),
        Switch(value: value, onChanged: onChanged),
      ],
    );
  }

  // ==================== Tab 3: 阈值设置（仅温湿度 / 烟雾 / CO / 重量） ====================
  Widget _buildThresholdTab() {
    return ListView(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 24),
      children: [
        _sectionCard(
          title: '报警阈值设置',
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
                '重量上限',
                '${_editCfg.weightMaxG} g',
                _editCfg.weightMaxG.toDouble(),
                100,
                5000,
                49,
                (v) => setState(() => _editCfg.weightMaxG = v.round()),
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: () {
                    if (_editCfg.tempMin >= _editCfg.tempMax - 1) {
                      _toast('温度下限必须低于温度上限');
                      return;
                    }
                    if (state.sendThresholds(_editCfg)) {
                      _toast('阈值已下发');
                    } else {
                      _toast('当前离线，下发失败');
                    }
                  },
                  child: const Text('下发阈值'),
                ),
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
          const SizedBox(height: 12),
          child,
        ],
      ),
    );
  }
}
