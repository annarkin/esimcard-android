import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nlpa2/l10n/app_localizations.dart';
import 'package:nlpa2/widgets/profiles_screen/esimcard_module_missing.dart';
import 'package:nlpa2/widgets/profiles_screen/state_messages.dart';

void main() {
  setUpAll(() async {
    final root = Platform.environment['FLUTTER_ROOT'];
    if (root == null) return;
    for (final (family, name) in [
      ('Roboto', 'Roboto-Regular.ttf'),
      ('MaterialIcons', 'MaterialIcons-Regular.otf'),
    ]) {
      final file = File('$root/bin/cache/artifacts/material_fonts/$name');
      if (!file.existsSync()) continue;
      final loader = FontLoader(family)
        ..addFont(Future.value(ByteData.sublistView(file.readAsBytesSync())));
      await loader.load();
    }
  });

  Future<void> show(
    WidgetTester tester, {
    required VoidCallback onAdd,
    required VoidCallback onRefresh,
    double scale = 1,
  }) async {
    tester.view.physicalSize = const Size(720, 1480);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      RepaintBoundary(
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          locale: const Locale('ru'),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          theme: ThemeData(
            fontFamily: 'Roboto',
            colorScheme: ColorScheme.fromSeed(
              seedColor: const Color(0xFF3276CD),
              primary: const Color(0xFF3276CD),
            ),
          ),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: TextScaler.linear(scale)),
            child: child!,
          ),
          home: Scaffold(
            body: NoProfilesState(onAdd: onAdd, onRefresh: onRefresh),
            bottomNavigationBar: const EsimCardSupportBar(),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('empty module: add, buy, refresh', (tester) async {
    var added = 0, refreshed = 0;
    await show(tester, onAdd: () => added++, onRefresh: () => refreshed++);
    expect(find.text('Модуль готов'), findsOneWidget);
    expect(find.text('Ещё нет eSIM? Купить'), findsOneWidget);
    expect(find.byType(OutlinedButton), findsNWidgets(2));
    expect(
      find.text('С eSIM от EsimCard остаток трафика виден прямо в приложении'),
      findsOneWidget,
    );
    await tester.tap(find.text('Добавить eSIM'));
    await tester.tap(find.text('Обновить'));
    await tester.pumpAndSettle();
    expect((added, refreshed), (1, 1));

    final dir = Platform.environment['TRAFFIC_SHOTS'];
    if (dir == null) return;
    final boundary = tester.renderObject<RenderRepaintBoundary>(
      find.byType(RepaintBoundary).first,
    );
    await tester.runAsync(() async {
      final image = await boundary.toImage(pixelRatio: 2);
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      File('$dir/30-empty-module.png')
        ..createSync(recursive: true)
        ..writeAsBytesSync(data!.buffer.asUint8List());
    });
  });

  testWidgets('large font fits', (tester) async {
    await show(tester, onAdd: () {}, onRefresh: () {}, scale: 1.6);
    expect(tester.takeException(), isNull);
    expect(find.text('Добавить eSIM'), findsOneWidget);
  });
}
