/* EsimCard: посуточные тарифы на выбор дней.
   Товар в каталоге = 1 день (артикул …-1D), количество в корзине = число дней одной eSIM.
   Скидка за срок: товары …-1D10, …-1D20, …-1D30 (от 10, 20, 30 дней) со своей ценой дня. */
(function () {
  // Подключается один раз в подвале сайта, на страницах стран (#ecc). Страну и флаг берёт из настроек страницы (CFG).
  // Раздел «Безлимит*» заменяется, только когда каталог ответил, иначе остаются прежние карточки.
  var me = document.currentScript, page = document.getElementById('ecc');
  if (page && page.classList.contains('ec-new')) return;
  var box = document.getElementById('ecdays'), inPage = false, cfg = [];
  if (page) for (var k = 0; k < document.scripts.length && !cfg[1]; k++) cfg = /var CFG=\{name:'([^']+)'(?:[^}]*?flag:'(\w+)')?/.exec(document.scripts[k].text) || [];
  if (!box) {
    if (!page || !page.querySelector('.js-grid2')) return;
    inPage = true; box = document.createElement('div'); box.id = 'ecdays'; page.classList.add('ec-new');
  }
  var PART = '495313929617', MAX = 30, QUICK = [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 20, 30], TIERS = [30, 20, 10], DAY = /-1D(10|20|30)?$/;
  var country = box.getAttribute('data-country') || me && me.getAttribute('data-country') || cfg[1] || '', items = [], cur = 0, days = 5;

  var css = document.createElement('style');
  css.textContent = [
    '#ecdays{max-width:760px;margin:0 auto;container-type:inline-size;font-family:TildaSans,Arial,sans-serif;color:#0f3b4d;font-size:16px;line-height:1.4}',
    '#ecc #ecdays{max-width:none}#ecdays *{box-sizing:border-box}#ecdays .bx{background:#fff;border:2px solid #d6ebf5;border-radius:20px;padding:18px 16px}',
    '#ecdays h2{margin:0 0 4px;font-size:24px;line-height:1.25;font-weight:700}#ecdays .m{color:#5c8294;font-size:15px;margin:0}#ecdays h2+.m{margin-bottom:18px}',
    '#ecdays .l{font-weight:600;margin:0 0 10px}#ecdays .g{display:grid;grid-template-columns:repeat(2,minmax(0,1fr));gap:8px;margin-bottom:22px}',
    '#ecdays button{font:inherit;cursor:pointer;-webkit-appearance:none;appearance:none}',
    '#ecdays .o{min-height:44px;padding:9px 12px;border:1.5px solid #d6ebf5;border-radius:14px;background:#fff;color:#0f3b4d;text-align:left;font-weight:600;line-height:1.3}',
    '#ecdays .o small{display:block;color:#5c8294;font-size:14px;font-weight:400}#ecdays .o[aria-checked=true]{border-color:#1e91be;background:#eaf6fc}',
    '#ecdays .dd{display:grid;grid-template-columns:repeat(6,minmax(0,1fr));gap:6px}#ecdays .dd .o{padding:0;text-align:center;font-weight:400;border-radius:12px}#ecdays .dd .o[aria-checked=true]{font-weight:700}',
    '#ecdays .st{display:flex;align-items:center;gap:8px;margin-top:14px;white-space:nowrap;color:#5c8294;font-size:15px}#ecdays .st button{flex:none;width:44px;height:44px;padding:0;border:1.5px solid #a9d3e8;border-radius:50%;background:#fff;color:#05658a;font-size:22px;line-height:1}',
    '#ecdays .st button[disabled]{opacity:.35;cursor:default}#ecdays .n{min-width:62px;text-align:center;color:#0f3b4d;font-size:16px;font-weight:600}',
    '#ecdays .t{display:flex;flex-direction:column;margin-top:20px;padding:16px;border-radius:16px;background:#f3fafd}#ecdays .y{font-size:18px;font-weight:600;margin:2px 0 12px}',
    '#ecdays .s{font-size:32px;line-height:1.2;font-weight:700;white-space:nowrap;margin:2px 0 16px}',
    '#ecdays .old{color:#7f9baa;font-size:17px;font-weight:400;text-decoration:line-through}#ecdays .s.d{display:flex;flex-wrap:wrap;align-items:baseline;column-gap:8px;margin-bottom:6px}#ecdays .sv{align-self:flex-start;margin:0 0 16px;padding:4px 10px;border-radius:9px;background:#e3f6ec;color:#12704a;font-size:14px;font-weight:600}',
    '#ecdays .hint{margin:10px 0 0;color:#5c8294;font-size:14px}#ecdays .dd .o{min-height:48px;line-height:1.15}#ecdays .dd .o small{margin-top:1px;color:#12704a;font-size:11.5px;font-weight:600}',
    '#ecdays .go{width:100%;min-height:50px;margin-top:auto;border:0;border-radius:14px;background:linear-gradient(120deg,#05658a,#1e91be);color:#fff;font-size:17px;font-weight:700}',
    '#ecdays .f{margin:16px 0 0;color:#5c8294;font-size:14px}#ecdays button:focus-visible{outline:3px solid #7fc4e6;outline-offset:2px}',
    '@container (max-width:290px){#ecdays .st{gap:5px;font-size:14px}#ecdays .st button{width:40px;height:40px}#ecdays .n{min-width:56px;font-size:15px}}',
    '@container (min-width:400px){#ecdays .g{grid-template-columns:repeat(3,minmax(0,1fr))}}',
    '@container (min-width:560px){#ecdays .bx{padding:22px}#ecdays .co{display:grid;grid-template-columns:minmax(0,1fr) 230px;gap:24px}#ecdays .t{margin:0;padding:18px;align-self:start}#ecdays .dd{gap:8px}}',
    // Страница страны: пакеты по 6 в ряд (телефон — по 2), «Купить» на каждом, фильтра нет
    '#ecc.ec-new .ecc__filters,#ecc.ec-new .js-grid .ecc__radio,#ecc.ec-new .js-grid .ecc__meta{display:none}#ecc.ec-new .ecc__main{grid-template-columns:minmax(0,1fr)}html.ec-new-page .cnhk{padding-left:20px}',
    '#ecc.ec-new .js-grid{display:grid;grid-template-columns:repeat(2,minmax(0,1fr));gap:14px 8px;margin-left:-8px;margin-right:-8px}',
    '#ecc.ec-new .js-grid .ecc__card{display:flex;position:relative;min-width:0;aspect-ratio:1/1;padding:14px 10px 10px;border-color:#d6ebf5;background:#fff;box-shadow:none;transform:none;cursor:default}',
    '#ecc.ec-new .js-grid .ecc__body{display:flex;flex-direction:column;justify-content:space-between;width:100%;min-width:0}#ecc.ec-new .js-grid .ecc__top{display:flex;justify-content:space-between;align-items:flex-start;gap:4px}',
    '#ecc.ec-new .js-grid .ecc__vol{font-size:17px;line-height:1.2;white-space:nowrap}#ecc.ec-new .js-grid .ecc__vol small{display:block;margin:5px 0 0;font-size:12px}',
    '#ecc.ec-new .js-grid .ecc__price{display:block;margin:0;text-align:right;white-space:nowrap}#ecc.ec-new .js-grid .ecc__sum{font-size:17px;line-height:1.2;color:#0f3b4d}#ecc.ec-new .js-grid .ecc__pgb{margin-top:5px;font-size:11.5px;line-height:1.3}',
    '#ecc.ec-new .js-grid .ecc__buy{display:block;width:100%;min-height:42px;margin:0;padding:0;border-radius:12px;background:#eaf6fc;box-shadow:none;color:#05658a;font-size:15px;text-align:center}',
    '#ecc.ec-new .js-grid .ecc__buy:hover,#ecc.ec-new .js-grid .ecc__buy:focus-visible{background:linear-gradient(120deg,#05658a,#1e91be);color:#fff}',
    '#ecc.ec-new .js-grid .ecc__badge{position:absolute;top:-10px;right:10px;margin:0}#ecc.ec-new .js-grid .ec-m{display:flex;justify-content:space-between;gap:4px;padding-top:11px;border-top:1px solid #dcecf5;color:#5c8294;font-size:12px;line-height:1.3;white-space:nowrap}',
    '@media(max-width:379px){#ecc.ec-new .js-grid .ecc__vol,#ecc.ec-new .js-grid .ecc__sum{font-size:16px}#ecc.ec-new .js-grid .ecc__vol small,#ecc.ec-new .js-grid .ecc__pgb,#ecc.ec-new .js-grid .ec-m{font-size:11px}#ecc.ec-new .js-grid .ec-m{padding-top:9px}}',
    '@media(max-width:339px){#ecc.ec-new .js-grid{grid-template-columns:minmax(0,1fr)}#ecc.ec-new .js-grid .ecc__card{aspect-ratio:auto}#ecc.ec-new .js-grid .ecc__buy,#ecc.ec-new .js-grid .ec-m{margin-top:12px}}',
    '@media(min-width:640px){#ecc.ec-new .js-grid{grid-template-columns:repeat(3,minmax(0,1fr));gap:16px 10px;margin-left:0;margin-right:0}}',
    '@media(min-width:640px) and (max-width:1079px){#ecc.ec-new .js-grid .ecc__card{padding:18px 16px 16px}#ecc.ec-new .js-grid .ecc__vol,#ecc.ec-new .js-grid .ecc__sum{font-size:22px}#ecc.ec-new .js-grid .ecc__vol small,#ecc.ec-new .js-grid .ecc__pgb,#ecc.ec-new .js-grid .ec-m{font-size:14px}#ecc.ec-new .js-grid .ec-m{padding-top:18px}}',
    '@media(min-width:1080px){#ecc.ec-new .js-grid{grid-template-columns:repeat(6,minmax(0,1fr))}}',
    '@media(min-width:1200px){#ecc.ec-new .js-grid .ecc__card{padding:16px 12px 12px}#ecc.ec-new .js-grid .ecc__vol,#ecc.ec-new .js-grid .ecc__sum{font-size:19px}#ecc.ec-new .js-grid .ecc__vol small{font-size:13px}#ecc.ec-new .js-grid .ecc__pgb{font-size:12px}}',
    '@container (min-width:900px){#ecdays .g{grid-template-columns:repeat(6,minmax(0,1fr));margin-bottom:18px}#ecdays .dd{grid-template-columns:repeat(12,minmax(0,1fr))}}',
    '.ec-dayson .js-sep2,.ec-dayson .js-grid2,.ec-dayson .ecc__foot{display:none!important}',
    '.ec-days .t706__product-quantity:after{content:" " attr(data-unit)}'
  ].join('');
  document.head.appendChild(css);
  if (inPage) {
    document.documentElement.classList.add('ec-new-page');
    // Строка «до 5G · только интернет» в каждой карточке; страница может перерисовать карточки — тогда добавляем снова
    var packs = page.querySelector('.js-grid'), net = 'до 5G';
    var addMeta = function () {
      packs.querySelectorAll('.ecc__card').forEach(function (c) {
        var top = c.querySelector('.ecc__top');
        if (!top || c.querySelector('.ec-m')) return;
        var m = document.createElement('div'); m.className = 'ec-m';
        m.innerHTML = '<span>' + net + '</span><span>только интернет</span>';
        top.after(m);
      });
    };
    if (packs) { addMeta(); new MutationObserver(addMeta).observe(packs, { childList: true }); }
  }

  function unit(n) { var a = n % 10, b = n % 100; return a === 1 && b !== 11 ? 'день' : a > 1 && a < 5 && (b < 12 || b > 14) ? 'дня' : 'дней'; }
  function money(n) { return Math.round(n).toLocaleString('ru-RU') + ' ₽'; }
  function opt(kind, i, on, text, label) { return '<button class="o" type="button" role="radio"' + (label ? ' aria-label="' + label + '"' : '') + ' aria-checked="' + on + '" data-k="' + kind + '" data-i="' + i + '">' + text + '</button>'; }

  // Товар, по которому продаём столько дней: ступень скидки или обычный день
  function at(x, n) { for (var i = 0; i < TIERS.length; i++) if (n >= TIERS[i] && x.tiers[TIERS[i]]) return x.tiers[TIERS[i]]; return x; }
  function off(x, n) { var t = at(x, n); return t === x ? 0 : Math.floor((1 - t.price / x.price) * 100 + 0.5); }
  function saleOf(n) { var a = items.map(function (x) { return off(x, n) ? 1 : 0; }); return a.indexOf(0) < 0 ? n >= 30 ? 15 : n >= 20 ? 10 : 5 : 0; }

  function draw(focus) {
    var p = items[cur], now = at(p, days), sum = now.price * days, save = p.price * days - sum, sale = saleOf(30);
    box.innerHTML = '<div class="bx">' + (inPage ? '' : '<h2>Безлимит* · ' + country + '</h2><p class="m">Каждый день новый лимит на полной скорости</p>') +
      '<div class="co"><div><p class="l" id="ecd1">Сколько в день</p><div class="g" role="radiogroup" aria-labelledby="ecd1">' + items.map(function (x, i) { return opt('g', i, i === cur, x.limit + '<small>' + money(at(x, days).price) + ' в день</small>'); }).join('') + '</div>' +
      '<p class="l" id="ecd2">На сколько дней</p><div class="dd" role="radiogroup" aria-labelledby="ecd2">' + QUICK.map(function (n) { return opt('d', n, n === days, n + (n >= 10 && saleOf(n) ? '<small>−' + saleOf(n) + '%</small>' : ''), n + ' ' + unit(n) + (n >= 10 && saleOf(n) ? ', скидка ' + saleOf(n) + '%' : '')); }).join('') + '</div>' +
      '<div class="st"><span>Другой срок</span><button type="button" data-k="minus" aria-label="Меньше дней"' + (days <= 1 ? ' disabled' : '') + '>−</button><span class="n">' + days + ' ' + unit(days) + '</span><button type="button" data-k="plus" aria-label="Больше дней"' + (days >= MAX ? ' disabled' : '') + '>+</button></div>' + (sale ? '<p class="hint">Чем дольше, тем дешевле день: от 10 дней −5%, от 20 −10%, от 30 −15%.</p>' : '') + '</div>' +
      '<div class="t" aria-live="polite"><p class="m">Ваш тариф</p><div class="y">' + p.limit + ' в день, ' + days + ' ' + unit(days) + '</div><p class="m">' + money(now.price) + ' × ' + days + ' ' + unit(days) + '</p><div class="s' + (save > 0 ? ' d' : '') + '">' + money(sum) + (save > 0 ? '<s class="old">' + money(p.price * days) + '</s>' : '') + '</div>' + (save > 0 ? '<div class="sv">Выгода ' + money(save) + '</div>' : '') +
      '<button class="go" type="button" data-k="buy">Купить</button></div></div>' +
      '<p class="f">* После дневного лимита скорость снижается до ' + p.speed + ' Мбит/с, на следующий день снова полная.</p></div>';
    var e = focus && box.querySelector(focus); if (e && !e.disabled) e.focus();
  }

  function fail() { if (!inPage) box.textContent = 'Не удалось загрузить тарифы. Обновите страницу.'; }
  function cart() { return window.tcart && window.tcart.products || []; }
  function sync() {
    try { window.tcart__updateTotalProductsinCartObj(); window.tcart__saveLocalObj(); } catch (e) {}
  }
  function redraw() { try { window.tcart__reDrawProducts(); window.tcart__reDrawTotal(); window.tcart__reDrawCartIcon(); } catch (e) {} }
  // В корзине поменяли число дней: берём товар нужной ступени, чтобы цена дня совпала со сроком
  function retier(p, n) {
    var base = String(p.sku).replace(DAY, '-1D'), x = items.filter(function (i) { return i.sku === base; })[0], t = x && at(x, n);
    if (!t || t.sku === p.sku) return false;
    p.sku = t.sku; p.uid = t.uid; p.name = t.title; p.price = t.price; p.amount = t.price * n;
    return true;
  }
  // В корзине у такого товара количество — это дни, больше 30 нельзя
  function cartRows() {
    var fixed = false;
    document.querySelectorAll('.t706__product').forEach(function (row) {
      var p = cart()[+row.getAttribute('data-cart-product-i')], q = row.querySelector('.t706__product-quantity'), t = row.querySelector('.t706__product-title');
      var on = !!p && DAY.test(p.sku || '');
      row.classList.toggle('ec-days', on); if (!on || !q) return;
      var n = parseInt(p.quantity, 10) || 1;
      if (n > MAX) { p.quantity = MAX; p.amount = p.price * MAX; n = MAX; fixed = true; }
      if (retier(p, n)) fixed = true;
      if (q.getAttribute('data-unit') !== unit(n)) q.setAttribute('data-unit', unit(n));
      var s = t && t.firstChild, name = String(p.name).replace(/\s*·\s*(1 день|от \d+ дней)$/, '');
      if (s && s.nodeType === 3 && s.nodeValue !== name) s.nodeValue = name;
    });
    if (fixed) { sync(); redraw(); }
  }
  function watch() {
    var l = document.querySelector('.t706__cartwin-products');
    if (l && !l.ecDays) { l.ecDays = true; new MutationObserver(cartRows).observe(l, { childList: true, subtree: true, characterData: true }); }
  }
  function buy() {
    var base = items[cur].sku, p = at(items[cur], days);
    if (typeof window.tcart__addProduct !== 'function') { alert('Корзина ещё загружается. Попробуйте через пару секунд.'); return; }
    // Тот же тариф уже в корзине: меняем число дней, а не складываем
    // Сразу сохраняем: при добавлении Tilda перечитывает корзину из памяти браузера
    window.tcart.products = cart().filter(function (x) { return String(x.sku).replace(DAY, '-1D') !== base; });
    sync();
    window.tcart__addProduct({ name: p.title, price: p.price, quantity: days, sku: p.sku, uid: p.uid, img: p.img, inv: 9999 });
    // Дней ровно столько, сколько выбрано
    cart().forEach(function (x) { if (x.sku === p.sku && +x.quantity !== days) { x.quantity = days; x.amount = p.price * days; sync(); redraw(); } });
    watch();
    if (window.tcart__reDrawCartIcon) window.tcart__reDrawCartIcon();
    if (window.tcart__openCart) window.tcart__openCart();
    cartRows(); setTimeout(cartRows, 400);
  }

  box.addEventListener('click', function (ev) {
    var b = ev.target.closest('[data-k]'); if (!b) return;
    var k = b.getAttribute('data-k'), i = +b.getAttribute('data-i');
    if (k === 'buy') return buy();
    if (k === 'g') cur = i;
    if (k === 'd') days = i;
    if (k === 'minus') days = Math.max(1, days - 1);
    if (k === 'plus') days = Math.min(MAX, days + 1);
    draw(k === 'g' ? '[data-k=g][aria-checked=true]' : k === 'd' ? '[data-k=d][aria-checked=true]' : '[data-k=' + k + ']');
  });

  fetch('https://store.tildaapi.com/api/getproductslist/?storepartuid=' + PART + '&slice=1&size=100&filters[query]=' + encodeURIComponent(country) + '&c=' + Date.now()).then(function (r) { return r.json(); }).then(function (j) {
    var all = (j.products || []).map(function (p) {
      var a = String(p.title).split('·').map(function (x) { return x.trim(); }), m = /([\d.,]+)\s*(МБ|ГБ)/.exec(a[1] || '') || [], s = /скорости до ([\d,]+) Мбит/.exec(p.text || ''), img = '';
      try { img = JSON.parse(p.gallery)[0].img; } catch (e) {}
      if (!img && cfg[2]) img = 'https://flagcdn.com/w1280/' + cfg[2] + '.png';
      return { country: a[0], limit: m[1] + ' ' + m[2], mb: parseFloat(String(m[1]).replace(',', '.')) * (m[2] === 'ГБ' ? 1000 : 1), price: parseFloat(p.price), sku: String(p.sku), uid: String(p.uid), title: p.title, img: img, speed: s ? s[1] : '', g5: /5G/.test(p.text || '') };
    }).filter(function (x) { return x.country === country && x.mb && x.price > 0 && x.speed && DAY.test(x.sku); });
    items = all.filter(function (x) { return /-1D$/.test(x.sku); }).sort(function (x, y) { return x.mb - y.mb; });
    items.forEach(function (x) { x.tiers = {}; all.forEach(function (t) { if (t !== x && t.sku.replace(DAY, '-1D') === x.sku && t.price < x.price) x.tiers[t.sku.slice(-2)] = t; }); });
    if (!items.length) return fail();
    items.forEach(function (x, i) { if (x.mb === 2000) cur = i; });
    if (inPage) {
      var g = page.querySelector('.js-grid2'), h = document.createElement('div');
      h.className = 'ecc__sep'; h.style.marginTop = '22px'; h.textContent = 'Безлимит*';
      g.after(h, box); page.classList.add('ec-dayson');
      // Где у поставщика только 4G, так и пишем
      if (!items.some(function (x) { return x.g5; })) { net = '4G'; page.querySelectorAll('.js-grid .ec-m span:first-child').forEach(function (e) { e.textContent = net; }); }
    }
    draw(); watch();
  }).catch(fail);
})();
