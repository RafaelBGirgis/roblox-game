// Pictures of golems without Roblox Studio, drawn by page.html from the scenes of golem.luau.
//   lune run tests/preview/golem.luau /tmp/golem-preview
//   THREE_DIR=/somewhere/node_modules/three NODE_PATH=$(npm root -g) node tests/preview/golem.mjs /tmp/golem-preview [--big] [name...]
import { createRequire } from "node:module";
import { createServer } from "node:http";
import { readFile } from "node:fs/promises";
import { dirname, extname, join, normalize } from "node:path";
import { fileURLToPath } from "node:url";

const { chromium } = createRequire(import.meta.url)("playwright");
const here = dirname(fileURLToPath(import.meta.url));
const args = process.argv.slice(2);
const big = args.includes("--big") ? 2 : 1;
const [out = "/tmp/golem-preview", ...only] = args.filter((arg) => arg !== "--big");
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
const front = { eye: [-13, 0, -29], look: [0, -4.6, 0] };
const side = { eye: [-33, -1, -3], look: [0, -4.6, 0] };
const back = { eye: [14, 1, 29], look: [0, -4.6, 0] };
// With the town on top
const tall = (view) => ({ ...view, eye: view.eye.map((x) => x * 1.12), look: [0, -2.9, 0] });
const row = { eye: [-3, -9.6, -34], look: [0, -11.5, 0], fov: 17, width: 1800, height: 560 };
const shots = {
	front: ["town", tall(front)],
	frontOpen: ["open", front],
	frontShut: ["bare", front],
	head: ["bare", { eye: [-6, 1, -15], look: [0, -0.6, 0], fov: 38 }],
	young: ["young", front],
	side: ["town", tall(side)],
	sideBare: ["open", side],
	back: ["town", tall(back)],
	backBare: ["bare", back],
	chest: ["town", { eye: [-3, -2, -16], look: [0, -3.5, 0], fov: 40 }],
	sitting: ["sit", { eye: [-17, 2, -27], look: [0, -5.6, -2] }],
	sittingSide: ["sit", { eye: [-33, -4, -3], look: [0, -8.6, -2] }],
	sittingBare: ["sit", { eye: [0, -4, -30], look: [0, -8.6, 0] }],
	walking: ["walk", tall({ eye: [-20, 0, -25] })],
	walkingSide: ["walk", tall(side)],
	running: ["run", { eye: [-20, 0, -25], look: [0, -4.6, 0] }],
	jumping: ["jump", { eye: [-20, 0, -25], look: [0, -4.6, 0] }],
	kinds: ["lineup", row],
	kindsShut: ["lineupShut", row],
	kindsTown: ["lineupTown", row],
	kindsBack: ["lineupShut", { ...row, eye: [3, -9.6, 34] }],
	kindsFar: ["lineup", { eye: [-14, 2, -110], look: [0, -11.6, 0], fov: 38, width: 900, height: 500 }],
	seeds: ["seeds", row],
	rival: ["rival", front],
	rivalWalking: ["rivalWalk", { eye: [-20, 0, -25], look: [0, -4.6, 0] }],
	rivals: ["rivals", row],
	moss: ["moss", { eye: [-22, 6, -42], look: [0, -3, -2] }],
	mossFront: ["moss", { eye: [-9, -4, -45], look: [0, -3, -2] }],
	mossSide: ["moss", { eye: [-48, 2, -5], look: [0, -4, -2] }],
	mossTown: ["mossTown", { eye: [-24, 10, -48], look: [0, 0.5, -1] }],
};
for (const kind of ["Fieldstone", "Clay", "Slate", "Ember", "Crystal"]) shots[kind] = [kind, front];

const scenes = JSON.parse(await readFile(join(out, "scenes.json")));
const browser = await chromium.launch();
const page = await browser.newPage({ viewport: { width: 1500 * big, height: 1000 * big } });
page.on("pageerror", (error) => console.error(error.message));
await page.goto(`http://127.0.0.1:${server.address().port}/page.html`);
await page.waitForFunction("window.ready", null, { timeout: 60000 });
for (const [name, [scene, view]] of Object.entries(shots)) {
	if ((only.length && !only.includes(name)) || !scenes[scene]) continue;
	const size = { width: (view.width ?? 1000) * big, height: (view.height ?? 900) * big };
	await page.evaluate(([s, v]) => window.show(s, v), [scene, { ...view, ...size }]);
	await page.locator("canvas").screenshot({ path: join(out, `${name}.png`) });
}
await browser.close();
server.close();
