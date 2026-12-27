import 'package:flutter/widgets.dart';

import '../settings/app_settings.dart';
import '../widgets/profiles_screen/esimcard_module_missing.dart';

class SizeFormatter {
  static String format(int? bytes, {int precision = 2}) {
    if (bytes == null) return "Unknown";

    final unit = AppSettings().sizeUnit;
    switch (unit) {
      case "settings_item_unit_b":
        return "${_withCommas(bytes)} B";
      case "settings_item_unit_kb":
        return "${_withCommas((bytes / 1000).toStringAsFixed(precision))} kB";
      case "settings_item_unit_kib":
        return "${_withCommas((bytes / 1024).toStringAsFixed(precision))} kiB";
      case "settings_item_unit_adaptive_bi":
        if (bytes < 1024) return "${_withCommas(bytes)} B";
        if (bytes < 1024 * 1024) {
          return "${_withCommas((bytes / 1024).toStringAsFixed(precision))} kiB";
        }
        if (bytes < 1024 * 1024 * 1024) {
          return "${_withCommas((bytes / (1024 * 1024)).toStringAsFixed(precision))} MiB";
        }
        return "${_withCommas((bytes / (1024 * 1024 * 1024)).toStringAsFixed(precision))} GiB";
      case "settings_item_unit_adaptive_si":
      default:
        // Default: 1024-based scaling labeled as KB/MB/GB, 2 decimal places
        if (bytes < 1024) return "${_withCommas(bytes)} B";
        if (bytes < 1024 * 1024) {
          return "${_withCommas((bytes / 1024).toStringAsFixed(precision))} KB";
        }
        if (bytes < 1024 * 1024 * 1024) {
          return "${_withCommas((bytes / (1024 * 1024)).toStringAsFixed(precision))} MB";
        }
        return "${_withCommas((bytes / (1024 * 1024 * 1024)).toStringAsFixed(precision))} GB";
    }
  }

  /// Short size in the app language: "416,7 КБ" in Russian.
  static String local(BuildContext context, int? bytes, {int precision = 1}) {
    if (bytes == null) return format(bytes);
    final text = format(bytes, precision: precision);
    return esimCardRussian(context) ? russian(text) : text;
  }

  @visibleForTesting
  static String russian(String text) {
    const units = {
      'B': 'Б',
      'kB': 'КБ',
      'KB': 'КБ',
      'MB': 'МБ',
      'GB': 'ГБ',
      'kiB': 'КиБ',
      'MiB': 'МиБ',
      'GiB': 'ГиБ',
    };
    final space = text.lastIndexOf(' ');
    if (space < 0) return text;
    final number = text
        .substring(0, space)
        .replaceAll(',', '\u00a0')
        .replaceAll('.', ',')
        .replaceFirst(RegExp(r',0+$'), '');
    final unit = text.substring(space + 1);
    return '$number\u00a0${units[unit] ?? unit}';
  }

  static final RegExp _thousands = RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))');

  static String _withCommas(dynamic number) {
    String str = number.toString();
    List<String> parts = str.split('.');
    parts[0] = parts[0].replaceAllMapped(_thousands, (Match m) => '${m[1]},');
    return parts.join('.');
  }
}
