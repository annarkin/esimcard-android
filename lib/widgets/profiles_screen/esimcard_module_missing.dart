import 'package:device_info_plus/device_info_plus.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import 'state_messages.dart';
import '../../utils/error_codes.dart';

/// EsimCard: shown instead of low-level errors (no Secure Element, ARA-M
/// denied, unsupported card, no card) when there is no EsimCard module in the
/// selected SIM slot — e.g. a phone with an ordinary SIM card.
class EsimCardModuleMissingState extends StatelessWidget {
  final VoidCallback onRetry;

  /// Error code shown in small print for support screenshots.
  final String? errorCode;

  const EsimCardModuleMissingState({
    super.key,
    required this.onRetry,
    this.errorCode,
  });

  static const String shopUrl = 'https://esimcard.ru';
  static const String supportUrl = 'https://t.me/EsimcardHelp_bot';

  static Widget supportButton(bool ru) => OutlinedButton.icon(
        onPressed: () => launchUrl(
          Uri.parse(supportUrl),
          mode: LaunchMode.externalApplication,
        ),
        icon: const Icon(Icons.support_agent_rounded, size: 18),
        label: Text(ru ? 'Поддержка' : 'Support'),
      );

  static bool _russian(BuildContext context) {
    const ruSpeaking = {'ru', 'kk', 'be', 'uk', 'uz', 'ky', 'hy', 'az', 'tg'};
    return ruSpeaking.contains(Localizations.localeOf(context).languageCode);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final ru = _russian(context);

    final title = ru ? 'Модуль EsimCard не найден' : 'EsimCard module not found';
    // Texts agreed with Anton (09.12.2026). Technical details are not shown.
    final subtitle = ru
        ? 'Вставьте модуль EsimCard в первый слот SIM-карты (SIM 1) и нажмите '
            '«Повторить».\n\n'
            'Если модуль уже вставлен, полностью закройте приложение (смахните '
            'его из списка открытых приложений) и откройте снова. Если не '
            'помогло — перезагрузите телефон. Если и это не помогло — напишите '
            'нам в поддержку, подскажем, как быть дальше.\n\n'
            'Обычные SIM-карты и встроенная eSIM телефона не поддерживаются.'
        : 'Insert the EsimCard module into the first SIM slot (SIM 1) and tap '
            '“Retry”.\n\n'
            'If the module is already inserted, fully close the app (swipe it '
            'away from recent apps) and open it again. If that does not help, '
            'restart the phone. If it still does not work, contact our support '
            '— we will help.\n\n'
            'Regular SIM cards and the phone’s built-in eSIM are not supported.';

    return ColumnStateMessage(
      icon: Icon(
        Icons.sim_card_outlined,
        size: 64,
        color: theme.colorScheme.primary,
      ),
      iconContainerColor: theme.colorScheme.primary.withValues(alpha: 0.1),
      title: title,
      subtitle: subtitle,
      footer: errorCode == null ? null : EsimCardErrorCode(code: errorCode!),
      actions: [
        ElevatedButton.icon(
          onPressed: onRetry,
          icon: const Icon(Icons.refresh, size: 18),
          label: Text(ru ? 'Повторить' : 'Retry'),
          style: ElevatedButton.styleFrom(
            backgroundColor: theme.colorScheme.primary,
            foregroundColor: Colors.white,
          ),
        ),
        OutlinedButton.icon(
          onPressed: () => launchUrl(
            Uri.parse(shopUrl),
            mode: LaunchMode.externalApplication,
          ),
          icon: const Icon(Icons.shopping_bag_outlined, size: 18),
          label: Text(ru ? 'Где купить модуль' : 'Get a module'),
        ),
        supportButton(ru),
      ],
    );
  }
}


/// EsimCard: the phone exposes no SIM slots to apps (no OMAPI access, e.g.
/// Android 7–8 or a vendor firmware without it).
class EsimCardPhoneUnsupportedState extends StatelessWidget {
  final VoidCallback onRetry;
  final String? errorCode;

  const EsimCardPhoneUnsupportedState({
    super.key,
    required this.onRetry,
    this.errorCode,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final ru = EsimCardModuleMissingState._russian(context);

    final title = ru ? 'Нет доступа к SIM-слоту' : 'No access to the SIM slot';
    final subtitle = ru
        ? 'Проверьте, что модуль EsimCard вставлен в первый слот SIM-карты '
            '(SIM 1).\n\n'
            'Полностью закройте приложение (смахните его из списка открытых '
            'приложений) и откройте снова — после сбоя телефон иногда временно '
            'закрывает доступ к SIM-слоту. Если не помогло — перезагрузите '
            'телефон.\n\n'
            'Если и это не помогло — напишите нам в поддержку: подскажем, как '
            'пользоваться модулем EsimCard на вашем телефоне.'
        : 'Make sure the EsimCard module is in the first SIM slot (SIM 1).\n\n'
            'Fully close the app (swipe it away from recent apps) and open it '
            'again — after a glitch the phone sometimes temporarily blocks '
            'access to the SIM slot. If that does not help, restart the '
            'phone.\n\n'
            'If it still does not work, contact our support: we will help you '
            'use the EsimCard module on your phone.';

    return ColumnStateMessage(
      icon: Icon(
        Icons.phonelink_lock_outlined,
        size: 64,
        color: theme.colorScheme.primary,
      ),
      iconContainerColor: theme.colorScheme.primary.withValues(alpha: 0.1),
      title: title,
      subtitle: subtitle,
      footer: errorCode == null ? null : EsimCardErrorCode(code: errorCode!),
      actions: [
        ElevatedButton.icon(
          onPressed: onRetry,
          icon: const Icon(Icons.refresh, size: 18),
          label: Text(ru ? 'Повторить' : 'Retry'),
          style: ElevatedButton.styleFrom(
            backgroundColor: theme.colorScheme.primary,
            foregroundColor: Colors.white,
          ),
        ),
        EsimCardModuleMissingState.supportButton(ru),
      ],
    );
  }
}

/// EsimCard: always-visible support strip at the bottom of the main screen.
class EsimCardSupportBar extends StatelessWidget {
  const EsimCardSupportBar({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final ru = EsimCardModuleMissingState._russian(context);
    return SafeArea(
      top: false,
      child: Material(
        color: theme.colorScheme.primary.withValues(alpha: 0.08),
        child: InkWell(
          onTap: () => launchUrl(
            Uri.parse(EsimCardModuleMissingState.supportUrl),
            mode: LaunchMode.externalApplication,
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Row(
              children: [
                Icon(
                  Icons.support_agent_rounded,
                  size: 22,
                  color: theme.colorScheme.primary,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(
                          text: ru ? 'Нужна помощь? ' : 'Need help? ',
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                        TextSpan(
                          text: ru
                              ? 'Поддержка в Telegram @EsimcardHelp_bot'
                              : 'Support on Telegram @EsimcardHelp_bot',
                        ),
                      ],
                    ),
                    style: TextStyle(
                      fontSize: 14,
                      color: theme.colorScheme.onSurface,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                Icon(
                  Icons.chevron_right_rounded,
                  color: theme.colorScheme.primary,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}


/// EsimCard: "Код: <code> · Android <version> · <model>" in small grey text,
/// so a screenshot sent to support tells what happened.
class EsimCardErrorCode extends StatelessWidget {
  final String code;

  const EsimCardErrorCode({super.key, required this.code});

  static Future<String>? _device;

  static Future<String> _deviceInfo() => _device ??= () async {
        try {
          final a = await DeviceInfoPlugin().androidInfo;
          return 'Android ${a.version.release} · ${a.model}';
        } catch (_) {
          return '';
        }
      }();

  @override
  Widget build(BuildContext context) {
    final ru = EsimCardModuleMissingState._russian(context);
    final label = ru ? 'Код' : 'Code';
    return FutureBuilder<String>(
      future: _deviceInfo(),
      builder: (context, snapshot) {
        final device = snapshot.data ?? '';
        final text =
            device.isEmpty ? '$label: $code' : '$label: $code · $device';
        return SelectableText(
          text,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 12,
            color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.45),
          ),
        );
      },
    );
  }
}

/// EsimCard: short code for an error, from the app's own error names.
String esimCardErrorCodeOf(Object error) {
  if (error is AppException) {
    return error.code.name.replaceFirst('ERROR_', '');
  }
  if (error is PlatformException) {
    final msg = error.message?.trim();
    return (msg == null || msg.isEmpty) ? error.code : '${error.code}: $msg';
  }
  final text = error.toString();
  return text.length > 80 ? '${text.substring(0, 80)}…' : text;
}
