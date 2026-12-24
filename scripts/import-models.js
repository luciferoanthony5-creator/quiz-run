// Uploads assets/export/valley.fbx to Roblox as a private Model, reads its mesh ids and writes
// src/server/Models.luau. Usage, with the game open in Studio in Edit mode:
//   STUDIO_ID=<id> node scripts/import-models.js
// It uses the Studio bridge of the sibling project; set STUDIO_BRIDGE to point elsewhere.
const fs = require("fs"), path = require("path"), os = require("os");
const { execFileSync } = require("child_process");
const root = path.join(__dirname, "..");
const bridge = process.env.STUDIO_BRIDGE || path.join(root, "..", "scrap", "scripts", "studio-mcp.js");
const tmp = fs.mkdtempSync(path.join(os.tmpdir(), "imp-"));
const studio_id = process.env.STUDIO_ID;
if (!studio_id) throw new Error("set STUDIO_ID to the Studio that has this game open");
const sleep = (ms) => Atomics.wait(new Int32Array(new SharedArrayBuffer(4)), 0, 0, ms);
function run(tool, args) {
	const f = path.join(tmp, "a.json");
	fs.writeFileSync(f, JSON.stringify({ studio_id, ...args }));
	// A fresh bridge can miss a Studio for a moment, more so with several open.
	for (let attempt = 0; ; attempt++) {
		const out = execFileSync("node", [bridge, "call", tool, f], { encoding: "utf8", stdio: ["ignore", "pipe", "ignore"], maxBuffer: 1 << 28 }).trim();
		if (attempt === 8 || !/^No Roblox Studio instances/.test(out)) return out;
		sleep(700);
	}
}
const lua = (code) => run("execute_luau", { datamodel_type: "Edit", code });
const json = (s) => { if (!s.includes("{")) throw new Error(s); return JSON.parse(s.slice(s.indexOf("{"))); };
function upload() {
	const userId = lua('return tostring(game:GetService("StudioService"):GetUserId())').match(/\d+/)[0];
	const request = JSON.stringify({ assetType: "Model", displayName: "last_one_standing_valley", description: "Last One Standing scenery kit", creationContext: { creator: { userId } } });
	let op = json(run("open_cloud_invoke", { endpoint: "/assets/v1/assets", method: "POST", scopes: ["asset:read", "asset:write"], body: JSON.stringify({ request }), files: [{ name: "fileContent", path: path.join(root, "assets", "export", "valley.fbx"), contentType: "model/fbx" }] }));
	for (let i = 0; i < 25 && !op.done; i++) {
		sleep(2000);
		op = json(run("open_cloud_invoke", { endpoint: "/assets/v1/" + op.path, method: "GET", scopes: ["asset:read"] }));
	}
	if (!op.done || !op.response) throw new Error("upload failed: " + JSON.stringify(op));
	return op.response.assetId;
}
// ASSET_ID reads a model that is already uploaded instead of uploading it again.
const assetId = process.env.ASSET_ID || upload();
console.log("model asset", assetId);
const found = json(lua(`local m = game:GetService("InsertService"):LoadAsset(${assetId})
local out = {}
for _, p in m:GetDescendants() do if p:IsA("MeshPart") then out[p.Name] = { id = p.MeshId, size = { p.Size.X, p.Size.Y, p.Size.Z } } end end
m:Destroy()
return game:GetService("HttpService"):JSONEncode(out)`));
const bounds = JSON.parse(fs.readFileSync(path.join(root, "assets", "export", "valley.json"), "utf8"));
const n = (x) => String(Math.round(x * 1000) / 1000);
const rows = Object.keys(bounds).sort().map((name) => {
	if (!found[name]) throw new Error("not in the upload: " + name);
	const { size, center } = bounds[name];
	return `\t${name} = {\n\t\tid = "${found[name].id}",\n\t\tsize = Vector3.new(${size.map(n).join(", ")}),\n\t\tcenter = Vector3.new(${center.map(n).join(", ")}),\n\t},`;
});
fs.writeFileSync(path.join(root, "src", "server", "Models.luau"), `--!strict
-- Written by scripts/import-models.js from model asset ${assetId}; do not edit by hand. Each
-- mesh is modelled in assets/blender/valley.py; \`center\` is its middle, seen from its origin.
return {
${rows.join("\n")}
} :: { [string]: { id: string, size: Vector3, center: Vector3 } }
`);
console.log(rows.length + " meshes written; sample size", JSON.stringify(found.Landmark3), JSON.stringify(bounds.Landmark3.size));
fs.rmSync(tmp, { recursive: true, force: true });
