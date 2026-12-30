import 'package:flutter/widgets.dart';

import '../models/euicc_profile.dart';
import '../services/esim_traffic_service.dart';
import '../widgets/profiles_screen/esimcard_module_missing.dart';
import 'profile_redaction.dart';
import 'profile_tag_utils.dart';

/// EsimCard: "Турция, 1 ГБ" instead of the supplier's name.
/// Only for our eSIMs whose balance was asked, and only on the screen: nothing
/// is written to the module. Agreed with Anton 30.12.2026.
class EsimCardTitle {
  /// Null: keep the usual name. The name given by the person always wins.
  static String? plan(BuildContext context, EuiccProfile profile) {
    if (!esimCardRussian(context) || renamed(profile)) return null;
    return EsimTrafficService.instance.traffic(profile.iccid)?.title;
  }

  static bool renamed(EuiccProfile profile) =>
      ProfileTagUtils.parse(profile.nickname).displayName.trim().isNotEmpty;

  /// Card: a name masked in "Скрытие данных" stays masked.
  static String card(BuildContext context, EuiccProfile profile) {
    final shown = ProfileRedaction.displayName(profile);
    if (shown != profile.displayName) return shown;
    return plan(context, profile) ?? shown;
  }

  /// Flag of the trip country, not of the operator that issued the eSIM.
  /// Null: keep the usual flag (other sellers, "Скрытие данных").
  static String? flagAsset(EuiccProfile profile) {
    if (ProfileRedaction.flagUrl(profile) != profile.flagUrl) return null;
    final code = EsimTrafficService.instance.traffic(profile.iccid)?.flag ?? '';
    return RegExp(r'^[A-Z]{2}$').hasMatch(code)
        ? 'assets/flags/$code.png'
        : null;
  }

  /// Menu and questions about this eSIM: the same name as on the card.
  static String of(BuildContext context, EuiccProfile profile) =>
      plan(context, profile) ?? profile.displayName;
}
