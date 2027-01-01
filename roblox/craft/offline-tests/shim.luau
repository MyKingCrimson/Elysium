-- shims for running shared Roblox modules in the luau CLI
local MODS, CACHE = {}, {}
local function mkScript(name)
  local s, at = { Name = name }, {}
  s.GetAttribute = function(_, k) return at[k] end
  s.SetAttribute = function(_, k, v) at[k] = v end
  s.Parent = { WaitForChild = function(_, n) return { __mod = n } end, FindFirstChild = function(_, n) return MODS[n] and { __mod = n } or nil end }
  return s
end
local realRequire = require
function require(x)
  if type(x) == "table" and x.__mod then
    local n = x.__mod
    if CACHE[n] == nil then CACHE[n] = MODS[n](mkScript(n)) end
    return CACHE[n]
  end
  return realRequire(x)
end
-- xorshift Random
Random = {}
Random.__index = Random
function Random.new(seed)
  seed = seed or os.clock() * 1e6
  local self = setmetatable({ s = (math.floor(seed) % 2147483646) + 1 }, Random)
  return self
end
function Random:NextNumber(a, b)
  self.s = (self.s * 48271) % 2147483647
  local u = self.s / 2147483647
  if a then return a + (b - a) * u end
  return u
end
function Random:NextInteger(a, b) return a + math.floor(self:NextNumber() * (b - a + 1)) end
Color3 = { fromHex = function(h) return { hex = h } end, new = function(r,g,b) return {r,g,b} end }
Vector3 = { new = function(...) return {...} end, zero = {0,0,0} }
