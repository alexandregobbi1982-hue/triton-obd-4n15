import 'package:material_ui/material_ui.dart';
import '../services/obd_controller.dart';
import '../widgets/automotive_gauge.dart';

class DiagnosticsScreen extends StatelessWidget {
  final ObdController controller;

  const DiagnosticsScreen({super.key, required this.controller});

  Future<void> _confirmClearDtcs(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AutomotiveColors.surface,
        title: const Text('Apagar códigos de falha?'),
        content: const Text(
          'Isso enviará o comando OBD2 Mode 04 para a ECU da L200 Triton e apagará a luz de injeção.\n\n'
          'Certifique-se de que a ignição está LIGADA (ON) e de anotar os códigos antes.',
          style: TextStyle(color: AutomotiveColors.textMuted, fontSize: 13),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: AutomotiveColors.accentRed,
              foregroundColor: Colors.white,
            ),
            child: const Text('Apagar (Mode 04)'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await controller.clearDtcs();
    }
  }

  @override
  Widget build(BuildContext context) {
    final elapsed = controller.tripStartTime == null
        ? Duration.zero
        : DateTime.now().difference(controller.tripStartTime!);
    final mm = elapsed.inMinutes.toString().padLeft(2, '0');
    final ss = (elapsed.inSeconds % 60).toString().padLeft(2, '0');

    return ListView(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 24),
      children: [
        // Seção Log de Viagem CSV
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: AutomotiveColors.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: controller.isRecording
                  ? AutomotiveColors.accentRed
                  : AutomotiveColors.border,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'LOG DE VIAGEM (CSV)',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.9,
                      color: AutomotiveColors.textMuted,
                    ),
                  ),
                  if (controller.isRecording)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: AutomotiveColors.accentRed.withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        '● GRAVANDO $mm:$ss',
                        style: const TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                          color: AutomotiveColors.accentRed,
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  _MiniPeak(label: 'Amostras', value: '${controller.tripRows.length}'),
                  _MiniPeak(
                    label: 'Máx ATF',
                    value: controller.maxAtfInTrip == null
                        ? '--'
                        : '${controller.maxAtfInTrip!.toStringAsFixed(0)}°C',
                  ),
                  _MiniPeak(
                    label: 'Máx Boost',
                    value: controller.maxBoostInTrip == null
                        ? '--'
                        : controller.maxBoostInTrip!.toStringAsFixed(2),
                  ),
                  _MiniPeak(
                    label: 'Máx Água',
                    value: controller.maxCoolantInTrip == null
                        ? '--'
                        : '${controller.maxCoolantInTrip!.toStringAsFixed(0)}°C',
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: controller.isConnected ? controller.toggleRecording : null,
                      icon: Icon(
                        controller.isRecording ? Icons.stop : Icons.fiber_manual_record,
                        size: 16,
                      ),
                      label: Text(controller.isRecording ? 'Parar' : 'Iniciar Log'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: controller.isRecording
                            ? AutomotiveColors.surfaceAlt
                            : AutomotiveColors.accentRed,
                        foregroundColor: Colors.white,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: controller.tripRows.isEmpty
                          ? null
                          : () async {
                              final path = await controller.exportTripCsv(share: true);
                              if (context.mounted && path != null) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(content: Text('CSV salvo: $path')),
                                );
                              }
                            },
                      icon: const Icon(Icons.share, size: 16),
                      label: const Text('Exportar CSV'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AutomotiveColors.accentCyan,
                        side: const BorderSide(color: AutomotiveColors.accentCyan),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),

        const SizedBox(height: 16),

        // Seção Diagnóstico DTC
        Row(
          children: [
            Expanded(
              child: ElevatedButton.icon(
                onPressed: controller.isReadingDtcs ? null : controller.readDtcs,
                icon: controller.isReadingDtcs
                    ? const SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                      )
                    : const Icon(Icons.search, size: 18),
                label: const Text('Ler Falhas (DTC)'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AutomotiveColors.accentCyan,
                  foregroundColor: const Color(0xFF0A0E14),
                  textStyle: const TextStyle(fontWeight: FontWeight.w800),
                  padding: const EdgeInsets.symmetric(vertical: 12),
                ),
              ),
            ),
            const SizedBox(width: 8),
            ElevatedButton.icon(
              onPressed: (!controller.isConnected || controller.isClearingDtcs)
                  ? null
                  : () => _confirmClearDtcs(context),
              icon: const Icon(Icons.delete_outline, size: 18),
              label: const Text('Apagar'),
              style: ElevatedButton.styleFrom(
                backgroundColor: AutomotiveColors.surfaceAlt,
                foregroundColor: AutomotiveColors.accentRed,
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          controller.dtcStatusMessage,
          style: const TextStyle(fontSize: 12, color: AutomotiveColors.textMuted),
        ),
        const SizedBox(height: 12),

        if (controller.dtcs.isEmpty)
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: AutomotiveColors.surface,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AutomotiveColors.border),
            ),
            child: const Column(
              children: [
                Icon(Icons.verified_outlined, color: AutomotiveColors.accentGreen, size: 38),
                SizedBox(height: 8),
                Text(
                  'Nenhum código DTC exibido',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
                ),
                SizedBox(height: 4),
                Text(
                  'Toque em "Ler Falhas (DTC)" para consultar códigos confirmados (03) e pendentes (07).',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 12, color: AutomotiveColors.textMuted),
                ),
              ],
            ),
          )
        else
          ...controller.dtcs.map((dtc) {
            final badgeColor = dtc.isPending
                ? AutomotiveColors.accentAmber
                : AutomotiveColors.accentRed;
            return Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AutomotiveColors.surface,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: badgeColor.withValues(alpha: 0.55)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                        decoration: BoxDecoration(
                          color: badgeColor.withValues(alpha: 0.2),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          dtc.code,
                          style: TextStyle(
                            fontFamily: 'monospace',
                            fontWeight: FontWeight.w900,
                            fontSize: 14,
                            color: badgeColor,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                        decoration: BoxDecoration(
                          color: AutomotiveColors.surfaceAlt,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          dtc.isPending ? 'PENDENTE' : 'CONFIRMADO',
                          style: const TextStyle(
                            fontSize: 9,
                            fontWeight: FontWeight.w800,
                            color: AutomotiveColors.textMuted,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    dtc.title,
                    style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    dtc.description,
                    style: const TextStyle(fontSize: 12.5, color: AutomotiveColors.textMuted),
                  ),
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.all(9),
                    decoration: BoxDecoration(
                      color: AutomotiveColors.surfaceAlt,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(Icons.build_circle_outlined,
                            size: 16, color: AutomotiveColors.accentCyan),
                        const SizedBox(width: 7),
                        Expanded(
                          child: Text(
                            dtc.tip,
                            style: const TextStyle(
                              fontSize: 11.5,
                              color: AutomotiveColors.textPrimary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            );
          }),
      ],
    );
  }
}

class _MiniPeak extends StatelessWidget {
  final String label;
  final String value;

  const _MiniPeak({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        children: [
          Text(
            value,
            style: const TextStyle(
              fontWeight: FontWeight.w800,
              fontSize: 14,
              color: AutomotiveColors.textPrimary,
            ),
          ),
          Text(
            label,
            style: const TextStyle(fontSize: 10, color: AutomotiveColors.textMuted),
          ),
        ],
      ),
    );
  }
}
