-- What the stand-in world shows in one frame (beams, lights, particle bursts, stones, ice, skinned meshes) as one JSON line.
local M = ...
local vec, CFrame = M.vec, M.CFrame
local ws = M.env.workspace
local function n(v) return string.format("%.4g", v) end
local function v3(v) return n(v.X) .. "," .. n(v.Y) .. "," .. n(v.Z) end
local function rgb(c) return n(c.R) .. "," .. n(c.G) .. "," .. n(c.B) end
local function keys(seq, each)
	local out = {}
	for _, k in seq.Keypoints do table.insert(out, "[" .. n(k.Time) .. "," .. each(k.Value) .. "]") end
	return "[" .. table.concat(out, ",") .. "]"
end
local function frameOf(a) return a.d.WorldCFrame or CFrame.new(a.WorldPosition) end
-- a slip's pictures: 2 = the ruled linen on its front, 3 = on its back, 4 = on both, 5 = a face on its front
local function marked(d)
	local a, b = d:FindFirstChild("Face").Texture, d:FindFirstChild("Lines").Texture
	return if a == "face" then ",5" elseif a ~= "" and b ~= "" then ",4" elseif b ~= "" then ",3" elseif a ~= "" then ",2" else ""
end
local bursts = {}
M.onEmit(function(e, count)
	local c = frameOf(e.Parent)
	local a = e.Acceleration or vec()
	table.insert(bursts, string.format('{"n":%d,"p":[%s],"d":[%s],"tex":"%s","life":[%s,%s],"speed":[%s,%s],"spread":%s,"drag":%s,"acc":[%s],"size":%s,"alpha":%s,"col":%s,"em":%s,"z":%s,"flip":%d,"vel":%d,"br":%s,"lit":%s,"turn":%s,"sq":%s}',
		count, v3(c.Position), v3(c.UpVector), e.Texture, n(e.Lifetime.Min), n(e.Lifetime.Max), n(e.Speed.Min), n(e.Speed.Max), n(e.SpreadAngle.X), n(e.Drag or 0), v3(a),
		keys(e.Size, n), keys(e.Transparency, n), keys(e.Color, rgb), n(e.LightEmission), n(e.ZOffset or 0),
		if e.FlipbookLayout then (if tostring(e.FlipbookLayout):find("8x8") then 8 elseif tostring(e.FlipbookLayout):find("4x4") then 4 else 2) else 0, if tostring(e.Orientation):find("VelocityParallel") then 1 else 0, n(e.Brightness or 1), n(e.LightInfluence), if e.Rotation then n(e.Rotation.Max) else "0", if e.Squash then n(e.Squash.Keypoints[1].Value) else "0"))
end)

return {
	clear = function() table.clear(bursts) end,
	frame = function(t, mouth)
		local beams, lights, bones, stones, ice, air, copies = {}, {}, {}, {}, {}, {}, {}
		for _, d in ws:GetDescendants() do
			local class = d.d.ClassName
			if class == "Beam" and d.Enabled then
				local a, b = frameOf(d.Attachment0), frameOf(d.Attachment1)
				table.insert(beams, string.format('{"a":[%s],"ax":[%s],"ay":[%s],"b":[%s],"bx":[%s],"by":[%s],"c":[%s,%s],"w":[%s,%s],"al":%s,"col":%s,"tex":"%s","em":%s,"z":%s,"fc":%d,"seg":%d,"tl":%s,"to":%s,"ts":%s,"br":%s,"lit":%s,"id":"%s"}',
					v3(a.Position), v3(a.XVector), v3(a.YVector), v3(b.Position), v3(b.XVector), v3(b.YVector), n(d.CurveSize0 or 0), n(d.CurveSize1 or 0), n(d.Width0), n(d.Width1),
					keys(d.Transparency, n), keys(d.Color, rgb), d.Texture or "", n(d.LightEmission), n(d.ZOffset or 0), if d.FaceCamera then 1 else 0, d.Segments, n(d.TextureLength or 1), n(d.d.offset or 0), n(d.TextureSpeed or 0), n(d.Brightness or 1), n(d.LightInfluence or 0), tostring(d):gsub("table: ", "")))
			elseif class == "PointLight" then
				table.insert(lights, string.format('{"p":[%s],"col":[%s],"b":%s,"r":%s}', v3(d.Parent.WorldPosition), rgb(d.Color), n(d.Brightness), n(d.Range)))
			elseif class == "Part" and (d.Name == "StormStone" or d.Name == "StrikeDrop" or d.Name == "StrikeDisc" or d.Name == "StrikeBlock" or d.Name == "StrikePlate" or d.Name == "StrikeTwinPart" or d.Name == "StrikeSlip" or d.Name == "StrikeTile") and d.Transparency < 1 then
				local shape = tostring(d.Shape)
				local kind = if shape:find("CornerWedge") then 2 elseif shape:find("Wedge") then 1 elseif shape:find("Ball") then 3 elseif shape:find("Cylinder") then 4 else 0
				table.insert(stones, "[" .. v3(d.CFrame.Position) .. "," .. v3(d.CFrame.XVector) .. "," .. v3(d.CFrame.YVector) .. "," .. v3(d.Size) .. "," .. rgb(d.Color) .. "," .. n(d.Transparency) .. "," .. kind .. (if d.Name == "StrikePlate" then ",1" elseif d.Name == "StrikeSlip" then marked(d) elseif d:FindFirstChild("Face") then ",5" else "") .. "]") -- the last number: drawn with the edge of its Highlight
			elseif class == "Part" and d.Name == "StrikeTileCopy" then
				if d.CFrame.Position.Y > -400 then table.insert(copies, "[" .. d.d.piece .. "," .. n(d.Size.X / d.d.full) .. "," .. v3(d.CFrame.Position) .. "," .. v3(d.CFrame.XVector) .. "," .. v3(d.CFrame.YVector) .. "]") end
			elseif class == "Part" and d.Name == "StrikeAir" then
				table.insert(air, "[" .. v3(d.CFrame.Position) .. "," .. n(d.Size.X) .. "]")
			elseif class == "CornerWedgePart" and d.Transparency < 1 then
				table.insert(ice, "[" .. v3(d.CFrame.Position) .. "," .. v3(d.CFrame.XVector) .. "," .. v3(d.CFrame.YVector) .. "," .. v3(d.CFrame.ZVector) .. "," .. v3(d.Size) .. "," .. rgb(d.Color) .. "," .. n(d.Transparency) .. "]")
			elseif class == "MeshPart" and d.d.bones and (d.Transparency or 0) < 1 then
				local list = {}
				for _, bone in d.d.bones do
					local c = bone.d.WorldCFrame or CFrame.identity
					table.insert(list, "[" .. v3(c.Position) .. "," .. v3(c.XVector) .. "," .. v3(c.YVector) .. "," .. v3(c.ZVector) .. "]")
				end
				table.insert(bones, string.format('{"mesh":"%s","col":[%s],"tr":%s,"tex":"%s","bones":[%s]}', d.Name, rgb(d.Color), n(d.Transparency or 0), d.TextureID or "", table.concat(list, ",")))
			end
		end
		local high, cc = {}, "null"
		for _, d in ws:GetDescendants() do
			if d.d.ClassName == "Highlight" and d.Adornee and (d.FillTransparency < 1 or (d.OutlineTransparency or 1) < 1) then
				table.insert(high, string.format('{"who":"%s","a":%s,"col":[%s],"e":%s,"ecol":[%s]}', d.Adornee.Name, n(1 - d.FillTransparency), rgb(d.FillColor or d.OutlineColor), n(1 - (d.OutlineTransparency or 1)), rgb(d.OutlineColor or d.FillColor)))
			end
		end
		for _, d in ws.CurrentCamera:GetChildren() do
			if d.d.ClassName == "ColorCorrectionEffect" and d.Enabled then cc = string.format("[%s,%s,%s,%s]", n(d.Brightness), n(d.Contrast), n(d.Saturation), rgb(d.TintColor)) end
		end
		local sent = {}
		if TOUCHES then
			for _, s in TOUCHES do table.insert(sent, string.format('{"kind":"%s","p":[%s],"size":%s}', s.kind, v3(s.p), n(s.size))) end
			table.clear(TOUCHES)
		end
		local extra = string.format('"high":[%s],"cc":%s,"touch":[%s],"air":[%s],"copies":[%s],', table.concat(high, ","), cc, table.concat(sent, ","), table.concat(air, ","), table.concat(copies, ","))
		return string.format('{"t":%s,' .. extra .. '"beams":[%s],"lights":[%s],"bursts":[%s],"meshes":[%s],"stones":[%s],"ice":[%s],"mouth":%s}', n(t), table.concat(beams, ","), table.concat(lights, ","), table.concat(bursts, ","), table.concat(bones, ","), table.concat(stones, ","), table.concat(ice, ","), if mouth then "[" .. v3(mouth.WorldPosition) .. "," .. v3(mouth.WorldCFrame.LookVector) .. "]" else "null")
	end,
}
