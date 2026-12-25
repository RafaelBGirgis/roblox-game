// The picture of the heroes on their joints, drawn by heroes.html from the scene of heroes.luau.
//   lune run tests/preview/heroes.luau /tmp/heroes
//   THREE_DIR=/somewhere/node_modules/three NODE_PATH=$(npm root -g) node tests/preview/heroes.mjs /tmp/heroes <picture.jpg> [0..4: one hero, near]
import { createRequire } from "node:module";
import { createServer } from "node:http";
import { mkdir, readFile } from "node:fs/promises";
import { dirname, extname, join, normalize } from "node:path";
import { fileURLToPath } from "node:url";

const { chromium } = createRequire(import.meta.url)("playwright");
const here = dirname(fileURLToPath(import.meta.url));
const [out = "/tmp/heroes", to = join(out, "heroes.jpg"), only] = process.argv.slice(2);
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

const rows = [
	{ pose: "Stand", turn: 0.35 },
	{ pose: "Step", turn: 0.7 },
	{ pose: "Step", turn: Math.PI / 2, up: 3 },
	{ pose: "Run", turn: -0.8 },
	{ pose: "Step", turn: Math.PI - 0.5 },
];
await mkdir(dirname(to), { recursive: true });
const browser = await chromium.launch();
const page = await browser.newPage({ viewport: { width: 1800, height: 2000 } });
page.on("pageerror", (error) => console.error(error.message));
page.on("console", (message) => message.type() === "error" && console.error(message.text()));
await page.goto(`http://127.0.0.1:${server.address().port}/heroes.html`);
await page.waitForFunction("window.ready", null, { timeout: 60000 });
await page.evaluate(([list, one]) => window.show(list, one === null ? 1800 : 500, 400, one === null ? undefined : one), [rows, only === undefined ? null : Number(only)]);
await page.locator("canvas").screenshot({ path: to, type: "jpeg", quality: 92 });
await browser.close();
server.close();
