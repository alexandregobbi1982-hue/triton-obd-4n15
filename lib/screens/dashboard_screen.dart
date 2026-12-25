import 'package:material_ui/material_ui.dart';
import '../models/telemetry.dart';
import '../services/obd_controller.dart';
import '../widgets/automotive_gauge.dart';

class DashboardScreen extends StatelessWidget {
  final ObdController controller;
  final VoidCallback onOpenSettings;
  final VoidCallback onOpenTransmission;

  const DashboardScreen({
    super.key,
    required this.controller,
    required this.onOpenSettings,
    required this.onOpenTransmission,
  });

  @override
  Widget build(BuildContext context) {
    final s = controller.snapshot;
    final boost = s.boostBar;
    final rpm = s.rpm;
    final coolant = s.coolantC;
    final atf = s.atfTempC;

    final boostColor = (boost != null && boost >= controller.thresholds.boostWarningBar)
        ? AutomotiveColors.accentRed
        : AutomotiveColors.accentCyan;

    final coolantColor = coolant == null
        ? AutomotiveColors.textMuted
        : (coolant >= controller.thresholds.coolantCriticalC
            ? AutomotiveColors.accentRed
            : (coolant >= controller.thresholds.coolantWarningC
                ? AutomotiveColors.accentAmber
                : AutomotiveColors.accentGreen));

    final atfColor = atf == null
        ? AutomotiveColors.textMuted
        : (atf >= controller.thresholds.atfCriticalC
            ? AutomotiveColors.accentRed
            : (atf >= controller.thresholds.atfWarningC
                ? AutomotiveColors.accentAmber
                : AutomotiveColors.accentCyan));

    final voltColor = s.voltageV == null
        ? AutomotiveColors.textMuted
        : (s.voltageV! < controller.thresholds.voltageLowV
            ? AutomotiveColors.accentRed
            : AutomotiveColors.accentGreen);

    return ListView(
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 24),
      children: [
        if (!controller.isConnected)
          _DisconnectedBanner(
            onConnectTap: onOpenSettings,
            onSimulateTap: controller.startSimulation,
          ),

        // Banner de alertas ativos (ATF / Motor / Bateria / Turbo)
        if (controller.activeAlerts.isNotEmpty) ...[
          const SizedBox(height: 10),
          ...controller.activeAlerts.map((alert) {
            final isCrit = alert.severity == AlertSeverity.critical;
            final color = isCrit ? AutomotiveColors.accentRed : AutomotiveColors.accentAmber;
            return Container(
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.16),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: color),
              ),
              child: Row(
                children: [
                  Icon(isCrit ? Icons.warning_rounded : Icons.error_outline, color: color, size: 22),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          alert.title,
                          style: TextStyle(fontWeight: FontWeight.w800, color: color, fontSize: 13),
                        ),
                        Text(
                          alert.message,
                          style: const TextStyle(color: AutomotiveColors.textPrimary, fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            );
          }),
        ],

        const SizedBox(height: 10),

        // Faixa rápida do Câmbio Automático + Velocidade
        InkWell(
          onTap: onOpenTransmission,
          borderRadius: BorderRadius.circular(14),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: AutomotiveColors.surface,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AutomotiveColors.border),
            ),
            child: Row(
              children: [
                Container(
                  width: 50,
                  height: 44,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: AutomotiveColors.accentRed.withValues(alpha: 0.18),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: AutomotiveColors.accentRed.withValues(alpha: 0.6)),
                  ),
                  child: Text(
                    s.gearLabel,
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w900,
                      color: AutomotiveColors.textPrimary,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'CÂMBIO AUTOMÁTICO',
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.9,
                          color: AutomotiveColors.textMuted,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Row(
                        children: [
                          Text(
                            atf == null ? '-- °C' : '${atf.toStringAsFixed(0)} °C ATF',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                              color: atfColor,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: (s.lockupEngaged == true
                                      ? AutomotiveColors.accentGreen
                                      : AutomotiveColors.surfaceAlt)
                                  .withValues(alpha: s.lockupEngaged == true ? 0.22 : 1),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              s.lockupEngaged == true ? 'LOCK-UP ON' : 'CONVERSOR',
                              style: TextStyle(
                                fontSize: 9,
                                fontWeight: FontWeight.w800,
                                color: s.lockupEngaged == true
                                    ? AutomotiveColors.accentGreen
                                    : AutomotiveColors.textMuted,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      s.speedKmh == null ? '--' : s.speedKmh!.toStringAsFixed(0),
                      style: const TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.w900,
                        color: AutomotiveColors.textPrimary,
                        height: 1.0,
                      ),
                    ),
                    const Text(
                      'km/h',
                      style: TextStyle(fontSize: 10, color: AutomotiveColors.textMuted),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),

        const SizedBox(height: 12),

        // Dois mostradores radiais principais: RPM e Turbo Boost
        Row(
          children: [
            Expanded(
              child: RadialGaugeCard(
                label: 'RPM 4N15',
                valueText: rpm == null ? '--' : rpm.toStringAsFixed(0),
                unit: 'rpm',
                progress: (rpm ?? 0) / 4800.0,
                color: (rpm != null && rpm > 3800)
                    ? AutomotiveColors.accentRed
                    : AutomotiveColors.accentAmber,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: RadialGaugeCard(
                label: 'Turbo Boost',
                valueText: boost == null ? '--' : boost.toStringAsFixed(2),
                unit: 'bar',
                progress: (boost ?? 0) / 1.9,
                color: boostColor,
                badge: s.boostPsi == null ? null : '${s.boostPsi!.toStringAsFixed(0)} PSI',
              ),
            ),
          ],
        ),

        const SizedBox(height: 12),

        // Grade de sensores críticos do motor 4N15
        GridView.count(
          crossAxisCount: 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          crossAxisSpacing: 10,
          mainAxisSpacing: 10,
          childAspectRatio: 1.55,
          children: [
            MetricTile(
              label: 'Pressão Rail Diesel',
              value: s.railPressureBar == null ? '--' : s.railPressureBar!.toStringAsFixed(0),
              unit: 'bar',
              icon: Icons.speed,
              accent: AutomotiveColors.accentAmber,
              sublabel: 'PID 0123 Common Rail',
            ),
            MetricTile(
              label: 'Arrefecimento (ECT)',
              value: coolant == null ? '--' : coolant.toStringAsFixed(0),
              unit: '°C',
              icon: Icons.thermostat,
              accent: coolantColor,
              sublabel: coolant == null
                  ? 'Aguardando leitura'
                  : (coolant >= controller.thresholds.coolantWarningC ? 'Atenção térmica' : 'Faixa normal'),
            ),
            MetricTile(
              label: 'Admissão (IAT)',
              value: s.intakeTempC == null ? '--' : s.intakeTempC!.toStringAsFixed(0),
              unit: '°C',
              icon: Icons.air,
              accent: AutomotiveColors.accentCyan,
              sublabel: s.mapKpa == null ? null : 'MAP ${s.mapKpa!.toStringAsFixed(0)} kPa',
            ),
            MetricTile(
              label: 'Válvula EGR',
              value: s.egrPct == null ? '--' : s.egrPct!.toStringAsFixed(0),
              unit: '%',
              icon: Icons.loop,
              accent: AutomotiveColors.accentGreen,
              sublabel: 'Comandada (012C)',
            ),
            MetricTile(
              label: 'Bateria / Alternador',
              value: s.voltageV == null ? '--' : s.voltageV!.toStringAsFixed(1),
              unit: 'V',
              icon: Icons.battery_charging_full,
              accent: voltColor,
              sublabel: s.voltageV == null
                  ? null
                  : (s.voltageV! > 13.2 ? 'Carregando OK' : 'Verifique carga'),
            ),
            MetricTile(
              label: 'Fluxo de Ar (MAF)',
              value: s.mafGs == null ? '--' : s.mafGs!.toStringAsFixed(1),
              unit: 'g/s',
              icon: Icons.wind_power,
              accent: AutomotiveColors.accentCyan,
              sublabel: s.throttlePct == null ? null : 'Borboleta ${s.throttlePct!.toStringAsFixed(0)}%',
            ),
          ],
        ),

        const SizedBox(height: 12),

        SparklineChart(
          title: 'Histórico Turbo Boost (bar)',
          values: controller.boostHistory,
          color: boostColor,
          latestText: boost == null ? null : '${boost.toStringAsFixed(2)} bar',
        ),
        const SizedBox(height: 10),
        SparklineChart(
          title: 'Histórico Pressão Rail Diesel (bar)',
          values: controller.railHistory,
          color: AutomotiveColors.accentAmber,
          latestText: s.railPressureBar == null ? null : '${s.railPressureBar!.toStringAsFixed(0)} bar',
        ),
      ],
    );
  }
}

class _DisconnectedBanner extends StatelessWidget {
  final VoidCallback onConnectTap;
  final VoidCallback onSimulateTap;

  const _DisconnectedBanner({
    required this.onConnectTap,
    required this.onSimulateTap,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AutomotiveColors.surfaceAlt,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AutomotiveColors.accentRed.withValues(alpha: 0.4)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.bluetooth_searching, color: AutomotiveColors.accentCyan, size: 18),
              SizedBox(width: 8),
              Text(
                'ELM327 não conectado',
                style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
              ),
            ],
          ),
          const SizedBox(height: 6),
          const Text(
            'Conecte ao seu dongle Bluetooth Clássico ou use o simulador da L200 Triton 2.4 2019.',
            style: TextStyle(fontSize: 12, color: AutomotiveColors.textMuted),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: onConnectTap,
                  icon: const Icon(Icons.bluetooth, size: 16),
                  label: const Text('Conectar'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AutomotiveColors.accentRed,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 10),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: onSimulateTap,
                  icon: const Icon(Icons.play_arrow, size: 16),
                  label: const Text('Simular L200'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AutomotiveColors.accentCyan,
                    side: const BorderSide(color: AutomotiveColors.accentCyan),
                    padding: const EdgeInsets.symmetric(vertical: 10),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
