// Pictures of what the real CityRenderer puts into the world, drawn by page.html from the scenes of city_smoke.luau.
//   lune run tests/preview/city_smoke.luau /tmp/city
//   THREE_DIR=/somewhere/node_modules/three NODE_PATH=$(npm root -g) node tests/preview/city.mjs /tmp/city [--big] [name...]
import { createRequire } from "node:module";
import { createServer } from "node:http";
import { readFile } from "node:fs/promises";
import { dirname, extname, join, normalize } from "node:path";
import { fileURLToPath } from "node:url";

const { chromium } = createRequire(import.meta.url)("playwright");
const here = dirname(fileURLToPath(import.meta.url));
const args = process.argv.slice(2);
const big = args.includes("--big") ? 2 : 1;
const [out = "/tmp/city", ...only] = args.filter((arg) => arg !== "--big");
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
const page = await browser.newPage({ viewport: { width: 1500, height: 1000 }, deviceScaleFactor: big });
page.on("pageerror", (error) => console.error(error.message));
await page.goto(`http://127.0.0.1:${server.address().port}/page.html`);
await page.waitForFunction("window.ready", null, { timeout: 60000 });
for (const [name, scene] of Object.entries(scenes)) {
	if (only.length && !only.includes(name)) continue;
	await page.evaluate(([n, v]) => window.show(n, v), [name, scene.view]);
	await page.locator("canvas").screenshot({ path: join(out, `${name}.png`) });
}
await browser.close();
server.close();
