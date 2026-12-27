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
import 'package:nlpa2/services/esim_traffic_service.dart';
import 'package:nlpa2/services/local_notification_service.dart';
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
      return http.Response(jsonEncode(reply()), 200);
    }),
  );

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    asked = [];
    online = true;
    reminders = _Reminders();
    EsimTrafficService.instance = service();
  });

  Future<void> show(WidgetTester tester, {double scale = 1, String? shot}) async {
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
            child: const Scaffold(
              body: Align(
                alignment: Alignment.topCenter,
                child: SizedBox(
                  width: 328,
                  child: EsimCardTrafficStrip(iccid: _iccid, name: 'Таиланд'),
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

  void phone(WidgetTester tester) {
    tester.view.physicalSize = const Size(720, 560);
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
        'Остаток виден только у eSIM, купленных на esimcard.ru.',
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
    reply = () => _answer('active', left: 4 * _gb);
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
}
