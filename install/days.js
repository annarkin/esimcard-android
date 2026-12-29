/* EsimCard: посуточные тарифы на выбор дней.
   Товар в каталоге = 1 день (артикул …-1D), количество в корзине = число дней одной eSIM. */
(function () {
  // На странице страны: <script src="…/days.js" data-country="Китай">. Раздел «Безлимит*» заменяется,
  // только когда каталог ответил, иначе остаются прежние карточки.
  var me = document.currentScript, page = document.getElementById('ecc');
  var box = document.getElementById('ecdays'), inPage = false;
  if (!box) {
    if (!page || !page.querySelector('.js-grid2')) return;
    inPage = true; box = document.createElement('div'); box.id = 'ecdays';
  }
  var PART = '495313929617', MAX = 30, QUICK = [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 15, 30];
  var country = box.getAttribute('data-country') || me && me.getAttribute('data-country') || '', items = [], cur = 0, days = 5;

  var css = document.createElement('style');
  css.textContent = [
    '#ecdays{max-width:520px;margin:0 auto;font-family:TildaSans,Arial,sans-serif;color:#0b2f40;font-size:16px;line-height:1.45}',
    '#ecdays *{box-sizing:border-box}#ecdays .bx{background:#fff;border:1.5px solid #d3e8f3;border-radius:22px;padding:22px 20px}',
    '#ecdays h2{margin:0 0 4px;font-size:24px;line-height:1.25;font-weight:700}#ecdays .m{color:#567080;font-size:15px;margin:0}',
    '#ecdays .l{font-weight:600;margin:20px 0 10px}#ecdays .ch{gap:8px}',
    '#ecdays .ch{display:grid;grid-template-columns:repeat(3,minmax(0,1fr))}#ecdays .dd{grid-template-columns:repeat(6,minmax(0,1fr));gap:6px}#ecdays .o{padding:8px 0;text-align:center}',
    '#ecc #ecdays{max-width:none}#ecc #ecdays .bx{padding:2px 16px 18px}.ec-dayson .js-sep2,.ec-dayson .js-grid2,.ec-dayson .ecc__foot{display:none!important}',
    '#ecdays button{font:inherit;cursor:pointer;-webkit-appearance:none;appearance:none}',
    '#ecdays .o{min-height:44px;padding:8px 14px;border:1.5px solid #d3e8f3;border-radius:13px;background:#fff;color:#0b2f40}',
    '#ecdays .o[aria-checked=true]{border-color:#1b85b5;background:#eaf6fc;font-weight:600}',
    '#ecdays .st{display:flex;align-items:center;gap:12px;margin-top:14px}#ecdays .st button{flex:none;width:44px;height:44px;padding:0;border:1.5px solid #a9d3e8;border-radius:50%;background:#fff;color:#0f6c98;font-size:22px;line-height:1}',
    '#ecdays .st button[disabled]{opacity:.35;cursor:default}#ecdays .n{min-width:92px;text-align:center;font-size:18px;font-weight:600}',
    '#ecdays .t{display:flex;justify-content:space-between;align-items:baseline;gap:12px;border-top:1px solid #d3e8f3;margin-top:20px;padding-top:16px}#ecdays .s{font-size:28px;font-weight:700;white-space:nowrap}',
    '#ecdays .go{width:100%;min-height:54px;margin-top:16px;border:0;border-radius:16px;background:#0f6c98;color:#fff;font-size:18px;font-weight:600}',
    '#ecdays .f{margin:14px 0 0;color:#567080;font-size:14px}#ecdays button:focus-visible{outline:3px solid #7fc4e6;outline-offset:2px}',
    '.ec-days .t706__product-quantity:after{content:" " attr(data-unit)}'
  ].join('');
  document.head.appendChild(css);

  function unit(n) { var a = n % 10, b = n % 100; return a === 1 && b !== 11 ? 'день' : a > 1 && a < 5 && (b < 12 || b > 14) ? 'дня' : 'дней'; }
  function money(n) { return Math.round(n).toLocaleString('ru-RU') + ' ₽'; }
  function opt(kind, i, on, text, label) { return '<button class="o" type="button" role="radio"' + (label ? ' aria-label="' + label + '"' : '') + ' aria-checked="' + on + '" data-k="' + kind + '" data-i="' + i + '">' + text + '</button>'; }

  function draw(focus) {
    var p = items[cur];
    box.innerHTML = '<div class="bx">' + (inPage ? '' : '<h2>Безлимит* · ' + country + '</h2><p class="m">Каждый день новый лимит на полной скорости</p>') +
      '<div class="l" id="ecd1">Сколько в день</div><div class="ch" role="radiogroup" aria-labelledby="ecd1">' + items.map(function (x, i) { return opt('g', i, i === cur, x.limit); }).join('') + '</div>' +
      '<div class="l" id="ecd2">На сколько дней</div><div class="ch dd" role="radiogroup" aria-labelledby="ecd2">' + QUICK.map(function (n) { return opt('d', n, n === days, n, n + ' ' + unit(n)); }).join('') + '</div>' +
      '<div class="st"><button type="button" data-k="minus" aria-label="Меньше дней"' + (days <= 1 ? ' disabled' : '') + '>−</button><span class="n" aria-live="polite">' + days + ' ' + unit(days) + '</span><button type="button" data-k="plus" aria-label="Больше дней"' + (days >= MAX ? ' disabled' : '') + '>+</button></div>' +
      '<div class="t"><span class="m">' + money(p.price) + ' в день</span><span class="s">' + money(p.price * days) + '</span></div>' +
      '<button class="go" type="button" data-k="buy">Купить</button>' +
      '<p class="f">* После дневного лимита скорость снижается до ' + p.speed + ' Мбит/с, на следующий день снова полная.</p></div>';
    var e = focus && box.querySelector(focus); if (e && !e.disabled) e.focus();
  }

  function fail() { if (!inPage) box.textContent = 'Не удалось загрузить тарифы. Обновите страницу.'; }
  function cart() { return window.tcart && window.tcart.products || []; }
  function sync() {
    try { window.tcart__updateTotalProductsinCartObj(); window.tcart__saveLocalObj(); } catch (e) {}
  }
  function redraw() { try { window.tcart__reDrawProducts(); window.tcart__reDrawTotal(); window.tcart__reDrawCartIcon(); } catch (e) {} }
  // В корзине у такого товара количество — это дни, больше 30 нельзя
  function cartRows() {
    var fixed = false;
    document.querySelectorAll('.t706__product').forEach(function (row) {
      var p = cart()[+row.getAttribute('data-cart-product-i')], q = row.querySelector('.t706__product-quantity'), t = row.querySelector('.t706__product-title');
      var on = !!p && /-1D$/.test(p.sku || '');
      row.classList.toggle('ec-days', on); if (!on || !q) return;
      var n = parseInt(p.quantity, 10) || 1;
      if (n > MAX) { p.quantity = MAX; p.amount = p.price * MAX; n = MAX; fixed = true; }
      if (q.getAttribute('data-unit') !== unit(n)) q.setAttribute('data-unit', unit(n));
      var s = t && t.firstChild, name = String(p.name).replace(/\s*·\s*1 день$/, '');
      if (s && s.nodeType === 3 && s.nodeValue !== name) s.nodeValue = name;
    });
    if (fixed) { sync(); redraw(); }
  }
  function watch() {
    var l = document.querySelector('.t706__cartwin-products');
    if (l && !l.ecDays) { l.ecDays = true; new MutationObserver(cartRows).observe(l, { childList: true, subtree: true, characterData: true }); }
  }
  function buy() {
    var p = items[cur];
    if (typeof window.tcart__addProduct !== 'function') { alert('Корзина ещё загружается. Попробуйте через пару секунд.'); return; }
    // Тот же тариф уже в корзине: меняем число дней, а не складываем
    // Сразу сохраняем: при добавлении Tilda перечитывает корзину из памяти браузера
    window.tcart.products = cart().filter(function (x) { return x.sku !== p.sku; });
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

  fetch('https://store.tildaapi.com/api/getproductslist/?storepartuid=' + PART + '&slice=1&size=500&c=' + Date.now()).then(function (r) { return r.json(); }).then(function (j) {
    items = (j.products || []).map(function (p) {
      var a = String(p.title).split('·').map(function (x) { return x.trim(); }), m = /([\d.,]+)\s*(МБ|ГБ)/.exec(a[1] || '') || [], s = /скорости до ([\d,]+) Мбит/.exec(p.text || ''), img = '';
      try { img = JSON.parse(p.gallery)[0].img; } catch (e) {}
      return { country: a[0], limit: m[1] + ' ' + m[2], mb: parseFloat(String(m[1]).replace(',', '.')) * (m[2] === 'ГБ' ? 1000 : 1), price: parseFloat(p.price), sku: String(p.sku), uid: String(p.uid), title: p.title, img: img, speed: s ? s[1] : '' };
    }).filter(function (x) { return x.country === country && x.mb && x.price > 0 && x.speed && /-1D$/.test(x.sku); }).sort(function (x, y) { return x.mb - y.mb; });
    if (!items.length) return fail();
    items.forEach(function (x, i) { if (x.mb === 2000) cur = i; });
    if (inPage) {
      var g = page.querySelector('.js-grid2'), h = document.createElement('div');
      h.className = 'ecc__sep'; h.style.marginTop = '22px'; h.textContent = 'Безлимит*';
      g.after(h, box); page.classList.add('ec-dayson');
    }
    draw(); watch();
  }).catch(fail);
})();
