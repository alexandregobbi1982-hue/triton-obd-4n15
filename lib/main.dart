import 'package:material_ui/material_ui.dart';
import 'models/telemetry.dart';
import 'screens/dashboard_screen.dart';
import 'screens/diagnostics_screen.dart';
import 'screens/settings_screen.dart';
import 'screens/transmission_screen.dart';
import 'services/obd_controller.dart';
import 'widgets/automotive_gauge.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const TritonObdApp());
}

class TritonObdApp extends StatefulWidget {
  const TritonObdApp({super.key});

  @override
  State<TritonObdApp> createState() => _TritonObdAppState();
}

class _TritonObdAppState extends State<TritonObdApp> {
  final ObdController _controller = ObdController();
  int _tabIndex = 0;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = ColorScheme.dark(
      primary: AutomotiveColors.accentRed,
      secondary: AutomotiveColors.accentCyan,
      surface: AutomotiveColors.surface,
    );

    return MaterialApp(
      title: 'TritonOBD 4N15',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        brightness: Brightness.dark,
        useMaterial3: true,
        colorScheme: colorScheme,
        scaffoldBackgroundColor: AutomotiveColors.bg,
        appBarTheme: const AppBarTheme(
          backgroundColor: AutomotiveColors.bg,
          elevation: 0,
          surfaceTintColor: Colors.transparent,
        ),
        navigationBarTheme: NavigationBarThemeData(
          backgroundColor: AutomotiveColors.surface,
          indicatorColor: AutomotiveColors.accentRed.withValues(alpha: 0.22),
          labelTextStyle: WidgetStateProperty.all(
            const TextStyle(fontSize: 11, fontWeight: FontWeight.w700),
          ),
        ),
      ),
      home: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          final statusColor = switch (_controller.state) {
            ConnectionStateMode.connected => AutomotiveColors.accentGreen,
            ConnectionStateMode.simulating => AutomotiveColors.accentCyan,
            ConnectionStateMode.connecting ||
            ConnectionStateMode.initializing =>
              AutomotiveColors.accentAmber,
            ConnectionStateMode.error => AutomotiveColors.accentRed,
            ConnectionStateMode.disconnected => AutomotiveColors.textMuted,
          };

          final statusText = switch (_controller.state) {
            ConnectionStateMode.connected => 'CONECTADO',
            ConnectionStateMode.simulating => 'SIMULADOR',
            ConnectionStateMode.connecting => 'CONECTANDO',
            ConnectionStateMode.initializing => 'INICIANDO',
            ConnectionStateMode.error => 'ERRO BT',
            ConnectionStateMode.disconnected => 'OFFLINE',
          };

          final pages = [
            DashboardScreen(
              controller: _controller,
              onOpenSettings: () => setState(() => _tabIndex = 3),
              onOpenTransmission: () => setState(() => _tabIndex = 1),
            ),
            TransmissionScreen(controller: _controller),
            DiagnosticsScreen(controller: _controller),
            SettingsScreen(controller: _controller),
          ];

          return Scaffold(
            appBar: AppBar(
              title: const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'TRITON OBD • 4N15',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 1.0,
                    ),
                  ),
                  Text(
                    'L200 Triton 2.4 Turbo Diesel 2019 AT',
                    style: TextStyle(
                      fontSize: 11,
                      color: AutomotiveColors.textMuted,
                    ),
                  ),
                ],
              ),
              actions: [
                if (_controller.isRecording)
                  const Padding(
                    padding: EdgeInsets.only(right: 6),
                    child: Icon(Icons.fiber_manual_record,
                        color: AutomotiveColors.accentRed, size: 16),
                  ),
                Padding(
                  padding: const EdgeInsets.only(right: 14),
                  child: InkWell(
                    onTap: () => setState(() => _tabIndex = 3),
                    borderRadius: BorderRadius.circular(20),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                      decoration: BoxDecoration(
                        color: statusColor.withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: statusColor.withValues(alpha: 0.7)),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 7,
                            height: 7,
                            decoration: BoxDecoration(
                              color: statusColor,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            statusText,
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                              color: statusColor,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
            body: pages[_tabIndex],
            bottomNavigationBar: NavigationBar(
              selectedIndex: _tabIndex,
              onDestinationSelected: (i) => setState(() => _tabIndex = i),
              destinations: [
                const NavigationDestination(
                  icon: Icon(Icons.speed_outlined),
                  selectedIcon: Icon(Icons.speed),
                  label: 'Motor',
                ),
                const NavigationDestination(
                  icon: Icon(Icons.settings_input_component_outlined),
                  selectedIcon: Icon(Icons.settings_input_component),
                  label: 'Câmbio',
                ),
                NavigationDestination(
                  icon: Badge(
                    isLabelVisible: _controller.dtcs.isNotEmpty,
                    label: Text('${_controller.dtcs.length}'),
                    child: const Icon(Icons.warning_amber_outlined),
                  ),
                  selectedIcon: const Icon(Icons.warning_amber),
                  label: 'Falhas/Log',
                ),
                const NavigationDestination(
                  icon: Icon(Icons.bluetooth_outlined),
                  selectedIcon: Icon(Icons.bluetooth),
                  label: 'ELM327',
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
