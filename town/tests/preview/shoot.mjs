// Pictures of the town without Roblox Studio.
//   lune run tests/preview/dump.luau /tmp/preview
//   THREE_DIR=/somewhere/node_modules/three NODE_PATH=$(npm root -g) node tests/preview/shoot.mjs /tmp/preview [name...]
// THREE_DIR is an `npm install three` outside this repo.
import { createRequire } from "node:module";
import { createServer } from "node:http";
import { readFile } from "node:fs/promises";
import { dirname, extname, join, normalize } from "node:path";
import { fileURLToPath } from "node:url";

const { chromium } = createRequire(import.meta.url)("playwright");
const here = dirname(fileURLToPath(import.meta.url));
const [out = "/tmp/preview", ...only] = process.argv.slice(2);
const three = process.env.THREE_DIR;
if (!three) throw new Error("Set THREE_DIR to an installed three package");

const types = { ".html": "text/html", ".js": "text/javascript", ".json": "application/json" };
const server = createServer(async (request, response) => {
	const path = normalize(new URL(request.url, "http://x").pathname);
	const file = path.startsWith("/three/") ? join(three, path.slice(6)) : path.startsWith("/out/") ? join(out, path.slice(4)) : join(here, path);
	try {
		response.writeHead(200, { "content-type": types[extname(file)] ?? "text/plain" }).end(await readFile(file));
	} catch {
		response.writeHead(404).end();
	}
});
await new Promise((done) => server.listen(0, "127.0.0.1", done));

// The giant faces -Z; his left shoulder is at -X
const shots = {
	front: ["day", { eye: [-9, 8, -30], look: [0, 0, 0] }],
	frontNight: ["night", { night: true, eye: [-9, 8, -30], look: [0, 0, 0] }],
	back: ["day", { eye: [12, 9, 30], look: [0, 0, 0] }],
	backNight: ["night", { night: true, eye: [12, 9, 30], look: [0, 0, 0] }],
	side: ["day", { eye: [-32, 7, 2], look: [0, 0, 1] }],
	shoulder: ["day", { eye: [-15, 10, -11], look: [-5, 4.8, 0], fov: 38 }],
	shoulderNight: ["night", { night: true, eye: [-15, 10, -11], look: [-5, 4.8, 0], fov: 38 }],
	rightShoulder: ["day", { eye: [15, 10, -11], look: [5, 4.8, 0], fov: 38 }],
	head: ["day", { eye: [-7, 14, -13], look: [0, 8.6, 0], fov: 38 }],
	headNight: ["night", { night: true, eye: [-7, 14, -13], look: [0, 8.6, 0], fov: 38 }],
	terraces: ["day", { eye: [6, 5, 17], look: [0, -0.8, 4], fov: 42 }],
	terracesNight: ["night", { night: true, eye: [6, 5, 17], look: [0, -0.8, 4], fov: 42 }],
	stride: ["stride", { eye: [-14, 9, -14], look: [-3, 3.5, 0], fov: 42 }],
	young: ["young", { eye: [-9, 8, -30], look: [0, 0, 0] }],
	hurt: ["hurt", { eye: [-15, 10, -11], look: [-5, 4.8, 0], fov: 38 }],
	hurtBack: ["hurt", { eye: [6, 5, 17], look: [0, -0.8, 4], fov: 42 }],
	simple: ["simple", { eye: [-9, 8, -30], look: [0, 0, 0] }],
	blocksNight: ["blocks", { night: true, eye: [-9, 8, -30], look: [0, 0, 0] }],
};
// Made by smoke.luau: a town that has been through the real controllers, people included
Object.assign(shots, {
	live: ["live", { night: true, eye: [11, 10.5, -13], look: [6.5, 6, 0], fov: 36 }],
	liveLeft: ["live", { night: true, eye: [-15, 10.5, -13], look: [-6.5, 6, 0], fov: 36 }],
});
for (const name of ["kinds", "kindsNight", "kindsBuild", "kindsDamaged", "kindsBroken", "kindsSimple", "kindsBlocks"]) {
	shots[name] = [name, { night: name === "kindsNight", eye: [-2, 6.5, -13], look: [0, 0.6, 0.2], fov: 38, width: 1500, height: 850 }];
}

const browser = await chromium.launch();
const page = await browser.newPage({ viewport: { width: 1500, height: 1000 } });
page.on("pageerror", (error) => console.error(error.message));
page.on("console", (message) => message.type() === "error" && console.error(message.text()));
await page.goto(`http://127.0.0.1:${server.address().port}/page.html`);
await page.waitForFunction("window.ready", null, { timeout: 60000 });
for (const [name, [scene, view]] of Object.entries(shots)) {
	if (only.length && !only.includes(name)) continue;
	await page.evaluate(([s, v]) => window.show(s, v), [scene, view]);
	await page.locator("canvas").screenshot({ path: join(out, `${name}.png`) });
}
await browser.close();
server.close();
