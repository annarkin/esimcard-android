import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nlpa2/utils/site_page.dart';
// ignore: depend_on_referenced_packages
import 'package:url_launcher_platform_interface/link.dart';
// ignore: depend_on_referenced_packages
import 'package:url_launcher_platform_interface/url_launcher_platform_interface.dart';

class _Launcher extends UrlLauncherPlatform {
  final opened = <(String, PreferredLaunchMode, bool)>[];

  /// What happens when the page is opened over the app.
  bool Function()? inApp;

  @override
  LinkDelegate? get linkDelegate => null;

  @override
  Future<bool> launchUrl(String url, LaunchOptions options) async {
    opened.add((url, options.mode, options.browserConfiguration.showTitle));
    if (options.mode == PreferredLaunchMode.inAppBrowserView) {
      return inApp?.call() ?? true;
    }
    return true;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late _Launcher launcher;
  setUp(() => UrlLauncherPlatform.instance = launcher = _Launcher());

  test('the shop opens over the app', () async {
    for (final url in [
      'https://esimcard.ru/esim',
      'https://esimcard.ru/internet',
      'https://esimcard.ru/my-esim#0123456789abcdefghijkl',
    ]) {
      launcher.opened.clear();
      await SitePage.open(Uri.parse(url));
      expect(launcher.opened, [
        (url, PreferredLaunchMode.inAppBrowserView, true),
      ]);
    }
  });

  test('Telegram and other sites open outside', () async {
    for (final url in [
      'https://t.me/EsimcardHelp_bot',
      'https://esimcard.ru.example.com/esim',
      'http://esimcard.ru/esim',
    ]) {
      launcher.opened.clear();
      await SitePage.open(Uri.parse(url));
      expect(launcher.opened.single.$2, PreferredLaunchMode.externalApplication);
    }
  });

  test('no suitable browser: opens outside, as before', () async {
    for (final failure in <bool Function()>[
      () => false,
      () => throw PlatformException(code: 'ACTIVITY_NOT_FOUND'),
    ]) {
      launcher
        ..opened.clear()
        ..inApp = failure;
      await SitePage.open(Uri.parse('https://esimcard.ru/esim'));
      expect(launcher.opened.map((o) => o.$2), [
        PreferredLaunchMode.inAppBrowserView,
        PreferredLaunchMode.externalApplication,
      ]);
    }
  });
}
