// Pictures of caves without Roblox Studio, drawn by page.html from the scenes of cave.luau.
//   lune run tests/preview/cave.luau /tmp/cave-preview
//   THREE_DIR=/somewhere/node_modules/three NODE_PATH=$(npm root -g) node tests/preview/cave.mjs /tmp/cave-preview [--big] [name...]
import { createRequire } from "node:module";
import { createServer } from "node:http";
import { readFile } from "node:fs/promises";
import { dirname, extname, join, normalize } from "node:path";
import { fileURLToPath } from "node:url";

const { chromium } = createRequire(import.meta.url)("playwright");
const here = dirname(fileURLToPath(import.meta.url));
const args = process.argv.slice(2);
const big = args.includes("--big") ? 2 : 1;
const [out = "/tmp/cave-preview", ...only] = args.filter((arg) => arg !== "--big");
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
const whole = { inside: true, eye: [-9, 2, -31], look: [0, -4.2, 0], fov: 42 };
const close = { inside: true, eye: [-1.4, -1.8, -18], look: [0, -4.1, 0], fov: 30, width: 1000, height: 900 };
const side = { ...close, eye: [-9.5, -0.5, -15.5] };
const night = { ...close, night: true };
const shots = {
	new: ["new", close],
	home: ["home", close],
	homeSide: ["home", side],
	homeWhole: ["home", whole],
	homeNight: ["homeNight", night],
	homeWholeNight: ["homeNight", { ...whole, night: true }],
	homeMedium: ["homeMedium", close],
	homeLow: ["homeLow", close],
	homeBlocks: ["homeBlocks", close],
	tunnels: ["tunnels", close],
	hollow: ["hollow", close],
	hollowMedium: ["hollowMedium", close],
	decor: ["decor", close],
	decorLow: ["decorLow", close],
	flood: ["flood", close],
	walking: ["walking", { ...whole, eye: [-17, 2, -27] }],
	closing: ["closing", whole],
	fight: ["fight", { ...whole, eye: [-17, 2, -27] }],
};
for (const kind of ["Fieldstone", "Clay", "Slate", "Ember", "Crystal"]) {
	shots[kind] = [kind, close];
	shots[`whole${kind}`] = [kind, whole];
	shots[`shut${kind}`] = [`${kind}Shut`, whole];
}

const scenes = JSON.parse(await readFile(join(out, "scenes.json")));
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
