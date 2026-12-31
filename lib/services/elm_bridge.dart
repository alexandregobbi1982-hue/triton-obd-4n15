import 'package:flutter/services.dart';
import '../models/telemetry.dart';

class ElmBridge {
  static const MethodChannel _channel = MethodChannel('br.com.tritonobd/elm327');

  Future<bool> hasPermissions() async {
    return (await _channel.invokeMethod<bool>('hasPermissions')) ?? false;
  }

  Future<bool> requestPermissions() async {
    return (await _channel.invokeMethod<bool>('requestPermissions')) ?? false;
  }

  Future<bool> isBluetoothEnabled() async {
    return (await _channel.invokeMethod<bool>('isBluetoothEnabled')) ?? false;
  }

  Future<List<BtDevice>> getPairedDevices() async {
    final rawList = await _channel.invokeMethod<List<dynamic>>('getPairedDevices');
    if (rawList == null) return [];
    return rawList
        .whereType<Map<dynamic, dynamic>>()
        .map(BtDevice.fromMap)
        .toList();
  }

  Future<void> connect(String address) async {
    await _channel.invokeMethod<bool>('connect', {'address': address});
  }

  Future<String> sendCommand(
    String command, {
    int timeoutMs = 2500,
    String terminator = '>',
  }) async {
    final res = await _channel.invokeMethod<String>('sendCommand', {
      'command': command,
      'timeoutMs': timeoutMs,
      'terminator': terminator,
    });
    return res ?? '';
  }

  Future<void> disconnect() async {
    try {
      await _channel.invokeMethod<bool>('disconnect');
    } catch (_) {}
  }

  Future<void> playAlertTone(AlertSeverity severity) async {
    try {
      await _channel.invokeMethod<bool>('playAlertTone', {
        'severity': severity == AlertSeverity.critical ? 'critical' : 'warning',
      });
    } catch (_) {}
  }

  Future<void> setKeepScreenOn(bool enabled) async {
    try {
      await _channel.invokeMethod<bool>('setKeepScreenOn', {'enabled': enabled});
    } catch (_) {}
  }

  Future<String> saveCsv({
    required String fileName,
    required String content,
    required bool share,
  }) async {
    final path = await _channel.invokeMethod<String>('saveCsv', {
      'fileName': fileName,
      'content': content,
      'share': share,
    });
    return path ?? '';
  }
}
