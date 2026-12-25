import 'package:material_ui/material_ui.dart';
import '../models/telemetry.dart';
import '../services/obd_controller.dart';
import '../widgets/automotive_gauge.dart';

class TransmissionScreen extends StatelessWidget {
  final ObdController controller;

  const TransmissionScreen({super.key, required this.controller});

  @override
  Widget build(BuildContext context) {
    final s = controller.snapshot;
    final atf = s.atfTempC;
    final warn = controller.thresholds.atfWarningC;
    final crit = controller.thresholds.atfCriticalC;

    final atfColor = atf == null
        ? AutomotiveColors.textMuted
        : (atf >= crit
            ? AutomotiveColors.accentRed
            : (atf >= warn
                ? AutomotiveColors.accentAmber
                : (atf < 55
                    ? AutomotiveColors.accentCyan
                    : AutomotiveColors.accentGreen)));

    final atfZoneLabel = atf == null
        ? 'Aguardando resposta TCM'
        : (atf < 55
            ? 'Aquecendo (evite carga forte)'
            : (atf < warn
                ? 'Faixa ideal de trabalho'
                : (atf < crit ? 'Atenção: ATF elevado' : 'CRÍTICO: pare / alivie carga!')));

    final lockupOn = s.lockupEngaged == true;

    return ListView(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 24),
      children: [
        // Cabeçalho com marcha atual gigante + status lock-up
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: AutomotiveColors.surface,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: AutomotiveColors.border),
          ),
          child: Row(
            children: [
              Container(
                width: 96,
                height: 96,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: AutomotiveColors.surfaceAlt,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: lockupOn ? AutomotiveColors.accentGreen : AutomotiveColors.accentRed,
                    width: 2.5,
                  ),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      s.gearLabel,
                      style: const TextStyle(
                        fontSize: 38,
                        fontWeight: FontWeight.w900,
                        color: AutomotiveColors.textPrimary,
                        height: 1.0,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      s.gearSource == 'EST'
                          ? 'ESTIMADA'
                          : (s.gearSource == 'SIM' ? 'SIMULADA' : 'MARCHA'),
                      style: const TextStyle(
                        fontSize: 9,
                        fontWeight: FontWeight.w700,
                        color: AutomotiveColors.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'CONVERSOR DE TORQUE (TCC)',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.8,
                        color: AutomotiveColors.textMuted,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      decoration: BoxDecoration(
                        color: (lockupOn ? AutomotiveColors.accentGreen : AutomotiveColors.accentAmber)
                            .withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: lockupOn ? AutomotiveColors.accentGreen : AutomotiveColors.accentAmber,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            lockupOn ? Icons.lock : Icons.lock_open,
                            size: 16,
                            color: lockupOn ? AutomotiveColors.accentGreen : AutomotiveColors.accentAmber,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            lockupOn ? 'LOCK-UP ACOPLADO' : 'EM ESCORREGAMENTO',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                              color: lockupOn ? AutomotiveColors.accentGreen : AutomotiveColors.accentAmber,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      s.rpmPerKmh == null
                          ? 'Relação RPM/km/h: --'
                          : 'Relação: ${s.rpmPerKmh!.toStringAsFixed(1)} RPM por km/h',
                      style: const TextStyle(fontSize: 12, color: AutomotiveColors.textMuted),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${s.speedKmh?.toStringAsFixed(0) ?? '--'} km/h • ${s.rpm?.toStringAsFixed(0) ?? '--'} rpm',
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: AutomotiveColors.textPrimary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),

        const SizedBox(height: 12),

        // Mostrador principal da temperatura ATF
        RadialGaugeCard(
          label: 'Temperatura do Óleo ATF',
          valueText: atf == null ? '--' : atf.toStringAsFixed(1),
          unit: '°C',
          progress: ((atf ?? 20) - 20) / 120.0,
          color: atfColor,
          badge: s.atfSource,
          size: 196,
        ),

        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: atfColor.withValues(alpha: 0.14),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: atfColor.withValues(alpha: 0.5)),
          ),
          child: Row(
            children: [
              Icon(Icons.thermostat_auto, color: atfColor, size: 18),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  atfZoneLabel,
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12, color: atfColor),
                ),
              ),
            ],
          ),
        ),

        const SizedBox(height: 12),

        SparklineChart(
          title: 'Evolução Térmica do ATF (°C)',
          values: controller.atfHistory,
          color: atfColor,
          height: 88,
          latestText: atf == null ? null : '${atf.toStringAsFixed(1)} °C',
        ),

        const SizedBox(height: 14),

        // Seletor de perfil PID Mitsubishi para o módulo do câmbio
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: AutomotiveColors.surface,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AutomotiveColors.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'PERFIL DE LEITURA ATF (TCM MITSUBISHI)',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.8,
                  color: AutomotiveColors.textMuted,
                ),
              ),
              const SizedBox(height: 6),
              const Text(
                'A L200 Triton 2019 pode variar o endereço TCM/ECU conforme revisão de firmware. Se o ATF não responder, troque o perfil abaixo:',
                style: TextStyle(fontSize: 12, color: AutomotiveColors.textMuted),
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<TcmPidProfile>(
                initialValue: controller.activeTcmProfile,
                isExpanded: true,
                dropdownColor: AutomotiveColors.surfaceAlt,
                decoration: InputDecoration(
                  filled: true,
                  fillColor: AutomotiveColors.surfaceAlt,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: const BorderSide(color: AutomotiveColors.border),
                  ),
                ),
                items: TcmPidProfile.presets.map((p) {
                  return DropdownMenuItem(
                    value: p,
                    child: Text(
                      p.name,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 13),
                    ),
                  );
                }).toList(),
                onChanged: (p) {
                  if (p != null) controller.selectTcmProfile(p);
                },
              ),
              const SizedBox(height: 8),
              Text(
                'Última resposta bruta TCM: ${controller.lastRawTcmResponse}',
                style: const TextStyle(
                  fontFamily: 'monospace',
                  fontSize: 11,
                  color: AutomotiveColors.accentCyan,
                ),
              ),
              if (controller.isSimulating) ...[
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  onPressed: controller.toggleSimHeatTest,
                  icon: const Icon(Icons.local_fire_department, size: 16),
                  label: const Text('Testar Alerta de Superaquecimento ATF'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AutomotiveColors.accentAmber,
                    side: const BorderSide(color: AutomotiveColors.accentAmber),
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}
