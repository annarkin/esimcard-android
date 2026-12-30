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

  /// Null in answers saved before 6091: not asked yet. Empty: not known.
  final String? apn;

  /// Page of this eSIM where it can be topped up. Empty: it cannot be.
  /// Null in answers saved before 6092: not asked yet.
  final String? topup;

  /// Country of the plan in Russian, "Турция". Empty: not known.
  /// Null in answers saved before 6092: not asked yet.
  final String? place;

  /// Country code of the trip for the flag, "TR". Empty: not known.
  /// Null in answers saved before 6092: not asked yet.
  final String? flag;

  /// Data per day of a daily plan, 0 if not known.
  final int perDay;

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
    this.apn,
    this.topup,
    this.place,
    this.flag,
    this.perDay = 0,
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
      apn: j['apn'] as String?,
      topup: j['topup'] as String?,
      place: j['place'] as String?,
      flag: j['flag'] as String?,
      perDay: n('perDay'),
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
    if (apn != null) 'apn': apn,
    if (topup != null) 'topup': topup,
    if (place != null) 'place': place,
    if (flag != null) 'flag': flag,
    if (perDay > 0) 'perDay': perDay,
  };

  /// The saved answer can be old: the plan may have ended since then.
  String stateAt(DateTime now) =>
      state == 'active' && until != null && !until!.isAfter(now)
      ? 'expired'
      : state;

  /// Only our own page, and only while the eSIM can still take more data.
  Uri? topupAt(DateTime now) {
    final link = topup ?? '';
    return !daily &&
            const {'active', 'used'}.contains(stateAt(now)) &&
            (until == null || until!.isAfter(now)) &&
            link.startsWith('https://esimcard.ru/my-esim#')
        ? Uri.tryParse(link)
        : null;
  }

  /// Card title: "Турция, 5 ГБ", "Китай, 500 МБ в день". Null: not known, the
  /// name from the supplier stays. Agreed with Anton 30.12.2026.
  String? get title {
    final country = (place ?? '').trim();
    if (country.isEmpty) return null;
    if (daily) {
      return perDay > 0 ? '$country, ${volumeRu(perDay)} в день' : country;
    }
    return total > 0 ? '$country, ${volumeRu(total)}' : country;
  }

  static String volumeRu(int bytes) {
    final mb = bytes / 1048576;
    if (mb < 1000) return '${mb.round()} МБ';
    var gb = (mb / 1024).toStringAsFixed(1);
    if (gb.endsWith('.0')) gb = gb.substring(0, gb.length - 2);
    return '${gb.replaceAll('.', ',')} ГБ';
  }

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
  static const Duration topupWatch = Duration(minutes: 30);
  static const String _prefsKey = 'esimcard_traffic';
  static const String _enabledKey = 'esimcard_traffic_enabled';
  static const String _hiddenKey = 'esimcard_traffic_hidden';
  static const String _helpHiddenKey = 'esimcard_help_hidden';

  final Logger _log = Logger('EsimTrafficService');
  final http.Client _client;
  final LocalNotificationService _reminders;

  final Map<String, EsimTraffic> _saved = {};
  final Set<String> _loading = {};
  final Set<String> _failed = {};
  final Map<String, DateTime> _lastTry = {};
  final Set<String> _hidden = {};
  final Set<String> _helpHidden = {};
  final Set<String> _refreshNow = {};

  /// The top-up page was opened: until this time ask on every return.
  final Map<String, DateTime> _topupUntil = {};

  /// Found to be bought elsewhere: hidden when the app is opened again.
  final Set<String> _hideLater = {};
  bool _enabled = true;
  bool _ready = false;
  String? _unavailable;
  Future<void>? _restoring;

  /// Settings > Appearance > "Остаток трафика".
  bool get enabled => _enabled;

  /// The saved data is read, so the rows can be drawn.
  bool get ready => _ready;

  /// The server does not know this eSIM: it was not bought at esimcard.ru.
  bool isForeign(String iccid) {
    final key = _clean(iccid);
    return _hidden.contains(key) ||
        _hideLater.contains(key) ||
        _unavailable == key;
  }

  /// The row was hidden on this card only.
  bool isHidden(String iccid) => _hidden.contains(_clean(iccid));

  /// "Помощь" was hidden on this card only.
  bool isHelpHidden(String iccid) => _helpHidden.contains(_clean(iccid));

  /// Whether the card has the row at all.
  bool isShown(String iccid) =>
      _ready && _enabled && !isRussian(iccid) && !isHidden(iccid);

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
      _enabled = prefs.getBool(_enabledKey) ?? true;
      _hidden.addAll(prefs.getStringList(_hiddenKey) ?? const []);
      _helpHidden.addAll(prefs.getStringList(_helpHiddenKey) ?? const []);
      final raw = prefs.getString(_prefsKey) ?? '{}';
      (jsonDecode(raw) as Map<String, dynamic>).forEach((iccid, value) {
        _saved.putIfAbsent(
          iccid,
          () => EsimTraffic.fromJson(value as Map<String, dynamic>),
        );
        // Saved by an older version: get what it did not know.
        final t = _saved[iccid]!;
        if (t.apn == null || t.topup == null || t.flag == null) {
          _refreshNow.add(iccid);
        }
      });
    } catch (e) {
      _log.warning('Could not read saved balances: ${e.runtimeType}');
    }
    _ready = true;
    notifyListeners();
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

  /// Off: no rows, no requests, no reminders. On again: hidden rows are back.
  Future<void> setEnabled(bool value) async {
    await restore();
    if (_enabled == value) return;
    _enabled = value;
    _unavailable = null;
    if (value) {
      _hidden.clear();
      _hideLater.clear();
      // Reminders were cancelled, the next refresh sets them again.
      _refreshNow.addAll(_saved.keys);
    }
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_enabledKey, value);
      await prefs.setStringList(_hiddenKey, _hiddenToSave);
    } catch (e) {
      _log.warning('Could not save the balance setting: ${e.runtimeType}');
    }
    if (!value) {
      for (final key in _saved.keys.toList()) {
        await _reminders.cancelEsimCardReminder(reminderId(key));
      }
    }
  }

  Future<void> setHidden(String iccid, bool value) async {
    await restore();
    final key = _clean(iccid);
    final wasLater = _hideLater.remove(key);
    final changed = value ? _hidden.add(key) : _hidden.remove(key);
    if (!changed && !wasLater) return;
    if (_unavailable == key) _unavailable = null;
    notifyListeners();
    await _storeHidden();
  }

  Future<void> setHelpHidden(String iccid, bool value) async {
    await restore();
    final key = _clean(iccid);
    if (!(value ? _helpHidden.add(key) : _helpHidden.remove(key))) return;
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(_helpHiddenKey, _helpHidden.toList());
    } catch (e) {
      _log.warning('Could not save hidden help: ${e.runtimeType}');
    }
  }

  List<String> get _hiddenToSave => {..._hidden, ..._hideLater}.toList();

  Future<void> _storeHidden() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(_hiddenKey, _hiddenToSave);
    } catch (e) {
      _log.warning('Could not save hidden rows: ${e.runtimeType}');
    }
  }

  /// The person has seen the "not available" line. Saved as hidden at once, so
  /// after a restart the row is gone; until then it stays where it is.
  Future<void> _markForeign(String key) async {
    _unavailable = key;
    await restore();
    if (_hidden.contains(key) || !_hideLater.add(key)) return;
    await _storeHidden();
  }

  /// The app was left and opened again without a restart.
  void reopened() {
    if (_hideLater.isEmpty) return;
    _hidden.addAll(_hideLater);
    if (_hideLater.contains(_unavailable)) _unavailable = null;
    _hideLater.clear();
    notifyListeners();
  }

  /// The "not available" line is folded when the user goes to another eSIM.
  void collapse() {
    if (_unavailable == null) return;
    _unavailable = null;
    notifyListeners();
  }

  /// The person went to the top-up page: the balance may change soon.
  void topupOpened(String iccid) =>
      _topupUntil[_clean(iccid)] = DateTime.now().add(topupWatch);

  /// Opening the app: only eSIMs the user has asked about before.
  Future<void> refreshIfStale(
    String iccid, {
    TrafficReminder? Function(EsimTraffic)? reminder,
  }) async {
    await restore();
    if (!isShown(iccid)) return;
    final key = _clean(iccid);
    final saved = _saved[key];
    if (saved == null) return;
    final now = DateTime.now();
    if (_topupUntil[key]?.isAfter(now) ?? false) {
      await load(iccid, reminder: reminder);
      return;
    }
    if (saved.stateAt(now) == 'expired' || saved.state == 'cancelled') return;
    if (now.difference(saved.fetchedAt) < refreshEvery &&
        !_refreshNow.contains(key)) {
      return;
    }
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
      await _markForeign(key);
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
        // No link in the answer: this eSIM cannot be topped up.
        final fresh = EsimTraffic.fromJson({
          'topup': '',
          'place': '',
          'flag': '',
          ...json,
        });
        if (fresh.total > (_saved[key]?.total ?? fresh.total)) {
          _topupUntil.remove(key);
        }
        _saved[key] = fresh;
        _refreshNow.remove(key);
        await _store();
        // Show the balance first: the reminder may ask for a permission.
        _loading.remove(key);
        notifyListeners();
        await _remind(key, fresh, reminder);
      } else if (json['error'] == 'unknown' && !_saved.containsKey(key)) {
        await _markForeign(key);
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
    if (reminder == null || !_enabled) return;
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
    await setHidden(iccid, false);
    await setHelpHidden(iccid, false);
    _topupUntil.remove(key);
    if (_saved.remove(key) == null) return;
    await _store();
    await _reminders.cancelEsimCardReminder(reminderId(key));
    notifyListeners();
  }
}
