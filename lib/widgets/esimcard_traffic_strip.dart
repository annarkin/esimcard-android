import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../services/esim_traffic_service.dart';
import '../services/sim_settings_service.dart';
import '../settings/app_settings.dart';
import 'common/loading_spinner.dart';
import 'profiles_screen/esimcard_module_missing.dart';

/// EsimCard: bottom strip of an eSIM card with the data balance and, on the
/// enabled eSIM, "Помощь" with the "Нет интернета?" steps.
/// Texts agreed with Anton (27.12.2026 - 29.12.2026).
class EsimCardTrafficStrip extends StatefulWidget {
  final String iccid;
  final String name;

  /// Only one eSIM of the module is on, so the steps are shown once.
  final bool enabled;

  static const String guideUrl = 'https://esimcard.ru/internet';

  const EsimCardTrafficStrip({
    super.key,
    required this.iccid,
    required this.name,
    this.enabled = false,
  });

  @override
  State<EsimCardTrafficStrip> createState() => _EsimCardTrafficStripState();
}

class _EsimCardTrafficStripState extends State<EsimCardTrafficStrip>
    with WidgetsBindingObserver {
  static const _monthsRu = [
    'января', 'февраля', 'марта', 'апреля', 'мая', 'июня', //
    'июля', 'августа', 'сентября', 'октября', 'ноября', 'декабря',
  ];
  static const _monthsEn = [
    'January', 'February', 'March', 'April', 'May', 'June', //
    'July', 'August', 'September', 'October', 'November', 'December',
  ];

  EsimTrafficService get _service => EsimTrafficService.instance;
  bool _ru = true;
  bool _open = false;
  bool _help = false;
  bool _left = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) => _refresh());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _ru = esimCardRussian(context);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Not for the notification shade or a permission dialog.
    if (state == AppLifecycleState.paused) _left = true;
    if (state != AppLifecycleState.resumed) return;
    if (_left) _service.reopened();
    _left = false;
    _refresh();
  }

  void _refresh() {
    if (mounted) _service.refreshIfStale(widget.iccid, reminder: _reminder);
  }

  void _load() => _service.load(widget.iccid, reminder: _reminder);

  /// The answer to the first tap is shown open.
  void _firstTap() {
    _open = true;
    _help = false;
    _load();
  }

  TrafficReminder? _reminder(EsimTraffic t) {
    if (!AppSettings().enableScheduledNotifications || t.until == null) {
      return null;
    }
    final time = _time(t.until!);
    final day = _day(t.updated ?? t.fetchedAt);
    return (
      title: _ru
          ? 'eSIM ${widget.name} заканчивается завтра в $time'
          : 'eSIM ${widget.name} ends tomorrow at $time',
      body: t.daily
          ? (_ru
                ? 'Израсходовано всего ${_volume(t.used)} на $day'
                : 'Used in total ${_volume(t.used)} as of $day')
          : (_ru
                ? 'Осталось ${_volume(t.left)} на $day'
                : '${_volume(t.left)} left as of $day'),
    );
  }

  String _volume(int bytes) {
    final mb = bytes / 1048576;
    if (mb < 1000) return '${mb.round()} ${_ru ? 'МБ' : 'MB'}';
    var gb = (mb / 1024).toStringAsFixed(1);
    if (gb.endsWith('.0')) gb = gb.substring(0, gb.length - 2);
    return '${_ru ? gb.replaceAll('.', ',') : gb} ${_ru ? 'ГБ' : 'GB'}';
  }

  String _time(DateTime d) =>
      '${d.hour.toString().padLeft(2, '0')}:'
      '${d.minute.toString().padLeft(2, '0')}';
  String _day(DateTime d) =>
      '${d.day} ${(_ru ? _monthsRu : _monthsEn)[d.month - 1]}';

  String _plural(int n, String one, String few, String many) {
    final d = n % 10, h = n % 100;
    if (d == 1 && h != 11) return '$n $one';
    if (d >= 2 && d <= 4 && (h < 12 || h > 14)) return '$n $few';
    return '$n $many';
  }

  String _rest(DateTime until) {
    final left = until.difference(DateTime.now());
    if (left.inHours < 1) return _ru ? 'меньше часа' : 'less than an hour';
    if (left.inHours < 24) {
      return _ru
          ? _plural(left.inHours, 'час', 'часа', 'часов')
          : '${left.inHours} h';
    }
    return _ru
        ? _plural(left.inDays, 'день', 'дня', 'дней')
        : '${left.inDays} d';
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _service,
      builder: (context, _) {
        if (_service.isShown(widget.iccid)) return _content(context);
        return _canHelp ? _helpOnly(context) : const SizedBox.shrink();
      },
    );
  }

  /// Not when the data or the plan has ended: the steps would not help.
  bool get _canHelp {
    if (!widget.enabled ||
        !_service.ready ||
        _service.isHelpHidden(widget.iccid) ||
        EsimTrafficService.isRussian(widget.iccid)) {
      return false;
    }
    final t = _service.traffic(widget.iccid);
    return t == null ||
        !const {
          'used',
          'expired',
          'cancelled',
        }.contains(t.stateAt(DateTime.now()));
  }

  void _toggleHelp() {
    setState(() {
      _help = !_help;
      if (_help) _open = false;
    });
    if (_help && _service.isUnavailable(widget.iccid)) _service.collapse();
  }

  /// The balance row is hidden or switched off.
  Widget _helpOnly(BuildContext context) {
    final theme = Theme.of(context);
    return _frame(
      theme,
      title: _helpTitle,
      color: theme.colorScheme.primary,
      onTap: _toggleHelp,
      body: _help ? _helpBody(theme) : null,
      endsWithLink: true,
    );
  }

  /// Not "Нет интернета?": in the row it would look like an error.
  String get _helpTitle => _ru ? 'Помощь' : 'Help';

  Widget _helpBody(ThemeData theme) {
    final scheme = theme.colorScheme;
    final small = TextStyle(
      fontSize: 12,
      height: 1.4,
      color: scheme.onSurface.withValues(alpha: 0.65),
    );
    final strong = TextStyle(
      fontWeight: FontWeight.w600,
      color: scheme.onSurface,
    );
    final apn = _service.traffic(widget.iccid)?.apn ?? '';

    // Text between asterisks is bold.
    Widget step(int n, String text, [Widget? more]) {
      final parts = text.split('*');
      return Padding(
        padding: const EdgeInsets.only(bottom: 5),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('$n.', style: small),
            const SizedBox(width: 6),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text.rich(
                    TextSpan(
                      children: [
                        for (var i = 0; i < parts.length; i++)
                          TextSpan(
                            text: parts[i],
                            style: i.isOdd ? strong : null,
                          ),
                      ],
                    ),
                    style: small,
                  ),
                  ?more,
                ],
              ),
            ),
          ],
        ),
      );
    }

    final Widget? apnHint;
    if (apn.isNotEmpty) {
      apnHint = _apnBox(theme, apn);
    } else if (!_service.isForeign(widget.iccid)) {
      apnHint = Text(
        _ru
            ? 'Для eSIM с esimcard.ru он указан на странице вашей eSIM, ссылка в письме.'
            : 'For eSIMs from esimcard.ru it is on your eSIM page, the link is in the email.',
        style: small,
      );
    } else {
      apnHint = null;
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 4),
          child: Text(
            _ru ? 'Нет интернета?' : 'No internet?',
            style: small.merge(strong),
          ),
        ),
        step(
          1,
          _ru
              ? 'eSIM работает только в стране поездки. *До прилёта интернета не будет.*'
              : 'The eSIM works only in the country of your trip. *No internet before you arrive.*',
        ),
        step(
          2,
          _ru
              ? 'В настройках телефона выберите для *мобильного интернета* SIM-карту с модулем.'
              : 'In the phone settings choose the SIM with the module for *mobile data*.',
        ),
        step(
          3,
          _ru
              ? 'Включите для неё *роуминг данных*.'
              : 'Turn on *data roaming* for it.',
        ),
        step(
          4,
          _ru
              ? 'Проверьте APN: *Настройки → SIM-карты → карта с модулем → Точки доступа (APN)*.'
              : 'Check the APN: *Settings → SIM cards → the card with the module → Access point names*.',
          apnHint,
        ),
        step(5, _ru ? '*Перезагрузите телефон.*' : '*Restart the phone.*'),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: _link(
            theme,
            _ru ? 'Открыть настройки SIM-карт' : 'Open SIM card settings',
            SimSettingsService.open,
            padding: const EdgeInsetsDirectional.fromSTEB(0, 5, 24, 6),
          ),
        ),
        Wrap(
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            _link(
              theme,
              _ru ? 'Подробная инструкция' : 'Detailed guide',
              () => launchUrl(
                Uri.parse(EsimCardTrafficStrip.guideUrl),
                mode: LaunchMode.externalApplication,
              ),
              padding: const EdgeInsetsDirectional.fromSTEB(0, 5, 8, 6),
            ),
            Padding(
              padding: const EdgeInsets.only(top: 5, bottom: 6),
              child: Text(
                _ru ? 'нужен Wi\u2011Fi' : 'needs Wi\u2011Fi',
                style: small,
              ),
            ),
          ],
        ),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: _link(
            theme,
            _ru ? 'Скрыть на этой карточке' : 'Hide on this card',
            _hideHelp,
            padding: const EdgeInsetsDirectional.fromSTEB(0, 5, 24, 11),
          ),
        ),
      ],
    );
  }

  Widget _apnBox(ThemeData theme, String apn) {
    final primary = theme.colorScheme.primary;
    return Padding(
      padding: const EdgeInsets.only(top: 5),
      child: Tooltip(
        message: _ru ? 'Скопировать' : 'Copy',
        child: _plain(
          onTap: () => _copyApn(apn),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              color: primary.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Row(
              children: [
                Text('APN', style: TextStyle(fontSize: 12, color: primary)),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    apn,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: primary,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Icon(Icons.copy_rounded, size: 16, color: primary),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _copyApn(String apn) async {
    final messenger = ScaffoldMessenger.of(context);
    await Clipboard.setData(ClipboardData(text: apn));
    messenger
      ..clearSnackBars()
      ..showSnackBar(
        SnackBar(
          duration: const Duration(seconds: 2),
          behavior: SnackBarBehavior.floating,
          content: Text(_ru ? 'APN скопирован' : 'APN copied'),
        ),
      );
  }

  Widget _content(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurface.withValues(alpha: 0.65);
    final small = TextStyle(fontSize: 12, height: 1.4, color: muted);
    final primary = theme.colorScheme.primary;
    final t = _service.traffic(widget.iccid);
    final loading = _service.isLoading(widget.iccid);
    final failed = _service.hasFailed(widget.iccid);
    final label = _ru ? 'Остаток трафика' : 'Data balance';

    if (t == null) {
      final unavailable = _service.isUnavailable(widget.iccid);
      return _frame(
        theme,
        title: loading ? (_ru ? 'Проверяем…' : 'Checking…') : label,
        color: loading ? muted : primary,
        loading: loading,
        onTap: loading ? null : (unavailable ? _service.collapse : _firstTap),
        endsWithLink: unavailable,
        body: loading
            ? null
            : unavailable
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _ru
                        ? 'Остаток виден только для eSIM с esimcard.ru'
                        : 'The balance is shown only for eSIMs from esimcard.ru',
                    style: small,
                  ),
                  _link(
                    theme,
                    _ru ? 'Скрыть на этой карточке' : 'Hide on this card',
                    _hide,
                  ),
                ],
              )
            : failed
            ? Text(
                _ru
                    ? 'Не удалось получить данные. Проверьте интернет и нажмите ещё раз.'
                    : 'Could not get data. Check the internet and tap again.',
                style: small,
              )
            : null,
      );
    }

    final now = DateTime.now();
    final state = t.stateAt(now);
    final low = state == 'active' && t.lowAt(now);
    final rest = t.until == null ? '' : _rest(t.until!);
    final title = switch (state) {
      'used' => _ru ? 'Трафик закончился' : 'No data left',
      'expired' => _ru ? 'Срок закончился' : 'Plan has ended',
      'cancelled' => _ru ? 'eSIM отменена' : 'eSIM is cancelled',
      'active' when t.daily => _ru ? 'Осталось $rest' : '$rest left',
      'active' =>
        _ru
            ? 'Остаток: ${_volume(t.left)} из ${_volume(t.total)}'
            : 'Left: ${_volume(t.left)} of ${_volume(t.total)}',
      _ when t.daily => label,
      _ => '${_ru ? 'Остаток' : 'Left'}: ${_volume(t.total)}',
    };

    final topup = t.topupAt(now);

    // Nothing to open here: the link is in the row itself.
    if (state == 'used' || state == 'expired') {
      return _frame(
        theme,
        title: title,
        color: primary,
        trailing: topup == null
            ? _buy(theme)
            : Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // The page does not open through the eSIM without data.
                  Text(_ru ? 'нужен Wi\u2011Fi' : 'needs Wi\u2011Fi', style: small),
                  _topup(
                    theme,
                    topup,
                    padding: const EdgeInsetsDirectional.fromSTEB(8, 9, 16, 10),
                  ),
                ],
              ),
      );
    }

    final Widget body;
    if (state == 'cancelled') {
      body = Text(
        _ru ? 'Напишите в поддержку.' : 'Contact support.',
        style: small,
      );
    } else if (state == 'active') {
      body = _active(
        theme,
        small,
        t,
        low: low,
        rest: rest,
        loading: loading,
        topup: topup,
      );
    } else {
      body = Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _ru
                      ? 'Срок начнётся в поездке.'
                      : 'The plan starts on your trip.',
                  style: small,
                ),
                if (t.before != null)
                  Text(
                    _ru
                        ? 'Активируйте до ${_day(t.before!)} ${t.before!.year}.'
                        : 'Activate before ${_day(t.before!)} ${t.before!.year}.',
                    style: small,
                  ),
                if (failed) _offline(small),
              ],
            ),
          ),
          _refreshButton(theme, loading),
        ],
      );
    }

    return _frame(
      theme,
      title: title,
      color: low ? theme.colorScheme.error : primary,
      onTap: () {
        setState(() {
          _open = !_open;
          _help = false;
        });
        if (_open) _refresh();
      },
      body: _open ? body : null,
      endsWithLink: low || topup != null,
    );
  }

  Widget _active(
    ThemeData theme,
    TextStyle small,
    EsimTraffic t, {
    required bool low,
    required String rest,
    required bool loading,
    required Uri? topup,
  }) {
    const linkPadding = EdgeInsetsDirectional.fromSTEB(0, 4, 24, 10);
    final color = low ? theme.colorScheme.error : theme.colorScheme.primary;
    final updated = t.updated;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (!t.daily && t.total > 0)
            Padding(
              padding: const EdgeInsets.only(top: 2, bottom: 7),
              child: LinearProgressIndicator(
                value: (t.left / t.total).clamp(0.0, 1.0),
                minHeight: 6,
                borderRadius: BorderRadius.circular(3),
                color: color,
                backgroundColor: theme.colorScheme.onSurface.withValues(
                  alpha: 0.1,
                ),
              ),
            ),
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (t.until != null)
                    Text(_until(t, rest), style: small),
                  if (t.daily)
                    Text(
                      _ru
                          ? 'Израсходовано всего ${_volume(t.used)}'
                          : 'Used in total ${_volume(t.used)}',
                      style: small,
                    ),
                  if (updated != null)
                    Text(
                      _ru
                          ? 'Обновлено ${_day(updated)}, ${_time(updated)}'
                          : 'Updated ${_day(updated)}, ${_time(updated)}',
                      style: small,
                    ),
                  if (_service.hasFailed(widget.iccid)) _offline(small),
                ],
              ),
            ),
            _refreshButton(theme, loading),
          ],
        ),
        if (low || topup != null)
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: topup != null
                ? _topup(theme, topup, padding: linkPadding)
                : _buy(theme, padding: linkPadding),
          ),
      ],
    );
  }

  String _until(EsimTraffic t, String rest) {
    final at = '${_day(t.until!)}, ${_time(t.until!)}';
    if (t.daily) return _ru ? 'До $at' : 'Until $at';
    return _ru ? '$rest, до $at' : '$rest left, until $at';
  }

  /// Only for eSIMs bought elsewhere. Back: "Вернуть", the card menu, or the
  /// switch in the settings.
  void _hide() {
    final service = _service;
    final iccid = widget.iccid;
    _undoBar(
      _ru ? 'Строка скрыта' : 'The row is hidden',
      () => service.setHidden(iccid, false),
    );
    service.setHidden(iccid, true);
  }

  /// Back: "Вернуть" or the card menu. A new eSIM has its own help.
  void _hideHelp() {
    final service = _service;
    final iccid = widget.iccid;
    _undoBar(
      _ru ? 'Помощь скрыта' : 'Help is hidden',
      () => service.setHelpHidden(iccid, false),
    );
    _help = false;
    service.setHelpHidden(iccid, true);
  }

  void _undoBar(String text, VoidCallback undo) {
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(
        SnackBar(
          duration: const Duration(seconds: 6),
          persist: false,
          behavior: SnackBarBehavior.floating,
          content: Text(text),
          action: SnackBarAction(
            label: _ru ? 'Вернуть' : 'Undo',
            onPressed: undo,
          ),
        ),
      );
  }

  Widget _offline(TextStyle style) => Text(
    _ru
        ? 'Нет связи. Показаны последние данные.'
        : 'No connection. Showing the latest data.',
    style: style,
  );

  Widget _refreshButton(ThemeData theme, bool loading) => SizedBox(
    width: 40,
    height: 40,
    child: loading
        ? const Align(
            alignment: AlignmentDirectional.centerEnd,
            child: LoadingSpinner(size: 16, strokeWidth: 2),
          )
        : IconButton(
            onPressed: _load,
            padding: EdgeInsets.zero,
            // Under the arrow of the row, at the same right edge.
            alignment: AlignmentDirectional.centerEnd,
            tooltip: _ru ? 'Обновить' : 'Refresh',
            icon: Icon(
              Icons.refresh_rounded,
              size: 18,
              color: theme.colorScheme.primary,
            ),
          ),
  );

  /// A small link, the same size as "Остаток трафика" (Anton, 27.12.2026).
  Widget _link(
    ThemeData theme,
    String text,
    VoidCallback onTap, {
    EdgeInsetsGeometry padding = const EdgeInsetsDirectional.fromSTEB(
      0,
      4,
      24,
      10,
    ),
  }) => _plain(
    onTap: onTap,
    child: Padding(
      padding: padding,
      child: Text(
        text,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: theme.colorScheme.primary,
        ),
      ),
    ),
  );

  Widget _buy(ThemeData theme, {EdgeInsetsGeometry? padding}) => _link(
    theme,
    _ru ? 'Купить ещё' : 'Buy more',
    () => launchUrl(
      Uri.parse(EsimCardSupportBar.tariffsUrl),
      mode: LaunchMode.externalApplication,
    ),
    padding:
        padding ?? const EdgeInsetsDirectional.fromSTEB(24, 9, 16, 10),
  );

  /// Opens the page of this eSIM on the site: the amount and the payment are
  /// there. Agreed with Anton 29.12.2026.
  /// A plan with a daily limit gets more days, not gigabytes.
  Widget _topup(
    ThemeData theme,
    Uri page, {
    required EdgeInsetsGeometry padding,
  }) {
    final daily = _service.traffic(widget.iccid)?.daily ?? false;
    final text = daily
        ? (_ru ? 'Продлить' : 'Extend')
        : (_ru ? 'Пополнить' : 'Top up');
    return _link(theme, text, () {
      _service.topupOpened(widget.iccid);
      launchUrl(page, mode: LaunchMode.externalApplication);
    }, padding: padding);
  }

  /// Tappable text without any outline or pressed background.
  Widget _plain({required VoidCallback? onTap, required Widget child}) =>
      Semantics(
        button: true,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: child,
        ),
      );

  /// Thin line, one small row, and the details when it is open.
  Widget _frame(
    ThemeData theme, {
    required String title,
    required Color color,
    VoidCallback? onTap,
    Widget? body,
    Widget? trailing,
    bool loading = false,
    // The link has its own bottom space, so that it is easier to tap.
    bool endsWithLink = false,
  }) {
    // The title of the steps-only row is the steps themselves.
    final withHelp = _canHelp && trailing == null && title != _helpTitle;
    final help = withHelp && _help;
    final shown = help ? _helpBody(theme) : body;
    final linkLast = help || endsWithLink;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Divider(
          height: 1,
          thickness: 0.5,
          indent: 16,
          endIndent: 16,
          color: theme.colorScheme.onSurface.withValues(alpha: 0.15),
        ),
        if (withHelp)
          // A tap between the titles must not open the card menu behind the row.
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () {},
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                spacing: 8,
                children: [
                  _half(
                    title,
                    color,
                    open: body != null && !help,
                    loading: loading,
                    onTap: onTap ?? (loading ? () {} : null),
                  ),
                  _half(
                    _helpTitle,
                    theme.colorScheme.primary,
                    open: help,
                    onTap: _toggleHelp,
                  ),
                ],
              ),
            ),
          )
        else if (trailing != null)
          Padding(
            padding: const EdgeInsets.only(left: 16),
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: color,
                  ),
                ),
                trailing,
              ],
            ),
          )
        else
          _plain(
            // While loading the tap must not open the card menu behind the row.
            onTap: onTap ?? (loading ? () {} : null),
            child: Padding(
              padding: EdgeInsets.fromLTRB(16, 9, 16, body == null ? 10 : 3),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      title,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: color,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  if (loading)
                    const LoadingSpinner(size: 14, strokeWidth: 2)
                  else
                    Icon(
                      body == null
                          ? Icons.keyboard_arrow_down_rounded
                          : Icons.keyboard_arrow_up_rounded,
                      size: 18,
                      color: color,
                    ),
                ],
              ),
            ),
          ),
        AnimatedSize(
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOut,
          alignment: Alignment.topCenter,
          child: shown == null
              ? const SizedBox(width: double.infinity)
              : Padding(
                  padding: EdgeInsets.fromLTRB(16, 0, 16, linkLast ? 0 : 10),
                  child: SizedBox(width: double.infinity, child: shown),
                ),
        ),
      ],
    );
  }

  /// One of two titles in the row. They wrap on a narrow screen.
  Widget _half(
    String title,
    Color color, {
    required bool open,
    required VoidCallback? onTap,
    bool loading = false,
  }) => _plain(
    onTap: onTap,
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 9),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(
            child: Text(
              title,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: color,
              ),
            ),
          ),
          const SizedBox(width: 2),
          if (loading)
            const LoadingSpinner(size: 14, strokeWidth: 2)
          else
            Icon(
              open
                  ? Icons.keyboard_arrow_up_rounded
                  : Icons.keyboard_arrow_down_rounded,
              size: 18,
              color: color,
            ),
        ],
      ),
    ),
  );
}
