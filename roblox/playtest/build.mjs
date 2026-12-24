// Builds install_playtest_tools.lua from src/ and installer.lua.   node roblox/playtest/build.mjs
import fs from "node:fs"
import path from "node:path"
const here = import.meta.dirname
const read = (...p) => fs.readFileSync(path.join(here, ...p), "utf8").replace(/\r/g, "")
const quote = (t) => { let e = "="; while (t.includes(`]${e}]`)) e += "="; return `[${e}[\n${t}]${e}]` }
let out = read("installer.lua")
for (const [, name] of out.matchAll(/__([\w.]+?\.lua)__/g)) out = out.replace(`__${name}__`, () => quote(read("src", name)))
fs.writeFileSync(path.join(here, "install_playtest_tools.lua"), out)
console.log("install_playtest_tools.lua", out.length)
