// Contact sheets of the homes, fields and workshops, drawn by page.html from the scenes of city_a.luau.
//   lune run tests/preview/city_a.luau /tmp/city-a
//   THREE_DIR=/somewhere/node_modules/three NODE_PATH=$(npm root -g) node tests/preview/city_a.mjs /tmp/city-a [part of a name...]
import { createRequire } from "node:module";
import { createServer } from "node:http";
import { readFile } from "node:fs/promises";
import { dirname, extname, join, normalize } from "node:path";
import { fileURLToPath } from "node:url";

const { chromium } = createRequire(import.meta.url)("playwright");
const here = dirname(fileURLToPath(import.meta.url));
const [out = "/tmp/city-a", ...only] = process.argv.slice(2);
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
const page = await browser.newPage({ viewport: { width: 1600, height: 1300 } });
page.on("pageerror", (error) => console.error(error.message));
await page.goto(`http://127.0.0.1:${server.address().port}/page.html`);
await page.waitForFunction("window.ready", null, { timeout: 60000 });
for (const name of Object.keys(scenes)) {
	if (only.length && !only.some((part) => name.includes(part))) continue;
	const homes = name.includes("homes");
	const cave = name.includes("Cave");
	// How wide and how high the sheet is
	let [left, right, low, high, near, far] = [0, 0, 0, 0, 0, 0];
	for (const { cf } of scenes[name].parts) {
		[left, right] = [Math.min(left, cf[0]), Math.max(right, cf[0])];
		[low, high] = [Math.min(low, cf[1]), Math.max(high, cf[1])];
		[near, far] = [Math.min(near, cf[2]), Math.max(far, cf[2])];
	}
	const wide = right - left + (cave ? 2 : 5);
	const middle = [(left + right) / 2, (low + high) / 2, (near + far) / 2];
	const tall = cave ? high - low + 1.5 : (far - near) * 0.62 + 5;
	const width = 1500;
	const height = Math.round(Math.min(1300, Math.max(500, (width * tall) / wide)));
	const distance = Math.max(wide * height / width, tall) / 2 / Math.tan((13 * Math.PI) / 180) + 2;
	const way = cave ? [-0.1, 0.1, -1] : [-0.25, 0.72, -1.05];
	const long = Math.hypot(...way);
	const eye = middle.map((at, i) => at + (way[i] / long) * distance);
	await page.evaluate(([s, view]) => window.show(s, view), [name, { night: name.includes("Night"), eye, look: middle, fov: 26, width, height, homes }]);
	await page.locator("canvas").screenshot({ path: join(out, `${name.replace("kinds_", "")}.png`) });
}
await browser.close();
server.close();
