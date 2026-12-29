/* ПРОБНАЯ КОПИЯ my.js с пополнением. Клиентам ссылку не давать.
   EsimCard: страница «Ваша eSIM» (установка и остаток трафика).
   Ссылка: <страница>#<код ссылки>. Данные отдаёт сценарий n8n «EsimCard — страница «Ваша eSIM»». */
(function () {
  'use strict';
  var root = document.getElementById('ecmy');
  if (!root) return;
  var API = 'https://n8n.xn--80aibmkl4ad.xn--p1ai:8443/webhook/my-esim?t=';
  var BUY = 'https://esimcard.ru/esim', HELP = 'https://t.me/EsimcardHelp_bot', APP = 'https://esimcard.ru/app';
  var here = (document.currentScript && document.currentScript.src || 'https://easyeuicc.ru/install/my.js').replace(/[^/]*$/, '');
  var DEMO = { // примеры экранов без настоящих кодов
    'demo-new': { ok: true, state: 'new', title: 'Турция, 5 ГБ на 30 дней', total: 5368709120, used: 0, left: 5368709120, before: new Date(Date.now() + 180 * 864e5).toISOString(), iccid: '8900000000000000000', ac: 'LPA:1$example.com$PRIMER-NE-USTANAVLIVAT' },
    'demo-topup': { ok: true, state: 'active', title: 'Китай  5 ГБ  30 дней', total: 5368709120, used: 4402341478, left: 966367642, until: new Date(Date.now() + 12 * 864e5).toISOString(), updated: new Date(Date.now() - 36e5).toISOString(), iccid: '8900000000000000000', apn: 'cmlink' },
    'demo-used': { ok: true, state: 'used', title: 'Китай  5 ГБ  30 дней', total: 5368709120, used: 5368709120, left: 0, until: new Date(Date.now() + 12 * 864e5).toISOString(), iccid: '8900000000000000000' }
  };
  var DEMO_ITEMS = [[1, 7], [3, 15], [5, 30], [10, 30], [20, 30], [50, 30]];
  var OPTS = 'https://n8n.xn--80aibmkl4ad.xn--p1ai:8443/webhook/topup-options?t=';
  var ORDER = 'https://n8n.xn--80aibmkl4ad.xn--p1ai:8443/webhook/topup-order';
  var STORE = 'https://store.tildaapi.com/api/getproductslist/?storepartuid=';
  var PARTS = {"Китай":"395699334953","Турция":"592743348263","Таиланд":"600643061743","Грузия":"586486915473","ОАЭ":"616939656113","Армения":"569697190683","Египет":"397825714193","Казахстан":"793918511733","Азербайджан":"581970484143","Япония":"418616210393","Южная Корея":"713607595663","Индонезия":"969012032123","Узбекистан":"925549038793","Франция":"636349277873","Гонконг":"141814739133","Малайзия":"337623908763","Испания":"605623368223","Италия":"756166479263","Литва":"834086024733","Индия":"428700334083","Филиппины":"966079712883","США":"378214410793","Шри-Ланка":"393931372243","Вьетнам":"261659926403","Черногория":"623065256263","Оман":"297550069873","Греция":"901790926103","Камбоджа":"506445418263","Саудовская Аравия":"332207988813","Иордания":"269814316093","Лаос":"670970116973","Кыргызстан":"445948890443","Мексика":"325937870823","Доминикана":"135073459583","Таджикистан":"284578868343","Кипр":"462918612643","Марокко":"685912765013","Великобритания":"836750766813","Сербия":"763651675203","Танзания":"734496736733","Германия":"456940611653","Сингапур":"388650849133","Польша":"189133199773","Швеция":"999658967253","Чехия":"672858016443","Португалия":"553639292063","Австрия":"276838289823","Нидерланды":"107439014113","Болгария":"754289427383","Хорватия":"668832967763","Финляндия":"573974821033","Бельгия":"379829229313","Норвегия":"698801325023","Венгрия":"706173953023","Мальта":"223753180313","Дания":"416404429923","Исландия":"980322098083","Люксембург":"849025080443","Эстония":"141588560543","Ирландия":"562968433453","Словакия":"360838002993","Румыния":"638756132143","Словения":"622546606933","Китай, Гонконг и Макао":"112673961673","Босния и Герцеговина":"931606647217"};
  var top = { key: '', items: null, open: false, sel: 0 };
  var ua = navigator.userAgent, android = /Android/i.test(ua),
    ios = /iPhone|iPod|iPad/i.test(ua) || (/Macintosh/.test(ua) && navigator.maxTouchPoints > 1);
  var data = null, busy = false, seq = 0, token = '';

  var css = document.createElement('style');
  css.textContent = [
    '#ecmy{box-sizing:border-box;min-height:100vh;margin:0;padding:28px 20px 36px;background:linear-gradient(#eaf7ff,#fff 340px);color:#0f2433;font:400 17px/1.5 -apple-system,BlinkMacSystemFont,"Segoe UI",Roboto,Arial,sans-serif}',
    '#ecmy *{box-sizing:border-box;font-family:inherit}',
    '#ecmy .in{max-width:420px;margin:0 auto}',
    '#ecmy .top{display:flex;align-items:center;gap:14px;margin:0 0 20px}',
    '#ecmy .top img{width:52px;height:52px;border-radius:13px;display:block;flex:none}',
    '#ecmy h1{font-size:24px;font-weight:700;line-height:1.2;margin:0;padding:0;color:#0f2433}',
    '#ecmy .tar{margin:2px 0 0;color:#567080;font-size:15px;line-height:1.35}',
    '#ecmy .box{border:1px solid #d9e8f1;border-radius:18px;background:#fff;padding:20px;margin:0 0 16px}',
    '#ecmy h2{font-size:19px;font-weight:700;line-height:1.3;margin:0 0 8px;padding:0;color:#0f2433}',
    '#ecmy p{margin:0 0 12px;padding:0;color:#567080;font-size:15px;line-height:1.5}',
    '#ecmy .box>:last-child{margin-bottom:0}',
    '#ecmy .lab{margin:0;font-size:15px}',
    '#ecmy .big{margin:0 0 14px;color:#0f2433;font-size:36px;font-weight:700;line-height:1.15;font-variant-numeric:tabular-nums}',
    '#ecmy .big small{font-size:18px;font-weight:400;color:#567080;white-space:nowrap}',
    '#ecmy .bar{height:10px;border-radius:5px;background:#e3eff6;overflow:hidden;margin:0 0 14px}',
    '#ecmy .bar i{display:block;height:100%;border-radius:5px;background:#007cc2}',
    '#ecmy .low .big{color:#c0262d}#ecmy .low .bar i{background:#c0262d}',
    '#ecmy .row{display:flex;justify-content:space-between;gap:12px;margin:0;padding:10px 0;border-top:1px solid #e6eff5;color:#567080;font-size:15px}',
    '#ecmy .row b{color:#0f2433;font-weight:600;text-align:right}',
    '#ecmy .sm{font-size:14px;color:#567080;margin:10px 0 0}',
    '#ecmy .btn{display:flex;align-items:center;justify-content:center;width:100%;min-height:54px;margin:0 0 12px;padding:12px 18px;border:1.5px solid #007cc2;border-radius:15px;font-weight:600;font-size:17px;line-height:1.25;text-decoration:none;cursor:pointer;background:#007cc2;color:#fff}',
    '#ecmy .btn:active{background:#00689f}#ecmy .btn[disabled]{opacity:.6;cursor:default}',
    '#ecmy .sec{background:#fff;color:#007cc2;border-color:#a9d8f2}#ecmy .sec:active{background:#eaf7ff}',
    '#ecmy .btn:focus-visible,#ecmy summary:focus-visible,#ecmy a:focus-visible{outline:3px solid #7fccf5;outline-offset:2px}',
    '#ecmy .qr{width:232px;max-width:100%;margin:12px auto 14px}#ecmy .qr svg{display:block;width:100%;height:auto}',
    '#ecmy details{margin:4px 0 0}#ecmy summary{cursor:pointer;color:#007cc2;font-weight:600;font-size:16px;padding:10px 0}',
    '#ecmy ol{margin:0;padding:0 0 0 22px;color:#0f2433;font-size:16px}#ecmy li{margin:0 0 8px}',
    '#ecmy .code{word-break:break-all;color:#0f2433;font-weight:600}',
    '#ecmy details.box{padding:10px 20px}#ecmy details.box ol{padding-top:4px}#ecmy .nets{font-size:15px;color:#567080}#ecmy .box a:not(.btn){color:#007cc2;font-weight:600}',
    '#ecmy .id.in-box{padding:0!important}',
    '#ecmy .id{display:flex;align-items:center;justify-content:space-between;gap:8px;padding:14px 16px}#ecmy .id p{margin:0;font-size:14px}#ecmy .id .code{font-size:13.5px;letter-spacing:-.1px}#ecmy .id .btn{width:auto;min-height:44px;font-size:14px;padding:8px 10px;flex:none}',
    '#ecmy .opt{display:flex;align-items:center;gap:12px;width:100%;margin:0 0 10px;padding:12px 14px;border:1.5px solid #d9e8f1;border-radius:14px;background:#fff;color:#0f2433;text-align:left;font-size:17px;line-height:1.3;cursor:pointer}',
    '#ecmy .opt:before{content:"";box-sizing:border-box;flex:none;width:20px;height:20px;border:2px solid #a9c4d3;border-radius:50%}#ecmy .opt[aria-checked=true]{border-color:#007cc2;background:#eaf7ff}#ecmy .opt[aria-checked=true]:before{border:6px solid #007cc2}',
    '#ecmy .opt:focus-visible{outline:3px solid #7fccf5;outline-offset:2px}#ecmy .opt small{display:block;font-size:14px;color:#567080}#ecmy .opt b{margin-left:auto;font-weight:600;white-space:nowrap}',
    '#t-footer .t-rec:not(:has(.t706)){display:none!important}.t706__carticon,.t706__product-plusminus{display:none!important}', // от подвала нужна только корзина
    '#ecmy .foot{text-align:center;font-size:14px;margin:20px 0 0}#ecmy .foot a{color:#007cc2;font-weight:600}'
  ].join('\n');
  document.head.appendChild(css);

  function esc(s) { return String(s == null ? '' : s).replace(/[&<>"]/g, function (c) { return { '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;' }[c]; }); }
  function num(n) { return String(n).replace('.', ','); }
  function vol(b) {
    var mb = b / 1048576;
    if (mb < 1000) return Math.round(mb) + ' МБ';
    return num(Math.round(mb / 1024 * 10) / 10) + ' ГБ';
  }
  function date(s) { return new Date(s).toLocaleString('ru-RU', { day: 'numeric', month: 'long', hour: '2-digit', minute: '2-digit' }).replace(' в ', ', '); }
  function day(s) { return new Date(s).toLocaleDateString('ru-RU', { day: 'numeric', month: 'long', year: 'numeric' }).replace(' г.', ''); }
  function country(n) { try { return n.code && new Intl.DisplayNames(['ru'], { type: 'region' }).of(n.code) || n.name; } catch (e) { return n.name; } }
  function before(d) { return d.before ? '<p>Активируйте до <b>' + day(d.before) + '</b>.</p>' : ''; }
  function noNet(d) {
    var n = (d.nets || []).filter(function (x) { return x.ops && x.ops.length; }), li = '<li>Включите для этой eSIM «Роуминг данных».</li>';
    if (n.length === 1) li += '<li>Выберите сеть вручную: <b>' + esc(n[0].ops.join(', ')) + '</b>.</li>';
    if (n.length > 1) li += '<li>Выберите сеть вручную:<div class="nets">' + n.map(function (x) { return country(x) + ': ' + x.ops.join(', '); }).sort(function (a, b) { return a.localeCompare(b, 'ru'); }).map(esc).join('<br>') + '</div></li>';
    if (d.apn) li += '<li>Проверьте APN: <b>' + esc(d.apn) + '</b>.</li>';
    return '<details class="box"><summary>Нет интернета?</summary><ol>' + li + '</ol></details>';
  }
  function iccid(d) {
    return d.iccid ? '<div class="box id"><p>ICCID<br><span class="code ym-hide-content">' + esc(d.iccid) + '</span></p><button class="btn sec" type="button" data-do="copy" data-key="iccid" data-text="Скопировать">Скопировать</button></div>' : '';
  }
  // APN виден сразу, ещё до установки (Антон, 28.12.2026)
  function apnBox(d) {
    return d.apn && /^(new|installed|active)$/.test(d.state) ? '<div class="box"><div class="id in-box"><p>APN<br><span class="code">' + esc(d.apn) + '</span></p><button class="btn sec" type="button" data-do="copy" data-key="apn" data-text="Скопировать">Скопировать</button></div><p class="sm">Понадобится, если в поездке не заработает интернет.</p></div>' : '';
  }
  function plural(n, a, b, c) { var d = n % 10, h = n % 100; return n + ' ' + (d === 1 && h !== 11 ? a : d > 1 && d < 5 && (h < 12 || h > 14) ? b : c); }
  function rest(s) {
    var h = (new Date(s) - Date.now()) / 36e5;
    if (h < 1) return 'меньше часа';
    return h < 24 ? plural(Math.floor(h), 'час', 'часа', 'часов') : plural(Math.floor(h / 24), 'день', 'дня', 'дней');
  }
  function row(a, b) { return '<div class="row"><span>' + a + '</span><b>' + esc(b) + '</b></div>'; }
  var buy = function (cls) { return '<a class="btn ' + (cls || '') + '" href="' + BUY + '">Купить ещё</a>'; };
  var help = '<a class="btn" href="' + HELP + '">Написать в поддержку</a>';
  var again = function (cls) { return '<button class="btn ' + (cls || '') + '" type="button" data-do="load">Обновить</button>'; };
  var copy = '<button class="btn sec" type="button" data-do="copy" data-key="ac" data-text="Скопировать код">Скопировать код</button>';

  // Приложение есть только на Android, на iPhone строку не показываем
  var appNote = ios ? '' : '<p class="sm">Остаток трафика можно смотреть прямо в приложении EsimCard: откройте карточку eSIM и нажмите «Остаток трафика». Обновите приложение до последней версии.</p>';

  function viewNew(d) {
    var p = String(d.ac || '').split('$'), qr = '<div class="qr ym-hide-content"></div>';
    var manual = '<p>Адрес SM-DP+:<br><span class="code ym-hide-content">' + esc(p[1]) + '</span></p><p>Код активации:<br><span class="code ym-hide-content">' + esc(p[2]) + '</span></p>';
    var h = '<div class="box"><h2>Установите eSIM</h2><p>Лучше заранее, дома по Wi-Fi. Срок начнётся при первом подключении к сети в поездке.</p>' + before(d);
    if (ios) return h + '<button class="btn" type="button" data-do="apple">Установить на iPhone</button><p>Нужна iOS 17.4 или новее.</p>' +
      '<details><summary>Другой способ</summary><p>Настройки → Сотовая связь → Добавить eSIM → Использовать QR-код. Отсканируйте код с другого экрана или введите данные вручную.</p>' + qr + manual + '</details></div>';
    if (android) return h + '<button class="btn" type="button" data-do="app">Установить через приложение EsimCard</button><p>Для модуля EsimCard. Нет приложения? <a href="' + APP + '">Скачать</a></p>' + appNote + '</div>' +
      '<div class="box"><h2>Телефон со встроенной eSIM?</h2><p>Настройки → Подключения → Диспетчер SIM → Добавить eSIM. Отсканируйте код с другого экрана или вставьте его вручную.</p>' + qr + copy + '</div>';
    return h + '<p>Отсканируйте код телефоном, на который ставите eSIM.</p>' + qr + copy + appNote + '</div>';
  }
  function viewInstalled(d) {
    return '<div class="box"><h2>eSIM установлена</h2>' + before(d) + '<p>Когда прилетите:</p><ol><li>Выберите эту eSIM для мобильных данных.</li><li>Включите для неё «Роуминг данных».</li></ol>' +
      '<p class="sm">Остаток трафика появится здесь после первого подключения. Не удаляйте eSIM: установить её второй раз не получится.</p>' +
      appNote + '</div>' + noNet(d) + again('sec');
  }
  function viewActive(d) {
    var soon = new Date(d.until) - Date.now() < 864e5, low = soon || (!d.daily && d.total > 0 && d.left / d.total <= 0.2), h;
    h = '<div class="box' + (low ? ' low' : '') + '">';
    if (d.daily) h += '<p class="lab">До конца тарифа</p><p class="big">' + rest(d.until) + '</p>' + row('Действует до', date(d.until)) + row('Израсходовано всего', vol(d.used)) +
      '<p class="sm">Лимит обновляется каждый день. Остаток именно на сегодня здесь не виден.</p>';
    else h += '<p class="lab">Осталось</p><p class="big">' + vol(d.left) + ' <small>из ' + vol(d.total) + '</small></p><div class="bar"><i style="width:' + Math.max(d.left > 0 ? 2 : 0, Math.min(100, d.left / d.total * 100)) + '%"></i></div>' +
      row('Действует до', date(d.until)) + row('До конца', rest(d.until));
    if (d.updated) h += '<p class="sm">Обновлено ' + date(d.updated) + '. Данные приходят с задержкой, иногда в несколько часов.</p>';
    return h + '</div>' + noNet(d) + (low ? (d.daily ? buy() : topBox()) + again('sec') : again() + (d.daily ? buy('sec') : topBox('sec')));
  }
  // --- Пополнение той же eSIM ---
  // Нет вариантов или корзины: остаётся «Купить ещё», как раньше.
  function money(n) { return String(n).replace(/\B(?=(\d{3})+$)/g, '\u00a0') + ' ₽'; }
  function topHtml(cls) {
    if (!top.items) return buy(cls);
    if (!top.open) return '<button class="btn ' + (cls || '') + '" type="button" data-do="topopen">Пополнить</button>';
    var c = top.items[top.sel];
    return '<div class="box"><h2 id="ectt">Сколько добавить?</h2><p>На эту же eSIM. Устанавливать ничего не нужно.</p><div role="radiogroup" aria-labelledby="ectt">' + top.items.map(function (x, i) {
      return '<button class="opt" type="button" role="radio" aria-checked="' + (i === top.sel) + '" data-do="toppick" data-i="' + i + '"><span>+' + num(x.gb) + ' ГБ<small>и ещё ' + plural(x.days, 'день', 'дня', 'дней') + '</small></span><b>' + money(x.price) + '</b></button>';
    }).join('') + '</div><button class="btn" type="button" data-do="toppay">Перейти к оплате, ' + money(c.price) + '</button></div>';
  }
  function topBox(cls) { return '<div data-top="' + (cls || '') + '">' + topHtml(cls) + '</div>'; }
  function topDraw(focus) {
    var e = root.querySelector('[data-top]'); if (!e) return;
    e.innerHTML = topHtml(e.getAttribute('data-top'));
    var f = focus && e.querySelector(focus); if (f) f.focus();
  }
  function json(u) { return fetch(u, { cache: 'no-store' }).then(function (r) { return r.json(); }); }
  function topLoad() {
    var d = data, t = token;
    if (!d || !d.ok || d.daily || !/^(active|used)$/.test(d.state)) return;
    if (top.key === t) return topDraw();
    top = { key: t, items: null, open: false, sel: 0 };
    var name = String(d.title || '').split(/\s{2,}|·|, \d|\s\d/)[0].trim(), part = PARTS[name];
    if (!part) return;
    Promise.all([DEMO[t] ? { ok: true, items: DEMO_ITEMS } : json(OPTS + t), json(STORE + part + '&slice=1&size=100&c=' + Date.now())]).then(function (a) {
      if (top.key !== t || !a[0].ok) return;
      var can = {}; a[0].items.forEach(function (x) { can[x[0] + '|' + x[1]] = 1; });
      var list = (a[1].products || []).map(function (p) {
        var m = /(\d+(?:[.,]\d+)?)\s*ГБ\D+?(\d+)\s*д/i.exec(p.title) || [], img = '';
        try { img = JSON.parse(p.gallery)[0].img; } catch (e) {}
        return { gb: parseFloat(String(m[1]).replace(',', '.')), days: +m[2], price: parseFloat(p.price), daily: /в день/i.test(p.title), uid: String(p.uid), sku: p.sku, title: p.title, img: img };
      }).filter(function (p) { return p.gb && p.days && p.price > 0 && !p.daily && can[p.gb + '|' + p.days]; })
        .sort(function (x, y) { return x.price - y.price; });
      if (!list.length) return;
      function show() {
        if (top.key !== t || !document.querySelector('.t706')) return; // корзины на странице нет — остаётся «Купить ещё»
        top.items = list;
        list.forEach(function (x, i) { if (x.gb === 5) top.sel = i; });
        topDraw();
      }
      if (document.readyState === 'loading') document.addEventListener('DOMContentLoaded', show); else show();
    }).catch(function () {});
  }
  // Перед переходом в банк сообщаем серверу номер заказа и чью eSIM он пополняет.
  // Нет ответа «записал» — в банк не пускаем: без записи оплата купила бы новую eSIM.
  function tell(order) {
    var n = 0, w = want;
    function once() {
      var stop = window.AbortController ? new AbortController() : null, timer = setTimeout(function () { if (stop) stop.abort(); }, 8000);
      return fetch(ORDER, { method: 'POST', body: new URLSearchParams({ order: order, t: w.token, sku: w.sku }), signal: stop ? stop.signal : undefined })
        .then(function (r) { return r.json(); })
        .then(function (d) { clearTimeout(timer); if (!d.ok || String(d.order) !== order) throw new Error('no'); })
        .catch(function (e) { clearTimeout(timer); if (++n < 3) return once(); throw e; });
    }
    return once();
  }
  function guard() {
    var f = window.tildaForm; if (!f || typeof f.payment !== 'function') return false;
    if (f.payment.ecTop) return true;
    var pay = f.payment;
    f.payment = function (form, next) {
      var self = this, args = arguments, el = form && form.nodeType ? form : form && form[0];
      if (!want || !inCart) return pay.apply(self, args);
      // Странице номер приходит как «T202612-1240804202», серверу после оплаты — «1240804202»
      var order = (/(?:^|-)(\d{6,14})$/.exec(String(el && el.tildaOrderId || '')) || [])[1];
      (order ? tell(order) : Promise.reject()).then(function () { pay.apply(self, args); }, function () {
        dropCart(); inCart = false;
        alert('Не получилось начать пополнение. Деньги не списаны. Попробуйте ещё раз.');
        location.reload();
      });
    };
    f.payment.ecTop = true;
    return true;
  }
  // Tilda может догрузить оплату позже и заменить функцию — проверяем ещё раз прямо перед оплатой
  document.addEventListener('tildaform:aftersuccess', function () { if (want && inCart) guard(); }, true);
  function dropCart() {
    var c = window.tcart; if (!c || !c.products) return;
    c.products = [];
    try { if (window.tcart__updateTotalProductsinCartObj) window.tcart__updateTotalProductsinCartObj(); if (window.tcart__saveLocalObj) window.tcart__saveLocalObj(); } catch (e) {}
  }
  // Окно пополнения: свои надписи. На остальных страницах сайта корзина остаётся обычной.
  function cartTexts() {
    var w = document.querySelector('.t706'); if (!w || !want) return;
    function put(e, t) { if (e && e.textContent !== t) e.textContent = t; }
    put(w.querySelector('.t706__cartwin-heading'), 'Пополнение вашей eSIM');
    put(w.querySelector('.t706__product-title'), want.name); // вместе с названием уходит строка с артикулом
    var l = w.querySelector('.t-input-group_em .t-input-title'), t = 'Email для чека и письма о пополнении';
    if (l) { l.setAttribute('data-orig', t); put(l, t); } // data-orig: иначе скрипт подвала вернёт обычную подпись
    var list = w.querySelector('.t706__cartwin-products');
    if (list && !list.ecTop && window.MutationObserver) { list.ecTop = true; new MutationObserver(cartTexts).observe(list, { childList: true, subtree: true }); }
  }
  var inCart = false, want = null;
  function topPay() {
    var x = top.items[top.sel];
    if (typeof window.tcart__addProduct !== 'function' || !guard()) { alert('Корзина ещё загружается. Попробуйте через пару секунд.'); return; }
    dropCart(); // в корзине только пополнение
    window.tcart__addProduct({ name: x.title, price: x.price, quantity: 1, sku: x.sku, uid: x.uid, img: x.img, inv: 1 });
    inCart = true;
    want = { token: token, sku: x.sku, name: 'Пополнение: ' + String(x.title).split('·')[0].trim() + ', +' + num(x.gb) + ' ГБ и ещё ' + plural(x.days, 'день', 'дня', 'дней') };
    cartTexts();
    if (window.tcart__openCart) window.tcart__openCart();
    setTimeout(cartTexts, 400);
  }
  // Ушли со страницы: пополнение не должно остаться в корзине сайта, там оно стало бы покупкой новой eSIM
  window.addEventListener('pagehide', function () { if (inCart) { dropCart(); inCart = false; } });

  function viewEnd(title, text, b) { return '<div class="box"><h2>' + title + '</h2><p>' + text + '</p></div>' + (b || buy()); }

  function view(d) {
    if (!d.ok) return d.error === 'link'
      ? ['Ссылка не найдена', '', '<div class="box"><p>Откройте ссылку из письма с eSIM ещё раз. Если не помогло, напишите в поддержку.</p></div>' + help]
      : ['Ваша eSIM', '', '<div class="box"><h2>Не удалось получить данные</h2><p>Проверьте интернет и нажмите «Обновить».</p></div>' + again()];
    var b;
    if (d.state === 'new') b = viewNew(d);
    else if (d.state === 'installed') b = viewInstalled(d);
    else if (d.state === 'active') b = viewActive(d);
    else if (d.state === 'used') b = viewEnd('Трафик закончился', 'Израсходован весь объём: ' + vol(d.total) + '.' + (d.daily ? ' Чтобы остаться на связи, купите новую eSIM.' : ''), d.daily ? '' : topBox());
    else if (d.state === 'expired') b = viewEnd('Срок закончился', 'Тариф действовал до ' + (d.until ? date(d.until) : 'окончания срока') + '. Для новой поездки купите новую eSIM.');
    else b = '<div class="box"><h2>' + (d.state === 'deleted' ? 'eSIM удалена с телефона' : 'eSIM отменена') + '</h2><p>Напишите в поддержку, поможем разобраться.</p></div>' + help;
    return ['Ваша eSIM', d.title, b + apnBox(d) + iccid(d)];
  }

  function draw(html) {
    root.innerHTML = '<div class="in"><div class="top"><img alt="EsimCard" src="' + here + 'logo.png"><div><h1>' + html[0] + '</h1>' + (html[1] ? '<p class="tar">' + esc(html[1]) + '</p>' : '') +
      '</div></div><div aria-live="polite">' + html[2] + '</div><p class="foot">Вопросы? <a href="' + HELP + '">Поддержка EsimCard</a><br>Не пересылайте эту ссылку:<br>по ней видна ваша eSIM.</p></div>';
    if (data && data.state === 'new') qr();
    topLoad();
  }
  function qr() {
    function put() {
      var q = window.ecQr(0, 'M'); q.addData(data.ac); q.make();
      var e = root.querySelector('.qr'); if (e) e.innerHTML = q.createSvgTag({ cellSize: 4, margin: 8, scalable: true });
    }
    if (window.ecQr) return put();
    var s = document.createElement('script'); s.src = here + 'qr.js'; s.onload = put; document.head.appendChild(s);
  }
  // Код ссылки сразу убираем из адресной строки, чтобы его не записали счётчики сайта.
  // Помним в браузере: страницу можно обновить или открыть из закладок.
  var KEY = 'ec-my-test';
  function take() {
    var t = location.hash.slice(1);
    if (t) {
      try { localStorage.setItem(KEY, t); } catch (e) { return t; }
      try { history.replaceState(null, '', location.href.split('#')[0]); } catch (e) {}
      return t;
    }
    try { return localStorage.getItem(KEY) || ''; } catch (e) { return ''; }
  }
  function load() {
    if (location.hash.length > 1 || !token) token = take();
    var t = token, my = ++seq;
    if (DEMO[t] || !/^[A-Za-z0-9_-]{22}$/.test(t)) { data = DEMO[t] || { ok: false, error: 'link' }; return draw(view(data)); }
    busy = true;
    var btn = root.querySelector('[data-do=load]');
    if (btn) { btn.disabled = true; btn.textContent = 'Обновляем…'; }
    else draw(['Ваша eSIM', '', '<div class="box"><p>Загружаем данные…</p></div>']);
    var stop = window.AbortController ? new AbortController() : null, timer = setTimeout(function () { if (stop) stop.abort(); }, 25000);
    fetch(API + t, { signal: stop ? stop.signal : undefined, cache: 'no-store' }).then(function (r) { return r.json(); })
      .catch(function () { return { ok: false, error: 'net' }; })
      .then(function (d) { clearTimeout(timer); if (my !== seq) return; busy = false; data = d; draw(view(d)); });
  }
  function doCopy(b) {
    var val = data[b.getAttribute('data-key')], text = b.getAttribute('data-text');
    function done(ok) { b.textContent = ok ? 'Скопировано' : 'Не удалось скопировать'; setTimeout(function () { b.textContent = text; }, 2500); }
    function old() {
      var t = document.createElement('textarea'); t.value = val; t.style.position = 'fixed'; t.style.opacity = '0';
      document.body.appendChild(t); t.select(); var ok = false; try { ok = document.execCommand('copy'); } catch (e) {} document.body.removeChild(t); done(ok);
    }
    if (navigator.clipboard && window.isSecureContext) navigator.clipboard.writeText(val).then(function () { done(true); }, old); else old();
  }
  root.addEventListener('click', function (ev) {
    var b = ev.target.closest('[data-do]'); if (!b) return;
    var a = b.getAttribute('data-do');
    if (a === 'load' && !busy) load();
    if (a === 'copy') doCopy(b);
    if (a === 'topopen') { top.open = true; topDraw('.opt[aria-checked=true]'); }
    if (a === 'toppick') { top.sel = +b.getAttribute('data-i'); topDraw('.opt[aria-checked=true]'); }
    if (a === 'toppay') topPay();
    if (a === 'app') location.href = 'intent:' + data.ac.slice(4) + '#Intent;scheme=lpa;package=ru.esimcard.app;S.browser_fallback_url=' + encodeURIComponent(APP) + ';end';
    if (a === 'apple') location.href = 'https://esimsetup.apple.com/esim_qrcode_provisioning?carddata=' + encodeURIComponent(data.ac);
  });
  window.addEventListener('hashchange', function () { if (location.hash.length < 2) return; data = null; root.innerHTML = ''; load(); });
  load();
})();
