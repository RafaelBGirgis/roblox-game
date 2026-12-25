// Pictures of the Deep without Roblox Studio, from the scenes of deep.luau: ambient light, fog and point lights only.
//   lune run tests/preview/deep.luau /tmp/deep-preview
//   THREE_DIR=/somewhere/node_modules/three NODE_PATH=$(npm root -g) node tests/preview/deep.mjs /tmp/deep-preview [name...]
import { createRequire } from "node:module";
import { createServer } from "node:http";
import { readFile } from "node:fs/promises";
import { extname, join, normalize } from "node:path";

const { chromium } = createRequire(import.meta.url)("playwright");
const [out = "/tmp/deep-preview", ...only] = process.argv.slice(2);
const three = process.env.THREE_DIR;
if (!three) throw new Error("Set THREE_DIR to an installed three package");

const html = `<!doctype html><meta charset="utf-8" /><style>body { margin: 0; overflow: hidden }</style>
<script type="importmap">{ "imports": { "three": "/three/build/three.module.js", "three/addons/": "/three/examples/jsm/" } }</script>
<script type="module">
import * as THREE from "three";
import { EffectComposer } from "three/addons/postprocessing/EffectComposer.js";
import { RenderPass } from "three/addons/postprocessing/RenderPass.js";
import { UnrealBloomPass } from "three/addons/postprocessing/UnrealBloomPass.js";
import { OutputPass } from "three/addons/postprocessing/OutputPass.js";
const scenes = await (await fetch("/out/scenes.json")).json();
window.names = Object.keys(scenes);
const width = 1200, height = 700;
const renderer = new THREE.WebGLRenderer({ antialias: true, preserveDrawingBuffer: true });
renderer.setSize(width, height);
document.body.append(renderer.domElement);
const wedge = new THREE.BufferGeometry();
{
	const a = [-0.5, -0.5, -0.5], b = [0.5, -0.5, -0.5], c = [0.5, -0.5, 0.5], d = [-0.5, -0.5, 0.5], e = [-0.5, 0.5, 0.5], f = [0.5, 0.5, 0.5];
	const faces = [[a, b, c], [a, c, d], [d, c, f], [d, f, e], [a, e, f], [a, f, b], [a, d, e], [b, f, c]];
	wedge.setAttribute("position", new THREE.BufferAttribute(new Float32Array(faces.flat(2)), 3));
	wedge.computeVertexNormals();
}
const ball = new THREE.SphereGeometry(0.5, 20, 14);
const shapes = { Block: new THREE.BoxGeometry(1, 1, 1), Wedge: wedge, Cylinder: new THREE.CylinderGeometry(0.5, 0.5, 1, 32).rotateZ(Math.PI / 2), Ball: ball, Ellipsoid: ball };
for (const [name, m] of Object.entries(await (await fetch("/out/meshes.json")).json())) {
	const g = new THREE.BufferGeometry();
	const colors = new Float32Array(m.C.length);
	for (let i = 0; i < m.C.length; i += 3) new THREE.Color().setRGB(m.C[i], m.C[i + 1], m.C[i + 2], THREE.SRGBColorSpace).toArray(colors, i);
	g.setAttribute("position", new THREE.BufferAttribute(new Float32Array(m.V), 3));
	g.setAttribute("normal", new THREE.BufferAttribute(new Float32Array(m.N), 3));
	g.setAttribute("color", new THREE.BufferAttribute(colors, 3));
	g.setIndex(m.T.map((i) => i - 1));
	// Roblox works the normals out itself, from the corners
	g.computeVertexNormals();
	shapes["Mesh:" + name] = g;
}
const tint = (c) => new THREE.Color().setRGB(...c, THREE.SRGBColorSpace);
window.show = (name) => {
	const data = scenes[name], scene = new THREE.Scene();
	scene.background = tint(data.fog);
	if (data.sight < 2000 && !/^above/.test(name)) scene.fog = new THREE.Fog(tint(data.fog), data.sight * 0.2, data.sight);
	// Ambient light in Roblox is not quite flat: a little more from above keeps shapes readable here
	const ambient = tint(data.ambient);
	scene.add(new THREE.HemisphereLight(ambient, ambient.clone().multiplyScalar(0.6), data.day ? 6 : 3.3));
	if (!data.day) {
		// The faint light from above of DeepLight
		const sun = new THREE.DirectionalLight(0xffffff, 0.9);
		sun.position.set(-40, 80, 30);
		scene.add(sun);
	}
	if (data.day) {
		const sun = new THREE.DirectionalLight(0xfff0d4, 2);
		sun.position.set(-40, 70, -60);
		scene.add(sun);
	}
	const eye = new THREE.Vector3(...data.eye);
	const near = Object.values(data.lights).map((l) => ({ ...l, far: eye.distanceTo(new THREE.Vector3(...l.at)) })).sort((a, b) => a.far - b.far);
	for (const light of near.slice(0, 12)) {
		const lamp = new THREE.PointLight(tint(light.color), light.power * 260, light.range * 1.15, 1.35);
		lamp.position.set(...light.at);
		scene.add(lamp);
	}
	for (const part of data.parts) {
		const color = tint(part.color), neon = part.material === "Neon";
		const material = neon ? new THREE.MeshBasicMaterial({ color: color.multiplyScalar(1.25) }) : new THREE.MeshLambertMaterial({ color, vertexColors: part.shape.startsWith("Mesh:") });
		if (part.transparency > 0) Object.assign(material, { transparent: true, opacity: 1 - part.transparency, depthWrite: false });
		const mesh = new THREE.Mesh(shapes[part.shape], material);
		const [x, y, z, a, b, c, d, e, f, g, h, i] = part.cf;
		mesh.matrixAutoUpdate = false;
		mesh.matrix.set(a, b, c, x, d, e, f, y, g, h, i, z, 0, 0, 0, 1).scale(new THREE.Vector3(...part.size));
		scene.add(mesh);
	}
	const camera = new THREE.PerspectiveCamera(data.fov, width / height, 0.5, 4000);
	camera.position.copy(eye);
	camera.lookAt(...data.look);
	const composer = new EffectComposer(renderer, new THREE.WebGLRenderTarget(width, height, { samples: 4, type: THREE.HalfFloatType }));
	composer.addPass(new RenderPass(scene, camera));
	composer.addPass(new UnrealBloomPass(new THREE.Vector2(width / 2, height / 2), 0.3, 0.4, 0.9));
	composer.addPass(new OutputPass());
	composer.render();
};
window.ready = true;
</script>`;

const types = { ".js": "text/javascript", ".json": "application/json" };
const server = createServer(async (request, response) => {
	const path = normalize(new URL(request.url, "http://x").pathname);
	if (path === "/") return response.setHeader("content-type", "text/html").end(html);
	const file = path.startsWith("/three/") ? join(three, path.slice(6)) : join(out, path.slice(4));
	try {
		response.setHeader("content-type", types[extname(file)] ?? "text/plain").end(await readFile(file));
	} catch {
		response.writeHead(404).end();
	}
});
await new Promise((done) => server.listen(0, "127.0.0.1", done));
const browser = await chromium.launch();
const page = await browser.newPage({ viewport: { width: 1200, height: 700 } });
page.on("pageerror", (error) => console.error(error.message));
await page.goto(`http://127.0.0.1:${server.address().port}/`);
await page.waitForFunction("window.ready", null, { timeout: 60000 });
for (const name of await page.evaluate("window.names")) {
	if (only.length && !only.some((wanted) => name.startsWith(wanted))) continue;
	await page.evaluate((scene) => window.show(scene), name);
	await page.locator("canvas").screenshot({ path: join(out, `${name}.jpg`), type: "jpeg", quality: 88 });
}
await browser.close();
server.close();
