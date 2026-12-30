import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:nlpa2/models/euicc_profile.dart';
import 'package:nlpa2/services/esim_traffic_service.dart';
import 'package:nlpa2/services/local_notification_service.dart';
import 'package:nlpa2/utils/esimcard_title.dart';
import 'package:nlpa2/widgets/esimcard_traffic_strip.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Reminders extends LocalNotificationService {
  _Reminders() : super.forTesting();
  final scheduled = <int, (DateTime, String, String)>{};
  final cancelled = <int>[];

  @override
  Future<void> scheduleEsimCardReminder({
    required int id,
    required DateTime at,
    required String title,
    required String body,
  }) async => scheduled[id] = (at, title, body);

  @override
  Future<void> cancelEsimCardReminder(int id) async => cancelled.add(id);
}

const _iccid = '89852244541252273005';
const _gb = 1073741824;

Map<String, dynamic> _answer(String state, {int? left, bool daily = false}) {
  final now = DateTime.now();
  final active = state != 'installed';
  return {
    'ok': true,
    'state': state,
    'daily': daily,
    'total': 5 * _gb,
    'used': 5 * _gb - (left ?? 5 * _gb),
    'left': left ?? 5 * _gb,
    if (active)
      'until': now
          .add(Duration(days: state == 'expired' ? -1 : 28, hours: 1))
          .toUtc()
          .toIso8601String(),
    if (active) 'updated': now.toUtc().toIso8601String(),
    if (!active)
      'before': now.add(const Duration(days: 180)).toUtc().toIso8601String(),
  };
}

void main() {
  late List<String> asked;
  late _Reminders reminders;
  late Map<String, dynamic> Function() reply;
  var online = true;

  EsimTrafficService service() => EsimTrafficService(
    reminders: reminders,
    client: MockClient((request) async {
      asked.add(request.body);
      if (!online) throw const SocketException('offline');
      return http.Response.bytes(utf8.encode(jsonEncode(reply())), 200);
    }),
  );

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    asked = [];
    online = true;
    reminders = _Reminders();
    EsimTrafficService.instance = service();
  });

  Future<void> show(
    WidgetTester tester, {
    double scale = 1,
    bool enabled = false,
    double width = 328,
  }) async {
    await tester.pumpWidget(
      RepaintBoundary(
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          locale: const Locale('ru'),
          supportedLocales: const [Locale('ru'), Locale('en')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          theme: ThemeData(
            fontFamily: 'Roboto',
            colorScheme: ColorScheme.fromSeed(
              seedColor: const Color(0xFF3276CD),
              primary: const Color(0xFF3276CD),
            ),
          ),
          home: MediaQuery(
            data: MediaQueryData(textScaler: TextScaler.linear(scale)),
            child: Scaffold(
              body: Align(
                alignment: Alignment.topCenter,
                child: SizedBox(
                  width: width,
                  child: EsimCardTrafficStrip(
                    iccid: _iccid,
                    name: 'Таиланд',
                    enabled: enabled,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> save(WidgetTester tester, String name) async {
    final dir = Platform.environment['TRAFFIC_SHOTS'];
    if (dir == null) return;
    final boundary = tester.renderObject<RenderRepaintBoundary>(
      find.byType(RepaintBoundary).first,
    );
    await tester.runAsync(() async {
      final image = await boundary.toImage(pixelRatio: 2);
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      File('$dir/$name.png')
        ..createSync(recursive: true)
        ..writeAsBytesSync(data!.buffer.asUint8List());
    });
  }

  setUpAll(() async {
    final root = Platform.environment['FLUTTER_ROOT'];
    if (root == null) return;
    Future<void> font(String family, List<String> files) async {
      final loader = FontLoader(family);
      for (final f in files) {
        final file = File('$root/bin/cache/artifacts/material_fonts/$f');
        if (!file.existsSync()) return;
        loader.addFont(
          Future.value(ByteData.sublistView(file.readAsBytesSync())),
        );
      }
      await loader.load();
    }

    await font('Roboto', ['Roboto-Regular.ttf', 'Roboto-Medium.ttf']);
    await font('MaterialIcons', ['MaterialIcons-Regular.otf']);
  });

  void phone(WidgetTester tester, {double height = 560}) {
    tester.view.physicalSize = Size(720, height);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
  }

  testWidgets('nothing is sent before the tap', (tester) async {
    phone(tester);
    await show(tester);
    expect(find.text('Остаток трафика'), findsOneWidget);
    expect(asked, isEmpty);
    await save(tester, '1-button');
  });

  testWidgets('balance after the tap, reminder a day before', (tester) async {
    phone(tester);
    reply = () => _answer('active', left: (4.4 * _gb).round());
    await show(tester);
    await tester.tap(find.text('Остаток трафика'));
    await tester.pumpAndSettle();
    expect(asked.single, '{"iccid":"$_iccid"}');
    // The number is shown once, in the row itself.
    expect(find.textContaining('4,4 ГБ'), findsOneWidget);
    expect(find.textContaining('28 дней, до '), findsOneWidget);
    expect(find.text('Купить ещё'), findsNothing);
    // Fold and unfold with the same row; the number stays visible.
    await tester.tap(find.text('Остаток: 4,4 ГБ из 5 ГБ'));
    await tester.pumpAndSettle();
    expect(find.textContaining('28 дней'), findsNothing);
    await save(tester, '2-active-folded');
    await tester.tap(find.text('Остаток: 4,4 ГБ из 5 ГБ'));
    await tester.pumpAndSettle();
    expect(find.textContaining('28 дней'), findsOneWidget);
    expect(asked, hasLength(1));
    final r = reminders.scheduled.values.single;
    expect(r.$1.difference(DateTime.now()).inDays, 27);
    expect(r.$2, startsWith('eSIM Таиланд заканчивается завтра в '));
    expect(r.$3, startsWith('Осталось 4,4 ГБ на '));
    await save(tester, '2-active');
  });

  testWidgets('low balance offers to buy', (tester) async {
    phone(tester);
    reply = () => _answer('active', left: 336 * 1048576);
    await show(tester);
    await tester.tap(find.text('Остаток трафика'));
    await tester.pumpAndSettle();
    expect(find.text('Остаток: 336 МБ из 5 ГБ'), findsOneWidget);
    expect(find.text('Купить ещё'), findsOneWidget);
    expect(find.byType(FilledButton), findsNothing);
    await save(tester, '3-low');
  });

  testWidgets('waiting for the trip', (tester) async {
    phone(tester);
    reply = () => _answer('installed');
    await show(tester);
    await tester.tap(find.text('Остаток трафика'));
    await tester.pumpAndSettle();
    expect(find.text('Срок начнётся в поездке.'), findsOneWidget);
    expect(find.textContaining('Активируйте до '), findsOneWidget);
    expect(reminders.scheduled, isEmpty);
    await save(tester, '4-waiting');
  });

  testWidgets('used up, ended, daily', (tester) async {
    phone(tester);
    for (final (state, daily, text, shot) in [
      ('used', false, 'Трафик закончился', '5-used'),
      ('expired', false, 'Срок закончился', '5-expired'),
      ('active', true, 'Осталось 28 дней', '7-daily'),
    ]) {
      SharedPreferences.setMockInitialValues({});
      EsimTrafficService.instance = service();
      reply = () => _answer(state, left: 4 * _gb, daily: daily);
      await tester.pumpWidget(const SizedBox());
      await show(tester);
      await tester.tap(find.text('Остаток трафика'));
      await tester.pumpAndSettle();
      expect(find.text(text), findsOneWidget);
      expect(
        find.text('Купить ещё'),
        state == 'active' ? findsNothing : findsOneWidget,
      );
      await save(tester, shot);
    }
  });

  testWidgets('after a restart the row is folded with the number', (
    tester,
  ) async {
    phone(tester);
    reply = () => _answer('active', left: 336 * 1048576);
    await EsimTrafficService.instance.load(_iccid);
    EsimTrafficService.instance = service();
    await show(tester);
    expect(find.text('Остаток: 336 МБ из 5 ГБ'), findsOneWidget);
    expect(find.text('Купить ещё'), findsNothing);
    await save(tester, '3-low-folded');
  });

  testWidgets('unknown eSIM folds back', (tester) async {
    phone(tester);
    reply = () => {'ok': false, 'error': 'unknown'};
    await show(tester);
    await tester.tap(find.text('Остаток трафика'));
    await tester.pumpAndSettle();
    expect(
      find.text(
        'Остаток виден только для eSIM с esimcard.ru',
      ),
      findsOneWidget,
    );
    await save(tester, '6-unavailable');
    EsimTrafficService.instance.collapse();
    await tester.pumpAndSettle();
    expect(find.text('Остаток трафика'), findsOneWidget);
  });

  testWidgets('offline: error first time, last data later', (tester) async {
    phone(tester);
    online = false;
    await show(tester);
    await tester.tap(find.text('Остаток трафика'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Проверьте интернет'), findsOneWidget);
    await save(tester, '8-offline-first');
    online = true;
    reply = () => _answer('active', left: 4 * _gb);
    await tester.tap(find.text('Остаток трафика'));
    await tester.pumpAndSettle();
    expect(find.text('Остаток: 4 ГБ из 5 ГБ'), findsOneWidget);
    online = false;
    await tester.tap(find.byIcon(Icons.refresh_rounded));
    await tester.pumpAndSettle();
    expect(find.text('Остаток: 4 ГБ из 5 ГБ'), findsOneWidget);
    expect(find.textContaining('Нет связи'), findsOneWidget);
    await save(tester, '9-offline-later');
  });

  testWidgets('large system font fits', (tester) async {
    phone(tester);
    reply = () => _answer('active', left: 336 * 1048576);
    await show(tester, scale: 1.6);
    await tester.tap(find.text('Остаток трафика'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await save(tester, '10-large-font');
  });

  test('remembered, refreshed not more than once an hour, forgotten', () async {
    reply = () => {
      ..._answer('active', left: 4 * _gb),
      'apn': '',
    };
    await EsimTrafficService.instance.load(_iccid);
    final restarted = service();
    await restarted.refreshIfStale(_iccid);
    expect(restarted.traffic(_iccid)!.left, 4 * _gb);
    expect(asked, hasLength(1));

    final prefs = await SharedPreferences.getInstance();
    final saved = jsonDecode(prefs.getString('esimcard_traffic')!) as Map;
    (saved[_iccid] as Map)['fetchedAt'] = DateTime.now()
        .subtract(const Duration(hours: 2))
        .toUtc()
        .toIso8601String();
    await prefs.setString('esimcard_traffic', jsonEncode(saved));
    final later = service();
    await later.refreshIfStale(_iccid);
    expect(asked, hasLength(2));

    await later.forget(_iccid);
    expect(later.traffic(_iccid), isNull);
    expect(reminders.cancelled, isNotEmpty);
    await service().refreshIfStale(_iccid);
    expect(asked, hasLength(2));
  });

  testWidgets('hide on a foreign card and bring it back', (tester) async {
    phone(tester);
    reply = () => {'ok': false, 'error': 'unknown'};
    await show(tester);
    await tester.tap(find.text('Остаток трафика'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Скрыть на этой карточке'));
    await tester.pumpAndSettle();
    expect(find.text('Остаток трафика'), findsNothing);
    expect(find.text('Строка скрыта'), findsOneWidget);
    await save(tester, '11-hidden');
    await tester.tap(find.text('Вернуть'));
    await tester.pumpAndSettle();
    expect(find.text('Остаток трафика'), findsOneWidget);

    // Hidden after a restart too; the switch off and on brings it back.
    await EsimTrafficService.instance.setHidden(_iccid, true);
    final restarted = service();
    await restarted.restore();
    expect(restarted.isShown(_iccid), isFalse);
    await restarted.setEnabled(false);
    await restarted.setEnabled(true);
    expect(restarted.isShown(_iccid), isTrue);
  });

  testWidgets('no hide link on our eSIMs', (tester) async {
    phone(tester);
    reply = () => _answer('active', left: 4 * _gb);
    await show(tester);
    await tester.tap(find.text('Остаток трафика'));
    await tester.pumpAndSettle();
    expect(find.text('Скрыть на этой карточке'), findsNothing);
  });

  test('switched off: no requests, reminder cancelled, saved', () async {
    reply = () => _answer('active', left: 4 * _gb);
    await EsimTrafficService.instance.load(_iccid);
    await EsimTrafficService.instance.setEnabled(false);
    expect(reminders.cancelled, contains(EsimTrafficService.reminderId(_iccid)));
    final restarted = service();
    await restarted.refreshIfStale(_iccid);
    expect(restarted.enabled, isFalse);
    expect(asked, hasLength(1));
    // On again: refreshed at once, so that the reminder is set again.
    await restarted.setEnabled(true);
    await restarted.refreshIfStale(_iccid);
    expect(asked, hasLength(2));
    expect(restarted.traffic(_iccid)!.left, 4 * _gb);
  });

  testWidgets('no button for Russian operators', (tester) async {
    phone(tester);
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: EsimCardTrafficStrip(iccid: '8970120000000000001', name: 'Т2'),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Остаток трафика'), findsNothing);
    expect(asked, isEmpty);
    expect(EsimTrafficService.isRussian('8999701560000000001'), isFalse);
    expect(EsimTrafficService.isRussian(_iccid), isFalse);
  });

  test('a foreign number is not sent at all', () async {
    await EsimTrafficService.instance.load('12345');
    expect(asked, isEmpty);
    expect(EsimTrafficService.instance.isUnavailable('12345'), isTrue);
  });

  const helpTitle = 'Помощь';
  const apnNote =
      'Для eSIM с esimcard.ru он указан на странице вашей eSIM, ссылка в письме.';

  testWidgets('steps only on the enabled eSIM', (tester) async {
    phone(tester, height: 1000);
    await show(tester);
    expect(find.text(helpTitle), findsNothing);
    await show(tester, enabled: true);
    expect(find.text('Остаток трафика'), findsOneWidget);
    expect(find.text(helpTitle), findsOneWidget);
    // Both in one row on a usual phone.
    expect(
      tester.getCenter(find.text(helpTitle)).dy,
      tester.getCenter(find.text('Остаток трафика')).dy,
    );
    await save(tester, '20-help-folded-before-tap');
    await tester.tap(find.text(helpTitle));
    await tester.pumpAndSettle();
    expect(find.text(apnNote), findsOneWidget);
    expect(find.text('Нет интернета?'), findsOneWidget);
    expect(find.text('Подробная инструкция'), findsOneWidget);
    expect(asked, isEmpty);
    await save(tester, '21-help-open-before-tap');
  });

  testWidgets('our eSIM: APN in the box, one part open at a time', (
    tester,
  ) async {
    phone(tester, height: 1000);
    reply = () => {
      ..._answer('active', left: (4.4 * _gb).round()),
      'apn': 'internet',
    };
    await show(tester, enabled: true);
    await tester.tap(find.text('Остаток трафика'));
    await tester.pumpAndSettle();
    expect(find.textContaining('28 дней'), findsOneWidget);
    await save(tester, '22-help-balance-open');
    await tester.tap(find.text(helpTitle));
    await tester.pumpAndSettle();
    expect(find.textContaining('28 дней'), findsNothing);
    expect(find.text('internet'), findsOneWidget);
    expect(find.text(apnNote), findsNothing);
    expect(
      tester.getCenter(find.text(helpTitle)).dy,
      tester.getCenter(find.text('Остаток: 4,4 ГБ из 5 ГБ')).dy,
    );
    await save(tester, '23-help-ours');

    String? copied;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          copied = (call.arguments as Map)['text'] as String;
        }
        return null;
      },
    );
    await tester.tap(find.text('internet'));
    await tester.pumpAndSettle();
    expect(copied, 'internet');
    expect(find.text('APN скопирован'), findsOneWidget);

    await tester.tap(find.text('Остаток: 4,4 ГБ из 5 ГБ'));
    await tester.pumpAndSettle();
    expect(find.text('internet'), findsNothing);
    expect(find.textContaining('28 дней'), findsOneWidget);

    // Kept for the time without internet.
    online = false;
    EsimTrafficService.instance = service();
    await tester.pumpWidget(const SizedBox());
    await show(tester, enabled: true);
    await tester.tap(find.text(helpTitle));
    await tester.pumpAndSettle();
    expect(find.text('internet'), findsOneWidget);
  });

  testWidgets('foreign eSIM: the balance button goes after one tap', (
    tester,
  ) async {
    phone(tester, height: 1000);
    reply = () => {'ok': false, 'error': 'unknown'};
    await show(tester, enabled: true);
    await tester.tap(find.text('Остаток трафика'));
    await tester.pumpAndSettle();
    expect(find.text('Остаток виден только для eSIM с esimcard.ru'), findsOneWidget);
    await save(tester, '24-help-foreign-tapped');
    await tester.tap(find.text(helpTitle));
    await tester.pumpAndSettle();
    expect(find.text('Остаток трафика'), findsOneWidget);
    expect(find.text(apnNote), findsNothing);

    // The notification shade is not "the app was opened again".
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(find.text('Остаток трафика'), findsOneWidget);
    for (final state in [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
    await tester.pumpAndSettle();
    expect(find.text('Остаток трафика'), findsNothing);
    expect(find.text(helpTitle), findsOneWidget);
    await save(tester, '25-help-foreign-later');

    // The same after a restart; the card menu brings it back.
    final restarted = service();
    await restarted.restore();
    expect(restarted.isShown(_iccid), isFalse);
    expect(restarted.isHidden(_iccid), isTrue);
    await restarted.setHidden(_iccid, false);
    expect(restarted.isShown(_iccid), isTrue);
  });

  testWidgets('no internet at the first tap does not hide the button', (
    tester,
  ) async {
    phone(tester, height: 1000);
    online = false;
    await show(tester, enabled: true);
    await tester.tap(find.text('Остаток трафика'));
    await tester.pumpAndSettle();
    final restarted = service();
    await restarted.restore();
    expect(restarted.isShown(_iccid), isTrue);
  });

  testWidgets('no steps when the data or the plan has ended', (tester) async {
    phone(tester);
    for (final state in ['used', 'expired', 'cancelled']) {
      SharedPreferences.setMockInitialValues({});
      EsimTrafficService.instance = service();
      reply = () => _answer(state, left: 0);
      await tester.pumpWidget(const SizedBox());
      await show(tester, enabled: true);
      await tester.tap(find.text('Остаток трафика'));
      await tester.pumpAndSettle();
      expect(find.text(helpTitle), findsNothing);
    }
  });

  testWidgets('no steps on a Russian SIM', (tester) async {
    phone(tester);
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: EsimCardTrafficStrip(
            iccid: '8970120000000000001',
            name: 'Т2',
            enabled: true,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(Text), findsNothing);
  });

  testWidgets('the balance setting does not switch the steps off', (
    tester,
  ) async {
    phone(tester, height: 1000);
    await EsimTrafficService.instance.setEnabled(false);
    await show(tester, enabled: true);
    expect(find.text('Остаток трафика'), findsNothing);
    expect(find.text(helpTitle), findsOneWidget);
  });

  testWidgets('a longer balance is still in one row', (tester) async {
    phone(tester);
    reply = () => {
      ..._answer('active', left: (30.4 * _gb).round()),
      'total': 35 * _gb,
      'apn': 'internet',
    };
    await EsimTrafficService.instance.load(_iccid);
    await show(tester, enabled: true);
    expect(
      tester.getCenter(find.text(helpTitle)).dy,
      tester.getCenter(find.text('Остаток: 30,4 ГБ из 35 ГБ')).dy,
    );
    await save(tester, '27-help-longer');
  });

  testWidgets('hide the help on one card and bring it back', (tester) async {
    phone(tester, height: 1100);
    reply = () => {
      ..._answer('active', left: (4.4 * _gb).round()),
      'apn': 'internet',
    };
    await EsimTrafficService.instance.load(_iccid);
    await show(tester, enabled: true);
    await tester.tap(find.text(helpTitle));
    await tester.pumpAndSettle();
    await save(tester, '28-help-with-hide');
    await tester.tap(find.text('Скрыть на этой карточке'));
    await tester.pumpAndSettle();
    expect(find.text(helpTitle), findsNothing);
    expect(find.text('Нет интернета?'), findsNothing);
    expect(find.text('Помощь скрыта'), findsOneWidget);
    // The balance is not touched.
    expect(find.text('Остаток: 4,4 ГБ из 5 ГБ'), findsOneWidget);
    await save(tester, '29-help-hidden');
    await tester.tap(find.text('Вернуть'));
    await tester.pumpAndSettle();
    expect(find.text(helpTitle), findsOneWidget);
    expect(find.text('Нет интернета?'), findsNothing);

    // Hidden after a restart too, and only on this card.
    await EsimTrafficService.instance.setHelpHidden(_iccid, true);
    final restarted = service();
    await restarted.restore();
    expect(restarted.isHelpHidden(_iccid), isTrue);
    expect(restarted.isHelpHidden('8900000000000000001'), isFalse);
    expect(restarted.isShown(_iccid), isTrue);
    // Deleted from the module: installed again, it has the help again.
    await restarted.forget(_iccid);
    expect(restarted.isHelpHidden(_iccid), isFalse);
  });

  testWidgets('narrow screen and large font fit', (tester) async {
    phone(tester, height: 2000);
    reply = () => {
      ..._answer('active', left: (4.4 * _gb).round()),
      'apn': 'internet',
    };
    await EsimTrafficService.instance.load(_iccid);
    await show(tester, enabled: true, scale: 1.6, width: 288);
    await tester.tap(find.text(helpTitle));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await save(tester, '26-help-large-font');
  });

  test('balance saved by 6090 is asked again to get the APN', () async {
    reply = () => _answer('active', left: 4 * _gb);
    await EsimTrafficService.instance.load(_iccid);
    reply = () => {..._answer('active', left: 4 * _gb), 'apn': 'internet'};
    final updated = service();
    await updated.refreshIfStale(_iccid);
    expect(updated.traffic(_iccid)!.apn, 'internet');
    expect(asked, hasLength(2));
    await updated.refreshIfStale(_iccid);
    expect(asked, hasLength(2));
  });

  const page = 'https://esimcard.ru/my-esim#0123456789abcdefghijkl';

  testWidgets('top up the same eSIM: enough, low, used up', (tester) async {
    phone(tester);
    for (final (state, left, shot) in [
      ('active', (3.2 * _gb).round(), '30-topup'),
      ('active', 750 * 1048576, '31-topup-low'),
      ('used', 0, '32-topup-used'),
    ]) {
      SharedPreferences.setMockInitialValues({});
      EsimTrafficService.instance = service();
      reply = () => {
        ..._answer(state, left: left),
        'apn': 'internet',
        'topup': page,
      };
      await tester.pumpWidget(const SizedBox());
      await show(tester, enabled: true);
      await tester.tap(find.text('Остаток трафика'));
      await tester.pumpAndSettle();
      expect(find.text('Пополнить'), findsOneWidget);
      expect(find.text('Купить ещё'), findsNothing);
      expect(
        find.text('нужен Wi\u2011Fi'),
        state == 'used' ? findsOneWidget : findsNothing,
      );
      await save(tester, shot);
    }
  });

  testWidgets('used up fits a narrow screen and a large font', (tester) async {
    phone(tester);
    reply = () => {..._answer('used', left: 0), 'topup': page};
    await EsimTrafficService.instance.load(_iccid);
    await show(tester, scale: 1.6, width: 288);
    expect(tester.takeException(), isNull);
    expect(find.text('Пополнить'), findsOneWidget);
    await save(tester, '33-topup-used-large-font');
  });

  testWidgets('no top-up: no link, daily, ended, waiting, other site', (
    tester,
  ) async {
    phone(tester);
    for (final (state, daily, link) in [
      ('active', false, null),
      ('active', true, page),
      ('expired', false, page),
      ('installed', false, page),
      ('used', false, 'https://example.com/my-esim#1'),
    ]) {
      SharedPreferences.setMockInitialValues({});
      EsimTrafficService.instance = service();
      reply = () => {
        ..._answer(state, left: _gb ~/ 2, daily: daily),
        'topup': ?link,
      };
      await tester.pumpWidget(const SizedBox());
      await show(tester);
      await tester.tap(find.text('Остаток трафика'));
      await tester.pumpAndSettle();
      expect(find.text('Пополнить'), findsNothing, reason: '$state $daily');
    }
  });

  test('foreign eSIM never gets the link', () async {
    reply = () => {'ok': false, 'error': 'unknown', 'topup': page};
    await EsimTrafficService.instance.load(_iccid);
    expect(EsimTrafficService.instance.traffic(_iccid), isNull);
    expect(EsimTrafficService.instance.isForeign(_iccid), isTrue);
  });

  test('after the top-up page the balance is asked on return', () async {
    final s = EsimTrafficService.instance;
    reply = () => {
      ..._answer('active', left: _gb),
      'apn': '',
      'topup': page,
    };
    await s.load(_iccid);
    await s.refreshIfStale(_iccid);
    expect(asked, hasLength(1));

    s.topupOpened(_iccid);
    await s.refreshIfStale(_iccid); // not paid yet
    expect(asked, hasLength(2));
    reply = () => {
      ..._answer('active', left: 2 * _gb),
      'total': 6 * _gb,
      'apn': '',
      'topup': page,
    };
    await s.refreshIfStale(_iccid);
    expect(s.traffic(_iccid)!.total, 6 * _gb);
    expect(asked, hasLength(3));
    await s.refreshIfStale(_iccid); // the new balance is here, enough
    expect(asked, hasLength(3));
  });

  test('balance saved by 6091 is asked again to get the link', () async {
    reply = () => {..._answer('active', left: _gb), 'apn': ''};
    await EsimTrafficService.instance.load(_iccid);
    final prefs = await SharedPreferences.getInstance();
    final saved = jsonDecode(prefs.getString('esimcard_traffic')!) as Map;
    (saved[_iccid] as Map).remove('topup');
    await prefs.setString('esimcard_traffic', jsonEncode(saved));
    reply = () => {
      ..._answer('active', left: _gb),
      'apn': '',
      'topup': page,
    };
    final updated = service();
    await updated.refreshIfStale(_iccid);
    expect(updated.traffic(_iccid)!.topup, page);
    expect(asked, hasLength(2));
  });

  EuiccProfile profile({String? nickname}) => EuiccProfile(
    iccid: _iccid,
    name: 'Supplier name',
    nickname: nickname,
    enabled: true,
  );

  Future<(String, String)> titles(
    WidgetTester tester,
    EuiccProfile p, {
    String language = 'ru',
  }) async {
    late (String, String) result;
    await tester.pumpWidget(
      Localizations(
        key: UniqueKey(),
        locale: Locale(language),
        delegates: const [DefaultWidgetsLocalizations.delegate],
        child: Builder(
          builder: (context) {
            result = (
              EsimCardTitle.card(context, p),
              EsimCardTitle.of(context, p),
            );
            return const SizedBox();
          },
        ),
      ),
    );
    await tester.pumpAndSettle();
    return result;
  }

  testWidgets('country and volume instead of the supplier name', (
    tester,
  ) async {
    const old = ('Supplier name', 'Supplier name');
    const mb = 1048576;
    expect(await titles(tester, profile()), old);
    for (final (extra, title) in [
      ({'place': 'Турция', 'total': _gb}, 'Турция, 1 ГБ'),
      ({'place': 'Турция', 'total': 500 * mb}, 'Турция, 500 МБ'),
      ({'place': 'Турция', 'total': 3 * _gb}, 'Турция, 3 ГБ'),
      (
        {'place': 'Китай', 'daily': true, 'perDay': 500 * mb},
        'Китай, 500 МБ в день',
      ),
      ({'place': 'Китай', 'daily': true, 'perDay': 0}, 'Китай'),
    ]) {
      reply = () => {..._answer('active', left: 100 * mb), ...extra};
      await EsimTrafficService.instance.load(_iccid);
      expect(await titles(tester, profile()), (title, title));
      // The name given by the person wins.
      expect(await titles(tester, profile(nickname: 'Отпуск')), (
        'Отпуск',
        'Отпуск',
      ));
      expect(await titles(tester, profile(), language: 'en'), old);
    }
    reply = () => {..._answer('active'), 'place': ''};
    await EsimTrafficService.instance.load(_iccid);
    expect(await titles(tester, profile()), old);
  });

  testWidgets('the reminder has the same name as the card', (tester) async {
    phone(tester);
    reply = () => {..._answer('active', left: 4 * _gb), 'place': 'Турция'};
    await show(tester);
    await tester.tap(find.text('Остаток трафика'));
    await tester.pumpAndSettle();
    expect(reminders.scheduled.values.single.$2, contains('eSIM Турция, 5 ГБ '));
  });

  test('the name is saved, an answer without it is asked again', () async {
    reply = () => {
      ..._answer('active'),
      'apn': 'internet',
      'place': 'Турция',
      'flag': 'TR',
    };
    await EsimTrafficService.instance.load(_iccid);
    final next = service();
    await next.restore();
    expect(next.traffic(_iccid)!.title, 'Турция, 5 ГБ');
    await next.refreshIfStale(_iccid);
    expect(asked, hasLength(1));

    SharedPreferences.setMockInitialValues({
      'esimcard_traffic': jsonEncode({
        _iccid: {
          ..._answer('active'),
          'apn': 'internet',
          'topup': '',
          'fetchedAt': DateTime.now().toUtc().toIso8601String(),
        },
      }),
    });
    final updated = service();
    await updated.restore();
    expect(updated.traffic(_iccid)!.title, isNull);
    await updated.refreshIfStale(_iccid);
    expect(asked, hasLength(2));
    expect(updated.traffic(_iccid)!.title, 'Турция, 5 ГБ');
  });

  testWidgets('flag of the trip country is in the app', (tester) async {
    expect(EsimCardTitle.flagAsset(profile()), isNull);
    // All countries sold on 30.12.2026.
    const sold =
        'AE AM AT AZ BA BE BG CN CY CZ DE DK DO EE EG ES FI FR GB GE GR HK HR '
        'HU ID IE IN IS IT JO JP KG KH KR KZ LA LK LT LU MA ME MT MX MY NL NO '
        'OM PH PL PT RO RS SA SE SG SI SK TH TJ TR TZ US UZ VN';
    for (final code in sold.split(' ')) {
      expect(File('assets/flags/$code.png').existsSync(), isTrue, reason: code);
    }
    reply = () => {..._answer('active'), 'place': 'Таиланд', 'flag': 'TH'};
    await EsimTrafficService.instance.load(_iccid);
    final asset = EsimCardTitle.flagAsset(profile());
    expect(asset, 'assets/flags/TH.png');
    // A renamed card has the flag too.
    expect(EsimCardTitle.flagAsset(profile(nickname: 'Отпуск')), asset);
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Image.asset(asset!),
      ),
    );
    await tester.runAsync(
      () => precacheImage(
        AssetImage(asset),
        tester.element(find.byType(Image)),
        onError: (e, _) => fail('$e'),
      ),
    );
    for (final bad in ['', 'th', '../X', 'THA']) {
      reply = () => {..._answer('active'), 'flag': bad};
      await EsimTrafficService.instance.load(_iccid);
      expect(EsimCardTitle.flagAsset(profile()), isNull, reason: bad);
    }
  });
}
