// HOLES=1: what shows nothing at all is magenta, so that a hole in the rock is seen.
// Pictures of a cavern inside the golem, drawn by cavern.html from the scenes and shots of cavern.luau.
//   lune run tests/preview/cavern.luau /tmp/cavern
//   THREE_DIR=/somewhere/node_modules/three NODE_PATH=$(npm root -g) node tests/preview/cavern.mjs /tmp/cavern [pictures folder] [name...]
import { createRequire } from "node:module";
import { createServer } from "node:http";
import { mkdir, readFile } from "node:fs/promises";
import { dirname, extname, join, normalize } from "node:path";
import { fileURLToPath } from "node:url";

const { chromium } = createRequire(import.meta.url)("playwright");
const here = dirname(fileURLToPath(import.meta.url));
const [out = "/tmp/cavern", to = out, ...only] = process.argv.slice(2);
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

// SWEEP pictures are many, so they are small
const [width, height] = only.length || !process.env.HOLES ? [1920, 1200] : [480, 300];
const shots = JSON.parse(await readFile(join(out, "shots.json")));
await mkdir(to, { recursive: true });
const browser = await chromium.launch();
const page = await browser.newPage({ viewport: { width: 1920, height: 1200 } });
page.on("pageerror", (error) => console.error(error.message));
page.on("console", (message) => message.type() === "error" && console.error(message.text()));
await page.goto(`http://127.0.0.1:${server.address().port}/cavern.html`);
await page.waitForFunction("window.ready", null, { timeout: 120000 });
for (const [name, { scene, ...view }] of Object.entries(shots)) {
	if (only.length && !only.includes(name)) continue;
	await page.evaluate(([s, v]) => window.show(s, v), [scene, { width, height, ...view, holes: !!process.env.HOLES }]);
	await page.locator("canvas").screenshot({ path: join(to, `${name}.jpg`), type: "jpeg", quality: 90 });
	console.log(name);
}
await browser.close();
server.close();
