// Pictures of the caves without Roblox Studio, drawn by page.html from the scenes of inner.luau.
//   lune run tests/preview/inner.luau /tmp/inner
//   THREE_DIR=/somewhere/node_modules/three NODE_PATH=$(npm root -g) node tests/preview/inner.mjs /tmp/inner [--big] [name...]
import { createRequire } from "node:module";
import { createServer } from "node:http";
import { readFile } from "node:fs/promises";
import { dirname, extname, join, normalize } from "node:path";
import { fileURLToPath } from "node:url";

const { chromium } = createRequire(import.meta.url)("playwright");
const here = dirname(fileURLToPath(import.meta.url));
const args = process.argv.slice(2);
const big = args.includes("--big") ? 2 : 1;
const [out = "/tmp/inner", ...only] = args.filter((arg) => arg !== "--big");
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

const shots = JSON.parse(await readFile(join(out, "shots.json")));
const scenes = JSON.parse(await readFile(join(out, "scenes.json")));
const browser = await chromium.launch();
const page = await browser.newPage({ viewport: { width: 1500, height: 1000 }, deviceScaleFactor: big });
page.on("pageerror", (error) => console.error(error.message));
await page.goto(`http://127.0.0.1:${server.address().port}/page.html`);
await page.waitForFunction("window.ready", null, { timeout: 60000 });
for (const [name, [scene, view]] of Object.entries(shots)) {
	if ((only.length && !only.some((wanted) => name.startsWith(wanted))) || !scenes[scene]) continue;
	const size = { width: view.width ?? 1000, height: view.height ?? 900 };
	await page.evaluate(([s, v]) => window.show(s, v), [scene, { ...view, ...size }]);
	await page.locator("canvas").screenshot({ path: join(out, `${name}.jpg`), type: "jpeg", quality: 88 });
}
await browser.close();
server.close();
