import 'package:device_info_plus/device_info_plus.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../widgets/profiles_screen/esimcard_module_missing.dart';

/// EsimCard: "Проверка телефона" — checks, without the EsimCard module,
/// whether this phone lets apps reach its SIM slots (OMAPI).
///
/// The check itself runs natively in CompatibilityCheck.kt through the
/// OMAPI plugin's hardware queue, so it never overlaps other SIM operations
/// and only reads (texts agreed with Anton on 12.12.2026).
class EsimCardCompatibilityCheckPage extends StatefulWidget {
  const EsimCardCompatibilityCheckPage({super.key});

  static Future<void> open(BuildContext context) => Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => const EsimCardCompatibilityCheckPage(),
        ),
      );

  @override
  State<EsimCardCompatibilityCheckPage> createState() =>
      _EsimCardCompatibilityCheckPageState();
}

enum _Status { checking, compatible, partial, busy }

class _EsimCardCompatibilityCheckPageState
    extends State<EsimCardCompatibilityCheckPage> {
  static const MethodChannel _channel = MethodChannel('ee.nekoko.omapi_plugin');

  _Status _status = _Status.checking;
  List<String> _accessibleSlots = const [];
  bool _usbHost = false;
  String _carrier = '';
  String _device = '';

  @override
  void initState() {
    super.initState();
    _loadDevice();
    _run();
  }

  Future<void> _loadDevice() async {
    try {
      final a = await DeviceInfoPlugin().androidInfo;
      if (!mounted) return;
      final brand = a.brand.isEmpty
          ? ''
          : '${a.brand[0].toUpperCase()}${a.brand.substring(1)} ';
      setState(
        () => _device =
            '$brand${a.model} (${a.device}) · Android ${a.version.release}',
      );
    } catch (_) {}
  }

  static String _slotLabel(String readerName) =>
      readerName.replaceFirstMapped(RegExp(r'^SIM(\d+)$'), (m) => 'SIM ${m[1]}');

  Future<void> _run() async {
    setState(() => _status = _Status.checking);
    var status = _Status.partial;
    var slots = <String>[];
    var usbHost = false;
    var carrier = '';
    try {
      final raw = await _channel.invokeMethod<dynamic>('checkCompatibility');
      final map = Map<String, dynamic>.from(raw as Map);
      final list = (map['slots'] as List? ?? const [])
          .map((e) => Map<String, dynamic>.from(e as Map))
          .toList();
      slots = [
        for (final s in list)
          if (s['state'] == 'access') _slotLabel('${s['name']}'),
      ];
      usbHost = map['usbHost'] == true;
      carrier = '${map['carrier'] ?? ''}'.trim();
      status = switch (map['status']) {
        'compatible' => _Status.compatible,
        'busy' => _Status.busy,
        _ => _Status.partial,
      };
    } catch (_) {
      // No OMAPI plugin / service (e.g. Android 7–8): phone gives no SIM access.
      status = _Status.partial;
    }
    if (!mounted) return;
    setState(() {
      _status = status;
      _accessibleSlots = slots;
      _usbHost = usbHost;
      _carrier = carrier;
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final ru = esimCardRussian(context);

    return Scaffold(
      appBar: AppBar(title: Text(ru ? 'Проверка телефона' : 'Phone check')),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
          child: _status == _Status.checking
              ? Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      CircularProgressIndicator(color: theme.colorScheme.primary),
                      const SizedBox(height: 16),
                      Text(ru ? 'Проверяем телефон…' : 'Checking the phone…'),
                    ],
                  ),
                )
              : _result(context, ru),
        ),
      ),
    );
  }

  Widget _result(BuildContext context, bool ru) {
    final theme = Theme.of(context);
    late final IconData icon;
    late final Color color;
    late final String title;
    late final String text;
    String? slotsLine;
    late final String button;
    late final VoidCallback onButton;

    switch (_status) {
      case _Status.compatible:
        icon = Icons.check_rounded;
        color = Colors.green;
        title = ru ? 'Телефон подходит' : 'Your phone is compatible';
        text = ru
            ? 'Скорее всего, модуль EsimCard будет работать на этом телефоне.'
            : 'The EsimCard module will most likely work on this phone.';
        if (_accessibleSlots.isNotEmpty) {
          slotsLine = ru
              ? 'Доступ к SIM-слотам: ${_accessibleSlots.join(', ')}'
              : 'SIM slot access: ${_accessibleSlots.join(', ')}';
        }
        button = ru ? 'Готово' : 'Done';
        onButton = () => Navigator.of(context).maybePop();
      case _Status.busy:
        icon = Icons.schedule_rounded;
        color = Colors.amber.shade700;
        title = ru ? 'Не удалось проверить' : 'Could not check';
        text = ru
            ? 'SIM-карта сейчас занята. Подождите несколько секунд и проверьте ещё раз.'
            : 'The SIM card is busy right now. Wait a few seconds and check again.';
        button = ru ? 'Проверить ещё раз' : 'Check again';
        onButton = _run;
      case _Status.partial:
      case _Status.checking:
        icon = Icons.close_rounded;
        color = Colors.red;
        title = ru ? 'Телефон подходит частично' : 'Your phone is partly compatible';
        if (_usbHost) {
          text = ru
              ? 'Скорее всего, на этом телефоне модуль нельзя записать через слот '
                  'SIM. Варианты:\n'
                  '• подключите SIM-ридер к телефону через USB-переходник и '
                  'записывайте eSIM прямо в приложении;\n'
                  '• или запишите eSIM на другом телефоне.\n\n'
                  'Переключать профили можно через SIM-меню телефона.\n'
                  'Если в телефоне нет SIM-карты — вставьте любую и проверьте ещё раз.'
              : 'On this phone the module most likely cannot be written through the '
                  'SIM slot. Options:\n'
                  '• connect a SIM card reader to the phone with a USB adapter and '
                  'install eSIM right in the app;\n'
                  '• or install eSIM on another phone.\n\n'
                  'You can switch profiles from the phone’s SIM menu.\n'
                  'If there is no SIM card in the phone, insert any SIM and check again.';
        } else {
          text = ru
              ? 'Скорее всего, на этом телефоне на модуле EsimCard можно только '
                  'переключать профили через SIM-меню. Записывать eSIM — на другом '
                  'телефоне или через SIM-ридер.\n'
                  'Если в телефоне нет SIM-карты — вставьте любую и проверьте ещё раз.'
              : 'On this phone you can most likely only switch EsimCard module profiles '
                  'from the SIM menu. Install eSIM on another phone or with a SIM card reader.\n'
                  'If there is no SIM card in the phone, insert any SIM and check again.';
        }
        button = ru ? 'Проверить ещё раз' : 'Check again';
        onButton = _run;
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        const Spacer(),
        Container(
          width: 72,
          height: 72,
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.12),
            shape: BoxShape.circle,
          ),
          child: Icon(icon, size: 40, color: color),
        ),
        const SizedBox(height: 20),
        Text(
          title,
          textAlign: TextAlign.center,
          style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 12),
        Text(
          text,
          textAlign: TextAlign.center,
          style: theme.textTheme.bodyMedium?.copyWith(
            color: theme.colorScheme.onSurface.withValues(alpha: 0.7),
            height: 1.45,
          ),
        ),
        if (slotsLine != null) ...[
          const SizedBox(height: 12),
          Text(
            slotsLine,
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium,
          ),
        ],
        const Spacer(),
        EsimCardGlassButton(label: button, onPressed: onButton),
        if (_device.isNotEmpty) ...[
          const SizedBox(height: 12),
          SelectableText(
            _carrier.isEmpty ? _device : '$_device · $_carrier',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 12,
              color: theme.colorScheme.onSurface.withValues(alpha: 0.45),
            ),
          ),
        ],
      ],
    );
  }
}
