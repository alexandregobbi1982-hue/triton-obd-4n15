import '../models/telemetry.dart';

/// Utilitário puro de parsing para respostas do ELM327 (Mode 01, 03, 07, 21 e ATRV).
class ObdParser {
  static final RegExp _hexByteRe = RegExp(r'^[0-9A-F]{2}$');

  /// Remove espaços, ecos, prompts `>`, retornos de carro e linhas de ruído.
  static String normalize(String raw) {
    return raw
        .toUpperCase()
        .replaceAll('>', '')
        .replaceAll('\r', '\n')
        .split('\n')
        .map((line) => line.trim())
        .where((line) => line.isNotEmpty)
        .join(' ')
        .trim();
  }

  static bool isErrorResponse(String raw) {
    final norm = normalize(raw);
    return norm.isEmpty ||
        norm.contains('NO DATA') ||
        norm.contains('UNABLE TO CONNECT') ||
        norm.contains('BUS INIT') && norm.contains('ERROR') ||
        norm.contains('CAN ERROR') ||
        norm.contains('STOPPED') ||
        norm.contains('ERROR') ||
        norm == '?';
  }

  /// Extrai bytes em hexadecimal contínuos ou separados por espaço.
  static List<int> extractHexBytes(String raw) {
    final cleaned = raw
        .toUpperCase()
        .replaceAll('>', '')
        .replaceAll('SEARCHING...', '')
        .replaceAll('BUS INIT...', '');

    final lines = cleaned
        .split(RegExp(r'[\r\n]+'))
        .map((l) => l.trim())
        .where((l) => l.isNotEmpty)
        .toList();

    final result = <int>[];
    for (final line in lines) {
      // Remove prefixo de linha ISO-TP multi-frame (ex: "0:", "1:")
      final withoutIdx = line.replaceFirst(RegExp(r'^[0-9A-F]:\s*'), '');
      final compact = withoutIdx.replaceAll(' ', '');
      if (compact.isEmpty) continue;
      if (!RegExp(r'^[0-9A-F]+$').hasMatch(compact)) continue;
      // Ignora contagem de bytes do primeiro quadro ISO-TP quando for linha única (ex: "00C")
      if (compact.length == 3) continue;

      for (var i = 0; i + 1 < compact.length; i += 2) {
        final pair = compact.substring(i, i + 2);
        if (_hexByteRe.hasMatch(pair)) {
          result.add(int.parse(pair, radix: 16));
        }
      }
    }
    return result;
  }

  /// Encontra os bytes de payload após o cabeçalho de resposta `41 <PID>`.
  static List<int>? extractMode01Payload(String raw, int pid) {
    if (isErrorResponse(raw)) return null;
    final bytes = extractHexBytes(raw);
    for (var i = 0; i + 1 < bytes.length; i++) {
      if (bytes[i] == 0x41 && bytes[i + 1] == pid) {
        return bytes.sublist(i + 2);
      }
    }
    return null;
  }

  /// Encontra os bytes de payload após o cabeçalho de resposta `61 <PID>` (Mode 21).
  static List<int>? extractMode21Payload(String raw, int pid) {
    if (isErrorResponse(raw)) return null;
    final bytes = extractHexBytes(raw);
    for (var i = 0; i + 1 < bytes.length; i++) {
      if (bytes[i] == 0x61 && bytes[i + 1] == pid) {
        return bytes.sublist(i + 2);
      }
    }
    return null;
  }

  /// Avalia comando Mode 21 com perfil configurável (ex: 7E1 / 2102 -> byte A - 40).
  static double? parseTcmTemp(String raw, TcmPidProfile profile) {
    final cmd = profile.command.replaceAll(' ', '').toUpperCase();
    if (cmd.length < 4 || !cmd.startsWith('21')) return null;
    final pid = int.tryParse(cmd.substring(2, 4), radix: 16);
    if (pid == null) return null;

    final payload = extractMode21Payload(raw, pid);
    if (payload == null || profile.byteIndex >= payload.length) return null;
    final rawByte = payload[profile.byteIndex];
    final temp = rawByte * profile.scale + profile.offset;
    // Filtra leituras claramente fora de faixa física (-40 a 180 °C)
    if (temp < -40 || temp > 180) return null;
    return temp;
  }

  static double? parseRpm(String raw) {
    final p = extractMode01Payload(raw, 0x0C);
    if (p == null || p.length < 2) return null;
    return ((p[0] * 256) + p[1]) / 4.0;
  }

  static double? parseSpeedKmh(String raw) {
    final p = extractMode01Payload(raw, 0x0D);
    if (p == null || p.isEmpty) return null;
    return p[0].toDouble();
  }

  static double? parseCoolantC(String raw) {
    final p = extractMode01Payload(raw, 0x05);
    if (p == null || p.isEmpty) return null;
    return p[0] - 40.0;
  }

  static double? parseIntakeTempC(String raw) {
    final p = extractMode01Payload(raw, 0x0F);
    if (p == null || p.isEmpty) return null;
    return p[0] - 40.0;
  }

  static double? parseMapKpa(String raw) {
    final p = extractMode01Payload(raw, 0x0B);
    if (p == null || p.isEmpty) return null;
    return p[0].toDouble();
  }

  static double? parseBaroKpa(String raw) {
    final p = extractMode01Payload(raw, 0x33);
    if (p == null || p.isEmpty) return null;
    return p[0].toDouble();
  }

  static double? parseMafGs(String raw) {
    final p = extractMode01Payload(raw, 0x10);
    if (p == null || p.length < 2) return null;
    return ((p[0] * 256) + p[1]) / 100.0;
  }

  static double? parseThrottlePct(String raw) {
    final p = extractMode01Payload(raw, 0x11);
    if (p == null || p.isEmpty) return null;
    return (p[0] * 100.0) / 255.0;
  }

  static double? parsePedalPct(String raw) {
    final p = extractMode01Payload(raw, 0x49);
    if (p == null || p.isEmpty) return null;
    return (p[0] * 100.0) / 255.0;
  }

  static double? parseEgrPct(String raw) {
    final p = extractMode01Payload(raw, 0x2C);
    if (p == null || p.isEmpty) return null;
    return (p[0] * 100.0) / 255.0;
  }

  /// PID 01 23: Fuel Rail Gauge Pressure (diesel).
  /// Fórmula SAE: ((A * 256) + B) * 10 kPa  -> dividir por 100 para bar.
  static double? parseRailPressureBar(String raw) {
    final p = extractMode01Payload(raw, 0x23);
    if (p == null || p.length < 2) return null;
    final kpa = ((p[0] * 256) + p[1]) * 10.0;
    return kpa / 100.0;
  }

  /// PID 01 42: Control module voltage (V).
  static double? parseModuleVoltage(String raw) {
    final p = extractMode01Payload(raw, 0x42);
    if (p == null || p.length < 2) return null;
    return ((p[0] * 256) + p[1]) / 1000.0;
  }

  /// Resposta do comando `ATRV` (ex: "13.8V").
  static double? parseAtrv(String raw) {
    final match = RegExp(r'(\d{1,2}\.\d{1,2})\s*V?', caseSensitive: false).firstMatch(raw);
    if (match == null) return null;
    return double.tryParse(match.group(1)!);
  }

  /// Decodifica códigos DTC retornados por Mode 03 (0x43) ou Mode 07 (0x47).
  static List<String> parseDtcs(String raw, {required int responseHeaderByte}) {
    if (isErrorResponse(raw)) return [];
    final bytes = extractHexBytes(raw);
    final codes = <String>{};

    var i = 0;
    while (i < bytes.length) {
      if (bytes[i] == responseHeaderByte) {
        i++;
        // No CAN (ISO 15765-4), o byte logo após 43/47 é a quantidade de DTCs.
        if (i < bytes.length) {
          final maybeCount = bytes[i];
          if ((bytes.length - (i + 1)) % 2 == 0 && maybeCount <= 12) {
            i++;
          }
        }
        while (i + 1 < bytes.length) {
          final b1 = bytes[i];
          final b2 = bytes[i + 1];
          i += 2;
          if (b1 == 0 && b2 == 0) continue;
          codes.add(_decodeDtcPair(b1, b2));
        }
      } else {
        i++;
      }
    }
    return codes.toList();
  }

  static String _decodeDtcPair(int b1, int b2) {
    const letters = ['P', 'C', 'B', 'U'];
    final firstChar = letters[(b1 & 0xC0) >> 6];
    final d1 = ((b1 & 0x30) >> 4).toString();
    final d2 = (b1 & 0x0F).toRadixString(16).toUpperCase();
    final d34 = b2.toRadixString(16).padLeft(2, '0').toUpperCase();
    return '$firstChar$d1$d2$d34';
  }

  /// Estimativa inteligente de marcha para câmbio automático da
  /// L200 Triton 2.4 2019 (relações aproximadas RPM / km/h em 5 marchas).
  static (String gear, double? ratio) estimateGear(double? rpm, double? speedKmh) {
    if (rpm == null || speedKmh == null) return ('—', null);
    if (speedKmh < 3.0) {
      return (rpm < 950 ? 'P/N' : '1', null);
    }
    final ratio = rpm / speedKmh;
    // Referências típicas L200 Triton 2.4 4N15 AT (pneu original 265/60R18):
    // 1ª ~ 90-130+, 2ª ~ 52-75, 3ª ~ 36-50, 4ª ~ 25-35, 5ª ~ 16-24
    if (ratio >= 82) return ('1', ratio);
    if (ratio >= 51) return ('2', ratio);
    if (ratio >= 35) return ('3', ratio);
    if (ratio >= 24.5) return ('4', ratio);
    if (ratio >= 13) return ('5', ratio);
    return ('5', ratio);
  }

  /// Detecta acoplamento provável do conversor de torque (Lock-up)
  /// com base na estabilidade da relação RPM/velocidade em 3ª, 4ª ou 5ª.
  static bool estimateLockup({
    required double? speedKmh,
    required String gearLabel,
    required List<double> recentRatios,
  }) {
    if (speedKmh == null || speedKmh < 48) return false;
    if (gearLabel != '3' && gearLabel != '4' && gearLabel != '5') return false;
    if (recentRatios.length < 4) return false;
    final minR = recentRatios.reduce((a, b) => a < b ? a : b);
    final maxR = recentRatios.reduce((a, b) => a > b ? a : b);
    return (maxR - minR) < 1.35;
  }
}
