// Pictures of the kingdom's screens from ui.luau's file.  node tests/preview/ui.mjs /tmp/city_ui.json /tmp [name...]
// NODE_PATH=$(npm root -g) for playwright. FONTS may name a folder with merriweather.woff2 (900) and sourcesans.woff2 (700).
// Also lists every text that does not fit its label.
import { createRequire } from "node:module";
import { existsSync, readFileSync } from "node:fs";
const { chromium } = createRequire(import.meta.url)("playwright");
const [file = "/tmp/city_ui.json", out = "/tmp", ...only] = process.argv.slice(2);
const shots = JSON.parse(readFileSync(file, "utf8")).filter((s) => !only.length || only.includes(s.name));
const fonts = process.env.FONTS ?? "/tmp/fonts";
const face = (name, path) => existsSync(path) ? `@font-face{font-family:${name};src:url(data:font/woff2;base64,${readFileSync(path).toString("base64")})}` : "";
const css = face("Head", `${fonts}/merriweather.woff2`) + face("Body", `${fonts}/sourcesans.woff2`) + `
*{margin:0;box-sizing:border-box}div{position:absolute}body{font-family:Body,Nunito,sans-serif}
.t{position:static;width:100%}`;
const esc = (s) => s.replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/\n/g, "<br>");
const html = (n, w, h, x0 = 0, y0 = 0) => {
	const W = n.s[0] * w + n.s[1], H = n.s[2] * h + n.s[3];
	const x = n.p[0] * w + n.p[1] - n.a[0] * W - x0, y = n.p[2] * h + n.p[3] - n.a[1] * H - y0;
	const radius = n.k ? Math.min(n.k[0] * Math.min(W, H) + n.k[1], Math.min(W, H) / 2) : 0;
	let style = `left:${x}px;top:${y}px;width:${W}px;height:${H}px;z-index:${n.z};border-radius:${radius}px;`;
	if (n.o > 0) style += `background:${n.b.replace("rgb", "rgba").replace(")", `,${n.o})`)};`;
	if (n.g && n.o > 0) style += "background-image:linear-gradient(#0000,#0003);";
	if (n.r) style += `transform:rotate(${n.r}deg);`;
	if (n.st) style += `box-shadow:0 0 0 ${n.st[0]}px ${n.st[1]};`;
	if (n.clip) style += "overflow:hidden;";
	let inner = "";
	if (n.t) {
		const align = { Left: "left", Center: "center", Right: "right" }[n.x];
		const down = { Top: "flex-start", Center: "center", Bottom: "flex-end" }[n.y];
		style += `display:flex;align-items:${down};color:${n.tc.replace("rgb", "rgba").replace(")", `,${n.to})`)};font:${n.ts}px/${1.25 * n.l} ${n.f === "h" ? "Head" : "Body"};`;
		// Roblox' text sizes are line heights: both fonts are 1.26 em high, so 0.8, and a little to be safe
		inner = `<div class="t" data-text="${esc(n.t).replace(/"/g, "'")}" style="text-align:${align};white-space:${n.w ? "normal" : "nowrap"};font-size:${n.ts * 0.83}px;line-height:${n.ts * n.l}px">${esc(n.t)}</div>`;
	}
	if (n.c === "ViewportFrame") inner = `<svg viewBox="0 0 40 40" width="100%" height="100%"><path d="M6 20L20 8 34 20V34H6Z" fill="#c98d58"/><path d="M3 21L20 6 37 21 33 23 20 12 7 23Z" fill="#b4583c"/><path d="M17 24h7v10h-7z" fill="#6d4630"/></svg>`;
	const [sx, sy] = n.scroll ?? [0, 0];
	return `<div style="${style}">${inner}${[].concat(n.kids.length ? n.kids : []).map((k) => html(k, W, H, sx, sy)).join("")}</div>`;
};
// A stand-in for the world: sky, meadow and a golem where he stands, or the ground or rock of a district
const scenes = {
	walk: (w, h) => { const s = h * 0.62, cx = w / 2, top = h * 0.3; return `<rect width="${w}" height="${h}" fill="#a9d6ea"/><rect y="${h * 0.55}" width="${w}" height="${h}" fill="#93bf6c"/>
		<g fill="#8c8a82"><rect x="${cx - s * .22}" y="${top + s * .2}" width="${s * .44}" height="${s * .42}" rx="9"/><rect x="${cx - s * .1}" y="${top}" width="${s * .2}" height="${s * .19}" rx="6"/><rect x="${cx - s * .36}" y="${top + s * .2}" width="${s * .13}" height="${s * .44}" rx="6"/><rect x="${cx + s * .23}" y="${top + s * .2}" width="${s * .13}" height="${s * .44}" rx="6"/><rect x="${cx - s * .19}" y="${top + s * .63}" width="${s * .15}" height="${s * .4}" rx="6"/><rect x="${cx + s * .04}" y="${top + s * .63}" width="${s * .15}" height="${s * .4}" rx="6"/></g>`; },
	cave: (w, h) => `<rect width="${w}" height="${h}" fill="#7d786e"/><ellipse cx="${w * .24}" cy="${h * .5}" rx="${h * .24}" ry="${h * .16}" fill="#3a332c"/><circle cx="${w * .24}" cy="${h * .47}" r="12" fill="#f6b83e"/>`,
	deck: (w, h) => `<rect width="${w}" height="${h}" fill="#a9d6ea"/><rect x="${w * .05}" y="${h * .22}" width="${w * .4}" height="${h * .7}" rx="16" fill="#8aa861"/><rect x="${w * .05}" y="${h * .52}" width="${w * .4}" height="14" fill="#d8c39a"/>`,
};
const browser = await chromium.launch(process.env.CHROMIUM ? { executablePath: process.env.CHROMIUM } : {});
for (const s of shots) {
	const page = await browser.newPage({ viewport: { width: s.w, height: s.h }, deviceScaleFactor: s.w < 800 || s.picture ? 2 : 1 });
	// Behind it the world as land.mjs has drawn it (cityview.luau), or a stand-in; `scale` is the layout's (Ui/Screen)
	const [w, h, scale] = [s.w, s.h, s.scale ?? 1];
	const world = s.picture
		? `<img style="position:absolute;left:0;top:0;width:${w}px;height:${h}px" src="data:image/png;base64,${readFileSync(s.picture).toString("base64")}">`
		: `<svg style="position:absolute" width="${w}" height="${h}">${scenes[s.scene](w, h)}</svg>`;
	await page.setContent(`<style>${css}</style>${world}<div style="left:0;top:0;width:${w / scale}px;height:${h / scale}px;transform-origin:0 0;transform:scale(${scale})">${html(s.root, w / scale, h / scale)}</div>`);
	await page.evaluate(() => document.fonts.ready);
	const bad = await page.evaluate(() => [...document.querySelectorAll(".t")].flatMap((t) => {
		const box = t.parentElement, range = document.createRange();
		range.selectNodeContents(t);
		const r = range.getBoundingClientRect(), b = box.getBoundingClientRect();
		const over = [Math.round(r.width - b.width), Math.round(r.height - b.height)];
		return over[0] > 2 || over[1] > 5 ? [`"${t.dataset.text}" ${over}`] : [];
	}));
	for (const line of new Set(bad)) console.log(`${s.name}: does not fit: ${line}`);
	await page.screenshot({ path: `${out}/${s.picture ? "" : "city_ui_"}${s.name}.png` });
	await page.close();
}
await browser.close();
