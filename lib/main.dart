import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'net/bemfa_client.dart';
import 'screens/home_screen.dart';
import 'state/app_state.dart';
import 'theme.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    systemNavigationBarColor: AppColors.surface,
    statusBarIconBrightness: Brightness.light,
  ));
  final state = await AppState.create();
  runApp(FreightMonitorApp(state: state));
}

class FreightMonitorApp extends StatefulWidget {
  final AppState state;
  const FreightMonitorApp({super.key, required this.state});

  @override
  State<FreightMonitorApp> createState() => _FreightMonitorAppState();
}

class _FreightMonitorAppState extends State<FreightMonitorApp> {
  AppState get state => widget.state;

  @override
  void initState() {
    super.initState();
    state.client = BemfaClient(
      host: state.host,
      port: state.port,
      uid: state.uid,
      topic: state.topic,
      onState: state.setConnState,
      onMessage: state.onCloudPayload,
      onLog: state.addLog,
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      state.client?.connect();
    });
  }

  @override
  void dispose() {
    state.client?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: '高铁货运监测',
      debugShowCheckedModeBanner: false,
      theme: buildTheme(),
      home: HomeScreen(state: state),
    );
  }
}
