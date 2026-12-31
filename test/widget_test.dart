import 'package:flutter_test/flutter_test.dart';
import 'package:triton_obd/data/triton_dtcs.dart';
import 'package:triton_obd/models/telemetry.dart';
import 'package:triton_obd/services/cdp_protocol.dart';
import 'package:triton_obd/services/obd_parser.dart';

void main() {
  group('ObdParser Mode 01', () {
    test('parses RPM (010C)', () {
      // (0x0F * 256 + 0xA0) / 4 = 4000 / 4 = 1000 RPM
      expect(ObdParser.parseRpm('41 0C 0F A0 >'), 1000.0);
    });

    test('parses Diesel Rail Pressure (0123) in bar', () {
      // (0x27 * 256 + 0x10) = 10000 -> *10 kPa = 100000 kPa = 1000 bar
      expect(ObdParser.parseRailPressureBar('41232710>'), 1000.0);
    });

    test('parses Coolant (0105) and MAP (010B)', () {
      expect(ObdParser.parseCoolantC('41 05 80'), 88.0);
      expect(ObdParser.parseMapKpa('41 0B DC'), 220.0);
    });

    test('parses EGR (012C) and Module Voltage (0142) / ATRV', () {
      expect(ObdParser.parseEgrPct('41 2C 80')!, closeTo(50.2, 0.2));
      expect(ObdParser.parseModuleVoltage('41 42 36 B0'), 14.0);
      expect(ObdParser.parseAtrv('13.8V\r>'), 13.8);
    });
  });

  group('ObdParser Mitsubishi Mode 21 TCM', () {
    test('parses ATF temp from 7E1 2102 profile (A - 40)', () {
      final profile = TcmPidProfile.presets.first; // 7E1 / 2102 / A - 40
      // 0x82 = 130 -> 130 - 40 = 90 °C
      expect(ObdParser.parseTcmTemp('61 02 82 00 11 >', profile), 90.0);
    });

    test('parses ATF temp from 7E0 2122 profile (A - 4)', () {
      final profile = TcmPidProfile.presets[1]; // 7E0 / 2122 / A - 4
      // 0x5E = 94 -> 94 - 4 = 90 °C
      expect(ObdParser.parseTcmTemp('61 22 5E 00', profile), 90.0);
    });
  });

  group('ObdParser DTC decoding', () {
    test('decodes confirmed Mode 03 DTCs', () {
      // 43 02 02 99 04 01 -> P0299, P0401
      final codes = ObdParser.parseDtcs('43 02 02 99 04 01 >', responseHeaderByte: 0x43);
      expect(codes, containsAll(['P0299', 'P0401']));
    });

    test('TritonDtcDatabase returns PT-BR details for known code', () {
      final entry = TritonDtcDatabase.lookup('P0299');
      expect(entry.isKnownTriton, isTrue);
      expect(entry.title.toLowerCase(), contains('turbo'));
    });
  });

  group('Gear & Lock-up estimation', () {
    test('estimates 5th gear at highway cruise', () {
      final (gear, ratio) = ObdParser.estimateGear(1960, 100);
      expect(gear, '5');
      expect(ratio, closeTo(19.6, 0.1));
    });

    test('detects lock-up when RPM/speed ratio is stable in 5th', () {
      final locked = ObdParser.estimateLockup(
        speedKmh: 100,
        gearLabel: '5',
        recentRatios: [19.5, 19.6, 19.6, 19.7, 19.6],
      );
      expect(locked, isTrue);
    });
  });

  group('CdpProtocol (Autocom CDP+ / Delphi DS150E)', () {
    test('parses voltage response *0 1362 -> 13.62V', () {
      expect(CdpProtocol.parseVoltage('*0 1362\r'), closeTo(13.62, 0.001));
    });

    test('parses simple device info responses', () {
      expect(CdpProtocol.parseSimpleValue('*CDP+\r'), 'CDP+');
      expect(CdpProtocol.parseSimpleValue('*1622\r'), '1622');
      expect(CdpProtocol.parseSimpleValue('*100251\r'), '100251');
    });

    test('parses *97 parameter read response (hex bytes)', () {
      final parsed = CdpProtocol.parseParamResponse('*97 02 00 80 4C\r');
      expect(parsed, isNotNull);
      expect(parsed!.index, 0x02);
      expect(parsed.bytes, [0x00, 0x80, 0x4C]);
    });

    test('parses *88 DTC count response', () {
      expect(CdpProtocol.parseDtcCount('*88 0\r'), 0);
      expect(CdpProtocol.parseDtcCount('*88 3\r'), 3);
    });

    test('blocks potentially unsafe write/relay commands', () {
      expect(CdpProtocol.isPotentiallyUnsafeCommand('*608_10_01'), isTrue);
      expect(CdpProtocol.isPotentiallyUnsafeCommand('*203'), isFalse);
      expect(CdpProtocol.isPotentiallyUnsafeCommand('*608_21_02'), isFalse);
    });
  });
}
