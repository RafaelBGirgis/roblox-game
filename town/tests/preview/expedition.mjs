// Pictures of the expedition screen without Roblox Studio, and a check that every text fits its box.
//   lune run tests/expedition_ui.luau /tmp/exped
//   FONT_DIR=/somewhere/node_modules/@fontsource NODE_PATH=$(npm root -g) node tests/preview/expedition.mjs /tmp/exped [name...]
// FONT_DIR needs `npm install @fontsource/fredoka-one @fontsource/nunito`, outside this repo.
import { createRequire } from "node:module";
import { readFileSync } from "node:fs";
import { join } from "node:path";

const { chromium } = createRequire(import.meta.url)("playwright");
const [out = "/tmp/exped", ...only] = process.argv.slice(2);
const fonts = process.env.FONT_DIR;
if (!fonts) throw new Error("Set FONT_DIR to an installed @fontsource folder");
const font = (path) => `url(data:font/woff2;base64,${readFileSync(join(fonts, path)).toString("base64")})`;
const css = `@font-face{font-family:H;src:${font("fredoka-one/files/fredoka-one-latin-400-normal.woff2")}}
@font-face{font-family:B;src:${font("nunito/files/nunito-latin-800-normal.woff2")}}
*{box-sizing:border-box}body{margin:0;background:linear-gradient(#9cd0ea,#b9dba0);position:relative;overflow:hidden}
div{position:absolute}span{display:block;width:100%}`;

function draw(list, parent) {
	// An empty list of Luau arrives as {}
	for (const item of Object.values(list).sort((a, b) => a.z - b.z || a.order - b.order)) {
		const box = document.createElement("div");
		const [sw, ow, sh, oh] = item.size;
		const [px, ox, py, oy] = item.position;
		const width = sw * parent.w + ow, height = sh * parent.h + oh;
		const short = Math.min(width, height);
		Object.assign(box.style, {
			width: `${width}px`,
			height: `${height}px`,
			left: `${px * parent.w + ox - item.anchor[0] * width}px`,
			top: `${py * parent.h + oy - item.anchor[1] * height}px`,
			transform: item.turn ? `rotate(${item.turn}deg)` : "",
			borderRadius: item.corner ? `${item.corner[0] * short + item.corner[1]}px` : "",
			overflow: item.clip ? "hidden" : "",
			boxShadow: item.stroke ? `0 0 0 ${item.stroke[1]}px ${item.stroke[0]}` : "",
			zIndex: 0,
		});
		if (item.back && item.clear < 1) {
			const ground = document.createElement("div");
			Object.assign(ground.style, { inset: 0, background: item.back, opacity: 1 - item.clear, borderRadius: "inherit" });
			box.append(ground);
		}
		if (item.text) {
			const label = document.createElement("span");
			label.textContent = item.text;
			// Roblox measures text by the height of a line, a browser by the em
			Object.assign(label.style, {
				font: `${item.textSize * (item.heading ? 0.83 : 0.74)}px/${item.textSize * item.line}px ${item.heading ? "H" : "B"}`,
				color: item.textColor,
				textAlign: item.center ? "center" : "left",
				whiteSpace: item.wrap ? "normal" : "nowrap",
			});
			box.style.display = "flex";
			box.style.alignItems = "center";
			box.append(label);
			box.dataset.text = item.text;
		}
		parent.box.append(box);
		draw(item.children, { box, w: width, h: height });
	}
}

const pages = JSON.parse(readFileSync(join(out, "expedition.json"), "utf8"));
const browser = await chromium.launch();
let tight = 0;
for (const page of pages) {
	if (only.length && !only.some((name) => page.name.includes(name))) continue;
	const tab = await browser.newPage({ viewport: { width: page.width, height: page.height }, deviceScaleFactor: 2 });
	await tab.setContent(`<style>${css}</style><body style="width:${page.width}px;height:${page.height}px"></body>`);
	await tab.addScriptTag({ content: draw.toString() });
	const bad = await tab.evaluate(async (data) => {
		await Promise.all([document.fonts.load("20px H"), document.fonts.load("20px B")]);
		draw(data.children, { box: document.body, w: data.width, h: data.height });
		return [...document.querySelectorAll("[data-text]")]
			.filter((box) => {
				const label = box.querySelector("span");
				return label.scrollWidth > box.clientWidth + 1 || label.offsetHeight > box.clientHeight + 2;
			})
			.map((box) => `"${box.dataset.text}" in ${box.clientWidth} x ${box.clientHeight}`);
	}, page);
	for (const text of bad) console.log(`TIGHT ${page.name}: ${text}`);
	tight += bad.length;
	await tab.screenshot({ path: join(out, `${page.name}.png`) });
	await tab.close();
}
await browser.close();
console.log(tight ? `${tight} texts do not fit` : "every text fits");
process.exit(tight ? 1 : 0);
