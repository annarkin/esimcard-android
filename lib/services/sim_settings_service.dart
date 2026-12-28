import 'package:flutter/services.dart';
import 'package:logging/logging.dart';

/// Opens the SIM card section of the phone settings.
abstract final class SimSettingsService {
  static const _channel = MethodChannel('ee.nekoko.certificate_plugin');

  static Future<void> open() async {
    try {
      await _channel.invokeMethod<bool>('openSimSettings');
    } catch (e) {
      Logger('SimSettingsService').warning('Not opened: ${e.runtimeType}');
    }
  }
}
