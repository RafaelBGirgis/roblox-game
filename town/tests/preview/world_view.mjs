// Pictures of a piece of the overworld, from the scene that world_view.luau wrote.
//   THREE_DIR=/somewhere/node_modules/three NODE_PATH=$(npm root -g) node tests/preview/world_view.mjs scene.json out.png \
//     "eyeX,eyeY,eyeZ,lookX,lookY,lookZ[,fov]" ["..." ...] [--golem X,Z,SCALE ...] [--size 1280x720] [--far 1500]
// Y counts from the ground under the point when it is written with a plus: "100,+40,20,0,+10,0". Several views make out-1.png, ...
import { createRequire } from "node:module";
import { readFileSync, writeFileSync } from "node:fs";
import { createServer } from "node:http";
const { chromium } = createRequire(import.meta.url)("playwright");
const args = process.argv.slice(2);
const golems = [], views = [];
let size = [1280, 720], far = 1500;
const [scenePath, out] = args.splice(0, 2);
for (let i = 0; i < args.length; i++) {
	if (args[i] === "--golem") golems.push(args[++i].split(",").map(Number));
	else if (args[i] === "--size") size = args[++i].split("x").map(Number);
	else if (args[i] === "--far") far = Number(args[++i]);
	else views.push(args[i].split(","));
}
const page_ = `<body style="margin:0"><script type="importmap">{"imports":{"three":"/three/build/three.module.js"}}</script><script type="module">
import * as T from "three";
const { views, golems, far, size } = await (await fetch("/setup")).json();
const s = await (await fetch("/scene")).json();
const r = new T.WebGLRenderer({ antialias: true, preserveDrawingBuffer: true });
r.setSize(size[0], size[1]); document.body.append(r.domElement);
r.shadowMap.enabled = true; r.shadowMap.type = T.PCFSoftShadowMap;
const scene = new T.Scene(); scene.background = new T.Color(0xb9dcf2); scene.fog = new T.Fog(0xb9dcf2, far * 0.35, far);
scene.add(new T.HemisphereLight(0xe8f2ff, 0x8a8468, 1.9));
const sun = new T.DirectionalLight(0xfff0d0, 2.4); scene.add(sun, sun.target);
sun.castShadow = true; sun.shadow.mapSize.set(2048, 2048); sun.shadow.bias = -0.0006; sun.shadow.normalBias = 1.2;
const geo = new T.PlaneGeometry(1, 1, s.side - 1, s.side - 1), pos = geo.attributes.position, col = new Float32Array(pos.count * 3), c = new T.Color();
for (let i = 0; i < pos.count; i++) {
	pos.setXYZ(i, s.x + (i % s.side) * s.step, s.heights[i], s.z + Math.floor(i / s.side) * s.step);
	c.setRGB(s.colors[i * 3] / 255, s.colors[i * 3 + 1] / 255, s.colors[i * 3 + 2] / 255, T.SRGBColorSpace); col.set([c.r, c.g, c.b], i * 3);
}
geo.setAttribute("color", new T.BufferAttribute(col, 3)); geo.computeVertexNormals();
const ground = new T.Mesh(geo, new T.MeshStandardMaterial({ vertexColors: true, roughness: 1, side: T.DoubleSide })); ground.receiveShadow = true; scene.add(ground);
const wide = s.side * s.step, sea = new T.Mesh(new T.PlaneGeometry(wide, wide), new T.MeshStandardMaterial({ color: 0x40b0ce, transparent: true, opacity: 0.62, roughness: 0.25 }));
sea.rotation.x = -Math.PI / 2; sea.position.set(s.x + wide / 2, -6, s.z + wide / 2); scene.add(sea);
const wedge = new T.BufferGeometry(); // slope rises towards +Z, like a WedgePart
{ const v = [[-.5,-.5,-.5],[.5,-.5,-.5],[-.5,-.5,.5],[.5,-.5,.5],[-.5,.5,.5],[.5,.5,.5]], f = [[0,1,3],[0,3,2],[2,3,5],[2,5,4],[0,4,5],[0,5,1],[0,2,4],[1,5,3]];
	wedge.setAttribute("position", new T.BufferAttribute(new Float32Array(f.flat().flatMap((i) => v[i])), 3)); wedge.computeVertexNormals(); }
const shapes = { Block: new T.BoxGeometry(1, 1, 1), Ball: new T.SphereGeometry(0.5, 20, 14), Cylinder: new T.CylinderGeometry(0.5, 0.5, 1, 24).rotateZ(Math.PI / 2), Wedge: wedge };
const box = (x, y, z, w, h, d, color, turn = 0) => ({ s: "Block", z: [w, h, d], f: [x, y, z, 1, 0, 0, 0, 1, 0, 0, 0, 1], c: color, t: 0, n: false });
const under = (x, z) => { const i = Math.round((x - s.x) / s.step), k = Math.round((z - s.z) / s.step); return s.heights[Math.max(0, Math.min(s.side - 1, k)) * s.side + Math.max(0, Math.min(s.side - 1, i))]; };
for (const [x, z, k] of golems) { const y = under(x, z), g = [0.52, 0.5, 0.47];
	s.parts.push(box(x - 0.5 * k, y + k, z, 0.8 * k, 2 * k, 0.9 * k, g), box(x + 0.5 * k, y + k, z, 0.8 * k, 2 * k, 0.9 * k, g), box(x, y + 3 * k, z, 2 * k, 2 * k, 1.2 * k, g),
		box(x - 1.45 * k, y + 2.9 * k, z, 0.8 * k, 2.2 * k, 0.9 * k, g), box(x + 1.45 * k, y + 2.9 * k, z, 0.8 * k, 2.2 * k, 0.9 * k, g), box(x, y + 4.6 * k, z, 1.2 * k, 1.2 * k, 1.2 * k, [0.62, 0.6, 0.55])); }
const groups = {};
for (const p of s.parts) (groups[p.s + (p.n ? "n" : "") + Math.round(p.t * 10)] ??= []).push(p);
const m = new T.Matrix4(), grow = new T.Matrix4();
for (const list of Object.values(groups)) {
	const p0 = list[0], mat = p0.n ? new T.MeshBasicMaterial() : new T.MeshStandardMaterial({ roughness: 0.9, side: p0.s === "Wedge" ? T.DoubleSide : T.FrontSide });
	if (p0.t > 0.02) { mat.transparent = true; mat.opacity = 1 - p0.t; }
	const mesh = new T.InstancedMesh(shapes[p0.s] ?? shapes.Block, mat, list.length); mesh.castShadow = !p0.n && p0.t < 0.5; mesh.receiveShadow = true; mesh.frustumCulled = false;
	list.forEach((p, i) => { const f = p.f, z = p.s === "Ball" ? Array(3).fill(Math.min(...p.z)) : p.s === "Cylinder" ? [p.z[0], Math.min(p.z[1], p.z[2]), Math.min(p.z[1], p.z[2])] : p.z;
		m.set(f[3], f[4], f[5], f[0], f[6], f[7], f[8], f[1], f[9], f[10], f[11], f[2], 0, 0, 0, 1); m.multiply(grow.makeScale(...z)); mesh.setMatrixAt(i, m); mesh.setColorAt(i, c.setRGB(...p.c, T.SRGBColorSpace)); });
	scene.add(mesh);
}
window.shoot = (index) => { const v = views[index], num = (i) => (v[i].trim().startsWith("+") ? under(+v[i - 1], +v[i + 1]) : 0) + Number(v[i]);
	const cam = new T.PerspectiveCamera(Number(v[6] ?? 60), size[0] / size[1], 1, far * 2); cam.position.set(+v[0], num(1), +v[2]);
	const look = new T.Vector3(+v[3], num(4), +v[5]); cam.lookAt(look);
	const reach = Math.min(700, Math.max(120, cam.position.distanceTo(look) * 1.3)); Object.assign(sun.shadow.camera, { left: -reach, right: reach, top: reach, bottom: -reach, near: 1, far: 3000 }); sun.shadow.camera.updateProjectionMatrix();
	sun.target.position.copy(look); sun.position.copy(look).add(new T.Vector3(-600, 900, 420)); r.render(scene, cam); return r.domElement.toDataURL("image/jpeg", 0.92); };
window.ready = true;
</script>`;
const three = process.env.THREE_DIR ?? `${process.env.HOME}/tools/three/node_modules/three`;
const server = createServer((q, a) => {
	const p = new URL(q.url, "http://x").pathname;
	try {
		if (p === "/") a.setHeader("content-type", "text/html").end(page_);
		else if (p === "/scene") a.end(readFileSync(scenePath));
		else if (p === "/setup") a.end(JSON.stringify({ views, golems, far, size }));
		else a.setHeader("content-type", "text/javascript").end(readFileSync(three + p.replace("/three", "")));
	} catch { a.writeHead(404).end(); }
});
await new Promise((done) => server.listen(0, "127.0.0.1", done));
const browser = await chromium.launch({ args: ["--use-gl=swiftshader", "--enable-unsafe-swiftshader"] });
const page = await browser.newPage({ viewport: { width: size[0], height: size[1] } });
page.on("pageerror", (e) => console.error(String(e)));
page.on("console", (e) => e.type() === "error" && console.error(e.text()));
await page.goto(`http://127.0.0.1:${server.address().port}/`);
await page.waitForFunction("window.ready", null, { timeout: 90000 });
for (let i = 0; i < views.length; i++) {
	const data = await page.evaluate((n) => window.shoot(n), i);
	const file = views.length > 1 ? out.replace(/(\.\w+)$/, `-${i + 1}$1`) : out;
	writeFileSync(file, Buffer.from(data.split(",")[1], "base64")); console.log(file);
}
await browser.close(); server.close();
