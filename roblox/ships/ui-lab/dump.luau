-- Purpose: writes the interface that the real client scripts built (on roblox_stub) as HTML, so it can be looked at without Studio.
-- Not a copy of the screens: every size, colour and text comes from the instances themselves.
local function hexOf(c) return ("#%02x%02x%02x"):format(math.round(c.R * 255), math.round(c.G * 255), math.round(c.B * 255)) end
local function rgba(c, t) return ("rgba(%d,%d,%d,%.3f)"):format(math.round(c.R * 255), math.round(c.G * 255), math.round(c.B * 255), 1 - (t or 0)) end
local function esc(s) return (s:gsub("&", "&amp;"):gsub("<", "&lt;"):gsub(">", "&gt;")) end
local function len(scale, px) if (scale or 0) == 0 then return ("%.1fpx"):format(px or 0) end return ("calc(%.3f%% + %.1fpx)"):format((scale or 0) * 100, px or 0) end
local FAMILY = { RomanAntique = "Cinzel", Merriweather = "Gelasio", Fondamento = "'IM Fell English'", BuilderSans = "'Inter','Helvetica Neue',Arial,sans-serif" }

local function hasList(n) return n:FindFirstChildOfClass("UIListLayout") end
local function auto(n) local a = n.AutomaticSize return a ~= nil and (a.Name == "Y" or a.Name == "XY") end
local function autoX(n) local a = n.AutomaticSize return a ~= nil and (a.Name == "X" or a.Name == "XY") end

local function node(n, flow, out)
	if not n:IsA("GuiObject") or n.Visible == false then return end
	local st = {}
	local function css(k, v) table.insert(st, k .. ":" .. v) end
	local size, pos, anchor = n.Size or UDim2.new(0, 0, 0, 0), n.Position or UDim2.new(0, 0, 0, 0), n.AnchorPoint or Vector2.zero
	if flow then
		css("position", "relative") css("flex", "none")
		if n.Position and flow == "block" then css("top", len(0, pos[4])) css("left", len(0, pos[2])) end
	else
		css("position", "absolute") css("left", len(pos[1], pos[2])) css("top", len(pos[3], pos[4]))
		if anchor.X ~= 0 or anchor.Y ~= 0 then css("transform", ("translate(%.1f%%,%.1f%%)"):format(-anchor.X * 100, -anchor.Y * 100)) end
	end
	if (n.Rotation or 0) ~= 0 then css("transform", (flow and "" or ("translate(%.1f%%,%.1f%%) "):format(-anchor.X * 100, -anchor.Y * 100)) .. ("rotate(%ddeg)"):format(n.Rotation)) end
	if not autoX(n) then css("width", len(size[1], size[2])) else css("min-width", len(size[1], size[2])) end
	css(auto(n) and "min-height" or "height", len(size[3], size[4]))
	if n.BackgroundColor3 and (n.BackgroundTransparency or 0) < 1 then css("background", rgba(n.BackgroundColor3, n.BackgroundTransparency)) end
	local stroke, corner = n:FindFirstChildOfClass("UIStroke"), n:FindFirstChildOfClass("UICorner")
	if stroke and stroke.Thickness then css("box-shadow", ("0 0 0 %dpx %s"):format(stroke.Thickness, hexOf(stroke.Color))) end
	if corner and corner.CornerRadius then css("border-radius", (corner.CornerRadius[2] or 0) .. "px") end
	if n.ClipsDescendants or n.ClassName == "ScrollingFrame" then css("overflow", "hidden") end
	if n.ZIndex then css("z-index", n.ZIndex) end
	table.insert(out, ('<div class="%s" data-n="%s" style="%s">'):format(n.ClassName, esc(n.Name), table.concat(st, ";")))

	local pad = n:FindFirstChildOfClass("UIPadding")
	local function p(k) return pad and pad[k] and pad[k][2] or 0 end
	local list = hasList(n)
	local grows = auto(n) or n.ClassName == "ScrollingFrame"

	if n.Text and n.Text ~= "" and n.TextSize then
		local ff = n.FontFace or {}
		local fam = tostring(ff[1] or ""):match("families/(%w+)") or "BuilderSans"
		local weight = ff[2] and ff[2].Name or "Regular"
		local italic = ff[3] and ff[3].Name == "Italic"
		local xa, ya = n.TextXAlignment and n.TextXAlignment.Name or "Center", n.TextYAlignment and n.TextYAlignment.Name or "Center"
		local s = {
			"display:flex", (grows or autoX(n)) and "position:relative" or "position:absolute;inset:0", "padding:" .. p("PaddingTop") .. "px " .. p("PaddingRight") .. "px",
			"font-family:" .. FAMILY[fam], "font-size:" .. n.TextSize .. "px", "line-height:" .. 1.2 * (n.LineHeight or 1), "color:" .. rgba(n.TextColor3 or Color3.new(0, 0, 0), n.TextTransparency),
			"font-weight:" .. (weight == "SemiBold" and 600 or weight == "Medium" and 500 or 400), italic and "font-style:italic" or "",
			"justify-content:" .. (xa == "Left" and "flex-start" or xa == "Right" and "flex-end" or "center"), "align-items:" .. (ya == "Top" and "flex-start" or ya == "Bottom" and "flex-end" or "center"),
			"text-align:" .. xa:lower(), n.TextWrapped and "white-space:pre-line" or "white-space:pre",
		}
		local text = n.RichText and n.Text or esc(n.Text)
		table.insert(out, ('<div class="t" data-wrap="%s" data-trunc="%s" style="%s"><span>%s</span></div>'):format(tostring(n.TextWrapped == true), tostring(n.TextTruncate ~= nil), table.concat(s, ";"), text))
	end
	if n.ClassName == "ImageLabel" and n.Name:match("^Pip") then
		table.insert(out, ('<div style="position:absolute;inset:0;background:%s;clip-path:polygon(0 0,100%% 35%%,100%% 65%%,0 100%%)"></div>'):format(hexOf(n.ImageColor3)))
	end
	if n.ClassName == "ViewportFrame" then
		local icon = n:GetAttribute("Icon")
		table.insert(out, icon and ('<div class="icon" data-icon="%s" data-color="%s"></div>'):format(icon, n:GetAttribute("Color")) or ('<div class="view" data-hull="%s"></div>'):format(tostring(n:GetAttribute("Hull"))))
	end

	local kids = {}
	for i, c in ipairs(n:GetChildren()) do
		if c:IsA("GuiObject") then table.insert(kids, { c, c.LayoutOrder or 0, i }) end
	end
	if #kids > 0 then
		if list then table.sort(kids, function(a, b) if a[2] ~= b[2] then return a[2] < b[2] end return a[3] < b[3] end) end
		local w = {}
		if grows then
			table.insert(w, ("position:relative;margin:%dpx %dpx %dpx %dpx"):format(p("PaddingTop"), p("PaddingRight"), p("PaddingBottom"), p("PaddingLeft")))
			table.insert(w, "display:flow-root")
		else
			table.insert(w, ("position:absolute;top:%dpx;right:%dpx;bottom:%dpx;left:%dpx"):format(p("PaddingTop"), p("PaddingRight"), p("PaddingBottom"), p("PaddingLeft")))
		end
		if list then
			local row = list.FillDirection.Name == "Horizontal"
			local main, cross = row and list.HorizontalAlignment.Name or list.VerticalAlignment.Name, row and list.VerticalAlignment.Name or list.HorizontalAlignment.Name
			local function al(a) return a == "Center" and "center" or (a == "Right" or a == "Bottom") and "flex-end" or "flex-start" end
			table.insert(w, ("display:flex;flex-direction:%s;gap:%dpx;justify-content:%s;align-items:%s"):format(row and "row" or "column", list.Padding[2] or 0, al(main), al(cross)))
		end
		table.insert(out, '<div style="' .. table.concat(w, ";") .. '">')
		for _, k in ipairs(kids) do node(k[1], list and "list" or grows and "block" or nil, out) end
		table.insert(out, "</div>")
	end
	table.insert(out, "</div>")
end

return function(skip)
	local out = {}
	local guis = game:GetService("Players").LocalPlayer:FindFirstChild("PlayerGui"):GetChildren()
	table.sort(guis, function(a, b) return (a.DisplayOrder or 0) < (b.DisplayOrder or 0) end)
	for _, g in ipairs(guis) do
		if g.Enabled and g.ClassName == "ScreenGui" and not (skip and skip[g.Name]) then
			table.insert(out, '<div class="gui" data-n="' .. g.Name .. '">')
			for _, c in ipairs(g:GetChildren()) do node(c, nil, out) end
			table.insert(out, "</div>")
		end
	end
	return table.concat(out, "\n")
end
