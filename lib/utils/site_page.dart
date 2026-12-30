import 'package:logging/logging.dart';
import 'package:url_launcher/url_launcher.dart';

/// EsimCard: pages of esimcard.ru open over the app, full screen, with a cross
/// and the address on top (Chrome Custom Tabs). It is the phone's own browser,
/// so bank apps (SBP, T-Pay) and saved cards work as usual. Agreed with Anton
/// 30.12.2026. Other sites and Telegram open outside, as before.
abstract final class SitePage {
  static bool isOurs(Uri uri) =>
      uri.scheme == 'https' && uri.host == 'esimcard.ru';

  static Future<void> open(Uri uri) async {
    if (isOurs(uri)) {
      try {
        final opened = await launchUrl(
          uri,
          mode: LaunchMode.inAppBrowserView,
          browserConfiguration: const BrowserConfiguration(showTitle: true),
        );
        if (opened) return;
      } catch (e) {
        Logger('SitePage').warning('Not opened in the app: ${e.runtimeType}');
      }
    }
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }
}
