import 'package:material_ui/material_ui.dart';
import '../models/telemetry.dart';
import '../services/obd_controller.dart';
import '../widgets/automotive_gauge.dart';

class SettingsScreen extends StatefulWidget {
  final ObdController controller;

  const SettingsScreen({super.key, required this.controller});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final TextEditingController _cmdCtrl = TextEditingController(text: '2102');

  @override
  void dispose() {
    _cmdCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;

    return ListView(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 24),
      children: [
        // Cartão de conexão ELM327 Bluetooth Clássico
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: AutomotiveColors.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AutomotiveColors.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'CONEXÃO SCANNER (BLUETOOTH CLÁSSICO)',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.9,
                  color: AutomotiveColors.textMuted,
                ),
              ),
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                child: SegmentedButton<AdapterType>(
                  segments: const [
                    ButtonSegment(
                      value: AdapterType.elm327,
                      icon: Icon(Icons.memory, size: 16),
                      label: Text('ELM327'),
                    ),
                    ButtonSegment(
                      value: AdapterType.autocomCdp,
                      icon: Icon(Icons.science_outlined, size: 16),
                      label: Text('CDP+ / DS150E'),
                    ),
                  ],
                  selected: {c.adapterType},
                  onSelectionChanged: c.isConnected
                      ? null
                      : (selection) {
                          final chosen = selection.first;
                          c.setAdapterType(chosen);
                          _cmdCtrl.text = chosen == AdapterType.autocomCdp
                              ? '*203'
                              : '2102';
                        },
                ),
              ),
              if (c.adapterType == AdapterType.autocomCdp) ...[
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: AutomotiveColors.accentAmber.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: AutomotiveColors.accentAmber.withValues(alpha: 0.6),
                    ),
                  ),
                  child: const Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        Icons.warning_amber_rounded,
                        color: AutomotiveColors.accentAmber,
                        size: 18,
                      ),
                      SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Modo experimental somente leitura baseado em smooker/obd (protocolo *cmd). Comandos de escrita/relé são bloqueados por segurança.',
                          style: TextStyle(
                            fontSize: 11.5,
                            color: AutomotiveColors.textPrimary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 10),
              Text(
                c.statusMessage,
                style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 4),
              Text(
                'Versão: ${c.adapterVersion}  •  Protocolo: ${c.protocolInfo}',
                style: const TextStyle(fontSize: 11, color: AutomotiveColors.textMuted),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: c.refreshPairedDevices,
                      icon: const Icon(Icons.refresh, size: 16),
                      label: const Text('Buscar Pareados'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AutomotiveColors.accentCyan,
                        foregroundColor: const Color(0xFF0A0E14),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  if (c.isConnected)
                    OutlinedButton.icon(
                      onPressed: c.disconnect,
                      icon: const Icon(Icons.link_off, size: 16),
                      label: const Text('Desconectar'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AutomotiveColors.accentRed,
                        side: const BorderSide(color: AutomotiveColors.accentRed),
                      ),
                    )
                  else
                    OutlinedButton.icon(
                      onPressed: c.startSimulation,
                      icon: const Icon(Icons.play_arrow, size: 16),
                      label: const Text('Simular'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AutomotiveColors.accentGreen,
                        side: const BorderSide(color: AutomotiveColors.accentGreen),
                      ),
                    ),
                ],
              ),
              if (c.pairedDevices.isNotEmpty) ...[
                const SizedBox(height: 12),
                const Divider(color: AutomotiveColors.border),
                ...c.pairedDevices.map((d) => ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(
                        Icons.bluetooth,
                        color: d.isElmLike
                            ? AutomotiveColors.accentGreen
                            : AutomotiveColors.textMuted,
                      ),
                      title: Text(
                        d.name,
                        style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
                      ),
                      subtitle: Text(
                        '${d.address}${d.isElmLike ? ' • Compatível OBD2' : ''}',
                        style: const TextStyle(fontSize: 11, color: AutomotiveColors.textMuted),
                      ),
                      trailing: ElevatedButton(
                        onPressed: () => c.connectToDevice(d),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AutomotiveColors.accentRed,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                        ),
                        child: const Text('Conectar'),
                      ),
                    )),
              ],
            ],
          ),
        ),

        const SizedBox(height: 14),

        // Preferências e alertas sonoros
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: AutomotiveColors.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AutomotiveColors.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'ALERTAS SONOROS & TELA',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.9,
                  color: AutomotiveColors.textMuted,
                ),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Manter tela ligada dirigindo'),
                value: c.keepScreenOn,
                onChanged: c.setKeepScreenOn,
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Alertas sonoros de temperatura/bateria'),
                value: c.thresholds.soundEnabled,
                onChanged: (v) {
                  setState(() => c.thresholds.soundEnabled = v);
                },
              ),
              _ThresholdSlider(
                label: 'Aviso ATF Câmbio',
                value: c.thresholds.atfWarningC,
                min: 80,
                max: 115,
                unit: '°C',
                onChanged: (v) => setState(() => c.thresholds.atfWarningC = v),
              ),
              _ThresholdSlider(
                label: 'Crítico ATF Câmbio',
                value: c.thresholds.atfCriticalC,
                min: 95,
                max: 135,
                unit: '°C',
                onChanged: (v) => setState(() => c.thresholds.atfCriticalC = v),
              ),
              _ThresholdSlider(
                label: 'Aviso Arrefecimento (Água)',
                value: c.thresholds.coolantWarningC,
                min: 88,
                max: 110,
                unit: '°C',
                onChanged: (v) => setState(() => c.thresholds.coolantWarningC = v),
              ),
              _ThresholdSlider(
                label: 'Aviso Boost Turbo',
                value: c.thresholds.boostWarningBar,
                min: 1.1,
                max: 2.0,
                unit: 'bar',
                decimals: 2,
                onChanged: (v) => setState(() => c.thresholds.boostWarningBar = v),
              ),
              _ThresholdSlider(
                label: 'Alerta Bateria Baixa',
                value: c.thresholds.voltageLowV,
                min: 11.2,
                max: 13.0,
                unit: 'V',
                decimals: 1,
                onChanged: (v) => setState(() => c.thresholds.voltageLowV = v),
              ),
            ],
          ),
        ),

        const SizedBox(height: 14),

        // Terminal Raw ELM327 / Mode 21 para testar PIDs específicos da 2019
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: AutomotiveColors.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AutomotiveColors.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                c.adapterType == AdapterType.autocomCdp
                    ? 'TERMINAL RAW CDP+ / DS150E (*CMD)'
                    : 'TERMINAL RAW ELM327 / MODE 21',
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.9,
                  color: AutomotiveColors.textMuted,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                c.adapterType == AdapterType.autocomCdp
                    ? 'Teste comandos ASCII somente leitura (ex: *20A, *201, *203, *607, *608_21_02).'
                    : 'Teste comandos diretos no dongle (ex: ATRV, ATSH 7E1, 2102, 2122, 0123).',
                style: const TextStyle(fontSize: 11.5, color: AutomotiveColors.textMuted),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _cmdCtrl,
                      textCapitalization: TextCapitalization.characters,
                      style: const TextStyle(fontFamily: 'monospace', fontSize: 14),
                      decoration: InputDecoration(
                        hintText: c.adapterType == AdapterType.autocomCdp
                            ? 'Ex: *203'
                            : 'Ex: 2102',
                        filled: true,
                        fillColor: AutomotiveColors.surfaceAlt,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                          borderSide: const BorderSide(color: AutomotiveColors.border),
                        ),
                        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  ElevatedButton(
                    onPressed: c.isSendingManual
                        ? null
                        : () => c.sendManualCommand(_cmdCtrl.text),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AutomotiveColors.accentRed,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
                    ),
                    child: const Text('Enviar'),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: (c.adapterType == AdapterType.autocomCdp
                        ? [
                            '*20A',
                            '*201',
                            '*200',
                            '*203',
                            '*607',
                            '*608_21_02',
                            '*608_21_03',
                            '*608_18_00_FF_00',
                          ]
                        : ['ATRV', 'ATSH 7E1', '2102', 'ATSH 7E0', '2122', 'ATSH 7DF'])
                    .map((cmd) => ActionChip(
                          label: Text(cmd, style: const TextStyle(fontSize: 11, fontFamily: 'monospace')),
                          onPressed: () {
                            _cmdCtrl.text = cmd;
                            c.sendManualCommand(cmd);
                          },
                        ))
                    .toList(),
              ),
              if (c.terminalLog.isNotEmpty) ...[
                const SizedBox(height: 10),
                Container(
                  constraints: const BoxConstraints(maxHeight: 190),
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: const Color(0xFF06080C),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: AutomotiveColors.border),
                  ),
                  child: ListView.builder(
                    itemCount: c.terminalLog.length,
                    itemBuilder: (_, idx) {
                      final entry = c.terminalLog[idx];
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: Text(
                          '> ${entry.command}\n  ${entry.response}',
                          style: TextStyle(
                            fontFamily: 'monospace',
                            fontSize: 11,
                            color: entry.isError
                                ? AutomotiveColors.accentRed
                                : AutomotiveColors.accentGreen,
                          ),
                        ),
                      );
                    },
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

class _ThresholdSlider extends StatelessWidget {
  final String label;
  final double value;
  final double min;
  final double max;
  final String unit;
  final int decimals;
  final ValueChanged<double> onChanged;

  const _ThresholdSlider({
    required this.label,
    required this.value,
    required this.min,
    required this.max,
    required this.unit,
    required this.onChanged,
    this.decimals = 0,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(label, style: const TextStyle(fontSize: 12.5)),
            Text(
              '${value.toStringAsFixed(decimals)} $unit',
              style: const TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: 12.5,
                color: AutomotiveColors.accentCyan,
              ),
            ),
          ],
        ),
        Slider(
          value: value.clamp(min, max),
          min: min,
          max: max,
          onChanged: onChanged,
        ),
      ],
    );
  }
}
