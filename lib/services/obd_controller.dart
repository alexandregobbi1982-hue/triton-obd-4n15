import 'dart:async';
import 'dart:math';
import 'package:flutter/foundation.dart';
import '../data/triton_dtcs.dart';
import '../models/telemetry.dart';
import 'cdp_protocol.dart';
import 'elm_bridge.dart';
import 'obd_parser.dart';

class ObdController extends ChangeNotifier {
  final ElmBridge _bridge = ElmBridge();

  AdapterType adapterType = AdapterType.elm327;
  ConnectionStateMode state = ConnectionStateMode.disconnected;
  String statusMessage = 'Desconectado — toque para conectar ao scanner';
  String adapterVersion = '—';
  String protocolInfo = '—';
  BtDevice? connectedDevice;
  List<BtDevice> pairedDevices = [];

  TelemetrySnapshot snapshot = TelemetrySnapshot.empty();
  final List<double> atfHistory = [];
  final List<double> boostHistory = [];
  final List<double> rpmHistory = [];
  final List<double> railHistory = [];
  final List<double> _recentRatios = [];

  // Diagnóstico DTC
  List<DtcEntry> dtcs = [];
  bool isReadingDtcs = false;
  bool isClearingDtcs = false;
  String dtcStatusMessage = 'Nenhuma leitura realizada ainda.';

  // Alertas
  final AlertThresholds thresholds = AlertThresholds();
  List<ActiveAlert> activeAlerts = [];
  final Map<String, DateTime> _lastAlertBeep = {};

  // Perfil TCM / Câmbio Automático
  TcmPidProfile activeTcmProfile = TcmPidProfile.presets.first;
  String lastRawTcmResponse = '—';
  bool keepScreenOn = true;

  // Log de viagem CSV
  bool isRecording = false;
  final List<TelemetrySnapshot> tripRows = [];
  DateTime? tripStartTime;
  double? maxAtfInTrip;
  double? maxBoostInTrip;
  double? maxCoolantInTrip;
  double? maxSpeedInTrip;
  String? lastSavedCsvPath;

  // Terminal raw ELM327
  final List<TerminalEntry> terminalLog = [];
  bool isSendingManual = false;

  // Estado interno
  bool _polling = false;
  bool _stopRequested = false;
  Timer? _simTimer;
  double _simTime = 0;
  bool _simHeatSpike = false;
  int _cycleCount = 0;
  double? _cachedBaroKpa = 101.0;

  bool get isConnected =>
      state == ConnectionStateMode.connected ||
      state == ConnectionStateMode.simulating;

  bool get isSimulating => state == ConnectionStateMode.simulating;

  Future<void> refreshPairedDevices() async {
    try {
      final hasPerm = await _bridge.hasPermissions();
      if (!hasPerm) {
        final granted = await _bridge.requestPermissions();
        if (!granted) {
          statusMessage = 'Permissão Bluetooth negada. Ative nas configurações.';
          notifyListeners();
          return;
        }
      }
      final enabled = await _bridge.isBluetoothEnabled();
      if (!enabled) {
        statusMessage = 'Ligue o Bluetooth do celular para listar o ELM327.';
        pairedDevices = [];
        notifyListeners();
        return;
      }
      pairedDevices = await _bridge.getPairedDevices();
      if (pairedDevices.isEmpty) {
        statusMessage = 'Nenhum dispositivo Bluetooth pareado. Pareie o ELM327 (senha 1234 ou 0000).';
      } else {
        statusMessage = '${pairedDevices.length} dispositivo(s) pareado(s) encontrado(s).';
      }
    } catch (e) {
      statusMessage = 'Erro ao listar dispositivos: $e';
    }
    notifyListeners();
  }

  String get _cmdTerminator => adapterType == AdapterType.autocomCdp ? '\r' : '>';

  void setAdapterType(AdapterType type) {
    if (adapterType == type) return;
    adapterType = type;
    if (state == ConnectionStateMode.disconnected) {
      statusMessage = type == AdapterType.autocomCdp
          ? 'Modo Autocom CDP+ / DS150E (experimental, somente leitura)'
          : 'Modo ELM327 (Bluetooth Clássico SPP)';
    }
    notifyListeners();
  }

  Future<void> connectToDevice(BtDevice device) async {
    await disconnect();
    connectedDevice = device;
    state = ConnectionStateMode.connecting;
    statusMessage = 'Conectando em ${device.name}...';
    notifyListeners();

    try {
      await _bridge.connect(device.address);
      state = ConnectionStateMode.initializing;
      statusMessage = adapterType == AdapterType.autocomCdp
          ? 'Inicializando Autocom CDP+ / DS150E (somente leitura)...'
          : 'Inicializando ELM327 para L200 Triton 4N15...';
      notifyListeners();

      await _bridge.setKeepScreenOn(keepScreenOn);
      if (adapterType == AdapterType.autocomCdp) {
        await _initializeCdp();
      } else {
        await _initializeElm327();
      }

      state = ConnectionStateMode.connected;
      statusMessage = 'Conectado a ${device.name} ($protocolInfo)';
      notifyListeners();

      if (adapterType == AdapterType.autocomCdp) {
        _startCdpPolling();
      } else {
        _startRealPolling();
      }
    } catch (e) {
      state = ConnectionStateMode.error;
      statusMessage = 'Falha ao conectar: ${e.toString().replaceFirst("PlatformException(", "").replaceAll(")", "")}';
      notifyListeners();
    }
  }

  Future<void> _initializeCdp() async {
    final nameRes = await _execLogged(CdpProtocol.cmdName, timeoutMs: 2000);
    final fwRes = await _execLogged(CdpProtocol.cmdFirmware, timeoutMs: 2000);
    await _execLogged(CdpProtocol.cmdSerial, timeoutMs: 2000);
    final voltRes = await _execLogged(CdpProtocol.cmdVoltage, timeoutMs: 2000);

    final devName = CdpProtocol.parseSimpleValue(nameRes) ?? 'CDP+/DS150E';
    final fw = CdpProtocol.parseSimpleValue(fwRes) ?? '?';
    adapterVersion = '$devName (FW $fw)';

    final volt = CdpProtocol.parseVoltage(voltRes);
    if (volt != null) {
      _updateSnapshot(TelemetrySnapshot(timestamp: DateTime.now(), voltageV: volt));
    }

    // Sequência confirmada em smooker/obd (TEST_RUN.md): *607 obrigatório antes de *668
    await _execLogged(CdpProtocol.cmdCloseSession, timeoutMs: 2000);
    final canRes = await _execLogged(CdpProtocol.cmdCanConfigObd2, timeoutMs: 6000);
    final partAscii = CdpProtocol.decodeAsciiBytesIfApplicable(canRes);
    protocolInfo = partAscii.isNotEmpty ? 'CDP+ CAN 500k ($partAscii)' : 'CDP+ CAN 500k (7E0/7E8)';
  }

  Future<void> _startCdpPolling() async {
    if (_polling) return;
    _polling = true;
    _stopRequested = false;

    while (!_stopRequested && state == ConnectionStateMode.connected) {
      try {
        _cycleCount++;
        final voltRes = await _bridge.sendCommand(
          CdpProtocol.cmdVoltage,
          timeoutMs: 1200,
          terminator: '\r',
        );
        final voltage = CdpProtocol.parseVoltage(voltRes) ?? snapshot.voltageV;

        double? coolant = snapshot.coolantC;
        double? intake = snapshot.intakeTempC;
        double? rpm = snapshot.rpm;
        double? throttle = snapshot.throttlePct;

        // Índices observados no Mitsubishi 4N13 em smooker/obd (TEST_RUN.md)
        final p02Res = await _bridge.sendCommand(
          CdpProtocol.cmdReadParam(0x02),
          timeoutMs: 1500,
          terminator: '\r',
        );
        final p02 = CdpProtocol.parseParamResponse(p02Res);
        if (p02 != null && p02.bytes.length >= 3) {
          coolant = p02.bytes[1] - 40.0;
          intake = p02.bytes[2] - 40.0;
        }

        final p03Res = await _bridge.sendCommand(
          CdpProtocol.cmdReadParam(0x03),
          timeoutMs: 1500,
          terminator: '\r',
        );
        final p03 = CdpProtocol.parseParamResponse(p03Res);
        if (p03 != null && p03.bytes.length >= 2) {
          rpm = ((p03.bytes[0] * 256) + p03.bytes[1]).toDouble();
        }

        if (_cycleCount % 2 == 0) {
          final p04Res = await _bridge.sendCommand(
            CdpProtocol.cmdReadParam(0x04),
            timeoutMs: 1500,
            terminator: '\r',
          );
          final p04 = CdpProtocol.parseParamResponse(p04Res);
          if (p04 != null && p04.bytes.length >= 3) {
            throttle = p04.bytes[2].toDouble().clamp(0, 100);
          }
        }

        _updateSnapshot(
          TelemetrySnapshot(
            timestamp: DateTime.now(),
            rpm: rpm,
            coolantC: coolant,
            intakeTempC: intake,
            voltageV: voltage,
            throttlePct: throttle,
            atfSource: '—',
            gearLabel: '—',
            gearSource: '—',
          ),
        );
      } catch (e) {
        statusMessage = 'Perda de conexão com CDP+/DS150E: $e';
        state = ConnectionStateMode.error;
        notifyListeners();
        break;
      }

      await Future.delayed(const Duration(milliseconds: 350));
    }

    _polling = false;
  }

  Future<void> _initializeElm327() async {
    final initRes = await _execLogged('ATZ', timeoutMs: 3000);
    final verMatch = RegExp(r'ELM327\s*v?[\d.]+', caseSensitive: false).firstMatch(initRes);
    adapterVersion = verMatch?.group(0) ?? 'ELM327 compatível';

    await _execLogged('ATE0'); // Echo off
    await _execLogged('ATL0'); // Linefeeds off
    await _execLogged('ATS0'); // Spaces off (mais rápido)
    await _execLogged('ATH0'); // Headers off
    await _execLogged('ATAT1'); // Adaptive timing normal
    await _execLogged('ATST64'); // Timeout ~400ms

    // L200 Triton 2.4 2019 (4N15) usa ISO 15765-4 CAN 11-bit 500kbps (ATSP6)
    await _execLogged('ATSP6');
    var testRpm = await _execLogged('0100', timeoutMs: 3000);
    if (ObdParser.isErrorResponse(testRpm)) {
      await _execLogged('ATSP0'); // Auto protocol fallback
      testRpm = await _execLogged('0100', timeoutMs: 4000);
    }

    final dp = await _execLogged('ATDP');
    protocolInfo = ObdParser.normalize(dp).replaceAll('AUTO,', '').trim();
    if (protocolInfo.isEmpty) protocolInfo = 'CAN 11-bit 500k';

    final baroRes = await _execLogged('0133');
    _cachedBaroKpa = ObdParser.parseBaroKpa(baroRes) ?? 101.0;
  }

  Future<String> _execLogged(String cmd, {int timeoutMs = 1500}) async {
    try {
      final res = await _bridge.sendCommand(
        cmd,
        timeoutMs: timeoutMs,
        terminator: _cmdTerminator,
      );
      final normalized = adapterType == AdapterType.autocomCdp
          ? CdpProtocol.normalize(res)
          : ObdParser.normalize(res);
      final isErr = adapterType == AdapterType.autocomCdp
          ? CdpProtocol.isEmptyOrError(res)
          : ObdParser.isErrorResponse(res);
      _appendTerminal(cmd, normalized, isError: isErr);
      return res;
    } catch (e) {
      _appendTerminal(cmd, e.toString(), isError: true);
      rethrow;
    }
  }

  void _appendTerminal(String cmd, String resp, {bool isError = false}) {
    terminalLog.insert(
      0,
      TerminalEntry(
        timestamp: DateTime.now(),
        command: cmd,
        response: resp.isEmpty ? '(sem resposta)' : resp,
        isError: isError,
      ),
    );
    if (terminalLog.length > 80) {
      terminalLog.removeLast();
    }
  }

  Future<void> _startRealPolling() async {
    if (_polling) return;
    _polling = true;
    _stopRequested = false;

    while (!_stopRequested && state == ConnectionStateMode.connected) {
      try {
        _cycleCount++;

        final rpmRes = await _bridge.sendCommand('010C', timeoutMs: 900);
        final speedRes = await _bridge.sendCommand('010D', timeoutMs: 900);
        final mapRes = await _bridge.sendCommand('010B', timeoutMs: 900);
        final railRes = await _bridge.sendCommand('0123', timeoutMs: 900);
        final coolantRes = await _bridge.sendCommand('0105', timeoutMs: 900);
        final intakeRes = await _bridge.sendCommand('010F', timeoutMs: 900);

        double? egr = snapshot.egrPct;
        double? throttle = snapshot.throttlePct;
        double? pedal = snapshot.pedalPct;
        double? maf = snapshot.mafGs;
        double? voltage = snapshot.voltageV;

        if (_cycleCount % 2 == 0) {
          final egrRes = await _bridge.sendCommand('012C', timeoutMs: 900);
          final tpsRes = await _bridge.sendCommand('0111', timeoutMs: 900);
          final mafRes = await _bridge.sendCommand('0110', timeoutMs: 900);
          egr = ObdParser.parseEgrPct(egrRes) ?? egr;
          throttle = ObdParser.parseThrottlePct(tpsRes) ?? throttle;
          maf = ObdParser.parseMafGs(mafRes) ?? maf;
        }

        if (_cycleCount % 3 == 0) {
          final pedRes = await _bridge.sendCommand('0149', timeoutMs: 900);
          pedal = ObdParser.parsePedalPct(pedRes) ?? pedal;
          final vRes = await _bridge.sendCommand('0142', timeoutMs: 900);
          voltage = ObdParser.parseModuleVoltage(vRes);
          if (voltage == null) {
            final atrvRes = await _bridge.sendCommand('ATRV', timeoutMs: 900);
            voltage = ObdParser.parseAtrv(atrvRes) ?? snapshot.voltageV;
          }
        }

        // Leitura da temperatura ATF no módulo do câmbio (TCM) via Mode 21
        double? atfTemp = snapshot.atfTempC;
        String atfSource = snapshot.atfSource;
        if (_cycleCount % 4 == 1) {
          await _bridge.sendCommand('ATSH ${activeTcmProfile.header}', timeoutMs: 700);
          final tcmRaw = await _bridge.sendCommand(activeTcmProfile.command, timeoutMs: 1100);
          await _bridge.sendCommand('ATSH 7DF', timeoutMs: 700);
          lastRawTcmResponse = ObdParser.normalize(tcmRaw);
          final parsedAtf = ObdParser.parseTcmTemp(tcmRaw, activeTcmProfile);
          if (parsedAtf != null) {
            atfTemp = parsedAtf;
            atfSource = 'TCM';
          }
        }

        final rpm = ObdParser.parseRpm(rpmRes) ?? snapshot.rpm;
        final speed = ObdParser.parseSpeedKmh(speedRes) ?? snapshot.speedKmh;
        final mapKpa = ObdParser.parseMapKpa(mapRes) ?? snapshot.mapKpa;
        final railBar = ObdParser.parseRailPressureBar(railRes) ?? snapshot.railPressureBar;
        final coolantC = ObdParser.parseCoolantC(coolantRes) ?? snapshot.coolantC;
        final intakeC = ObdParser.parseIntakeTempC(intakeRes) ?? snapshot.intakeTempC;

        final (gear, ratio) = ObdParser.estimateGear(rpm, speed);
        if (ratio != null) {
          _recentRatios.add(ratio);
          if (_recentRatios.length > 6) _recentRatios.removeAt(0);
        } else {
          _recentRatios.clear();
        }
        final lockup = ObdParser.estimateLockup(
          speedKmh: speed,
          gearLabel: gear,
          recentRatios: _recentRatios,
        );

        _updateSnapshot(
          TelemetrySnapshot(
            timestamp: DateTime.now(),
            rpm: rpm,
            speedKmh: speed,
            coolantC: coolantC,
            intakeTempC: intakeC,
            mapKpa: mapKpa,
            baroKpa: _cachedBaroKpa,
            railPressureBar: railBar,
            egrPct: egr,
            voltageV: voltage,
            throttlePct: throttle,
            pedalPct: pedal,
            mafGs: maf,
            atfTempC: atfTemp,
            atfSource: atfSource,
            gearLabel: gear,
            gearSource: gear == '—' ? '—' : 'EST',
            lockupEngaged: gear == '—' ? null : lockup,
            lockupSource: gear == '—' ? '—' : 'EST',
            rpmPerKmh: ratio,
          ),
        );
      } catch (e) {
        statusMessage = 'Perda de conexão com ELM327: $e';
        state = ConnectionStateMode.error;
        notifyListeners();
        break;
      }

      await Future.delayed(const Duration(milliseconds: 120));
    }

    _polling = false;
  }

  /// Inicia o simulador realista da L200 Triton 2.4 Turbo Diesel 2019 (automática).
  void startSimulation() {
    disconnect();
    state = ConnectionStateMode.simulating;
    adapterVersion = 'SIMULADOR L200 4N15';
    protocolInfo = 'ISO 15765-4 CAN 11-bit (Simulado)';
    statusMessage = 'Modo demonstração — dados simulados em tempo real';
    _simTime = 0;
    _simHeatSpike = false;
    _bridge.setKeepScreenOn(keepScreenOn);
    notifyListeners();

    _simTimer = Timer.periodic(const Duration(milliseconds: 450), (_) {
      _simTime += 0.45;
      final cycle = _simTime % 60.0; // Ciclo urbano + rodovia de 60s

      double speed;
      String gear;
      bool lockup;
      double throttle;
      double boostBar;

      if (cycle < 10) {
        // Arranque 1ª -> 2ª
        speed = 5 + cycle * 3.8;
        gear = speed < 22 ? '1' : '2';
        lockup = false;
        throttle = 38 + 15 * sin(_simTime);
        boostBar = 0.55 + (speed / 60.0) * 0.55;
      } else if (cycle < 28) {
        // Aceleração rodovia 3ª -> 4ª -> 5ª
        speed = 43 + (cycle - 10) * 3.2;
        gear = speed < 62 ? '3' : (speed < 82 ? '4' : '5');
        lockup = speed >= 68;
        throttle = 48 + 18 * sin(_simTime * 0.8);
        boostBar = 0.92 + 0.42 * sin((cycle - 10) * 0.35).abs();
      } else if (cycle < 46) {
        // Cruzeiro 95–108 km/h em 5ª com lock-up acoplado
        speed = 98 + 8 * sin((cycle - 28) * 0.3);
        gear = '5';
        lockup = true;
        throttle = 28 + 8 * sin(_simTime * 0.5);
        boostBar = 0.65 + 0.25 * sin(_simTime * 0.4).abs();
      } else {
        // Redução para parada
        speed = max(0, 96 - (cycle - 46) * 7.2);
        gear = speed < 4
            ? 'P/N'
            : (speed < 20 ? '1' : (speed < 38 ? '2' : (speed < 60 ? '3' : '4')));
        lockup = false;
        throttle = speed < 4 ? 0 : 10;
        boostBar = speed < 4 ? 0.04 : 0.22;
      }

      final gearRatio = switch (gear) {
        '1' => 98.0,
        '2' => 60.0,
        '3' => 41.0,
        '4' => 28.5,
        '5' => 19.6,
        _ => 0.0,
      };
      final rpm = speed < 4
          ? 760 + 18 * sin(_simTime * 2)
          : (speed * gearRatio + (lockup ? 0 : 210 + 90 * sin(_simTime))).clamp(780, 3950).toDouble();

      final baro = 95.0; // ex: altitude interior SP/MG
      final mapKpa = baro + boostBar * 100.0;
      final railBar = 320 + throttle * 16.5 + (rpm / 4000.0) * 420;
      final egr = throttle > 55 ? 8.0 : (speed < 5 ? 38.0 : 24.0 + 10 * sin(_simTime * 0.4));
      final baseAtf = _simHeatSpike ? 117.5 : (84.0 + 8.5 * sin(_simTime * 0.08) + (lockup ? -2.0 : 4.0));
      final baseCoolant = _simHeatSpike ? 104.0 : (88.0 + 3.2 * sin(_simTime * 0.1));
      final voltage = 13.85 + 0.18 * sin(_simTime * 0.6);

      _updateSnapshot(
        TelemetrySnapshot(
          timestamp: DateTime.now(),
          rpm: rpm,
          speedKmh: speed,
          coolantC: baseCoolant,
          intakeTempC: 36.0 + boostBar * 14.0,
          mapKpa: mapKpa,
          baroKpa: baro,
          railPressureBar: railBar,
          egrPct: egr.clamp(0, 95),
          voltageV: voltage,
          throttlePct: throttle.clamp(0, 100),
          pedalPct: throttle.clamp(0, 100),
          mafGs: 14.0 + (rpm / 4000.0) * 95.0 + boostBar * 28.0,
          atfTempC: baseAtf,
          atfSource: 'SIM',
          gearLabel: gear,
          gearSource: 'SIM',
          lockupEngaged: speed < 4 ? false : lockup,
          lockupSource: 'SIM',
          rpmPerKmh: speed >= 3 ? rpm / speed : null,
        ),
      );
    });
  }

  void toggleSimHeatTest() {
    _simHeatSpike = !_simHeatSpike;
    notifyListeners();
  }

  void _updateSnapshot(TelemetrySnapshot next) {
    snapshot = next;
    if (next.atfTempC != null) _pushHistory(atfHistory, next.atfTempC!);
    if (next.boostBar != null) _pushHistory(boostHistory, next.boostBar!);
    if (next.rpm != null) _pushHistory(rpmHistory, next.rpm!);
    if (next.railPressureBar != null) _pushHistory(railHistory, next.railPressureBar!);

    if (isRecording) {
      tripRows.add(next);
      if (next.atfTempC != null) {
        maxAtfInTrip = max(maxAtfInTrip ?? -999, next.atfTempC!);
      }
      if (next.boostBar != null) {
        maxBoostInTrip = max(maxBoostInTrip ?? -999, next.boostBar!);
      }
      if (next.coolantC != null) {
        maxCoolantInTrip = max(maxCoolantInTrip ?? -999, next.coolantC!);
      }
      if (next.speedKmh != null) {
        maxSpeedInTrip = max(maxSpeedInTrip ?? -999, next.speedKmh!);
      }
    }

    _evaluateAlerts(next);
    notifyListeners();
  }

  void _pushHistory(List<double> list, double value) {
    list.add(value);
    if (list.length > 40) list.removeAt(0);
  }

  void _evaluateAlerts(TelemetrySnapshot s) {
    final now = DateTime.now();
    final found = <ActiveAlert>[];

    if (s.atfTempC != null) {
      if (s.atfTempC! >= thresholds.atfCriticalC) {
        found.add(ActiveAlert(
          key: 'atf_crit',
          title: 'ATF Crítico!',
          message: 'Câmbio a ${s.atfTempC!.toStringAsFixed(0)} °C — reduza carga imediatamente.',
          severity: AlertSeverity.critical,
          timestamp: now,
        ));
      } else if (s.atfTempC! >= thresholds.atfWarningC) {
        found.add(ActiveAlert(
          key: 'atf_warn',
          title: 'ATF Elevado',
          message: 'Óleo do câmbio a ${s.atfTempC!.toStringAsFixed(0)} °C.',
          severity: AlertSeverity.warning,
          timestamp: now,
        ));
      }
    }

    if (s.coolantC != null) {
      if (s.coolantC! >= thresholds.coolantCriticalC) {
        found.add(ActiveAlert(
          key: 'ect_crit',
          title: 'Motor Superaquecendo!',
          message: 'Arrefecimento a ${s.coolantC!.toStringAsFixed(0)} °C.',
          severity: AlertSeverity.critical,
          timestamp: now,
        ));
      } else if (s.coolantC! >= thresholds.coolantWarningC) {
        found.add(ActiveAlert(
          key: 'ect_warn',
          title: 'Arrefecimento Alto',
          message: 'Temperatura do motor em ${s.coolantC!.toStringAsFixed(0)} °C.',
          severity: AlertSeverity.warning,
          timestamp: now,
        ));
      }
    }

    if (s.voltageV != null && s.voltageV! < thresholds.voltageLowV) {
      found.add(ActiveAlert(
        key: 'volt_low',
        title: 'Bateria / Alternador Baixo',
        message: 'Tensão em ${s.voltageV!.toStringAsFixed(1)} V.',
        severity: AlertSeverity.warning,
        timestamp: now,
      ));
    }

    if (s.boostBar != null && s.boostBar! >= thresholds.boostWarningBar) {
      found.add(ActiveAlert(
        key: 'boost_high',
        title: 'Pico de Turbo',
        message: 'Boost atingiu ${s.boostBar!.toStringAsFixed(2)} bar.',
        severity: AlertSeverity.warning,
        timestamp: now,
      ));
    }

    activeAlerts = found;

    if (thresholds.soundEnabled && found.isNotEmpty) {
      final highest = found.any((a) => a.severity == AlertSeverity.critical)
          ? AlertSeverity.critical
          : AlertSeverity.warning;
      final key = highest == AlertSeverity.critical ? 'crit' : 'warn';
      final last = _lastAlertBeep[key];
      final cooldown = highest == AlertSeverity.critical ? 8 : 18;
      if (last == null || now.difference(last).inSeconds >= cooldown) {
        _lastAlertBeep[key] = now;
        _bridge.playAlertTone(highest);
      }
    }
  }

  Future<void> readDtcs() async {
    if (!isConnected) {
      dtcStatusMessage = 'Conecte ao ELM327 ou ative o modo Simulação primeiro.';
      notifyListeners();
      return;
    }
    isReadingDtcs = true;
    dtcStatusMessage = 'Lendo códigos confirmados (03) e pendentes (07)...';
    notifyListeners();

    try {
      if (isSimulating) {
        await Future.delayed(const Duration(milliseconds: 700));
        dtcs = [
          TritonDtcDatabase.lookup('P0299'),
          TritonDtcDatabase.lookup('P0401', isPending: true),
          TritonDtcDatabase.lookup('P0741'),
        ];
        dtcStatusMessage = '3 código(s) simulados carregados para demonstração.';
      } else if (adapterType == AdapterType.autocomCdp) {
        final wasPolling = _polling;
        _stopRequested = true;
        await Future.delayed(const Duration(milliseconds: 220));

        final res = await _execLogged(CdpProtocol.cmdReadDtcs, timeoutMs: 3500);
        final count = CdpProtocol.parseDtcCount(res);
        dtcs = [];
        dtcStatusMessage = count == null
            ? 'Resposta bruta CDP+: ${CdpProtocol.normalize(res)} (veja no Terminal Raw).'
            : (count == 0
                ? 'ECU respondeu *88 0 — nenhuma falha ativa.'
                : 'ECU reportou $count código(s) ativo(s): ${CdpProtocol.normalize(res)}');

        if (wasPolling && state == ConnectionStateMode.connected) {
          _startCdpPolling();
        }
      } else {
        final wasPolling = _polling;
        _stopRequested = true;
        await Future.delayed(const Duration(milliseconds: 220));

        await _bridge.sendCommand('ATSH 7DF', timeoutMs: 700);
        final res03 = await _execLogged('03', timeoutMs: 2500);
        final res07 = await _execLogged('07', timeoutMs: 2500);

        final confirmed = ObdParser.parseDtcs(res03, responseHeaderByte: 0x43);
        final pending = ObdParser.parseDtcs(res07, responseHeaderByte: 0x47);

        dtcs = [
          ...confirmed.map((c) => TritonDtcDatabase.lookup(c, isPending: false)),
          ...pending
              .where((c) => !confirmed.contains(c))
              .map((c) => TritonDtcDatabase.lookup(c, isPending: true)),
        ];
        dtcStatusMessage = dtcs.isEmpty
            ? 'Nenhuma falha encontrada na ECU.'
            : '${dtcs.length} código(s) encontrado(s).';

        if (wasPolling && state == ConnectionStateMode.connected) {
          _startRealPolling();
        }
      }
    } catch (e) {
      dtcStatusMessage = 'Erro ao ler códigos DTC: $e';
    } finally {
      isReadingDtcs = false;
      notifyListeners();
    }
  }

  Future<bool> clearDtcs() async {
    if (!isConnected) return false;
    if (adapterType == AdapterType.autocomCdp && !isSimulating) {
      dtcStatusMessage =
          'Apagar falhas está desabilitado no modo CDP+/DS150E experimental (somente leitura por segurança).';
      notifyListeners();
      return false;
    }
    isClearingDtcs = true;
    dtcStatusMessage = 'Apagando códigos de falha (Mode 04)...';
    notifyListeners();

    try {
      if (isSimulating) {
        await Future.delayed(const Duration(milliseconds: 600));
        dtcs = [];
        dtcStatusMessage = 'Falhas simuladas apagadas com sucesso.';
        return true;
      }

      _stopRequested = true;
      await Future.delayed(const Duration(milliseconds: 220));
      await _bridge.sendCommand('ATSH 7DF', timeoutMs: 700);
      await _execLogged('04', timeoutMs: 3000);
      dtcs = [];
      dtcStatusMessage = 'Comando 04 enviado! Luz de injeção e falhas apagadas.';
      if (state == ConnectionStateMode.connected) {
        _startRealPolling();
      }
      return true;
    } catch (e) {
      dtcStatusMessage = 'Falha ao apagar DTCs: $e';
      return false;
    } finally {
      isClearingDtcs = false;
      notifyListeners();
    }
  }

  void selectTcmProfile(TcmPidProfile profile) {
    activeTcmProfile = profile;
    notifyListeners();
  }

  void setKeepScreenOn(bool enabled) {
    keepScreenOn = enabled;
    _bridge.setKeepScreenOn(enabled);
    notifyListeners();
  }

  void toggleRecording() {
    if (isRecording) {
      isRecording = false;
    } else {
      tripRows.clear();
      tripStartTime = DateTime.now();
      maxAtfInTrip = null;
      maxBoostInTrip = null;
      maxCoolantInTrip = null;
      maxSpeedInTrip = null;
      lastSavedCsvPath = null;
      isRecording = true;
    }
    notifyListeners();
  }

  Future<String?> exportTripCsv({bool share = true}) async {
    if (tripRows.isEmpty) return null;
    final now = DateTime.now();
    String pad(int n) => n.toString().padLeft(2, '0');
    final fileName =
        'triton_4n15_${now.year}${pad(now.month)}${pad(now.day)}_${pad(now.hour)}${pad(now.minute)}.csv';

    final buffer = StringBuffer()..writeln(TelemetrySnapshot.csvHeader);
    for (final row in tripRows) {
      buffer.writeln(row.toCsvRow());
    }

    final savedPath = await _bridge.saveCsv(
      fileName: fileName,
      content: buffer.toString(),
      share: share,
    );
    lastSavedCsvPath = savedPath;
    notifyListeners();
    return savedPath;
  }

  Future<void> sendManualCommand(String rawCmd) async {
    final cmd = rawCmd.trim().toUpperCase();
    if (cmd.isEmpty) return;

    if (adapterType == AdapterType.autocomCdp &&
        CdpProtocol.isPotentiallyUnsafeCommand(cmd)) {
      _appendTerminal(
        cmd,
        'BLOQUEADO: comando de escrita/relé não permitido no modo seguro.',
        isError: true,
      );
      notifyListeners();
      return;
    }

    isSendingManual = true;
    notifyListeners();

    try {
      if (isSimulating) {
        final mock = adapterType == AdapterType.autocomCdp
            ? switch (cmd) {
                '*20A' => '*CDP+ (SIMULADO)',
                '*201' => '*1622 (SIMULADO)',
                '*200' => '*100251 (SIMULADO)',
                '*203' => '*0 1385 (SIMULADO)',
                '*607' => '*0 (SESSÃO FECHADA)',
                _ => '*97 02 00 80 4C 00 (SIMULADO)',
              }
            : (cmd == 'ATRV'
                ? '13.9V'
                : (cmd == '2102' ? '61 02 7E 14 00 00' : 'OK (SIMULADO)'));
        _appendTerminal(cmd, mock);
      } else if (state == ConnectionStateMode.connected) {
        _stopRequested = true;
        await Future.delayed(const Duration(milliseconds: 220));
        await _execLogged(cmd, timeoutMs: 2500);
        if (state == ConnectionStateMode.connected) {
          if (adapterType == AdapterType.autocomCdp) {
            _startCdpPolling();
          } else {
            _startRealPolling();
          }
        }
      } else {
        _appendTerminal(cmd, 'Adaptador não conectado.', isError: true);
      }
    } catch (e) {
      _appendTerminal(cmd, e.toString(), isError: true);
    } finally {
      isSendingManual = false;
      notifyListeners();
    }
  }

  Future<void> disconnect() async {
    _stopRequested = true;
    _simTimer?.cancel();
    _simTimer = null;
    if (adapterType == AdapterType.autocomCdp &&
        state == ConnectionStateMode.connected) {
      try {
        await _bridge.sendCommand(
          CdpProtocol.cmdCloseSession,
          timeoutMs: 800,
          terminator: '\r',
        );
      } catch (_) {}
    }
    await _bridge.disconnect();
    state = ConnectionStateMode.disconnected;
    activeAlerts = [];
    statusMessage = 'Desconectado';
    notifyListeners();
  }

  @override
  void dispose() {
    _stopRequested = true;
    _simTimer?.cancel();
    _bridge.disconnect();
    super.dispose();
  }
}
