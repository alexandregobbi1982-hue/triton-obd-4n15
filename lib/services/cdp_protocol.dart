/// Parser e construtor de comandos seguros (somente leitura) para
/// interfaces Autocom CDP+ / Delphi DS150E (protocolo ASCII `*<cmd>\r`).
///
/// Baseado na engenharia reversa pública de https://github.com/smooker/obd
/// (licença GPL-3.0), testado via Bluetooth em Mitsubishi 4N13 diesel.
class CdpProtocol {
  static const String cmdName = '*20A';
  static const String cmdSerial = '*200';
  static const String cmdFirmware = '*201';
  static const String cmdVoltage = '*203';
  static const String cmdCloseSession = '*607';
  static const String cmdCanConfigObd2 =
      '*668_0_500_7E0_7E8_000_01C_02_3E_02_00_00_00_00_00_080_1A_87';
  static const String cmdReadDtcs = '*608_18_00_FF_00';

  static String cmdReadParam(int idx) {
    return '*608_21_${idx.toRadixString(16).toUpperCase().padLeft(2, '0')}';
  }

  /// Bloqueia comandos de escrita/relé potencialmente perigosos no terminal manual.
  static bool isPotentiallyUnsafeCommand(String rawCmd) {
    final c = rawCmd.trim().toUpperCase();
    return c.startsWith('*608_10') ||
        c.startsWith('*F1F5') ||
        c.startsWith('*F0F5');
  }

  static String normalize(String raw) {
    return raw
        .replaceAll('\r', '\n')
        .split('\n')
        .map((l) => l.trim())
        .where((l) => l.isNotEmpty)
        .join(' ')
        .trim();
  }

  static bool isEmptyOrError(String raw) {
    final n = normalize(raw);
    return n.isEmpty || n.contains('ERR') || n.contains('FAIL');
  }

  /// Parse de `*203` -> resposta típica `*0 1362` (13.62 V).
  static double? parseVoltage(String raw) {
    final norm = normalize(raw);
    if (!norm.startsWith('*')) return null;
    final match = RegExp(r'^\*\d+\s+(\d{3,5})').firstMatch(norm);
    if (match == null) return null;
    final rawVal = int.tryParse(match.group(1)!);
    if (rawVal == null || rawVal <= 0) return null;
    // rawVal * 10 mV => / 100.0 em Volts (ex: 1362 -> 13.62V)
    return rawVal / 100.0;
  }

  /// Parse de `*20A` (`*CDP+`), `*200` (`*100251`), `*201` (`*1622`).
  static String? parseSimpleValue(String raw) {
    final norm = normalize(raw);
    if (!norm.startsWith('*')) return null;
    final stripped = norm.substring(1).trim();
    return stripped.isEmpty ? null : stripped;
  }

  /// Parse de resposta `*97 <idx> <b0> <b1> ...` (em hex, conforme `ds150e_lib.c`).
  static ({int index, List<int> bytes})? parseParamResponse(String raw) {
    final norm = normalize(raw).toUpperCase();
    if (!norm.startsWith('*')) return null;
    final parts = norm.split(RegExp(r'\s+'));
    if (parts.length < 3) return null;
    final idx = int.tryParse(parts[1], radix: 16);
    if (idx == null) return null;

    final bytes = <int>[];
    for (var i = 2; i < parts.length; i++) {
      final token = parts[i];
      if (token.length == 2) {
        final b = int.tryParse(token, radix: 16);
        if (b != null) bytes.add(b);
      } else {
        final dec = int.tryParse(token);
        if (dec != null && dec >= 0 && dec <= 255) {
          bytes.add(dec);
        }
      }
    }
    return (index: idx, bytes: bytes);
  }

  /// Parse básico de `*608_18_00_FF_00` -> `*88 <count>` (número de DTCs).
  static int? parseDtcCount(String raw) {
    final norm = normalize(raw);
    final match = RegExp(r'\*88\s+(\d+)').firstMatch(norm);
    if (match == null) return null;
    return int.tryParse(match.group(1)!);
  }

  /// Extrai string ASCII legível se a resposta de `*668` vier em bytes decimais.
  static String decodeAsciiBytesIfApplicable(String raw) {
    final norm = normalize(raw);
    final tokens = norm.split(RegExp(r'\s+'));
    if (tokens.length < 4) return norm;
    final codes = <int>[];
    for (final t in tokens) {
      final v = int.tryParse(t);
      if (v == null || v < 32 || v > 126) return norm;
      codes.add(v);
    }
    return String.fromCharCodes(codes);
  }
}
