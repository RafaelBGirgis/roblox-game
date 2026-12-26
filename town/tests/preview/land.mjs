// Pictures of a kingdom without Roblox Studio, drawn by page.html from the scenes of land.luau.
//   lune run tests/preview/land.luau /tmp/land
//   THREE_DIR=/somewhere/node_modules/three NODE_PATH=$(npm root -g) node tests/preview/land.mjs /tmp/land [--big] [name...]
import { createRequire } from "node:module";
import { createServer } from "node:http";
import { readFile } from "node:fs/promises";
import { dirname, extname, join, normalize } from "node:path";
import { fileURLToPath } from "node:url";

const { chromium } = createRequire(import.meta.url)("playwright");
const here = dirname(fileURLToPath(import.meta.url));
const args = process.argv.slice(2);
const big = args.includes("--big") ? 2 : 1;
const [out = "/tmp/land", ...only] = args.filter((arg) => arg !== "--big");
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

// The golem faces -Z; soles at Y -15.3, 4 studs to the unit
const front = { inside: true, eye: [-13, 7, -33], look: [0, -4, 0], fov: 42 };
const back = { eye: [12, 9, 34], look: [0, -3, 1], fov: 42 };
const top = { eye: [-7, 24, -15], look: [0, 1, 0], fov: 38 };
const above = { eye: [0, 46, -0.02], look: [0, 0, 0], fov: 30 };
const chest = { inside: true, eye: [-1.4, -1.2, -18], look: [0, -4, 0], fov: 28 };
const room = { inside: true, eye: [1.6, -2.4, -9], look: [1.6, -4.4, 0], fov: 30 };
const crown = { eye: [-5, 13, -13], look: [0, 4.5, 0], fov: 34 };
const left = { eye: [-13, 9, -11], look: [-5.4, 0.8, 0], fov: 34 };
const right = { eye: [13, 9, -11], look: [5.4, 0.8, 0], fov: 34 };
const hunch = { eye: [6, 13, 19], look: [0, 1.5, 3], fov: 36 }; // the town on his back
const aside = { eye: [27, 7, 24], look: [0, -3.5, 0.5], fov: 40 };
const arm = { inside: true, eye: [-8.5, -4.5, -11], look: [-6.8, -6, 0], fov: 26 };
const leg = { inside: true, eye: [-3, -10, -12], look: [0, -11, 0], fov: 34 };
const seam = { eye: [17, 8, -17], look: [6, 0.8, -1.5], fov: 24 }; // where the shoulder's hill meets his rock
const seamSide = { eye: [30, 4, -3], look: [2, 0.5, 0], fov: 36 };
const linkLeft = { eye: [-9, 12, 15], look: [-1.6, 3.2, 1.5], fov: 30 }; // the bridges and stairs between the towns
const linkRight = { eye: [6, 11, 15], look: [1.2, 3.4, 1.4], fov: 24 };
const gate = { eye: [2, 6.5, 10], look: [0.05, 1.7, 4.4], fov: 16 };
const skull = { inside: true, eye: [2, 4, 15], look: [0, 1.6, 0], fov: 26 };
const cliffLeft = { eye: [-27, 3, -14], look: [-6.5, -3.4, -3], fov: 34 }; // the shelves in packed rock
const cliffBack = { eye: [6, 6, 26], look: [0, -1, 5], fov: 38 };
const cliffWhole = { eye: [-31, 5, -22], look: [0, -4, 0], fov: 42 };
const cliffClose = { eye: [-19, 0.5, -11], look: [-8, -3.6, -3.5], fov: 34 };
const cliffTop = { eye: [-20, 14, -12], look: [-8, -3.4, -4], fov: 30 };
const cliffFall = { eye: [3, 1, 19], look: [1.5, -2, 6], fov: 32 };
const cliffSide = { eye: [15, -1, 13], look: [0, -4.5, 7.5], fov: 44 };
const views = { cliffSide, cliffTop, cliffFall, cliffLeft, cliffBack, cliffWhole, cliffClose, front, back, top, above, chest, room, crown, left, right, hunch, aside, seam, seamSide, linkLeft, linkRight, gate, arm, leg, skull };
const shots = {};
for (const scene of ["moat", "moat3", "moat2", "moat1", "moatWide", "moss", "hills", "mossLow", "full", "night", "medium", "low", "clay", "slate", "shut", "outside", "linked", "empty", "marks", "shelves", "shelvesFar", "shelf1"])
	for (const [name, view] of Object.entries(views)) shots[`${scene}_${name}`] = [scene, { ...view, night: scene === "night" }];

const scenes = JSON.parse(await readFile(join(out, "scenes.json")));
// Every scene also brings the views a player builds its decks from: moat_buildCrown, moat_buildCrownFar ...
for (const [scene, made] of Object.entries(scenes))
	for (const [name, view] of Object.entries(made.views ?? {})) shots[`${scene}_${name}`] = [scene, view];
const browser = await chromium.launch();
const page = await browser.newPage({ viewport: { width: 1500, height: 1000 }, deviceScaleFactor: big });
page.on("pageerror", (error) => console.error(error.message));
await page.goto(`http://127.0.0.1:${server.address().port}/page.html`);
await page.waitForFunction("window.ready", null, { timeout: 60000 });
for (const [name, [scene, view]] of Object.entries(shots)) {
	if ((only.length && !only.includes(name)) || !scenes[scene]) continue;
	const size = { width: view.width ?? 1000, height: view.height ?? 900 };
	await page.evaluate(([s, v]) => window.show(s, v), [scene, { ...view, ...size }]);
	await page.locator("canvas").screenshot({ path: join(out, `${name}.png`) });
}
await browser.close();
server.close();
