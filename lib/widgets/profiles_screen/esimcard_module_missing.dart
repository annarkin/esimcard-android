import 'package:device_info_plus/device_info_plus.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import 'state_messages.dart';
import '../../utils/site_page.dart';
import '../../pages/esimcard_compatibility_check_page.dart';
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

  static bool _russian(BuildContext context) => esimCardRussian(context);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final ru = _russian(context);

    final title = ru ? 'Модуль EsimCard не найден' : 'EsimCard module not found';
    // Texts agreed with Anton (09.12.2026). Technical details are not shown.
    final subtitle = ru
        ? 'Вставьте модуль EsimCard в SIM 1 и нажмите «Повторить».\n\n'
            'Если модуль уже вставлен — закройте приложение (смахните из '
            'списка открытых) и откройте снова. Если не помогло — '
            'перезагрузите телефон или напишите в поддержку.'
        : 'Insert the EsimCard module into SIM 1 and tap “Retry”.\n\n'
            'If the module is already inserted, close the app (swipe it away '
            'from recent apps) and open it again. If that does not help, '
            'restart the phone or contact support.';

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
        EsimCardGlassButton(
          label: ru ? 'Повторить' : 'Retry',
          onPressed: onRetry,
        ),
        EsimCardCheckAndShopLinks(ru: ru),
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
        ? 'Проверьте, что модуль EsimCard вставлен в SIM 1.\n\n'
            'Закройте приложение (смахните из списка открытых) и откройте '
            'снова. Если не помогло — перезагрузите телефон или напишите в '
            'поддержку.\n\n'
            'Модуль можно записать и через SIM-ридер, подключённый к разъёму '
            'зарядки телефона.'
        : 'Make sure the EsimCard module is in SIM 1.\n\n'
            'Close the app (swipe it away from recent apps) and open it again. '
            'If that does not help, restart the phone or contact support.\n\n'
            'You can also write the module with a SIM card reader connected to '
            'the phone over USB.';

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
        EsimCardGlassButton(
          label: ru ? 'Повторить' : 'Retry',
          onPressed: onRetry,
        ),
        EsimCardCheckAndShopLinks(ru: ru),
      ],
    );
  }
}

/// EsimCard: always-visible bar at the bottom of the main screen:
/// [Telegram] Поддержка | [cart] Купить eSIM.
class EsimCardSupportBar extends StatelessWidget {
  const EsimCardSupportBar({super.key});

  static const String tariffsUrl = 'https://esimcard.ru/esim';

  Widget _half(
    BuildContext context, {
    required IconData icon,
    required String label,
    required String url,
  }) {
    final theme = Theme.of(context);
    return Expanded(
      child: InkWell(
        // Telegram opens in Telegram, the shop over the app.
        onTap: () => SitePage.open(Uri.parse(url)),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 14),
          // Large system font: shrink only when the label does not fit.
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, size: 20, color: theme.colorScheme.primary),
                const SizedBox(width: 8),
                Text(
                  label,
                  maxLines: 1,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: theme.colorScheme.onSurface,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final ru = EsimCardModuleMissingState._russian(context);
    return SafeArea(
      top: false,
      child: Material(
        color: theme.colorScheme.primary.withValues(alpha: 0.08),
        child: IntrinsicHeight(
          child: Row(
            children: [
              _half(
                context,
                icon: Icons.telegram,
                label: ru ? 'Поддержка' : 'Support',
                url: EsimCardModuleMissingState.supportUrl,
              ),
              VerticalDivider(
                width: 1,
                thickness: 1,
                indent: 10,
                endIndent: 10,
                color: theme.colorScheme.primary.withValues(alpha: 0.25),
              ),
              _half(
                context,
                icon: Icons.shopping_cart_outlined,
                label: ru ? 'Купить eSIM' : 'Buy eSIM',
                url: tariffsUrl,
              ),
            ],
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


/// EsimCard: Russian texts for Russian-speaking locales, English otherwise.
bool esimCardRussian(BuildContext context) {
  const ruSpeaking = {'ru', 'kk', 'be', 'uk', 'uz', 'ky', 'hy', 'az', 'tg'};
  return ruSpeaking.contains(Localizations.localeOf(context).languageCode);
}

/// EsimCard: iPhone-style button — thin outline, translucent fill.
class EsimCardGlassButton extends StatelessWidget {
  final String label;
  final VoidCallback onPressed;

  const EsimCardGlassButton({
    super.key,
    required this.label,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 360),
      child: SizedBox(
        width: double.infinity,
        height: 48,
        child: TextButton(
          onPressed: onPressed,
          style: TextButton.styleFrom(
            backgroundColor: primary.withValues(alpha: 0.12),
            foregroundColor: primary,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
              side: BorderSide(color: primary.withValues(alpha: 0.45), width: 0.8),
            ),
            textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
          ),
          child: Text(label),
        ),
      ),
    );
  }
}

/// EsimCard: "Проверить телефон · Где купить модуль" links under Retry.
class EsimCardCheckAndShopLinks extends StatelessWidget {
  final bool ru;

  const EsimCardCheckAndShopLinks({super.key, required this.ru});

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    final style = TextButton.styleFrom(
      foregroundColor: primary,
      textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500),
    );
    final check = TextButton(
      style: style,
      onPressed: () => EsimCardCompatibilityCheckPage.open(context),
      child: Text(ru ? 'Проверить телефон' : 'Check phone'),
    );
    final shop = TextButton(
      style: style,
      onPressed: () => launchUrl(
        Uri.parse(EsimCardModuleMissingState.shopUrl),
        mode: LaunchMode.externalApplication,
      ),
      child: Text(ru ? 'Где купить модуль' : 'Get a module'),
    );
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 360),
      child: LayoutBuilder(
        builder: (context, constraints) {
          // Measure both labels with the user's font scale; if they do not
          // fit in one line (large system font), put them one under another.
          final scaler = MediaQuery.textScalerOf(context);
          double w(String t) {
            final tp = TextPainter(
              text: TextSpan(
                text: t,
                style: const TextStyle(
                    fontSize: 14, fontWeight: FontWeight.w500),
              ),
              textScaler: scaler,
              textDirection: TextDirection.ltr,
              maxLines: 1,
            )..layout();
            return tp.width + 26; // TextButton horizontal padding
          }

          final need = w(ru ? 'Проверить телефон' : 'Check phone') +
              w(ru ? 'Где купить модуль' : 'Get a module') +
              8;
          if (need <= constraints.maxWidth) {
            return SizedBox(
              width: double.infinity,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [check, shop],
              ),
            );
          }
          return Column(
            mainAxisSize: MainAxisSize.min,
            children: [check, shop],
          );
        },
      ),
    );
  }
}


/// EsimCard: the OMAPI safety guard blocks SIM access until the phone is
/// restarted (the app was closed in the middle of a SIM operation). Retrying
/// does not help, so there is no button.
class EsimCardRebootRequiredState extends StatelessWidget {
  const EsimCardRebootRequiredState({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final ru = esimCardRussian(context);
    return ColumnStateMessage(
      icon: Icon(
        Icons.restart_alt_rounded,
        size: 64,
        color: theme.colorScheme.primary,
      ),
      iconContainerColor: theme.colorScheme.primary.withValues(alpha: 0.1),
      title: ru ? 'Перезагрузите телефон' : 'Restart your phone',
      subtitle: ru
          ? 'Приложение закрыли во время работы с SIM-картой. Чтобы не '
              'повредить модуль, работа с ним приостановлена до перезагрузки '
              'телефона.\n\n'
              'Перезагрузите телефон и откройте приложение снова.'
          : 'The app was closed while it was working with the SIM card. To '
              'protect the module, access to it is paused until the phone is '
              'restarted.\n\n'
              'Restart your phone and open the app again.',
      footer: const EsimCardErrorCode(code: 'OMAPI_SESSION_CORRUPTED'),
    );
  }
}
