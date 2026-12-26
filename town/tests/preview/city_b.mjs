// Pictures of the models of city_b.luau.
//   THREE_DIR=/somewhere/node_modules/three NODE_PATH=$(npm root -g) node tests/preview/city_b.mjs /tmp/city-b [scene...]      (BACK=1: from behind)
import { createRequire } from "node:module";
import { createServer } from "node:http";
import { readFile } from "node:fs/promises";
import { dirname, extname, join, normalize } from "node:path";
import { fileURLToPath } from "node:url";

const { chromium } = createRequire(import.meta.url)("playwright");
const here = dirname(fileURLToPath(import.meta.url));
const [out = "/tmp/city-b", ...only] = process.argv.slice(2);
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
const page = await browser.newPage({ viewport: { width: 1600, height: 1400 }, deviceScaleFactor: Number(process.env.SHARP ?? 1) });
page.on("pageerror", (error) => console.error(error.message));
await page.goto(`http://127.0.0.1:${server.address().port}/page.html`);
await page.waitForFunction("window.ready", null, { timeout: 60000 });
for (const [name, scene] of Object.entries(scenes)) {
	if (!scene.parts.length || (only.length ? !only.some((want) => name.startsWith(want)) : name.includes("_"))) continue;
	const cave = name.includes("Cave");
	const pitch = cave ? 0.16 : 0.62;
	// The sheet as the camera sees it, and how far away that needs it to be
	const wide = scene.width + 0.8;
	const high = scene.deep * Math.sin(pitch) + scene.tall * Math.cos(pitch) + 0.6;
	const width = 1500;
	const height = Math.round(Math.min(1400, Math.max(420, (width * high) / wide)));
	const fov = 24;
	const away = (Math.max(high, (wide * height) / width) / 2 / Math.tan((fov * Math.PI) / 360)) * (cave ? 1.05 : 0.95) + scene.deep * 0.4;
	const middle = [0, scene.tall * (cave ? 0.5 : 0.36), cave ? 0 : -scene.deep * 0.06];
	const side = process.env.BACK ? -1 : 1;
	const eye = [-away * 0.12, middle[1] + away * Math.sin(pitch), middle[2] - side * away * Math.cos(pitch)];
	await page.evaluate(([s, v]) => window.show(s, v), [name, { night: name.endsWith("Night"), lamps: 0, eye, look: middle, fov, width, height }]);
	await page.locator("canvas").screenshot({ path: join(out, `${name.replace("kinds", "")}${process.env.BACK ? "Back" : ""}.png`) });
}
await browser.close();
server.close();
