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
		response.setHeader("content-type", types[extname(file)] ?? "text/plain").end(await readFile(file));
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
	medium: ["medium", { eye: [-9, 8, -30], look: [0, 0, 0] }],
	mediumBack: ["medium", { eye: [12, 9, 30], look: [0, 0, 0] }],
	mediumShoulder: ["medium", { eye: [-15, 10, -11], look: [-5, 4.8, 0], fov: 38 }],
	low: ["low", { eye: [-9, 8, -30], look: [0, 0, 0] }],
	lowBack: ["low", { eye: [12, 9, 30], look: [0, 0, 0] }],
	lowShoulder: ["low", { eye: [-15, 10, -11], look: [-5, 4.8, 0], fov: 38 }],
	grand: ["grand", { eye: [-9, 10, -30], look: [0, 2, 0] }],
	grandBack: ["grand", { eye: [12, 11, 30], look: [0, 2, 0] }],
	grandNight: ["grandNight", { night: true, eye: [-9, 10, -30], look: [0, 2, 0] }],
	grandMedium: ["grandMedium", { eye: [-9, 10, -30], look: [0, 2, 0] }],
	grandLow: ["grandLow", { eye: [-9, 10, -30], look: [0, 2, 0] }],
	fightLow: ["fightLow", { eye: [-14, 12, -46], look: [0, 1, 0] }],
	fightBlocks: ["fightBlocks", { eye: [-14, 12, -46], look: [0, 1, 0] }],
	fightHigh: ["hurt", { eye: [-14, 12, -46], look: [0, 1, 0] }],
	blocksNight: ["blocks", { night: true, eye: [-9, 8, -30], look: [0, 0, 0] }],
};
// The rooms in the chest, seen the way the building camera looks in
for (const name of ["chest4", "chest3", "chest2", "chest1", "chestNight", "chestNight2", "chestOthers", "chestBare", "chestEmpty4", "chestEmpty3", "chestEmpty2", "chestHurt", "chestBuild"]) {
	shots[name] = [name, { inside: name !== "chestNight2", night: name.startsWith("chestNight"), eye: [0, 1.7, -18.5], look: [0, -0.68, -1.24], fov: 36 }];
}
Object.assign(shots, {
	chestSide: ["chest4", { inside: true, eye: [-9, 3.5, -15], look: [0, -0.68, -1.24], fov: 36 }],
	chestLive: ["chestLive", { inside: true, eye: [0, 1.7, -18.5], look: [0, -0.68, -1.24], fov: 36 }],
	chestFlood: ["chestFlood", { inside: true, eye: [0, 1.7, -18.5], look: [0, -0.68, -1.24], fov: 36 }],
	chestFestival: ["chestFestival", { inside: true, eye: [0, 1.7, -18.5], look: [0, -0.68, -1.24], fov: 36 }],
	chestWalk: ["day", { inside: true, eye: [-9, 5, -30], look: [0, 0, 0], fov: 40 }],
	chestShut: ["shut", { inside: true, eye: [-9, 5, -30], look: [0, 0, 0], fov: 40 }],
	chestWalkNight: ["night", { inside: true, night: true, eye: [-9, 5, -30], look: [0, 0, 0], fov: 40 }],
});
for (const name of ["indoor4", "indoor3", "indoor2", "indoor1", "indoorDamaged", "indoorBroken"]) {
	shots[name] = [name, { eye: [-1.4, 5, -10], look: [0, 0.6, 0.2], fov: 38, width: 1500, height: 850 }];
}
// Made by smoke.luau: a town that has been through the real controllers, people included
Object.assign(shots, {
	live: ["live", { night: true, eye: [11, 10.5, -13], look: [6.5, 6, 0], fov: 36 }],
	liveLeft: ["live", { night: true, eye: [-15, 10.5, -13], look: [-6.5, 6, 0], fov: 36 }],
});
for (const name of ["wonders4", "wonders3", "wonders2", "wonders1", "wondersNight", "wondersDamaged", "wondersBroken", "wondersBuild"]) {
	shots[name] = [name, { night: name === "wondersNight", eye: [-1.5, 6, -14], look: [0, 1.9, 0], fov: 40, width: 1700, height: 760 }];
}
["SunTemple", "RainOrgan", "CoralPalace", "StarDome", "KiteTower", "DreamGarden"].forEach((name, i) => {
	const x = (i - 2.5) * 0.62 * 4;
	shots[name] = ["wonders4", { eye: [x - 2.2, 4, -6.6], look: [x, 2.5, 0], fov: 50, width: 900, height: 900 }];
});
// Festivals and residents, from smoke.luau
for (const id of ["QuietFeast", "RainDance", "LanternNight", "SnowDay", "Regatta", "TwoTowns"]) {
	const night = id === "LanternNight" || id === "TwoTowns";
	shots[id] = [id, { night, eye: [-14, 13, -26], look: [0, 4, 0], fov: 42 }];
	shots[`${id}Back`] = [id, { night, eye: [13, 12, 27], look: [0, 3, 0], fov: 42 }];
	shots[`${id}Close`] = [id, { night, eye: [15, 11, -12], look: [6, 6, 0], fov: 40 }];
}
Object.assign(shots, {
	SnowDayMedium: ["SnowDayMedium", { eye: [-14, 13, -26], look: [0, 4, 0], fov: 42 }],
	SnowDayLow: ["SnowDayLow", { eye: [-14, 13, -26], look: [0, 4, 0], fov: 42 }],
	residents: ["residents", { eye: [14, 9.5, -11], look: [6, 5.4, 0], fov: 36 }],
	residentsLeft: ["residents", { eye: [-14, 9.5, -11], look: [-6, 5.4, 0], fov: 36 }],
	residentsLow: ["residentsLow", { eye: [14, 9.5, -11], look: [6, 5.4, 0], fov: 36 }],
});
for (const name of ["kinds", "kindsMedium", "kindsNight", "kindsBuild", "kindsDamaged", "kindsBroken", "kindsSimple", "kindsBlocks"]) {
	shots[name] = [name, { night: name === "kindsNight", eye: [-2, 6.5, -13], look: [0, 0.6, 0.2], fov: 38, width: 1500, height: 850 }];
}

const browser = await chromium.launch();
const page = await browser.newPage({ viewport: { width: 1500, height: 1000 }, deviceScaleFactor: Number(process.env.SHARP ?? 1) });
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
