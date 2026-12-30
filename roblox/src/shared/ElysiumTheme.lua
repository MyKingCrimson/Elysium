--!strict
-- ElysiumTheme: every value of the Elysium Game design system (colours, type, space, motion, ornament ids).
-- Dependencies: none. Safe to require on the server and the client.
-- API: Theme.Color / Vellum / Alpha / Grade / GradeOrder / Rarity / Font / Type / Space / Size / Motion / Image / Sky,
--      Theme.gradeKey(word), Theme.worldLabel(label, kind).
--
-- Put this ModuleScript in ReplicatedStorage, named "ElysiumTheme". This is the
-- one source: no colour, size, font or duration is typed anywhere else. The
-- interface reaches it through ElysiumUI (which adds the components); server
-- scripts that draw text on the world (nameplates, signs) require it directly.
--
--   Sunless (Theme.Color)  the game: the HUD and every menu.
--   Vellum  (Theme.Vellum) paper: books, scrolls, letters, the atlas.

local UI = {} :: any

---------------------------------------------------------------------------
-- Tokens
---------------------------------------------------------------------------
local function hex(s)
	return Color3.fromHex(s)
end

-- Sunless. Names follow the design system's tokens (bg -> Bg, surface-2 ->
-- Surface2, ink-soft -> InkSoft ...).
UI.Color = {
	Bg = hex("#14110F"), -- the ground of a menu
	Surface = hex("#1B1714"), -- raised areas: panels, cards
	Surface2 = hex("#221D19"), -- recessed areas: slot wells, bar tracks, previews
	Ink = hex("#E9E3D9"), -- text
	InkSoft = hex("#A79F94"), -- secondary lines
	InkFaint = hex("#8F877D"), -- small tracked-caps labels only
	Rule = hex("#2F2822"), -- hairline borders
	RuleSoft = hex("#241F1A"),
	Wine = hex("#C4605A"), -- the house: current tab, selected slot, focus
	WineSoft = hex("#A8514C"), -- hover borders, ornament
	WineOnSurface = hex("#E9E3D9"), -- small wine text on a raised ground (ink in Sunless)
	Alarm = hex("#D9934A"), -- trouble, and nothing else
	Gold = hex("#C2A059"), -- hope. Rule 3: gold is earned
	OnWine = hex("#14110F"), -- text on a wine fill
	OnAlarm = hex("#14110F"), -- text on an alarm fill
	FocusRing = hex("#C4605A"),
	Verdigris = hex("#7FB09A"),
	Tide = hex("#8FB0D6"),
	-- Kairos (owner, Dec 17): the whole city in a greyed green between verdigris and tide
	KairosGreen = hex("#8EA99E"),
	Health = hex("#C4605A"), -- wine
	Stamina = hex("#7FB09A"), -- verdigris
	Mana = hex("#8FB0D6"), -- tide
	HudPlate = hex("#14110F"), -- with UI.Alpha.HudPlate
	WorldHalo = hex("#14110F"), -- 1px stroke round text drawn on the world
	Scrim = hex("#000000"),
	Abyss = hex("#050404"),
	Fog = hex("#4D463F"),
	Wax = hex("#8F3C3C"),
}
-- BackgroundTransparency for the tokens that carry an alpha.
UI.Alpha = { Wash = 0.9, HudPlate = 0.1, Scrim = 0.53 }

-- Vellum: read this table instead of UI.Color for one sheet and its children.
UI.Vellum = {
	Bg = hex("#EFEDE7"), Surface = hex("#F8F6F2"), Surface2 = hex("#E7E3DA"),
	Ink = hex("#1A1614"), InkSoft = hex("#55504B"), InkFaint = hex("#69625B"),
	Rule = hex("#D8D3C9"), RuleSoft = hex("#E4DFD6"),
	Wine = hex("#5E1F1F"), WineSoft = hex("#8A3A3A"), WineOnSurface = hex("#5E1F1F"),
	Alarm = hex("#8C4A12"), Gold = hex("#8A6D33"),
	OnWine = hex("#F8F6F2"), OnAlarm = hex("#F8F6F2"), FocusRing = hex("#5E1F1F"),
	Verdigris = hex("#2F6652"), Tide = hex("#2F4F7A"),
	Health = hex("#5E1F1F"), Stamina = hex("#2F6652"), Mana = hex("#2F4F7A"),
	Wax = hex("#5E1F1F"),
}

-- The game's own resources keep their names and take the system's fills:
-- Health is health (wine), Poise is stamina (verdigris), Resolve is mana (tide).
UI.Color.Poise = UI.Color.Stamina
-- Blood (effects): wine-soft darkened halfway toward bg. In Elysium blood is the colour of Vessina's
-- wine, dark and close, never bright red (VFX master prompt, Blood family).
UI.Color.Blood = UI.Color.WineSoft:Lerp(UI.Color.Bg, 0.45)
UI.Color.Resolve = UI.Color.Mana

-- Names from the first interface (before the design system), kept so older
-- scripts keep working. New code uses the names above.
do
	local C = UI.Color
	C.Panel = C.Surface
	C.Panel2 = C.Surface2
	C.Muted = C.InkSoft
	C.Line = C.Rule
	C.LineHi = C.WineSoft
	C.Accent = C.Wine
	C.AccentHi = C.Wine
	C.Accent2 = C.Verdigris
	C.Black = C.Bg
	C.Danger = C.Alarm
	C.Parry = C.Ink
	C.Stagger = C.Alarm
	C.HealthChip = C.Ink
end

-- The six grades, in their fixed order. A grade is never shown by colour
-- alone: it always carries its word or its wedge count (UI.grade).
UI.GradeOrder = { "poor", "common", "fine", "superior", "masterwork", "mythic" }
UI.Grade = {
	poor = { name = "Poor", pips = 1, color = hex("#8F877D") },
	common = { name = "Common", pips = 2, color = hex("#E9E3D9") },
	fine = { name = "Fine", pips = 3, color = hex("#7FB09A") },
	superior = { name = "Superior", pips = 4, color = hex("#8FB0D6") },
	masterwork = { name = "Masterwork", pips = 5, color = hex("#D9837B") },
	mythic = { name = "Mythic", pips = 6, color = hex("#C2A059") },
}
-- Item data written before the six grades used five rarity words. They are
-- the same scale now: uncommon is Fine, rare is Superior, legendary is
-- Masterwork, unique (and iconic) is Mythic.
local GRADE_ALIAS = { uncommon = "fine", rare = "superior", legendary = "masterwork", unique = "mythic", iconic = "mythic" }
function UI.gradeKey(word)
	if type(word) ~= "string" then return "common" end
	local k = string.lower(word)
	k = GRADE_ALIAS[k] or k
	return UI.Grade[k] and k or "common"
end
UI.Rarity = setmetatable({}, {
	__index = function(_, word)
		if type(word) ~= "string" then return nil end
		local k = string.lower(word)
		k = GRADE_ALIAS[k] or k
		return UI.Grade[k]
	end,
})

-- Fonts. Roblox cannot load the system's font files; it has its own
-- catalogue. FontFamily holds the wanted family where the catalogue has it and
-- the system's named fallback where it does not (never a mix of the two).
UI.FontFamily = {
	Display = "rbxasset://fonts/families/RomanAntique.json", -- wanted: Cinzel
	Body = "rbxasset://fonts/families/Merriweather.json", -- wanted: Gelasio
	Hand = "rbxasset://fonts/families/Fondamento.json", -- wanted: IM Fell English
	UI = "rbxasset://fonts/families/BuilderSans.json",
}
local function face(family, weight, style)
	local ok, f = pcall(Font.new, UI.FontFamily[family], weight or Enum.FontWeight.Regular, style or Enum.FontStyle.Normal)
	if ok then return f end
	return Font.fromEnum(Enum.Font.SourceSans)
end
UI.Font = {
	Display = face("Display", Enum.FontWeight.Medium),
	DisplayBold = face("Display", Enum.FontWeight.SemiBold),
	Body = face("Body", Enum.FontWeight.Regular),
	BodyItalic = face("Body", Enum.FontWeight.Regular, Enum.FontStyle.Italic),
	BodyBold = face("Body", Enum.FontWeight.SemiBold),
	Label = face("UI", Enum.FontWeight.Regular),
	LabelBold = face("UI", Enum.FontWeight.SemiBold),
	Hand = face("Hand", Enum.FontWeight.Regular),
	HandItalic = face("Hand", Enum.FontWeight.Regular, Enum.FontStyle.Italic),
}

-- Type styles (px at 1920x1080). caps: the style sets its text in capitals;
-- track: thin spaces between characters stand in for letter spacing.
UI.Type = {
	-- the design system's styles
	RegionTitle = { font = "DisplayBold", size = 44, caps = true, track = true, color = "Ink" },
	WindowTitle = { font = "DisplayBold", size = 21, caps = true, color = "Ink" },
	CardTitle = { font = "Display", size = 16, color = "Ink" },
	Judgement = { font = "DisplayBold", size = 28, caps = true, color = "Ink" },
	Damage = { font = "DisplayBold", size = 22, color = "Ink" },
	Prose = { font = "Body", size = 17, color = "Ink" },
	Lede = { font = "BodyItalic", size = 17, color = "InkSoft" },
	Small = { font = "Body", size = 14, color = "InkSoft" },
	Eyebrow = { font = "Label", size = 11, caps = true, track = true, color = "InkFaint" },
	TabLabel = { font = "LabelBold", size = 11, caps = true, color = "InkSoft" },
	HudLabel = { font = "LabelBold", size = 10, caps = true, color = "InkSoft" },
	HudValue = { font = "LabelBold", size = 11, color = "Ink" },
	Flag = { font = "Label", size = 10, caps = true, color = "InkFaint" },
	Table = { font = "Label", size = 14, color = "Ink" },
	Document = { font = "Hand", size = 19, color = "Ink" },
	Signature = { font = "HandItalic", size = 22, color = "Ink" },
	-- names from the first interface, mapped onto the styles above
	Hero = { font = "DisplayBold", size = 88, caps = true, track = true, color = "Ink" },
	Title = { font = "DisplayBold", size = 21, caps = true, color = "Ink" },
	Heading = { font = "Display", size = 21, color = "Ink" },
	Subheading = { font = "Display", size = 17, color = "Ink" },
	Body = { font = "Body", size = 15, color = "Ink" },
	Label = { font = "LabelBold", size = 11, caps = true, color = "InkSoft" },
	Caption = { font = "Label", size = 11, caps = true, color = "InkFaint" },
	Number = { font = "LabelBold", size = 13, color = "Ink" },
}

-- Space and layout
UI.Space = { xs = 4, s = 8, m = 12, l = 16, xl = 22, xxl = 34, [4] = 4, [8] = 8, [12] = 12, [16] = 16, [22] = 22, [26] = 26, [34] = 34 }
UI.Radius = 3 -- radius-sm: buttons, inputs, key caps
UI.RadiusXS = 2 -- radius-xs: slots, chips, tabs, flags
UI.Size = { PanelNarrow = 360, PanelWide = 760, Slot = 56, SlotSmall = 40, BarHeight = 10, HudMargin = 22, TapMin = 44 }

-- Four durations and one curve (fast out, slow to rest, no overshoot).
UI.Motion = {
	State = 0.12, -- hover, press, a bar changing, a slot filling
	Panel = 0.22, -- a panel, tooltip, toast or dialogue arriving or leaving
	Travel = 0.42, -- the map flying to a place, the preview camera settling
	Reveal = 0.9, -- a grade revealed, a level gained, a region named. Once.
	Ease = Enum.EasingStyle.Cubic,
}
UI.Motion.Fast = UI.Motion.State
UI.Motion.Base = UI.Motion.Panel
UI.Motion.Slow = UI.Motion.Reveal

-- Uploaded ornament (white on transparent, tinted with ImageColor3) and the
-- seal (its own inks, never tinted). An empty id draws nothing, or a plain
-- stand-in where the mark carries meaning (the grade pips).
UI.Image = {
	Pip = "rbxassetid://78883569247544", -- the single wedge, AS: counts a grade
	WedgeRule = "rbxassetid://125807581998758", -- divides major movements
	Tailpiece = "rbxassetid://98694240417056", -- closes a record
	Frieze = "rbxassetid://83703619005291", -- edges the most important panel on screen
	Corner = "rbxassetid://138341315861116", -- frames an epigraph or title block
	Bullet = "rbxassetid://78883569247544",
	Seal = "rbxassetid://125309957643008", -- vvh-seal-dark: loading and title screens
	SealFoil = "rbxassetid://95588425306655", -- vvh-seal-foil-dark: the title screen alone
	SealMark = "rbxassetid://96291764794519", -- vvh-seal-mark-dark: the small mark in a menu corner
}

-- The sky (look A "smoke and vellum", proposed Dec 13): no blue by day, the
-- red giant's light is the colour of old paper, dusk is the wine hour, night
-- sits near Bg and is never blue. SkySystem, FogService and WeatherFX read this
-- table; no sky colour is typed anywhere else. To change the look, change
-- these values only.
local function rgb(r, g, b)
	return Color3.fromRGB(r, g, b)
end
UI.Sky = {
	-- Skybox faces (plain gradients, roblox/assets/sky). Empty = keep the place's
	-- own Sky textures. Vellum: pale warm grey. Slate: a faint greyed blue.
	-- Smoke: darker grey.
	-- Painted skies, one per weather and time of day plus the event skies
	-- (roblox/tools/paint_skies.py). The sky is the one place the game is richly
	-- coloured. Haze is the sky's horizon colour, which the fog takes on.
	-- BEGIN SKIES (generated)
	Skies = {
		BlueHour = { Lf = "rbxassetid://120607027191204", Bk = "rbxassetid://108124587808397", Rt = "rbxassetid://135407209491701", Ft = "rbxassetid://90641076157442", Up = "rbxassetid://125252703177196", Haze = hex("#4A60A8"), Cloud = hex("#A8D0FF") },
		ClearDawn = { Lf = "rbxassetid://98511646828072", Bk = "rbxassetid://133548401317441", Rt = "rbxassetid://81415268103139", Ft = "rbxassetid://119744105695458", Up = "rbxassetid://72721780072035", Haze = hex("#E7B4C4"), Cloud = hex("#FFD9B8") },
		ClearDay = { Lf = "rbxassetid://130462958294344", Bk = "rbxassetid://81444549429359", Rt = "rbxassetid://112999456689712", Ft = "rbxassetid://85834219428193", Up = "rbxassetid://105901435052201", Haze = hex("#C9BDE8"), Cloud = hex("#FFF6EA") },
		ClearDusk = { Lf = "rbxassetid://121045706312375", Bk = "rbxassetid://122058223651856", Rt = "rbxassetid://122205690247638", Ft = "rbxassetid://136444094198296", Up = "rbxassetid://108823088075850", Haze = hex("#C7578C"), Cloud = hex("#FFA070") },
		ClearNight = { Lf = "rbxassetid://115975451251509", Bk = "rbxassetid://129565078656514", Rt = "rbxassetid://90355641474448", Ft = "rbxassetid://103848137654339", Up = "rbxassetid://87862814620398", Haze = hex("#33276A"), Cloud = hex("#8478C8") },
		CloudyDawn = { Lf = "rbxassetid://131526257698864", Bk = "rbxassetid://120247783011603", Rt = "rbxassetid://103996359908708", Ft = "rbxassetid://90581232003491", Up = "rbxassetid://87065445814625", Haze = hex("#C8A8D0"), Cloud = hex("#FFD0B0") },
		CloudyDay = { Lf = "rbxassetid://125260180943511", Bk = "rbxassetid://129042162226258", Rt = "rbxassetid://76227738037781", Ft = "rbxassetid://122962334233127", Up = "rbxassetid://87626676396039", Haze = hex("#C4BAE4"), Cloud = hex("#FFFAF2") },
		CloudyDusk = { Lf = "rbxassetid://98880910867832", Bk = "rbxassetid://131149436733806", Rt = "rbxassetid://72637598035151", Ft = "rbxassetid://91693398535410", Up = "rbxassetid://110436585864433", Haze = hex("#A04C8A"), Cloud = hex("#FF9A58") },
		CloudyNight = { Lf = "rbxassetid://129136004832188", Bk = "rbxassetid://80753818600189", Rt = "rbxassetid://93829633159441", Ft = "rbxassetid://121384483944553", Up = "rbxassetid://89873612851379", Haze = hex("#2A2258"), Cloud = hex("#B8B4E8") },
		FogDawn = { Lf = "rbxassetid://101395743900982", Bk = "rbxassetid://134629840628662", Rt = "rbxassetid://127917398506649", Ft = "rbxassetid://137525850330684", Up = "rbxassetid://99390555302707", Haze = hex("#E4DAEC"), Cloud = hex("#F2ECF6") },
		FogDay = { Lf = "rbxassetid://131658723425130", Bk = "rbxassetid://79402477009312", Rt = "rbxassetid://138300389820231", Ft = "rbxassetid://107127965522667", Up = "rbxassetid://136972898644899", Haze = hex("#D2C8E0"), Cloud = hex("#E8E0F0") },
		FogDusk = { Lf = "rbxassetid://79420447402321", Bk = "rbxassetid://87327849528642", Rt = "rbxassetid://74642495784081", Ft = "rbxassetid://83318077156343", Up = "rbxassetid://89375985397047", Haze = hex("#E0A898"), Cloud = hex("#F4C8A0") },
		FogNight = { Lf = "rbxassetid://95530053361806", Bk = "rbxassetid://119700778773993", Rt = "rbxassetid://72172229260333", Ft = "rbxassetid://130850843359349", Up = "rbxassetid://112687012498160", Haze = hex("#2A2A5C"), Cloud = hex("#44447C") },
		FullMoon = { Lf = "rbxassetid://79654898364528", Bk = "rbxassetid://95057729757479", Rt = "rbxassetid://113648881245563", Ft = "rbxassetid://97240612699682", Up = "rbxassetid://110370676437782", Haze = hex("#443E88"), Cloud = hex("#C8C4F0") },
		Lightning = { Lf = "rbxassetid://73129024252488", Bk = "rbxassetid://78598083266324", Rt = "rbxassetid://84788724805735", Ft = "rbxassetid://125969611356407", Up = "rbxassetid://101148664802904", Haze = hex("#4A4470"), Cloud = hex("#E8E4FF") },
		OvercastDawn = { Lf = "rbxassetid://80730976820357", Bk = "rbxassetid://75762073592760", Rt = "rbxassetid://91564075149694", Ft = "rbxassetid://140472858647207", Up = "rbxassetid://115806547472008", Haze = hex("#C8B0C8"), Cloud = hex("#E6D0DC") },
		OvercastDay = { Lf = "rbxassetid://104535537833488", Bk = "rbxassetid://74792021519115", Rt = "rbxassetid://126373289202825", Ft = "rbxassetid://127246400478944", Up = "rbxassetid://113011549420382", Haze = hex("#9C94B8"), Cloud = hex("#C6BEDC") },
		OvercastDusk = { Lf = "rbxassetid://116674971454121", Bk = "rbxassetid://117049572394095", Rt = "rbxassetid://96559326165825", Ft = "rbxassetid://100484923968855", Up = "rbxassetid://128612957340626", Haze = hex("#7A4860"), Cloud = hex("#9A6078") },
		OvercastNight = { Lf = "rbxassetid://89929436924677", Bk = "rbxassetid://112906888999983", Rt = "rbxassetid://108587106083950", Ft = "rbxassetid://99055922208786", Up = "rbxassetid://111087461125571", Haze = hex("#3C3050"), Cloud = hex("#584A7A") },
		RainDawn = { Lf = "rbxassetid://112653362527892", Bk = "rbxassetid://123960497294097", Rt = "rbxassetid://78657552146950", Ft = "rbxassetid://72417634999932", Up = "rbxassetid://80858863079200", Haze = hex("#857E9E"), Cloud = hex("#A098B8") },
		RainDay = { Lf = "rbxassetid://105160036279683", Bk = "rbxassetid://120756203726134", Rt = "rbxassetid://89431608680406", Ft = "rbxassetid://82932623991101", Up = "rbxassetid://91283542730617", Haze = hex("#6E6890"), Cloud = hex("#8E88B0") },
		RainDusk = { Lf = "rbxassetid://93954309593910", Bk = "rbxassetid://105616269261803", Rt = "rbxassetid://95523712302446", Ft = "rbxassetid://115346489925677", Up = "rbxassetid://120199935263089", Haze = hex("#5A3050"), Cloud = hex("#8A3C48") },
		RainNight = { Lf = "rbxassetid://107333999031956", Bk = "rbxassetid://97375983513887", Rt = "rbxassetid://105315974315763", Ft = "rbxassetid://81848070874320", Up = "rbxassetid://128538880459335", Haze = hex("#34346A"), Cloud = hex("#54528C") },
		StormDawn = { Lf = "rbxassetid://81907917682540", Bk = "rbxassetid://139229035327857", Rt = "rbxassetid://135326660759395", Ft = "rbxassetid://86193649570601", Up = "rbxassetid://132716254941684", Haze = hex("#3A3848"), Cloud = hex("#5E5880") },
		StormDay = { Lf = "rbxassetid://133261777410429", Bk = "rbxassetid://79659932631694", Rt = "rbxassetid://84190450497038", Ft = "rbxassetid://107162808643361", Up = "rbxassetid://109947087915807", Haze = hex("#2E2648"), Cloud = hex("#5A5080") },
		StormDusk = { Lf = "rbxassetid://76291202343308", Bk = "rbxassetid://134622915535300", Rt = "rbxassetid://86739698402211", Ft = "rbxassetid://83973366453542", Up = "rbxassetid://112724180116201", Haze = hex("#5A2E48"), Cloud = hex("#9A4256") },
		StormNight = { Lf = "rbxassetid://73957533299304", Bk = "rbxassetid://93936014481735", Rt = "rbxassetid://79711593981934", Ft = "rbxassetid://127993284327921", Up = "rbxassetid://137895501324595", Haze = hex("#2E2A40"), Cloud = hex("#4C4470") },
	},
	-- END SKIES
	-- The flat cloud cards CloudCards.lua moves round the camera (painted by
	-- roblox/tools/paint_cloud_cards.py; near white, tinted by each sky's Cloud colour).
	-- Skies of the mist and awe look: each stands in for the sky of the same name while the look is on
	-- (Lighting attribute MistSky, 0 or 1; unset = MistSkyOn). A sky without one, every night among them, stays as it is.
	MistSkyOn = true,
	-- BEGIN MIST SKIES (generated)
	MistSkies = {
		ClearDawn = { Lf = "rbxassetid://98541687206001", Bk = "rbxassetid://139801891925105", Rt = "rbxassetid://86312418831536", Ft = "rbxassetid://139776911352257", Up = "rbxassetid://88987853104493", Haze = hex("#DDBEC6"), Cloud = hex("#FBDCC0"), SunAt = 45 },
		ClearDay = { Lf = "rbxassetid://71310200564649", Bk = "rbxassetid://98357511775172", Rt = "rbxassetid://102620365402678", Ft = "rbxassetid://96291674584304", Up = "rbxassetid://110533616080710", Haze = hex("#DACEDA"), Cloud = hex("#FAEBD8") },
		ClearDusk = { Lf = "rbxassetid://115935363172340", Bk = "rbxassetid://113805714383324", Rt = "rbxassetid://87517789713662", Ft = "rbxassetid://106287743419844", Up = "rbxassetid://120619048727451", Haze = hex("#C5B1A9"), Cloud = hex("#D0D0BC"), SunAt = 238, HazeSun = hex("#FAB689"), HazeAway = hex("#91ACCA") },
		ClearNight = { Lf = "rbxassetid://71304353931598", Bk = "rbxassetid://123150287864566", Rt = "rbxassetid://103602777548815", Ft = "rbxassetid://91037204037621", Up = "rbxassetid://93804990711269", Haze = hex("#33276A"), Cloud = hex("#8478C8") },
		CloudyDawn = { Lf = "rbxassetid://125305354472679", Bk = "rbxassetid://132294323697561", Rt = "rbxassetid://83743842803272", Ft = "rbxassetid://70934275640185", Up = "rbxassetid://113074170011872", Haze = hex("#D2B6C4"), Cloud = hex("#F6D6C0") },
		CloudyDay = { Lf = "rbxassetid://73371094608127", Bk = "rbxassetid://140283558177766", Rt = "rbxassetid://84736971903438", Ft = "rbxassetid://135365601380920", Up = "rbxassetid://93864880674409", Haze = hex("#CCC0D2"), Cloud = hex("#F4E5D4") },
		CloudyDusk = { Lf = "rbxassetid://110494001806387", Bk = "rbxassetid://115688802901830", Rt = "rbxassetid://135891570054438", Ft = "rbxassetid://89059227591407", Up = "rbxassetid://132062784585187", Haze = hex("#B7A8A4"), Cloud = hex("#CCC6B4"), SunAt = 222, HazeSun = hex("#E7AB86"), HazeAway = hex("#88A6C3") },
		FullMoon = { Lf = "rbxassetid://134162339192073", Bk = "rbxassetid://120434964805257", Rt = "rbxassetid://105828540361926", Ft = "rbxassetid://101034095151790", Up = "rbxassetid://88558812170781", Haze = hex("#443E88"), Cloud = hex("#C8C4F0") },
		StormDawn = { Lf = "rbxassetid://129443196182223", Bk = "rbxassetid://120741709273414", Rt = "rbxassetid://115747777766067", Ft = "rbxassetid://115146424395684", Up = "rbxassetid://97258428837860", Haze = hex("#74767E"), Cloud = hex("#8A8A90"), RainAt = 290 },
		StormDay = { Lf = "rbxassetid://132081307284662", Bk = "rbxassetid://96089882070307", Rt = "rbxassetid://88340865799333", Ft = "rbxassetid://106348892568883", Up = "rbxassetid://99705693428600", Haze = hex("#626B76"), Cloud = hex("#767F8A"), RainAt = 290 },
	},
	-- END MIST SKIES
	-- BEGIN CLOUD CARDS (generated)
	CloudCards = { Images = { "rbxassetid://73735234330723", "rbxassetid://131877029797729", "rbxassetid://86856640708238", "rbxassetid://70566928264232", "rbxassetid://87739428526774", "rbxassetid://112041970152485" } },
	-- END CLOUD CARDS
	Skyboxes = {
		Vellum = { Lf = "rbxassetid://124009160621480", Bk = "rbxassetid://125399515547387", Rt = "rbxassetid://88145812363357", Ft = "rbxassetid://111046781389457", Up = "rbxassetid://121405555810649", Dn = "rbxassetid://116622637386225" },
		Slate = { Lf = "rbxassetid://125769752360920", Bk = "rbxassetid://111187681390946", Rt = "rbxassetid://140296596473700", Ft = "rbxassetid://101193234249147", Up = "rbxassetid://140449326319961", Dn = "rbxassetid://83352597917581" },
		Smoke = { Lf = "rbxassetid://91058466025558", Bk = "rbxassetid://126771561459044", Rt = "rbxassetid://111648493345701", Ft = "rbxassetid://136260416189714", Up = "rbxassetid://113820520664033", Dn = "rbxassetid://83131524794809" },
	},
	-- What each season does to the sky, in order spring, summer, autumn, winter.
	-- Bright multiplies the light; Density, Haze and Saturation are added;
	-- Stars multiplies the star count.
	Seasons = {
		{ Skybox = "Vellum", Bright = 1, Density = 0, Haze = 0, Saturation = 0, Stars = 1 },
		{ Skybox = "Slate", Bright = 1.06, Density = -0.03, Haze = -0.25, Saturation = 0.05, Stars = 1 },
		{ Skybox = "Vellum", Bright = 0.95, Density = 0.03, Haze = 0.3, Saturation = -0.03, Stars = 0.9 },
		{ Skybox = "Smoke", Bright = 0.84, Density = 0.06, Haze = 0.5, Saturation = -0.08, Stars = 1.15 },
	},
	-- StarSky. The night stays as dark as it is: only points of light are bright.
	Stars = {
		Color = UI.Color.Ink, Line = UI.Color.InkSoft,
		-- what a nameless star is, by share of all of them
		Tints = {
			{ Share = 0.40, Color = UI.Color.Ink },
			{ Share = 0.26, Color = hex("#C9DAF4") }, -- cold and far
			{ Share = 0.16, Color = hex("#F6E3BC") }, -- old gold
			{ Share = 0.10, Color = hex("#A9C2F0") }, -- kin of the blue sun
			{ Share = 0.08, Color = hex("#F0B79C") }, -- kin of the red giant
		},
		-- the brightest star of each figure carries its god's colour (names: ConstellationData Of)
		Figures = {
			Aranyi = hex("#BFE0C6"), ["The Warden of the Way"] = hex("#F2D898"), Agni = hex("#F7B98A"), Thalasys = hex("#A8CDEE"),
			Asthopholes = hex("#F4E2B0"), Vargos = hex("#E4E8F4"), Hadad = hex("#C6C0F2"), ["The Hatching"] = hex("#F0B0A6"),
		},
		GardenA = hex("#A9D8B4"), GardenB = hex("#EFD79A"), -- the Garden Planets: one green, one the colour of ripe corn
	},
	-- Added to the place's own "old book" ColorCorrection; weather, season and
	-- the hour (each key's Sat and Tint) add to it.
	Grade = { Saturation = -0.15, Contrast = 0 },
	RedGiant = {
		Core = rgb(226, 170, 128), -- high in the sky: pale, paper-warm
		HorizonCore = UI.Color.Wine, -- low: the wine hour
		Glow = rgb(214, 132, 104),
		HorizonGlow = rgb(214, 120, 110),
		-- the painted living star (sky-bodies v5, approved Dec 17): Day high in the sky, Dusk low
		Painted = {
			-- by day the disc burns from a pale heart through Alarm red to a wine rim, so a blue sky still shows a RED giant (VFX critic)
			DayCentre = hex("#FFC590"), DayEdge = hex("#D9502F"), DayRim = hex("#7E2420"), DayGlow = hex("#F0835A"), DayHot = hex("#FFCFA0"), DayFlare = hex("#F27A4A"),
			DuskCentre = hex("#F0683E"), DuskEdge = hex("#C62A26"), DuskRim = hex("#A02C2C"), DuskGlow = hex("#F8765A"), DuskHot = hex("#FF9A6A"), DuskFlare = hex("#FF7A54"),
			Haze = hex("#D8544E"), -- the wide flat band along the horizon at the wine hour
			Wine = hex("#C4483C"), -- the lower limb below about 8 degrees
		},
	},
	BlueDwarf = {
		Core = rgb(236, 246, 255),
		Glow = UI.Color.Tide,
		-- a small sun of its own, not a star: white-blue swirling face, soft short shafts
		Painted = { Centre = hex("#FFFFFF"), Edge = hex("#9CC8FF"), Rim = hex("#4A80D0"), Glow = UI.Color.Tide, Rays = hex("#DCEAFA"), Ring = UI.Color.Tide, Hot = hex("#EEF6FF"), Halo = UI.Color.Tide },
	},
	BlueHour = { Tint = UI.Color.Tide, Strength = 0.45 },
	Moon = { Tint = UI.Color.Ink, Sea = hex("#9A9DA9"), Halo = UI.Color.Ink, Glow = hex("#B4BCE6"), Silver = hex("#E4EAFF"), GiltRim = UI.Color.Gold, Earthshine = UI.Color.Tide },
	Lightning = { Ambient = UI.Color.Ink, Outdoor = UI.Vellum.Surface, Bolt = UI.Vellum.Surface, Light = UI.Color.Ink },
	Clouds = { Fair = UI.Vellum.Surface2, Storm = rgb(66, 61, 56), MapFair = UI.Vellum.Surface2, MapStorm = rgb(86, 80, 74) },
	-- fog tint (design system `fog`): FogService and GroundMist; night uses the dark value.
	-- Ash is the fog of the ash lands. Forest is teal (owner's choice, Dec 14, after the
	-- stylised forest reference clip): verdigris softened towards the day fog.
	Fog = { Dawn = hex("#A39B90"), Day = rgb(196, 190, 180), Night = UI.Color.Fog, Forest = UI.Color.Verdigris:Lerp(rgb(196, 190, 180), 0.3), Ash = UI.Color.Fog, Kairos = UI.Color.KairosGreen },
	-- the far land painted on the horizon ring (HorizonRing.lua), before light and haze tint it
	Horizon = {
		Forest = hex("#4F6248"), Rock = hex("#8C8074"),
		Basalt = hex("#4B4442"), -- the Colum's eastern volcanoes
		Snow = hex("#F1ECE2"), Sea = hex("#4A6A84"),
		Shade = rgb(196, 206, 236), -- the shaded side is multiplied by this cool light
		NightFog = UI.Color.Fog:Lerp(UI.Color.Abyss, 0.3):Lerp(UI.Color.Tide, 0.12), -- night fog over the far land (never a black void)
		-- the countries' ground, as the map builds it (biomes.json; HorizonData.Lands holds the index)
		Lands = {
			{ Grass = hex("#74855A"), Earth = hex("#8E6650") }, -- the open country
			{ Grass = hex("#8D8F5C"), Earth = hex("#9B8B62") }, -- Vessina causse
			{ Grass = hex("#6E8468"), Earth = hex("#6A6252") }, -- Beleth west coast
			{ Grass = hex("#6A7D6A"), Earth = hex("#5F5A50") }, -- StormWall isle
			{ Grass = hex("#708660"), Earth = hex("#6B604C") }, -- Bound Isle
			{ Grass = hex("#6F8F58"), Earth = hex("#70603F") }, -- Valley of Amaria
			{ Grass = hex("#7E9060"), Earth = hex("#786548") }, -- Arrendell valley
			{ Grass = hex("#7F8A66"), Earth = hex("#7A6A52") }, -- Siren's End heath
			{ Grass = hex("#9A9484"), Earth = hex("#7A7468") }, -- Sunless Wastes
			{ Grass = hex("#5F7560"), Earth = hex("#4F5244") }, -- Kairos marsh
		},
	},
	-- Kairos: permanent green twilight; its fog ring is lit from inside by cold green fell-fire.
	Kairos = {
		Ambient = UI.Color.KairosGreen:Lerp(rgb(0, 0, 0), 0.6),
		OutdoorAmbient = UI.Color.KairosGreen:Lerp(rgb(0, 0, 0), 0.5),
		Atmosphere = UI.Color.KairosGreen:Lerp(rgb(0, 0, 0), 0.12),
		Decay = UI.Color.Verdigris:Lerp(rgb(0, 0, 0), 0.55),
		Tint = UI.Color.KairosGreen:Lerp(rgb(255, 255, 255), 0.72),
	},
	Rain = { Drop = rgb(196, 193, 187), Puddle = rgb(52, 47, 43), Lamp = rgb(255, 176, 92) }, -- Lamp: drops and wet air in lantern light
	-- Light in the shade, on top of the palette below. Strength is the switch: 0 = off, 1 = as set here,
	-- up to 2 = more; Lighting's attribute ShadeStrength overrides it while the game runs (for comparing).
	-- Per time of day: Lift = times the light where the sky is hidden (under trees, indoors); Tint, Cool =
	-- how far that light turns to the tint, at the same brightness; Open = the same under open sky;
	-- Contrast is added to the grade (the place's own effect adds 0.06, which crushes near-blacks to black).
	Shade = {
		Strength = 1,
		Night = { Lift = 1, Tint = hex("#5E8296"), Cool = 0, Open = 0, Contrast = 0 }, -- owner: keep the night as it was
		Dusk = { Lift = 1.45, Tint = hex("#5F8C98"), Cool = 0.55, Open = 0.1, Contrast = -0.05 },
		Day = { Lift = 1.6, Tint = hex("#5E9A96"), Cool = 0.7, Open = 0.2, Contrast = -0.06 },
		Hours = { { 0, "Night" }, { 5.2, "Night" }, { 6.5, "Dusk" }, { 8.5, "Day" }, { 16, "Day" }, { 18, "Dusk" }, { 18.9, "Night" }, { 24, "Night" } },
	},
	-- Lighting by hour. Sat is added to the grade's saturation, Dens and Haze to
	-- the atmosphere (thinner at night, so the stars show). Values were tuned in
	-- the place: the engine's own sunset is orange, so the wine hour leans on
	-- a rose Tint and a lower Sat.
	-- Night at the darkest (first) and the full moon.
	NightDark = {
		Bright = 0.12, Amb = UI.Color.Bg, Out = UI.Color.Surface2, Shift = rgb(62, 55, 48),
		AtmoCol = rgb(30, 26, 23), Decay = rgb(16, 13, 11), Tint = rgb(255, 252, 248), Sat = 0, Dens = -0.09, Haze = -1.2, Exp = -0.35,
	},
	NightFull = {
		Bright = 0.65, Amb = rgb(46, 41, 36), Out = rgb(98, 91, 82), Shift = UI.Color.InkSoft,
		AtmoCol = UI.Color.Fog, Decay = rgb(44, 38, 33), Tint = rgb(255, 252, 248), Sat = 0, Dens = -0.09, Haze = -1.2, Exp = -0.05,
	},
	-- Day, keyed by game hour. "N" = the moon-scaled night above.
	Keys = {
		{ 0, "N" },
		{ 5.2, "N" },
		{ 6.0, { Bright = 0.9, Amb = rgb(74, 62, 56), Out = rgb(140, 112, 98), Shift = rgb(220, 160, 140), AtmoCol = rgb(176, 160, 150), Decay = rgb(112, 96, 92), Tint = rgb(255, 232, 232), Sat = -0.1, Dens = 0, Haze = 0, Exp = 0.05 } },
		{ 7.2, { Bright = 1.7, Amb = rgb(84, 76, 70), Out = rgb(150, 132, 118), Shift = rgb(236, 206, 176), AtmoCol = rgb(204, 198, 188), Decay = rgb(140, 132, 124), Tint = rgb(255, 250, 246), Sat = 0, Dens = 0, Haze = 0, Exp = 0.05 } },
		{ 9.0, { Bright = 2.2, Amb = rgb(80, 75, 70), Out = rgb(142, 134, 124), Shift = rgb(240, 232, 220), AtmoCol = rgb(214, 213, 209), Decay = rgb(150, 150, 150), Tint = rgb(248, 250, 255), Sat = -0.08, Dens = 0, Haze = 0, Exp = 0 } },
		{ 15.0, { Bright = 2.2, Amb = rgb(80, 75, 70), Out = rgb(142, 134, 124), Shift = rgb(240, 232, 220), AtmoCol = rgb(214, 213, 209), Decay = rgb(150, 150, 150), Tint = rgb(248, 250, 255), Sat = -0.08, Dens = 0, Haze = 0, Exp = 0 } },
		{ 16.8, { Bright = 1.7, Amb = rgb(86, 74, 68), Out = rgb(154, 126, 112), Shift = rgb(232, 180, 150), AtmoCol = rgb(200, 176, 168), Decay = rgb(130, 104, 104), Tint = rgb(255, 238, 238), Sat = -0.06, Dens = 0, Haze = 0, Exp = 0.05 } },
		{ 18.0, { Bright = 0.9, Amb = rgb(72, 50, 52), Out = rgb(132, 80, 80), Shift = rgb(206, 104, 96), AtmoCol = rgb(150, 92, 96), Decay = rgb(72, 40, 48), Tint = rgb(255, 212, 224), Sat = -0.17, Dens = 0, Haze = 0, Exp = 0.05 } },
		{ 18.9, "N" },
		{ 24, "N" },
	},
}

-- World tone A (owner's choice, Dec 13): every world part colour is pulled
-- towards ink and vellum. Applied once to the place by
-- install/apply_world_tone.lua; new world content uses the same numbers.
UI.WorldTone = {
	Saturation = 0.55, -- share of the original saturation that is kept
	Value = 0.9, -- share of the original brightness that is kept
	Warm = 0.25, -- blend towards the neutral ramp below
	Low = Color3.fromRGB(20, 17, 15), -- dark end of the ramp
	High = Color3.fromRGB(233, 227, 217), -- light end of the ramp
}

-- The world tone as a function: world content that is built while the game
-- runs passes its colours through this so it matches the toned map.
function UI.worldTone(color: Color3): Color3
	local t = UI.WorldTone
	local h, s, v = color:ToHSV()
	local value = v * t.Value
	return Color3.fromHSV(h, s * t.Saturation, value):Lerp(t.Low:Lerp(t.High, value), t.Warm)
end

-- Text drawn straight on the world with no plate (a nameplate, a sign, a
-- damage number): the style's font and size, ink, and the 1px world halo.
function UI.worldLabel(label: TextLabel, kind: string?): TextLabel
	local t = UI.Type[kind or "CardTitle"] or UI.Type.CardTitle
	label.FontFace = UI.Font[t.font]
	label.TextSize = t.size
	label.TextColor3 = UI.Color[t.color] or UI.Color.Ink
	label.TextStrokeTransparency = 1
	if not label:FindFirstChild("WorldHalo") then
		local halo = Instance.new("UIStroke")
		halo.Name = "WorldHalo"
		halo.Color = UI.Color.WorldHalo
		halo.Thickness = 1
		halo.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
		halo.Parent = label
		-- [ElysiumBugfix] a stroke does not fade with its text: without this the outline of a
		-- faded label stays on screen (the city titles that never went away)
		halo.Transparency = label.TextTransparency
		label:GetPropertyChangedSignal("TextTransparency"):Connect(function()
			halo.Transparency = label.TextTransparency
		end)
	end
	return label
end

return UI
