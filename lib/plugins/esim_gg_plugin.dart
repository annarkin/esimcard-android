import '../l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'plugin_base.dart';
import '../models/euicc_profile.dart';
import '../services/card_status_cache.dart';
import 'package:url_launcher/url_launcher.dart';
import '../theme/app_theme.dart';
import 'package:dlibphonenumber/dlibphonenumber.dart';
import '../models/profile_card_bottom_data.dart';

class EsimGgPlugin extends ProfilePlugin {
  @override
  String get id => 'esim_gg';

  @override
  String get name => 'eSIM.gg';

  @override
  bool isMatch(EuiccProfile profile) {
    return profile.iccid.startsWith('893720401');
  }

  // EsimCard: the status lookup sent ICCIDs to the upstream server
  // (api.nekoko.tel), so it is removed.

  @override
  Map<String, WidgetBuilder> get routes => {
    '/plugin/esim_gg': (context) => const EsimGgPortalPage(),
  };

  @override
  Widget? buildProfileCardExtra(BuildContext context, EuiccProfile profile) {
    if (!isMatch(profile)) return null;

    final cacheKey = '${id}_${profile.iccid}';
    final data = CardStatusCache().getCardStatusSync(cacheKey);
    if (data == null) {
      return Padding(
        padding: const EdgeInsets.only(top: 4.0),
        child: Row(
          children: [
            Icon(
              Icons.verified_user_outlined,
              size: 12,
              color: Colors.blue[700],
            ),
            const SizedBox(width: 4),
            Text(
              AppLocalizations.of(context)!.pluginEsimGgProfile,
              style: AppTheme.badgeTextStyle(context, Colors.blue[700]!),
            ),
          ],
        ),
      );
    }

    return null;
  }

  @override
  ProfileCardBottomData? getProfileCardBottomData(EuiccProfile profile) {
    if (!isMatch(profile)) return null;

    final cacheKey = '${id}_${profile.iccid}';
    final data = CardStatusCache().getCardStatusSync(cacheKey);
    if (data == null) return null;

    final rawNumber = data['number'] as String?;
    String? number = rawNumber;
    if (rawNumber != null && rawNumber.isNotEmpty) {
      try {
        final util = PhoneNumberUtil.instance;
        final parsed = util.parse(
          rawNumber.startsWith('+') ? rawNumber : '+$rawNumber',
          null,
        );
        number = util.format(parsed, PhoneNumberFormat.international);
      } catch (_) {
        number = (rawNumber.startsWith('372') || rawNumber.startsWith('+372'))
            ? (rawNumber.startsWith('+') ? rawNumber : '+$rawNumber')
            : rawNumber;
      }
    }

    final balance = data['balance'];
    final lineExpiry = data['expire_date'] as String?;

    final packageName = data['package_name'] as String?;
    final remainingRaw = data['remaining_data'];
    final totalRaw = data['total_data'];
    final packageExpiry = data['package_expiry'] as String? ?? lineExpiry;

    final hasPackage =
        packageName != null && remainingRaw != null && totalRaw != null;

    return ProfileCardBottomData(
      themeColor: Colors.blue,
      phoneNumber: number,
      lineExpiry: null, // User requested no line expiry for eSIM.gg
      balance: (balance is num)
          ? "${balance.toDouble().toStringAsFixed(2)} €"
          : null,
      packages: hasPackage
          ? <ProfilePackage>[
              ProfilePackage(
                name: packageName,
                totalBytes: (totalRaw is num) ? totalRaw.toDouble() : 0.0,
                usedBytes: (totalRaw is num && remainingRaw is num)
                    ? (totalRaw.toDouble() - remainingRaw.toDouble())
                    : 0.0,
                expiry: packageExpiry,
              ),
            ]
          : <ProfilePackage>[],
    );
  }
}

class EsimGgPortalPage extends StatelessWidget {
  const EsimGgPortalPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(AppLocalizations.of(context)!.pluginEsimGgPortal),
      ),
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(
              Icons.shopping_bag_outlined,
              size: 64,
              color: Colors.blue,
            ),
            const SizedBox(height: 24),
            Text(
              AppLocalizations.of(context)!.pluginEsimGgWelcome,
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: () => _launchUrl('https://esim.gg/'),
              child: Text(AppLocalizations.of(context)!.pluginVisitWebsite),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _launchUrl(String url) async {
    final uri = Uri.parse(url);
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri);
    }
  }
}
