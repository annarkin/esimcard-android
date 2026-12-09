import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import 'state_messages.dart';

/// EsimCard: shown instead of low-level errors (no Secure Element, ARA-M
/// denied, unsupported card, no card) when there is no EsimCard module in the
/// selected SIM slot — e.g. a phone with an ordinary SIM card.
class EsimCardModuleMissingState extends StatelessWidget {
  final VoidCallback onRetry;

  /// Optional raw error, shown in small print for support.
  final String? technicalDetails;

  const EsimCardModuleMissingState({
    super.key,
    required this.onRetry,
    this.technicalDetails,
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
    var subtitle = ru
        ? 'Вставьте модуль EsimCard в слот SIM-карты и нажмите «Повторить».\n\n'
            'Если модуль уже вставлен, перезагрузите телефон. Если не помогло — '
            'этот телефон не даёт доступ к модулю: запишите eSIM на другом '
            'телефоне или через SIM-ридер.\n\n'
            'Обычные SIM-карты и встроенная eSIM телефона не поддерживаются.'
        : 'Insert the EsimCard module into the SIM slot and tap “Retry”.\n\n'
            'If the module is already inserted, restart the phone. If that does '
            'not help, this phone does not allow access to the module: install '
            'eSIM on another phone or with a SIM card reader.\n\n'
            'Regular SIM cards and the phone’s built-in eSIM are not supported.';
    final details = technicalDetails?.trim();
    if (details != null && details.isNotEmpty) {
      subtitle += ru ? '\n\nТехническая информация: $details' : '\n\nDetails: $details';
    }

    return ColumnStateMessage(
      icon: Icon(
        Icons.sim_card_outlined,
        size: 64,
        color: theme.colorScheme.primary,
      ),
      iconContainerColor: theme.colorScheme.primary.withValues(alpha: 0.1),
      title: title,
      subtitle: subtitle,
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

  const EsimCardPhoneUnsupportedState({super.key, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final ru = EsimCardModuleMissingState._russian(context);

    final title = ru ? 'Нет доступа к SIM-слоту' : 'No access to the SIM slot';
    final subtitle = ru
        ? 'Перезагрузите телефон и откройте приложение снова — после сбоя '
            'телефон иногда временно закрывает доступ к SIM-слоту.\n\n'
            'Если не помогло, модуль EsimCard всё равно можно использовать:\n\n'
            '• Запишите eSIM на другом телефоне (Android 9 и новее), затем '
            'вставьте модуль в этот телефон. Переключать профили можно через '
            'SIM-меню телефона.\n'
            '• Докупите SIM-ридер и записывайте профили через него. '
            'С выбором ридера поможем в поддержке: Telegram @EsimcardHelp_bot.'
        : 'Restart the phone and open the app again — after a glitch the '
            'phone sometimes temporarily blocks access to the SIM slot.\n\n'
            'If that does not help, you can still use the EsimCard module:\n\n'
            '• Install eSIM on another phone (Android 9 or newer), then insert '
            'the module into this phone. Switch profiles from the phone’s SIM '
            'menu.\n'
            '• Get a SIM card reader and install profiles with it. Our support '
            'will help you choose one: Telegram @EsimcardHelp_bot.';

    return ColumnStateMessage(
      icon: Icon(
        Icons.phonelink_lock_outlined,
        size: 64,
        color: theme.colorScheme.primary,
      ),
      iconContainerColor: theme.colorScheme.primary.withValues(alpha: 0.1),
      title: title,
      subtitle: subtitle,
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
            Uri.parse(EsimCardModuleMissingState.shopUrl),
            mode: LaunchMode.externalApplication,
          ),
          icon: const Icon(Icons.info_outline, size: 18),
          label: Text(ru ? 'Подробнее' : 'Learn more'),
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
