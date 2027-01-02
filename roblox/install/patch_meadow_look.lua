local RS=game:GetService("ReplicatedStorage")
local function fix(n,want,e) local m=RS[n] local s=m.Source for i,p in e do local a,b=string.find(s,p[1],1,true) assert(a and not string.find(s,p[1],b+1,true),n.." edit "..i) s=string.sub(s,1,a-1)..p[2]..string.sub(s,b+1) end assert(#s==want,n.." is "..#s) m.Source=s print("PATCHED",n,#s) end
fix("GrassMeadow",17108,{{[==[
--   Meadow.plantColor(kind, spot, roll), Meadow.lit(color)
--   Meadow.mesh[name], Meadow.windYaw()      mesh data; the turn that makes a mesh lean downwind
]==],[==[
--   Meadow.plantColor(kind, spot, roll), Meadow.lit(color)
--   Meadow.setLook(on) -> changed           the mist look: every colour drawn towards one deep olive green, as that look paints the ground
--   Meadow.mesh[name], Meadow.windYaw()      mesh data; the turn that makes a mesh lean downwind
]==]},
{[==[

function Meadow.lit(c)
]==],[==[

-- The mist look (Dec 24, settled by the owner): the same rule its ground repaint uses, so blades and ground stay one.
local LOOK = { Hue = 0.232, Saturation = 0.27, Most = 0.78, Value = 0.78, Mix = 0.88, Weeds = 0.82 }
local look = false
function Meadow.setLook(on)
	on = on == true
	if on == look then return false end
	look = on
	return true
end
local function toned(c)
	if not look then return c end
	local h, s, v = c:ToHSV()
	-- grey ash and purple heath keep their own colour, bare tan land most of it
	local mix = LOOK.Mix * ss(0.05, 0.13, h) * (1 - ss(0.4, 0.46, h)) * ss(0.08, 0.16, s)
	if mix <= 0 then return c end
	return c:Lerp(Color3.fromHSV(LOOK.Hue, math.min(s + LOOK.Saturation, LOOK.Most), v * LOOK.Value), mix)
end

function Meadow.lit(c)
]==]},
{[==[
	spot.color = Color3.new(out1, out2, out3)
]==],[==[
	spot.color = toned(Color3.new(out1, out2, out3))
]==]},
{[==[
		return Meadow.lit(s.color:Lerp(Color3.new(five[10], five[11], five[12]), 0.35))
]==],[==[
		return Meadow.lit(s.color:Lerp(toned(Color3.new(five[10], five[11], five[12])), if look then 0.6 else 0.35))
]==]},
{[==[
	local v = 0.9 + 0.1 * p.roll
]==],[==[
	local v = (0.9 + 0.1 * p.roll) * (if look then LOOK.Weeds else 1)
]==]}})
fix("GrassSystem",114388,{{[==[
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Theme = require(ReplicatedStorage:WaitForChild("ElysiumTheme"))
]==],[==[
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Lighting = game:GetService("Lighting")
local Theme = require(ReplicatedStorage:WaitForChild("ElysiumTheme"))
]==]},
{[==[
-- After the meshes or the quality changed: the bands and ranges that go with them (call clearAll first).
function Cover.refresh()
]==],[==[
-- After the meshes or the quality changed: the bands and ranges that go with them (call clearAll first).
-- The mist look's switch (attribute MistAwe on Lighting, 0..1) changes the meadow's colours with it.
function Cover.readLook()
	if not Cover.Look then return end
	local on = (tonumber(Lighting:GetAttribute("MistAwe")) or 0) > 0.5
	if Cover.Look.setLook(on) and started and Cover.meadow then
		Cover.clearAll()
		Cover.refresh()
	end
end

function Cover.refresh()
]==]},
{[==[
	if Carpet then Carpet.clearAll() end
end

---------------------------------------------------------------------------
]==],[==[
	if Carpet then Carpet.clearAll() end
end
Cover.clearAll = clearAll

---------------------------------------------------------------------------
]==]},
{[==[
	if Cover.Touch then Cover.startTouch() end -- it finds nothing to do while the meadow is not the grass
	Grass.setQuality(autoQuality())
]==],[==[
	if Cover.Touch then Cover.startTouch() end -- it finds nothing to do while the meadow is not the grass
	Cover.readLook()
	table.insert(connections, Lighting:GetAttributeChangedSignal("MistAwe"):Connect(Cover.readLook))
	Grass.setQuality(autoQuality())
]==]}})
return true
