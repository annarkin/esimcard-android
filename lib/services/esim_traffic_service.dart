import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:logging/logging.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'local_notification_service.dart';

/// Answer of the EsimCard server about one eSIM.
class EsimTraffic {
  final String state; // active, installed, used, expired, cancelled
  final bool daily;
  final int total;
  final int used;
  final int left;
  final DateTime? until;
  final DateTime? before;
  final DateTime? updated;
  final DateTime fetchedAt;

  const EsimTraffic({
    required this.state,
    required this.daily,
    required this.total,
    required this.used,
    required this.left,
    required this.fetchedAt,
    this.until,
    this.before,
    this.updated,
  });

  factory EsimTraffic.fromJson(Map<String, dynamic> j) {
    int n(String k) => (j[k] as num?)?.toInt() ?? 0;
    DateTime? d(String k) => DateTime.tryParse('${j[k] ?? ''}')?.toLocal();
    return EsimTraffic(
      state: '${j['state']}',
      daily: j['daily'] == true,
      total: n('total'),
      used: n('used'),
      left: n('left'),
      until: d('until'),
      before: d('before'),
      updated: d('updated'),
      fetchedAt: d('fetchedAt') ?? DateTime.now(),
    );
  }

  Map<String, dynamic> toJson() => {
    'state': state,
    'daily': daily,
    'total': total,
    'used': used,
    'left': left,
    'until': until?.toUtc().toIso8601String(),
    'before': before?.toUtc().toIso8601String(),
    'updated': updated?.toUtc().toIso8601String(),
    'fetchedAt': fetchedAt.toUtc().toIso8601String(),
  };

  /// The saved answer can be old: the plan may have ended since then.
  String stateAt(DateTime now) =>
      state == 'active' && until != null && !until!.isAfter(now)
      ? 'expired'
      : state;

  bool lowAt(DateTime now) =>
      (until != null && until!.difference(now) < const Duration(days: 1)) ||
      (!daily && total > 0 && left / total <= 0.2);
}

/// Reminder text, built by the widget in the app language.
typedef TrafficReminder = ({String title, String body});

/// EsimCard: data balance of eSIMs bought at esimcard.ru.
///
/// Nothing is sent until the user taps "Остаток трафика" on a card. After a
/// successful answer that eSIM is remembered and refreshed at most once an hour
/// while the app is open.
class EsimTrafficService extends ChangeNotifier {
  EsimTrafficService({http.Client? client, LocalNotificationService? reminders})
    : _client = client ?? http.Client(),
      _reminders = reminders ?? LocalNotificationService();

  static EsimTrafficService instance = EsimTrafficService();

  static final Uri endpoint = Uri.parse(
    'https://n8n.xn--80aibmkl4ad.xn--p1ai:8443/webhook/app-esim',
  );
  static const Duration refreshEvery = Duration(hours: 1);
  static const Duration retryEvery = Duration(minutes: 5);
  static const String _prefsKey = 'esimcard_traffic';

  final Logger _log = Logger('EsimTrafficService');
  final http.Client _client;
  final LocalNotificationService _reminders;

  final Map<String, EsimTraffic> _saved = {};
  final Set<String> _loading = {};
  final Set<String> _failed = {};
  final Map<String, DateTime> _lastTry = {};
  String? _unavailable;
  Future<void>? _restoring;

  EsimTraffic? traffic(String iccid) => _saved[_clean(iccid)];
  bool isLoading(String iccid) => _loading.contains(_clean(iccid));
  bool hasFailed(String iccid) => _failed.contains(_clean(iccid));
  bool isUnavailable(String iccid) => _unavailable == _clean(iccid);

  static String _clean(String iccid) => iccid.replaceAll(RegExp(r'\D'), '');

  /// SIMs of Russian operators (MTS 8970101, MegaFon 8970102, T2 8970120,
  /// Beeline 8970199): never sold at esimcard.ru, so no balance button.
  static bool isRussian(String iccid) => _clean(iccid).startsWith('89701');

  Future<void> restore() => _restoring ??= _restore();

  Future<void> _restore() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_prefsKey);
      if (raw == null) return;
      (jsonDecode(raw) as Map<String, dynamic>).forEach((iccid, value) {
        _saved.putIfAbsent(
          iccid,
          () => EsimTraffic.fromJson(value as Map<String, dynamic>),
        );
      });
      notifyListeners();
    } catch (e) {
      _log.warning('Could not read saved balances: ${e.runtimeType}');
    }
  }

  Future<void> _store() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _prefsKey,
        jsonEncode(_saved.map((k, v) => MapEntry(k, v.toJson()))),
      );
    } catch (e) {
      _log.warning('Could not save balances: ${e.runtimeType}');
    }
  }

  /// The "not available" line is folded when the user goes to another eSIM.
  void collapse() {
    if (_unavailable == null) return;
    _unavailable = null;
    notifyListeners();
  }

  /// Opening the app: only eSIMs the user has asked about before.
  Future<void> refreshIfStale(
    String iccid, {
    TrafficReminder? Function(EsimTraffic)? reminder,
  }) async {
    await restore();
    final key = _clean(iccid);
    final saved = _saved[key];
    if (saved == null) return;
    final now = DateTime.now();
    if (saved.stateAt(now) == 'expired' || saved.state == 'cancelled') return;
    if (now.difference(saved.fetchedAt) < refreshEvery) return;
    final tried = _lastTry[key];
    if (tried != null && now.difference(tried) < retryEvery) return;
    await load(iccid, reminder: reminder);
  }

  Future<void> load(
    String iccid, {
    TrafficReminder? Function(EsimTraffic)? reminder,
  }) async {
    final key = _clean(iccid);
    if (_loading.contains(key)) return;
    if (!_saved.containsKey(key)) _unavailable = null;
    _failed.remove(key);
    if (!RegExp(r'^89\d{16,18}$').hasMatch(key)) {
      _unavailable = key;
      notifyListeners();
      return;
    }
    _loading.add(key);
    _lastTry[key] = DateTime.now();
    notifyListeners();
    try {
      final response = await _client
          .post(
            endpoint,
            headers: const {'content-type': 'application/json'},
            body: jsonEncode({'iccid': key}),
          )
          .timeout(const Duration(seconds: 25));
      final json =
          jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
      if (json['ok'] == true) {
        final fresh = EsimTraffic.fromJson(json);
        _saved[key] = fresh;
        await _store();
        // Show the balance first: the reminder may ask for a permission.
        _loading.remove(key);
        notifyListeners();
        await _remind(key, fresh, reminder);
      } else if (json['error'] == 'unknown' && !_saved.containsKey(key)) {
        _unavailable = key;
      } else {
        _failed.add(key);
      }
    } catch (e) {
      // The number of the eSIM must not get into the log.
      _log.warning('Balance request failed: ${e.runtimeType}');
      _failed.add(key);
    } finally {
      _loading.remove(key);
      notifyListeners();
    }
  }

  /// Stable across launches, so that a new answer replaces the old reminder.
  @visibleForTesting
  static int reminderId(String iccid) {
    var h = 0;
    for (final c in iccid.codeUnits) {
      h = (h * 31 + c) & 0x0fffffff;
    }
    return 0x20000000 | h;
  }

  Future<void> _remind(
    String key,
    EsimTraffic t,
    TrafficReminder? Function(EsimTraffic)? reminder,
  ) async {
    if (reminder == null) return;
    final id = reminderId(key);
    final at = t.until?.subtract(const Duration(days: 1));
    final text = t.stateAt(DateTime.now()) == 'active' ? reminder(t) : null;
    if (at == null || text == null || !at.isAfter(DateTime.now())) {
      await _reminders.cancelEsimCardReminder(id);
      return;
    }
    await _reminders.scheduleEsimCardReminder(
      id: id,
      at: at,
      title: text.title,
      body: text.body,
    );
  }

  /// The eSIM was deleted from the module.
  Future<void> forget(String iccid) async {
    await restore();
    final key = _clean(iccid);
    if (_unavailable == key) _unavailable = null;
    _failed.remove(key);
    if (_saved.remove(key) == null) return;
    await _store();
    await _reminders.cancelEsimCardReminder(reminderId(key));
    notifyListeners();
  }
}
