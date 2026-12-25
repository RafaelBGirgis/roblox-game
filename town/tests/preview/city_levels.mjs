// A strip of pictures for every scene of city_levels.luau: one kind at every level, level 1 on the left, seen as the
// building camera sees a deck (CityUiConfig.Views, about 50 degrees down) or a cave (from the front).
//   lune run tests/preview/city_levels.luau /tmp/looks
//   THREE_DIR=/somewhere/node_modules/three NODE_PATH=$(npm root -g) node tests/preview/city_levels.mjs /tmp/looks [part of a name...]
// Then tests/preview/city_levels.py /tmp/looks puts the strips on one sheet.
import { createRequire } from "node:module";
import { createServer } from "node:http";
import { readFile } from "node:fs/promises";
import { dirname, extname, join, normalize } from "node:path";
import { fileURLToPath } from "node:url";

const { chromium } = createRequire(import.meta.url)("playwright");
const here = dirname(fileURLToPath(import.meta.url));
const [out = "/tmp/looks", ...only] = process.argv.slice(2);
const three = process.env.THREE_DIR;
if (!three) throw new Error("Set THREE_DIR to an installed three package");

const types = { ".html": "text/html", ".js": "text/javascript", ".json": "application/json" };
const server = createServer(async (request, response) => {
	const path = normalize(new URL(request.url, "http://x").pathname);
	const file = path.startsWith("/three/") ? join(three, path.slice(6)) : path.startsWith("/out/") ? join(out, path.slice(4)) : join(here, path);
	try {
		response.setHeader("content-type", types[extname(file)] ?? "text/plain").end(await readFile(file));
	} catch {
		response.writeHead(404).end();
	}
});
await new Promise((done) => server.listen(0, "127.0.0.1", done));

const scenes = JSON.parse(await readFile(join(out, "scenes.json")));
const browser = await chromium.launch();
const page = await browser.newPage({ viewport: { width: 1600, height: 1400 } });
page.on("pageerror", (error) => console.error(error.message));
await page.goto(`http://127.0.0.1:${server.address().port}/page.html`);
await page.waitForFunction("window.ready", null, { timeout: 60000 });
for (const [name, scene] of Object.entries(scenes)) {
	if (!scene.parts.length || (only.length && !only.some((want) => name.includes(want)))) continue;
	const cave = name.includes("_Cave_");
	const pitch = ((cave ? 5 : 50) * Math.PI) / 180;
	const wide = scene.width + 0.5;
	const high = scene.deep * Math.sin(pitch) + scene.tall * Math.cos(pitch) + 0.5;
	// The same scale for every strip of three, so that kinds can be compared; the Keep's six fill the whole width
	const width = scene.levels > 3 ? 1800 : 900;
	const height = Math.round(Math.max(200, (width * high) / wide));
	const fov = 20;
	const away = high / 2 / Math.tan((fov * Math.PI) / 360) + scene.deep * 0.5;
	const middle = [0, scene.tall * (cave ? 0.5 : 0.42), cave ? 0 : -scene.deep * 0.04];
	const eye = [0, middle[1] + away * Math.sin(pitch), middle[2] - away * Math.cos(pitch)];
	await page.evaluate(([s, v]) => window.show(s, v), [name, { night: false, lamps: 0, eye, look: middle, fov, width, height }]);
	await page.locator("canvas").screenshot({ path: join(out, `${name.replace("kinds_", "")}.png`) });
}
await browser.close();
server.close();
