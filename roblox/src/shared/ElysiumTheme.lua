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
	CastGold = hex("#FFD275"), -- magic being cast (owner, Dec 21: "ethereal gold"): Gold's hue lit from inside; effects only, not UI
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
-- Sword strikes (owner, Dec 21-22: plain white, with a look per school of magic). Effects only, never UI.
UI.Strike = {
	Cut = hex("#FFFFFF"), -- the plain strike
	FireDeep = hex("#801405"), Fire = hex("#F25210"), FireHot = hex("#FFAE40"), FireCore = hex("#FFEBBF"),
	Storm = hex("#B8B4E8"), StormGlow = hex("#9985FF"), StormCore = hex("#F7F5FF"), StormLight = hex("#7A55FF"),
	SeaDeep = hex("#1A476B"), Sea = hex("#3D8AAD"), SeaPale = hex("#9ED6E6"), SeaFoam = hex("#F0F7F5"), SeaShade = hex("#9DBDCB"),
	Frost = hex("#8CC4DC"), FrostPale = hex("#DCF0F7"), -- a creature's cold breath and its ice
	Holy = UI.Color.CastGold, HolyLight = hex("#FFA63D"), HolyCore = hex("#FFF0CC"), -- the light it throws (orange, or grass turns olive), the hot middle
	Leaf = hex("#57A05C"), LeafPale = hex("#D8F0DC"), Soil = hex("#6B5236"), Petal = hex("#FFD9E3"), PetalDeep = hex("#F5A9C0"), -- nature: petals over a meadow
	-- what the nature strike throws, by place and season: three colours each
	NatureCherry = { hex("#F7B2C8"), hex("#FFE1EA"), hex("#E98BAC") },
	NatureWild = { hex("#FFF3D6"), hex("#B9A6F2"), hex("#FFD35C") },
	NatureHeather = { hex("#B07CC6"), hex("#D9B4E2"), hex("#8C5FAE") },
	NatureGreen = { hex("#8CC152"), hex("#C7E58A"), hex("#5E9E48") },
	NatureDeep = { hex("#4F8A45"), hex("#7DB05A"), hex("#356B3C") },
	NatureGold = { hex("#F0B540"), hex("#FFD977"), hex("#D98E2B") },
	NatureCopper = { hex("#D9813A"), hex("#F0A95A"), hex("#A85A2C") },
	NaturePine = { hex("#5C9468"), hex("#8DBB86"), hex("#3F7354") },
	NatureFrost = { hex("#CFE6F2"), hex("#FFFFFF"), hex("#9CC4DC") },
	NatureDown = { hex("#FFFFFF"), hex("#E9EEE4"), hex("#D3DDD0") },
	NatureStraw = { hex("#EAD9A0"), hex("#FFF2C9"), hex("#C9AF6A") },
	NatureSnow = { hex("#FFFFFF"), hex("#E4F0FA"), hex("#F6E3EC") },
	Death = hex("#5A3BFF"), DeathPale = hex("#E4DEFF"), DeathDark = hex("#08050F"), -- death: black, and an edge like black light
	Grass = hex("#98A652"), -- blades a blow tears up
	Force = hex("#EFEDE7"), ForceEarth = hex("#836B50"), ForceDeep = hex("#3A2C20"), -- force: no colour of its own, only bent air and broken ground
	Ash = hex("#A7A29A"), AshPale = hex("#D8D3CA"), AshDark = hex("#4C4845"), -- ash: grey, warm, dead
	Wish = hex("#EEE4D6"), WishDim = hex("#A89A90"), WishHollow = hex("#130C0F"), WishInk = hex("#3A0816"), -- Amaria: pale linen, the same while it holds its breath, what is inside (nothing), her lines
	Blood = hex("#1A0710"), BloodEdge = hex("#7C1F5E"), BloodGlow = hex("#4A1A66"), -- near-black with a faint glow (owner's pick, Dec 22); never red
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
		BlueHour = { Lf = "rbxassetid://123376423858193", Bk = "rbxassetid://82302994005003", Rt = "rbxassetid://79658485575444", Ft = "rbxassetid://75942502700370", Up = "rbxassetid://127632919129023", Haze = hex("#4A60A8"), Cloud = hex("#A8D0FF") },
		ClearDawn = { Lf = "rbxassetid://95820681982625", Bk = "rbxassetid://77086162043932", Rt = "rbxassetid://89528318430535", Ft = "rbxassetid://92780232701747", Up = "rbxassetid://137907926717712", Haze = hex("#E7B4C4"), Cloud = hex("#FFD9B8") },
		ClearDay = { Lf = "rbxassetid://140432192668219", Bk = "rbxassetid://97896943635938", Rt = "rbxassetid://84077525677366", Ft = "rbxassetid://83685885281210", Up = "rbxassetid://79770402059439", Haze = hex("#C9BDE8"), Cloud = hex("#FFF6EA") },
		ClearDusk = { Lf = "rbxassetid://111050723760955", Bk = "rbxassetid://126825206954178", Rt = "rbxassetid://119477433471335", Ft = "rbxassetid://139847945187680", Up = "rbxassetid://127245003136672", Haze = hex("#C7578C"), Cloud = hex("#FFA070") },
		ClearNight = { Lf = "rbxassetid://107652553530138", Bk = "rbxassetid://91852312351282", Rt = "rbxassetid://102724078958520", Ft = "rbxassetid://135872979492135", Up = "rbxassetid://100114285682538", Haze = hex("#33276A"), Cloud = hex("#8478C8") },
		CloudyDawn = { Lf = "rbxassetid://120564342821031", Bk = "rbxassetid://95417652544485", Rt = "rbxassetid://132085668500047", Ft = "rbxassetid://90128551827769", Up = "rbxassetid://116938172628443", Haze = hex("#C8A8D0"), Cloud = hex("#FFD0B0") },
		CloudyDay = { Lf = "rbxassetid://89498014692103", Bk = "rbxassetid://91640846004682", Rt = "rbxassetid://115911985104349", Ft = "rbxassetid://99042875938740", Up = "rbxassetid://123074406876330", Haze = hex("#C4BAE4"), Cloud = hex("#FFFAF2") },
		CloudyDusk = { Lf = "rbxassetid://135337422200516", Bk = "rbxassetid://77864044634646", Rt = "rbxassetid://97843058246899", Ft = "rbxassetid://91214268433592", Up = "rbxassetid://122369946259485", Haze = hex("#A04C8A"), Cloud = hex("#FF9A58") },
		CloudyNight = { Lf = "rbxassetid://98909441919098", Bk = "rbxassetid://95491439275075", Rt = "rbxassetid://74345309865178", Ft = "rbxassetid://121275222314066", Up = "rbxassetid://105345671336640", Haze = hex("#2A2258"), Cloud = hex("#B8B4E8") },
		FogDawn = { Lf = "rbxassetid://118773777353025", Bk = "rbxassetid://90024938138189", Rt = "rbxassetid://135042940261385", Ft = "rbxassetid://87562877385613", Up = "rbxassetid://93832115074173", Haze = hex("#E4DAEC"), Cloud = hex("#F2ECF6") },
		FogDay = { Lf = "rbxassetid://86850059400164", Bk = "rbxassetid://119757973930370", Rt = "rbxassetid://76368449808376", Ft = "rbxassetid://140537729756830", Up = "rbxassetid://105607607251987", Haze = hex("#D2C8E0"), Cloud = hex("#E8E0F0") },
		FogDusk = { Lf = "rbxassetid://130298098675537", Bk = "rbxassetid://117586723447838", Rt = "rbxassetid://129094259135314", Ft = "rbxassetid://100780005026837", Up = "rbxassetid://111477635151029", Haze = hex("#E0A898"), Cloud = hex("#F4C8A0") },
		FogNight = { Lf = "rbxassetid://75429693467464", Bk = "rbxassetid://93425770617993", Rt = "rbxassetid://83342093491494", Ft = "rbxassetid://130806997591255", Up = "rbxassetid://113936699934480", Haze = hex("#2A2A5C"), Cloud = hex("#44447C") },
		FullMoon = { Lf = "rbxassetid://71813723540161", Bk = "rbxassetid://70813852707175", Rt = "rbxassetid://103113249188824", Ft = "rbxassetid://85519833660842", Up = "rbxassetid://88005088060245", Haze = hex("#443E88"), Cloud = hex("#C8C4F0") },
		Lightning = { Lf = "rbxassetid://72828617945166", Bk = "rbxassetid://87154822520157", Rt = "rbxassetid://126118078277918", Ft = "rbxassetid://129882464250021", Up = "rbxassetid://136980642570388", Haze = hex("#4A4470"), Cloud = hex("#E8E4FF") },
		OvercastDawn = { Lf = "rbxassetid://105320015445949", Bk = "rbxassetid://72899289243857", Rt = "rbxassetid://97964836469393", Ft = "rbxassetid://129680554950281", Up = "rbxassetid://86343878503857", Haze = hex("#C8B0C8"), Cloud = hex("#E6D0DC") },
		OvercastDay = { Lf = "rbxassetid://85085411993993", Bk = "rbxassetid://82503185206940", Rt = "rbxassetid://75019588672903", Ft = "rbxassetid://81680121036629", Up = "rbxassetid://130821377519778", Haze = hex("#9C94B8"), Cloud = hex("#C6BEDC") },
		OvercastDusk = { Lf = "rbxassetid://82957280034596", Bk = "rbxassetid://73733881166397", Rt = "rbxassetid://81710399775101", Ft = "rbxassetid://70842847891711", Up = "rbxassetid://139833191911893", Haze = hex("#7A4860"), Cloud = hex("#9A6078") },
		OvercastNight = { Lf = "rbxassetid://84110711017875", Bk = "rbxassetid://134639687599521", Rt = "rbxassetid://126395421941064", Ft = "rbxassetid://132994063161007", Up = "rbxassetid://110777865108280", Haze = hex("#3C3050"), Cloud = hex("#584A7A") },
		RainDawn = { Lf = "rbxassetid://135325383930305", Bk = "rbxassetid://71698674751192", Rt = "rbxassetid://140157887146961", Ft = "rbxassetid://140550541632404", Up = "rbxassetid://137003434294962", Haze = hex("#857E9E"), Cloud = hex("#A098B8") },
		RainDay = { Lf = "rbxassetid://132825971289062", Bk = "rbxassetid://126748231637556", Rt = "rbxassetid://99602377301990", Ft = "rbxassetid://74223293056371", Up = "rbxassetid://112620335455531", Haze = hex("#6E6890"), Cloud = hex("#8E88B0") },
		RainDusk = { Lf = "rbxassetid://84679769238882", Bk = "rbxassetid://75232635452957", Rt = "rbxassetid://130273625359276", Ft = "rbxassetid://118752937262735", Up = "rbxassetid://85520252038390", Haze = hex("#5A3050"), Cloud = hex("#8A3C48") },
		RainNight = { Lf = "rbxassetid://83960229897695", Bk = "rbxassetid://131256136546212", Rt = "rbxassetid://137311364012444", Ft = "rbxassetid://106507758552599", Up = "rbxassetid://97401714781113", Haze = hex("#34346A"), Cloud = hex("#54528C") },
		StormDawn = { Lf = "rbxassetid://94419852068851", Bk = "rbxassetid://84958622392059", Rt = "rbxassetid://125350620119939", Ft = "rbxassetid://137241177064913", Up = "rbxassetid://93220441109993", Haze = hex("#3A3848"), Cloud = hex("#5E5880") },
		StormDay = { Lf = "rbxassetid://100388996128805", Bk = "rbxassetid://133353708000978", Rt = "rbxassetid://102072953148025", Ft = "rbxassetid://120520653203181", Up = "rbxassetid://104092027003796", Haze = hex("#2E2648"), Cloud = hex("#5A5080") },
		StormDusk = { Lf = "rbxassetid://109860021186997", Bk = "rbxassetid://104677017901811", Rt = "rbxassetid://100496742936634", Ft = "rbxassetid://122595061087022", Up = "rbxassetid://70948474744736", Haze = hex("#4A2030"), Cloud = hex("#7A3028") },
		StormNight = { Lf = "rbxassetid://133995113094957", Bk = "rbxassetid://102096149017910", Rt = "rbxassetid://90467168871755", Ft = "rbxassetid://131963197738348", Up = "rbxassetid://86756343180327", Haze = hex("#2E2A40"), Cloud = hex("#4C4470") },
	},
	-- END SKIES
	-- The flat cloud cards CloudCards.lua moves round the camera (painted by
	-- roblox/tools/paint_cloud_cards.py; near white, tinted by each sky's Cloud colour).
	-- BEGIN CLOUD CARDS (generated)
	CloudCards = { Images = { "rbxassetid://84160554758787", "rbxassetid://92068120060068", "rbxassetid://129887509128275", "rbxassetid://126130419546371", "rbxassetid://126790390635863", "rbxassetid://110897868388096" } },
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
	Stars = { Color = UI.Color.Ink, Line = UI.Color.InkSoft },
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
			DayCentre = hex("#FCE8C4"), DayEdge = hex("#EFA46C"), DayGlow = hex("#F6D2A8"), DayHot = hex("#FFF4E2"), DayFlare = hex("#FFC08C"),
			DuskCentre = hex("#FFB48E"), DuskEdge = UI.Color.Wine, DuskGlow = hex("#F88A68"), DuskHot = hex("#FFD8BE"), DuskFlare = hex("#FF9670"),
			Haze = hex("#D8544E"), -- the wide flat band along the horizon at the wine hour
			Wine = hex("#C4483C"), -- the lower limb below about 8 degrees
		},
	},
	BlueDwarf = {
		Core = rgb(236, 246, 255),
		Glow = UI.Color.Tide,
		-- a small sun of its own, not a star: white-blue swirling face, soft short shafts
		Painted = { Centre = hex("#D6E8FF"), Edge = hex("#5F8CCB"), Glow = UI.Color.Tide, Rays = hex("#DCEAFA"), Ring = UI.Color.Tide, Hot = hex("#EEF6FF") },
	},
	BlueHour = { Tint = UI.Color.Tide, Strength = 0.45 },
	Moon = { Tint = UI.Color.Ink, Halo = UI.Color.Ink, GiltRim = UI.Color.Gold, Earthshine = UI.Color.Tide },
	Lightning = { Ambient = UI.Color.Ink, Outdoor = UI.Vellum.Surface, Bolt = UI.Vellum.Surface, Light = UI.Color.Ink },
	Clouds = { Fair = UI.Vellum.Surface2, Storm = rgb(66, 61, 56), MapFair = UI.Vellum.Surface2, MapStorm = rgb(86, 80, 74) },
	-- fog tint (design system `fog`): FogService and GroundMist; night uses the dark value.
	-- Ash is the fog of the ash lands. Forest is teal (owner's choice, Dec 14, after the
	-- stylised forest reference clip): verdigris softened towards the day fog.
	Fog = { Dawn = hex("#A39B90"), Day = rgb(196, 190, 180), Night = UI.Color.Fog, Forest = UI.Color.Verdigris:Lerp(rgb(196, 190, 180), 0.3), Ash = UI.Color.Fog, Kairos = UI.Color.KairosGreen },
	-- the far land painted on the horizon ring (HorizonRing.lua), before light and haze tint it
	Horizon = {
		Grass = hex("#74805A"), Forest = hex("#4E5E44"), Rock = hex("#8E877C"),
		Basalt = hex("#46403E"), -- the Colum's eastern volcanoes
		Snow = UI.Color.Ink, Sea = hex("#3E5A78"),
	},
	-- Kairos: permanent green twilight; its fog ring is lit from inside by cold green fell-fire.
	Kairos = {
		Ambient = UI.Color.KairosGreen:Lerp(rgb(0, 0, 0), 0.6),
		OutdoorAmbient = UI.Color.KairosGreen:Lerp(rgb(0, 0, 0), 0.5),
		Atmosphere = UI.Color.KairosGreen:Lerp(rgb(0, 0, 0), 0.12),
		Decay = UI.Color.Verdigris:Lerp(rgb(0, 0, 0), 0.55),
		Tint = UI.Color.KairosGreen:Lerp(rgb(255, 255, 255), 0.72),
	},
	Rain = { Drop = rgb(196, 193, 187), Puddle = rgb(52, 47, 43) },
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
