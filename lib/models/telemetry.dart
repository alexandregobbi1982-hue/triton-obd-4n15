enum AdapterType {
  elm327,
  autocomCdp,
}

enum ConnectionStateMode {
  disconnected,
  connecting,
  initializing,
  connected,
  simulating,
  error,
}

enum AlertSeverity {
  warning,
  critical,
}

class BtDevice {
  final String name;
  final String address;
  final bool isElmLike;

  const BtDevice({
    required this.name,
    required this.address,
    required this.isElmLike,
  });

  factory BtDevice.fromMap(Map<dynamic, dynamic> map) {
    return BtDevice(
      name: (map['name'] ?? 'Dispositivo Bluetooth').toString(),
      address: (map['address'] ?? '').toString(),
      isElmLike: map['isElmLike'] == true,
    );
  }
}

class TcmPidProfile {
  final String id;
  final String name;
  final String header; // ex: 7E1 ou 7E0
  final String command; // ex: 2102 ou 2122
  final int byteIndex; // 0-indexed após cabeçalho de resposta (ex: 0=A, 1=B...)
  final double scale;
  final double offset;
  final String description;

  const TcmPidProfile({
    required this.id,
    required this.name,
    required this.header,
    required this.command,
    required this.byteIndex,
    required this.scale,
    required this.offset,
    required this.description,
  });

  static const List<TcmPidProfile> presets = [
    TcmPidProfile(
      id: 'tcm_7e1_2102',
      name: 'Triton TCM (7E1 / 2102)',
      header: '7E1',
      command: '2102',
      byteIndex: 0,
      scale: 1.0,
      offset: -40.0,
      description: 'Perfil padrão Mitsubishi Pajero / Triton (A - 40 °C)',
    ),
    TcmPidProfile(
      id: 'ecu_7e0_2122_a4',
      name: 'Triton MQ/MR (7E0 / 2122, A-4)',
      header: '7E0',
      command: '2122',
      byteIndex: 0,
      scale: 1.0,
      offset: -4.0,
      description: 'Alternativo MQ/MR Triton & Pajero Sport (A - 4 °C)',
    ),
    TcmPidProfile(
      id: 'ecu_7e0_2122_a40',
      name: 'Triton MQ/MR (7E0 / 2122, A-40)',
      header: '7E0',
      command: '2122',
      byteIndex: 0,
      scale: 1.0,
      offset: -40.0,
      description: 'Alternativo MQ/MR para firmware com offset -40',
    ),
    TcmPidProfile(
      id: 'tcm_7e1_2102_b',
      name: 'Triton TCM Byte B (7E1 / 2102)',
      header: '7E1',
      command: '2102',
      byteIndex: 1,
      scale: 1.0,
      offset: -40.0,
      description: 'Leitura no segundo byte de dados (B - 40 °C)',
    ),
  ];

  TcmPidProfile copyWith({
    String? header,
    String? command,
    int? byteIndex,
    double? scale,
    double? offset,
    String? name,
  }) {
    return TcmPidProfile(
      id: id,
      name: name ?? this.name,
      header: header ?? this.header,
      command: command ?? this.command,
      byteIndex: byteIndex ?? this.byteIndex,
      scale: scale ?? this.scale,
      offset: offset ?? this.offset,
      description: description,
    );
  }
}

class AlertThresholds {
  double atfWarningC;
  double atfCriticalC;
  double coolantWarningC;
  double coolantCriticalC;
  double voltageLowV;
  double boostWarningBar;
  bool soundEnabled;

  AlertThresholds({
    this.atfWarningC = 100.0,
    this.atfCriticalC = 115.0,
    this.coolantWarningC = 98.0,
    this.coolantCriticalC = 105.0,
    this.voltageLowV = 12.2,
    this.boostWarningBar = 1.65,
    this.soundEnabled = true,
  });
}

class ActiveAlert {
  final String key;
  final String title;
  final String message;
  final AlertSeverity severity;
  final DateTime timestamp;

  const ActiveAlert({
    required this.key,
    required this.title,
    required this.message,
    required this.severity,
    required this.timestamp,
  });
}

class DtcEntry {
  final String code;
  final bool isPending;
  final String title;
  final String description;
  final String tip;
  final bool isKnownTriton;

  const DtcEntry({
    required this.code,
    required this.isPending,
    required this.title,
    required this.description,
    required this.tip,
    required this.isKnownTriton,
  });
}

class TelemetrySnapshot {
  final DateTime timestamp;
  final double? rpm;
  final double? speedKmh;
  final double? coolantC;
  final double? intakeTempC;
  final double? mapKpa;
  final double? baroKpa;
  final double? railPressureBar;
  final double? egrPct;
  final double? voltageV;
  final double? throttlePct;
  final double? pedalPct;
  final double? mafGs;

  // Câmbio automático
  final double? atfTempC;
  final String atfSource; // 'TCM' | 'SIM' | '—'
  final String gearLabel; // 'P', 'N', '1', '2', '3', '4', '5', '—'
  final String gearSource; // 'TCM' | 'EST' | 'SIM' | '—'
  final bool? lockupEngaged;
  final String lockupSource; // 'TCM' | 'EST' | 'SIM' | '—'
  final double? rpmPerKmh;

  const TelemetrySnapshot({
    required this.timestamp,
    this.rpm,
    this.speedKmh,
    this.coolantC,
    this.intakeTempC,
    this.mapKpa,
    this.baroKpa,
    this.railPressureBar,
    this.egrPct,
    this.voltageV,
    this.throttlePct,
    this.pedalPct,
    this.mafGs,
    this.atfTempC,
    this.atfSource = '—',
    this.gearLabel = '—',
    this.gearSource = '—',
    this.lockupEngaged,
    this.lockupSource = '—',
    this.rpmPerKmh,
  });

  /// Pressão efetiva do turbo (Boost) em bar, descontando a pressão atmosférica.
  double? get boostBar {
    if (mapKpa == null) return null;
    final atm = baroKpa ?? 101.0;
    final diff = (mapKpa! - atm) / 100.0;
    return diff < 0 ? 0.0 : diff;
  }

  double? get boostPsi => boostBar == null ? null : boostBar! * 14.5038;

  static TelemetrySnapshot empty() => TelemetrySnapshot(timestamp: DateTime.now());

  String toCsvRow() {
    String f(double? v, [int dec = 1]) => v == null ? '' : v.toStringAsFixed(dec);
    return [
      timestamp.toIso8601String(),
      f(rpm, 0),
      f(speedKmh, 0),
      f(boostBar, 2),
      f(mapKpa, 0),
      f(railPressureBar, 0),
      f(coolantC, 1),
      f(intakeTempC, 1),
      f(egrPct, 1),
      f(voltageV, 2),
      f(throttlePct, 1),
      f(atfTempC, 1),
      atfSource,
      gearLabel,
      gearSource,
      lockupEngaged == null ? '' : (lockupEngaged! ? 'LOCK' : 'SLIP'),
      f(mafGs, 1),
    ].join(',');
  }

  static const String csvHeader =
      'timestamp,rpm,vel_kmh,boost_bar,map_kpa,rail_bar,arrefecimento_c,admissao_c,egr_pct,bateria_v,tps_pct,atf_c,atf_fonte,marcha,marcha_fonte,lockup,maf_gs';
}

class TerminalEntry {
  final DateTime timestamp;
  final String command;
  final String response;
  final bool isError;

  const TerminalEntry({
    required this.timestamp,
    required this.command,
    required this.response,
    this.isError = false,
  });
}
