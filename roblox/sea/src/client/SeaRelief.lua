--!strict
--!native
-- Purpose: ripples that catch sun and sky on the water's meshes without a triangle more: a SurfaceAppearance of small pictures, its relief changing a few times a second.
-- Dependencies: SeaConfig.Relief and Look, SeaPaint, AssetService's editable images. Client only.
-- Public: new(level) -> relief or nil (the painted ripples then do alone), relief:dress(part, close) -> boolean (close = the water round the camera), relief:step(now, grey 0..1), relief:destroy()

local AssetService = game:GetService("AssetService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require((ReplicatedStorage :: any).SeaConfig)
local SeaPaint = require((script.Parent :: any).SeaPaint)
local RELIEF, LOOK = Config.Relief, Config.Look

local SeaRelief = {}
SeaRelief.__index = SeaRelief

local function picture(side: number, pixels: buffer): EditableImage?
	local size = Vector2.new(side, side)
	local image = AssetService:CreateEditableImage({ Size = size })
	if image then
		image:WritePixelsBuffer(Vector2.zero, size, pixels)
	end
	return image
end

function SeaRelief.new(level: number): any
	if not RELIEF.On then
		return nil
	end
	local loop = SeaPaint.relief(RELIEF.Size, RELIEF.Frames[level + 1], 7, RELIEF.Slope, RELIEF.Down)
	local veil = picture(LOOK.Texture, SeaPaint.veil(SeaPaint.ripples(LOOK.Texture, 11, LOOK.StrokeTone, LOOK.StrokeDepth)))
	local normal = picture(RELIEF.Size, loop.pictures[1])
	local far, near = SeaPaint.shine(RELIEF.Size, 19, RELIEF.Smooth, RELIEF.Rough), SeaPaint.shine(RELIEF.Size, 19, RELIEF.Smooth + RELIEF.Close, RELIEF.Rough + RELIEF.Close)
	local rough, close = picture(RELIEF.Size, far), picture(RELIEF.Size, near)
	local self = setmetatable({ loop = loop, veil = veil, normal = normal, rough = rough, close = close, far = far, near = near, storm = 0, rate = RELIEF.Rate[level + 1], shown = 1 }, SeaRelief)
	if not (veil and normal and rough and close) then
		self:destroy() -- the device's memory for editable pictures is spent
		return nil
	end
	return self
end

-- The corners' colours shine through where the veil is clear: that is what AlphaMode Overlay does with them.
function SeaRelief.dress(self: any, part: MeshPart, close: boolean): boolean
	local ok, look = pcall(function()
		return (AssetService :: any):CreateSurfaceAppearanceAsync({
			ColorMap = Content.fromObject(self.veil),
			NormalMap = Content.fromObject(self.normal),
			RoughnessMap = Content.fromObject(if close then self.close else self.rough),
		})
	end)
	if not ok or not look then
		warn("SeaRelief: plain ripples instead:", look)
		return false
	end
	look.AlphaMode = Enum.AlphaMode.Overlay
	look.Parent = part
	return true
end

-- Under a storm's sky the water stops sparkling, in ten steps.
local function dull(self: any, grey: number)
	local storm = math.round(grey * 10) / 10
	if storm == self.storm then
		return
	end
	self.storm = storm
	for _, pair in { { self.rough, self.far }, { self.close, self.near } } do
		local out = buffer.create(buffer.len(pair[2]))
		for at = 0, buffer.len(out) - 4, 4 do
			local value = buffer.readu8(pair[2], at)
			value = math.floor(value + (RELIEF.Storm * 255 - value) * storm + 0.5)
			buffer.writeu32(out, at, 0xFF000000 + value * 0x010101)
		end
		pair[1]:WritePixelsBuffer(Vector2.zero, pair[1].Size, out)
	end
end

function SeaRelief.step(self: any, now: number, grey: number)
	dull(self, grey)
	local count = #self.loop.pictures
	if self.rate == 0 or self.loop.ready < count then
		return
	end
	local n = math.floor(now * self.rate) % count + 1
	if n ~= self.shown then
		self.shown = n
		self.normal:WritePixelsBuffer(Vector2.zero, self.normal.Size, self.loop.pictures[n])
	end
end

function SeaRelief.destroy(self: any)
	if self.loop.painter then
		pcall(task.cancel, self.loop.painter)
	end
	for _, name in { "veil", "normal", "rough", "close" } do
		if self[name] then
			self[name]:Destroy()
			self[name] = nil
		end
	end
end

return SeaRelief
