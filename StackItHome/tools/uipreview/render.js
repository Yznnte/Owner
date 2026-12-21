// Draws the JSON screens of run.luau with Chromium: an approximation of Roblox GUI layout.
// Use: node render.js <dir>   (fonts: npm i @fontsource/fredoka-one @fontsource/montserrat, path in FONTS)
const fs = require('fs');
const path = require('path');
let playwright;
try { playwright = require('playwright'); } catch { playwright = require('/opt/node22/lib/node_modules/playwright'); }

const dir = process.argv[2];
const FONTS = process.env.FONTS || path.join(__dirname, 'node_modules');
const font = (p) => { try { return fs.readFileSync(path.join(FONTS, p)).toString('base64'); } catch { return ''; } };
const face = (name, file, weight) => `@font-face{font-family:'${name}';font-weight:${weight};src:url(data:font/woff2;base64,${font(file)})}`;
const CSS = face('Fredoka', '@fontsource/fredoka-one/files/fredoka-one-latin-400-normal.woff2', 400)
  + face('Gotham', '@fontsource/montserrat/files/montserrat-latin-700-normal.woff2', 700);

function page(data) {
  // runs in the browser
  const [W, H] = data.screen;
  const body = document.body;
  body.style.cssText = `margin:0;width:${W}px;height:${H}px;overflow:hidden;position:relative;`
    + 'background:linear-gradient(#8fd3ff 0 45%,#7ccf5b 45% 100%)';
  const el = (parent, css) => { const d = document.createElement('div'); d.style.cssText = 'position:absolute;box-sizing:border-box;' + css; parent.appendChild(d); return d; };
  const rgb = (c, a = 1) => `rgba(${c[0]},${c[1]},${c[2]},${a})`;
  // what Roblox draws by itself: top bar, thumbstick and jump button (roughly)
  for (let i = 0; i < 2; i++) el(body, `left:${12 + i * 52}px;top:8px;width:44px;height:44px;border-radius:22px;background:rgba(20,20,30,.6)`);
  if (data.touch) {
    const small = H <= 500;
    const stick = small ? 90 : 120, jump = small ? 70 : 120;
    el(body, `left:${small ? 40 : 80}px;top:${H - stick - (small ? 30 : 90)}px;width:${stick}px;height:${stick}px;border-radius:50%;background:rgba(0,0,0,.25);border:2px solid #fff8`);
    el(body, `left:${W - jump * 1.5 + 10}px;top:${H - (small ? jump + 20 : jump * 1.75)}px;width:${jump}px;height:${jump}px;border-radius:50%;background:rgba(0,0,0,.25);border:2px solid #fff8`);
  }
  // Guide's own pill (not part of the UI), drawn so that overlaps show
  if (data.guide) {
    el(body, `left:${W / 2 - 100}px;top:${data.inset + 90}px;width:200px;height:40px;border-radius:20px;background:#231e37d9;border:2px solid #ffd628;color:#fff;font:22px Fredoka;text-align:center;line-height:34px;z-index:4`).textContent = data.guide;
  }
  const texts = [];
  const list = (v) => (Array.isArray(v) ? v : []); // empty Luau tables arrive as {}
  function draw(n, host, rect, s) {
    if (n.visible === false) return;
    const k = s * n.scale;
    const anchor = n.anchor || [0, 0];
    const size = n.size || [0, 0, 0, 0], pos = n.pos || [0, 0, 0, 0];
    let w = size[0] * rect.w + size[1] * s, h = size[2] * rect.h + size[3] * s;
    let x = rect.x + pos[0] * rect.w + pos[1] * s - anchor[0] * w, y = rect.y + pos[2] * rect.h + pos[3] * s - anchor[1] * h;
    if (rect.at) { x = rect.at.x; y = rect.at.y; }
    // UIScale grows around the anchor point
    x += anchor[0] * w * (1 - n.scale); y += anchor[1] * h * (1 - n.scale); w *= n.scale; h *= n.scale;
    const bg = n.bg && (n.bgT || 0) < 1 ? rgb(n.bg, 1 - (n.bgT || 0)) : 'transparent';
    const border = list(n.strokes).find((t) => t.border);
    const d = el(host, `left:${x}px;top:${y}px;width:${w}px;height:${h}px;z-index:${n.z || 1};border-radius:${(n.corner || 0) * k}px;background:${bg};`);
    if (n.gradient) d.style.background = `linear-gradient(120deg,${n.gradient.map((c) => rgb(c)).join(',')})`;
    if (border) d.style.boxShadow = `0 0 0 ${border.t * k}px ${rgb(border.color)}`;
    d.dataset.name = n.name; d.dataset.cls = n.class;
    if (n.text) {
      const rim = list(n.strokes).find((t) => !t.border);
      const span = document.createElement('div');
      span.textContent = n.text;
      span.style.cssText = `position:absolute;width:${w}px;left:0;top:50%;transform:translateY(-50%);text-align:${{ Left: 'left', Right: 'right' }[n.alignX] || 'center'};white-space:pre-wrap;line-height:1.05;`
        + `color:${rgb(n.color || [0, 0, 0])};font-family:${n.font === 'FredokaOne' ? 'Fredoka' : 'Gotham'},'Noto Color Emoji',sans-serif;font-weight:${n.font === 'FredokaOne' ? 400 : 700};`
        + (rim ? `-webkit-text-stroke:${rim.t * k * 2}px ${rgb(rim.color)};paint-order:stroke fill;` : '');
      d.appendChild(span);
      texts.push({ span, w, h, max: (n.maxText || 14) * k, text: n.text });
    }
    if (n.view) viewport(d, n.view, w, h);
    if (n.class === 'ScrollingFrame') d.style.overflow = 'hidden';
    layout(n, d, { x: 0, y: 0, w, h }, k);
  }
  function layout(n, d, inner, k) {
    if (n.padding) inner = { x: n.padding[0] * k, y: n.padding[1] * k, w: inner.w - 2 * n.padding[0] * k, h: inner.h - 2 * n.padding[1] * k };
    if (!n.list) return list(n.children).forEach((c) => draw(c, d, inner, k));
    const kids = list(n.children).filter((c) => c.visible !== false).sort((a, b) => a.order - b.order);
    const sizes = kids.map((c) => ({ w: c.size[0] * inner.w + c.size[1] * k, h: c.size[2] * inner.h + c.size[3] * k }));
    const across = n.list.horizontal;
    const total = sizes.reduce((t, z) => t + (across ? z.w : z.h), 0) + n.list.gap * k * Math.max(0, kids.length - 1);
    let at = across && n.list.align === 'Center' ? (inner.w - total) / 2 : 0;
    kids.forEach((c, i) => {
      const cross = !across && n.list.align === 'Center' ? (inner.w - sizes[i].w) / 2 : 0;
      draw(c, d, { ...inner, at: across ? { x: inner.x + at, y: inner.y } : { x: inner.x + cross, y: inner.y + at } }, k);
      at += (across ? sizes[i].w : sizes[i].h) + n.list.gap * k;
    });
  }
  function viewport(d, view, w, h) {
    const c = document.createElement('canvas');
    c.width = w * 2; c.height = h * 2; c.style.cssText = `width:${w}px;height:${h}px`;
    d.appendChild(c);
    const g = c.getContext('2d');
    const f = c.height / 2 / Math.tan(view.fov * Math.PI / 360);
    const proj = (p) => [c.width / 2 + p[0] * f / -p[2], c.height / 2 - p[1] * f / -p[2]];
    const faces = [];
    const Q = [[0, 2, 6, 4], [1, 5, 7, 3], [0, 4, 5, 1], [2, 3, 7, 6], [0, 1, 3, 2], [4, 6, 7, 5]];
    for (const part of list(view.parts)) {
      Q.forEach((q, i) => faces.push({ pts: q.map((j) => part.c[j]), color: part.color, shade: [0.75, 0.82, 0.6, 1.08, 0.92, 0.7][i] }));
    }
    const depth = (face) => face.pts.reduce((t, p) => t + p[2], 0);
    faces.sort((a, b) => depth(a) - depth(b));
    for (const face of faces) {
      g.fillStyle = rgb(face.color.map((v) => Math.min(255, v * face.shade)));
      g.beginPath(); face.pts.map(proj).forEach((p, i) => (i ? g.lineTo(...p) : g.moveTo(...p))); g.closePath(); g.fill();
    }
  }
  for (const gui of data.guis) {
    const top = gui.full ? 0 : data.inset;
    const layer = el(body, `left:0;top:${top}px;width:${W}px;height:${H - top}px;z-index:${gui.order}`);
    list(gui.children).forEach((c) => draw(c, layer, { x: 0, y: 0, w: W, h: H - top }, 1));
  }
  return document.fonts.ready.then(() => {
    const small = [];
    for (const t of texts) {
      let lo = 3, hi = Math.max(3, t.max);
      for (let i = 0; i < 12; i++) {
        const mid = (lo + hi) / 2;
        t.span.style.fontSize = mid + 'px';
        if (t.span.scrollWidth <= t.w + 1 && t.span.offsetHeight <= t.h + 1) lo = mid; else hi = mid;
      }
      t.span.style.fontSize = lo + 'px';
      if (lo < 9) small.push(`${t.text.slice(0, 30)} @${lo.toFixed(1)}px`);
    }
    // HUD pieces that lie over each other (panels and the banner are allowed to cover the HUD)
    const all = [...document.querySelectorAll('[data-cls=TextButton],[data-name=Cash],[data-name=Stack]')]
      .filter((e) => e.offsetWidth < W * 0.6 && !e.closest('[data-name=Window],[data-name=PayOut]'))
      .map((e) => ({ name: e.dataset.name, r: e.getBoundingClientRect() }));
    const hits = [];
    for (let i = 0; i < all.length; i++) for (let j = i + 1; j < all.length; j++) {
      const a = all[i].r, b = all[j].r;
      if (a.left < b.right && b.left < a.right && a.top < b.bottom && b.top < a.bottom) hits.push(`${all[i].name}/${all[j].name}`);
    }
    return { small: [...new Set(small)], hits };
  });
}

(async () => {
  const browser = await playwright.chromium.launch();
  for (const file of fs.readdirSync(dir).filter((f) => f.endsWith('.json')).sort()) {
    const data = JSON.parse(fs.readFileSync(path.join(dir, file)));
    const tab = await browser.newPage({ viewport: { width: data.screen[0], height: data.screen[1] } });
    await tab.setContent(`<style>${CSS}</style><body></body>`);
    const report = await tab.evaluate(page, data);
    await tab.screenshot({ path: path.join(dir, file.replace('.json', '.png')) });
    console.log(file.replace('.json', ''), report.small.length || report.hits.length ? JSON.stringify(report) : 'ok');
    await tab.close();
  }
  await browser.close();
})();
