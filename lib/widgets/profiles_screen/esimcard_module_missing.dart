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
            'Приложение работает с модулем EsimCard. Обычные SIM-карты и '
            'встроенная eSIM телефона не поддерживаются.'
        : 'Insert the EsimCard module into the SIM slot and tap “Retry”.\n\n'
            'This app works with the EsimCard module. Regular SIM cards and '
            'the phone’s built-in eSIM are not supported.';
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
      ],
    );
  }
}
