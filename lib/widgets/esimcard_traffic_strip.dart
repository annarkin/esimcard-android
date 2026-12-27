import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../services/esim_traffic_service.dart';
import '../settings/app_settings.dart';
import 'common/loading_spinner.dart';
import 'profiles_screen/esimcard_module_missing.dart';

/// EsimCard: bottom strip of an eSIM card with the data balance.
/// Texts agreed with Anton (27.12.2026).
class EsimCardTrafficStrip extends StatefulWidget {
  final String iccid;
  final String name;

  const EsimCardTrafficStrip({
    super.key,
    required this.iccid,
    required this.name,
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
    if (state == AppLifecycleState.resumed) _refresh();
  }

  void _refresh() {
    if (mounted) _service.refreshIfStale(widget.iccid, reminder: _reminder);
  }

  void _load() => _service.load(widget.iccid, reminder: _reminder);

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
    if (EsimTrafficService.isRussian(widget.iccid)) {
      return const SizedBox.shrink();
    }
    return ListenableBuilder(
      listenable: _service,
      builder: (context, _) => _content(context),
    );
  }

  Widget _content(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurface.withValues(alpha: 0.65);
    final small = TextStyle(fontSize: 12, height: 1.4, color: muted);
    final t = _service.traffic(widget.iccid);
    final loading = _service.isLoading(widget.iccid);
    final failed = _service.hasFailed(widget.iccid);

    if (t == null) {
      if (_service.isUnavailable(widget.iccid)) {
        return _frame(
          theme,
          Text(
            _ru
                ? 'Остаток виден только у eSIM, купленных на esimcard.ru.'
                : 'Balance is shown only for eSIMs bought at esimcard.ru.',
            style: small,
          ),
        );
      }
      return _frame(
        theme,
        Row(
          children: [
            if (loading)
              const LoadingSpinner(size: 16, strokeWidth: 2)
            else
              Icon(
                Icons.data_usage_rounded,
                size: 18,
                color: theme.colorScheme.primary,
              ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                loading
                    ? (_ru ? 'Проверяем…' : 'Checking…')
                    : failed
                    ? (_ru
                          ? 'Не удалось получить данные. Проверьте интернет и нажмите ещё раз.'
                          : 'Could not get data. Check the internet and tap again.')
                    : (_ru ? 'Остаток трафика' : 'Data balance'),
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: loading ? muted : theme.colorScheme.primary,
                ),
              ),
            ),
          ],
        ),
        onTap: loading ? null : _load,
      );
    }

    final now = DateTime.now();
    final state = t.stateAt(now);
    final big = TextStyle(
      fontSize: 16,
      fontWeight: FontWeight.w600,
      color: theme.colorScheme.onSurface,
    );

    if (state == 'used' || state == 'expired') {
      return _frame(
        theme,
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              state == 'used'
                  ? (_ru ? 'Трафик закончился' : 'No data left')
                  : (_ru ? 'Срок закончился' : 'Plan has ended'),
              style: big,
            ),
            _buy(theme),
          ],
        ),
      );
    }
    if (state == 'cancelled') {
      return _frame(
        theme,
        Text(
          _ru
              ? 'eSIM отменена. Напишите в поддержку.'
              : 'eSIM is cancelled. Contact support.',
          style: small,
        ),
      );
    }
    if (state != 'active') {
      return _frame(
        theme,
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (!t.daily) Text(_volume(t.total), style: big),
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
        ),
      );
    }

    final low = t.lowAt(now);
    final color = low ? theme.colorScheme.error : theme.colorScheme.primary;
    final rest = t.until == null ? '' : _rest(t.until!);
    final updated = t.updated;
    return _frame(
      theme,
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  t.daily
                      ? (_ru ? 'Осталось $rest' : '$rest left')
                      : (_ru
                            ? '${_volume(t.left)} из ${_volume(t.total)}'
                            : '${_volume(t.left)} of ${_volume(t.total)}'),
                  style: low ? big.copyWith(color: color) : big,
                ),
              ),
              if (!t.daily) ...[
                const SizedBox(width: 8),
                Text(rest, style: small),
              ],
            ],
          ),
          if (!t.daily && t.total > 0)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 7),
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
                    if (t.daily)
                      Text(
                        _ru
                            ? 'Израсходовано всего ${_volume(t.used)}'
                            : 'Used in total ${_volume(t.used)}',
                        style: small,
                      ),
                    if (t.until != null)
                      Text(
                        _ru
                            ? 'До ${_day(t.until!)}, ${_time(t.until!)}'
                            : 'Until ${_day(t.until!)}, ${_time(t.until!)}',
                        style: small,
                      ),
                    if (updated != null)
                      Text(
                        _ru
                            ? 'Обновлено ${_day(updated)}, ${_time(updated)}'
                            : 'Updated ${_day(updated)}, ${_time(updated)}',
                        style: small.copyWith(fontSize: 11),
                      ),
                    if (failed) _offline(small),
                  ],
                ),
              ),
              _refreshButton(theme, loading),
            ],
          ),
          if (low) _buy(theme),
        ],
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
    width: 44,
    height: 44,
    child: loading
        ? const Center(child: LoadingSpinner(size: 18, strokeWidth: 2))
        : IconButton(
            onPressed: _load,
            tooltip: _ru ? 'Обновить' : 'Refresh',
            icon: Icon(
              Icons.refresh_rounded,
              size: 22,
              color: theme.colorScheme.primary,
            ),
          ),
  );

  /// A small link, the same size as "Остаток трафика" (Anton, 27.12.2026).
  Widget _buy(ThemeData theme) => Align(
    alignment: AlignmentDirectional.centerStart,
    child: InkWell(
      onTap: () => launchUrl(
        Uri.parse(EsimCardSupportBar.tariffsUrl),
        mode: LaunchMode.externalApplication,
      ),
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(0, 10, 12, 6),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.shopping_cart_outlined,
              size: 18,
              color: theme.colorScheme.primary,
            ),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                _ru ? 'Купить ещё' : 'Buy more',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: theme.colorScheme.primary,
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );

  Widget _frame(ThemeData theme, Widget child, {VoidCallback? onTap}) =>
      Container(
        width: double.infinity,
        decoration: BoxDecoration(
          border: Border(
            top: BorderSide(
              color: theme.colorScheme.onSurface.withValues(alpha: 0.1),
            ),
          ),
        ),
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
            child: child,
          ),
        ),
      );
}
