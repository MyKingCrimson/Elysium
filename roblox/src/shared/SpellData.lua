--!strict
-- Purpose: every spell's rules and the look of its effect, as data (no logic). First spell: Mend (healing).
-- Dependencies: none (colours are named keys of ElysiumTheme.Color, resolved by SpellFX).
-- Public: the table below. Server rules are read by MagicService, Fx tables by SpellFX, Input by MagicClient.

export type Spell = {
	id: string,
	name: string,
	caption: string,
	Cast: number, -- seconds from the request to the effect
	Cooldown: number, -- seconds after a finished cast
	InterruptCooldown: number, -- seconds after a cast broken by a hit
	Range: number, -- studs to a target other than yourself
	Heal: number, -- health restored
	LimbHeal: number, -- region health restored, worst regions first (LimbService.treat)
	CastMoveMul: number, -- walk speed while casting
	Fx: string, -- key of SpellData.Fx
}

local Mend: Spell = {
	id = "Mend",
	name = "Mend",
	caption = "CLOSE WOUNDS AND SET BROKEN LIMBS",
	Cast = 0.9,
	Cooldown = 12,
	InterruptCooldown = 4,
	Range = 28,
	Heal = 35,
	LimbHeal = 60,
	CastMoveMul = 0.45,
	Fx = "Heal",
}

return {
	Spells = { Mend = Mend } :: { [string]: Spell },
	Order = { "Mend" },

	-- Until talents exist every Ringbearer knows these. Replace with the character's own list then.
	KnownByAll = { Mend = true } :: { [string]: boolean },

	Net = {
		Folder = "MagicRemotes", -- in ReplicatedStorage: Cast (RemoteEvent), Fx (UnreliableRemoteEvent)
		MinGap = 0.25, -- seconds between cast requests from one player
		FxRange = 160, -- studs from the caster within which players are sent the effect
	},

	Input = {
		Mend = { Key = Enum.KeyCode.G, Pad = Enum.KeyCode.ButtonR3 },
	},

	-- Effect looks. Colours are ElysiumTheme.Color keys. Counts are per quality level 0..3.
	Fx = {
		MaxDistance = 140, -- studs from the camera beyond which an effect is not drawn at all
		MaxActive = 6, -- effects alive at once on this client (the oldest is ended early)
		Textures = { -- own images once uploaded (roblox/assets/vfx); empty = Roblox's built-in sparkle
			Glow = "",
			Spark = "",
		},
		Heal = {
			Color = "Verdigris",
			Accent = "Gold",
			Radius = 7, -- ground ring, studs
			RingGrow = 0.6, -- share of the radius the ring reaches while charging
			RingStroke = 0.035, -- ring line thickness, share of its diameter
			RingSpin = 40, -- degrees per second
			RingFade = 1.2, -- seconds the ring lingers after release
			Shock = { Scale = 1.8, Time = 0.5 }, -- shockwave ring: final size (x radius) and seconds
			Orb = { From = 0.25, To = 0.95, Pulse = 0.12, PulseHz = 5 }, -- charge orb diameters, studs
			Pillar = { Height = 15, Width = 3.2, Time = 0.75 },
			Light = { Range = 14, Brightness = 2.2, Time = 0.6 },
			ChargeMotes = { [0] = 0, 8, 14, 22 }, -- per second, drawn inward
			BurstMotes = { [0] = 0, 10, 22, 36 }, -- once, at release
			Leaves = { [0] = 0, 0, 8, 14 }, -- parts spiralling up round the target
			LeafTime = 1.5,
			LeafRise = 7.5,
			LeafTurns = 1.4,
			TargetGlow = 0.8, -- seconds the healed character is washed with the colour (quality 2+)
			GrassImpulse = { Scale = 1.7, Strength = 0.9, Time = 0.7 },
			GrassBloom = { Scale = 1.2, Time = 9 }, -- flowers open in the grass around the healed for this long
		},
		-- A broken region knitting back, in four clear stages: bone, muscle, skin, then the limb itself.
		-- Stages are { from, until } as shares of Time; they overlap a little so nothing pops.
		Regrow = {
			Time = 2.8, -- seconds per region
			Stagger = 0.3, -- seconds between regions when several mend at once
			Stages = {
				Bone = { 0, 0.34 }, -- shafts grow out joint by joint, each ending in a knuckle
				Muscle = { 0.3, 0.64 }, -- strands run down the bone one after another, then swell
				Skin = { 0.6, 0.9 }, -- bare skin closes over the muscle from the top down
				Limb = { 0.88, 1 }, -- the real limb (with its clothing) fades back in
			},
			BoneWidth = 0.3, -- shares of the limb part's thickness
			JointWidth = 0.48,
			JointLength = 0.14, -- share of the limb part's length
			Strands = 4, -- muscle strands per limb part at Detail 2
			StrandWidth = { 0.2, 0.46 }, -- thin when they arrive, swollen when done
			StrandSpread = 0.21, -- how far strands sit from the bone's centre line
			MuscleWidth = 0.86, -- the single sheath used at Detail 0 and 1
			SkinWidth = 0.97,
			Detail = { [0] = 0, 1, 2, 2 }, -- by quality: 0 shaft + sheath + skin, 1 adds knuckles, 2 adds strands
			Bone = Color3.fromRGB(226, 216, 196),
			Muscle = "Health", -- wine
			MuscleShade = 0.22, -- every other strand is this much darker
			Outline = "Wine",
			Gore = true, -- inward flecks of the muscle colour while it knits; false turns them off for everyone
			GoreMotes = { [0] = 0, 6, 12, 18 }, -- per second per region
		},
	},
}
