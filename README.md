# 高铁货运车厢智能监测控制系统（Android Flutter 客户端）

基于 Flutter 开发的暗色工业风格 Android 客户端，通过 **巴法云 TCP 设备云（`bemfa.com:8344`）** 与 STM32F103C8T6 + ESP-01S（默认 AT 固件）双向实时通信。

## 核心功能
- **监测总览**：实时显示车厢温度、湿度、MQ-2 烟雾、MQ-7 一氧化碳、HX711 货物重量、车门舵机状态、执行器状态、安全告警横幅与最近 30 点趋势曲线。
- **远程控制**：切换 `AUTO/MANUAL` 模式、三档控制车门模拟舵机（`0° / 45° / 90°`）、开关排风扇 / 主电源联锁继电器 / 蜂鸣器 / 警示灯、称重去皮、一键消音。
- **阈值配置**：在线下发 8 项报警阈值与延时参数到 STM32 内部 Flash 持久化保存，支持修改巴法云 UID/Topic 并查看实时通信日志。

## 云端自动构建 APK
推送到 `main` 分支后，GitHub Actions（`.github/workflows/build_android.yml`）会自动运行 `flutter pub get` → `flutter analyze` → `flutter build apk --release`，完成后在仓库 **Actions → Artifacts** 下载 `FreightMonitor-android` 即可安装到手机。
