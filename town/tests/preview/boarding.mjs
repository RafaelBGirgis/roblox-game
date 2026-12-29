// Pictures of boarding without Roblox Studio, drawn by page.html from the scenes of boarding.luau.
//   lune run tests/preview/boarding.luau /tmp/boarding-preview
//   THREE_DIR=/somewhere/node_modules/three NODE_PATH=$(npm root -g) node tests/preview/boarding.mjs /tmp/boarding-preview [name...]
import { createRequire } from "node:module";
import { createServer } from "node:http";
import { readFile } from "node:fs/promises";
import { dirname, extname, join, normalize } from "node:path";
import { fileURLToPath } from "node:url";

const { chromium } = createRequire(import.meta.url)("playwright");
const here = dirname(fileURLToPath(import.meta.url));
const [out = "/tmp/boarding-preview", ...only] = process.argv.slice(2);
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

// Golems face -Z; the attacker is the blue one at X -10.5, the boarded one stands at X 10.5
const both = { eye: [-4, 8, -42], look: [0, -2.5, 0], width: 1500, height: 950 };
const shoulder = { eye: [0.5, 7.5, -8], look: [5.4, 1.6, 0], fov: 34 };
const chest = { eye: [9, -0.5, -13], look: [10.5, -1.6, -2], fov: 40 };
const shots = {
	throw: ["throw", both],
	ropes: ["ropesHigh", both],
	ropesClose: ["ropesHigh", { eye: [-3, 6, -15], look: [0, 1.5, 0], fov: 42 }],
	ropesLow: ["ropesLow", both],
	fight: ["fightHigh", shoulder],
	fightLater: ["fightLaterHigh", shoulder],
	fightChest: ["fightHigh", chest],
	fightMedium: ["fightMedium", both],
	fightLow: ["fightLow", both],
	held: ["held", chest],
	heldFar: ["held", both],
	burst: ["burst", { eye: [2, 4, -34], look: [2, 0, 0], width: 1500, height: 950 }],
	taken: ["taken", { eye: [-5, 6, -40], look: [-1, 0.5, 0], width: 1500, height: 950 }],
	soldiers: ["kindsSoldiers", { eye: [-1.2, 3, -7.5], look: [0, 0.6, 0.6], fov: 34, width: 1500, height: 850 }],
};

const scenes = JSON.parse(await readFile(join(out, "scenes.json")));
const browser = await chromium.launch();
const page = await browser.newPage({ viewport: { width: 1500, height: 1000 }, deviceScaleFactor: Number(process.env.SHARP ?? 1) });
page.on("pageerror", (error) => console.error(error.message));
await page.goto(`http://127.0.0.1:${server.address().port}/page.html`);
await page.waitForFunction("window.ready", null, { timeout: 60000 });
for (const [name, [scene, view]] of Object.entries(shots)) {
	if ((only.length && !only.includes(name)) || !scenes[scene]) continue;
	await page.evaluate(([s, v]) => window.show(s, v), [scene, view]);
	await page.locator("canvas").screenshot({ path: join(out, `${name}.png`) });
}
await browser.close();
server.close();
