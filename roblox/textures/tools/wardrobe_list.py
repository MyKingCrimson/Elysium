"""The wardrobe as data: every drawn outfit, its name, what it is for, one line of text, and the pieces it is put together from.
Dependencies: none (the pieces and colours are explained in outfit_kit.Outfit).
Public API: WARDROBE {key: spec}, GROUPS (the order they are shown in)."""

GROUPS = ("Farm", "Work", "Town", "Travel", "City", "Lore", "Steel")

WARDROBE = {
    # ---------------------------------------------------------------- the fields
    "Smock": dict(name="Fieldhand's Smock", group="Farm", text="Sun-bleached linen, patched at the knee. Somebody has walked a long way behind an ox in it.",
        cloth="#D9CCA8", second="#6B5638", trim="#B79C6A", thread="#8A6A3C", leather="#6A4A30", fabric="linen", fabric2="canvas", neck="vee:20:30", folds=1.2,
        torso=["ribbed_yoke", "border:#C9B68A:40:9:zig:#7E5A34", "laces:18:34:#7E5A34:3", "rope:#A8874E:100"], sleeve=["band:#C9B68A:18:9:zig:#7E5A34", "rolled:66:#E6DBBB"],
        legs=["skirt:26:plain", "patches:#8A6E48:#4E5A54", "turnup:98:#8A7450", "clogs"], hem=None),
    "Dungarees": dict(name="Orchard Dungarees", group="Farm", text="Deep pockets, strong braces. The left one always has an apple in it.",
        cloth="#D8CDB0", second="#3F5870", trim="#A34A36", thread="#D9B26A", leather="#6E4A30", metal="#C08A4A", fabric="linen", fabric2="twill", pattern=["plaid:#A34A36:#5C2E28:25.6"], neck="round:19:13", collar="#C9BC9A",
        torso=["bib:#3F5870:36"], sleeve=["rolled:64:#C9BC9A"], legs=["patches:#6E8494:#A34A36", "turnup:102:#6C8496", "boots:#5A3E2A:104"], hem=None),
    "Fair": dict(name="Harvest Fair Dress", group="Farm", text="Worn once a year when the last cart is in, and talked about until the next.",
        cloth="#EFE6D0", second="#7A2E2C", trim="#2E4A38", thread="#E8D9A8", leather="#4A3226", metal="#C9A050", fabric="linen", fabric2="wool", neck="square:27:15", collar="#D9B26A", folds=0.6,
        torso=["corset:#2E4A38:46:108", "emblem:wheat:#E0B858:b:30:14"], sleeve=["puff:#D9B26A:44", "short:58:#D9B26A"],
        legs=["stockings:#EFE6D0:78", "skirt:88:round:#7A2E2C:#D9B26A", "apron:#EFE6D0:38:64"], hem=None),
    # ---------------------------------------------------------------- town and road
    "Sunday": dict(name="Sunday Waistcoat", group="Town", text="Brushed, buttoned, and never worn on a day with work in it.",
        cloth="#E2DCCB", second="#4A4038", trim="#6A3A3A", thread="#C9B080", leather="#33261F", metal="#D0AA58", fabric="linen", fabric2="wool", pattern=["stripes:#8FA0AC:9.14:2.2"], neck="stand", collar="#E9E3D2", collar_h=8,
        torso=["waistcoat:#7A3238:5:42:108", "halfbelt:#5E2429:78"], sleeve=["band:#33261F:44:5", "cuff:#E9E3D2:12"], legs=["stockings:#E2DCCB:62", "stripe:#6A5A4C:5"], hem=None),
    "Jumper": dict(name="Netmender's Jumper", group="Work", text="Every family on the quay knits its own pattern, so the sea knows whom to bring home.",
        cloth="#2F4A5E", second="#3A3630", trim="#24394A", thread="#D9D2BC", leather="#3E3428", metal="#A8A090", fabric="cable", fabric2="canvas", neck="stand", collar="#24394A", collar_h=13,
        torso=["border:#D9D2BC:20:8:wave:#2F4A5E", "border:#24394A:118:12:none"], sleeve=["cuff:#24394A:15"], legs=["boots:#4E4234:62:plain:#6E5E48"], hem=None, folds=0.4),
    # ---------------------------------------------------------------- the cities
    "Masque": dict(name="Vessina Masque Gown", group="City", text="In Vessina a bare shoulder is a greeting. The black diamonds are a warning, and nobody says of what.",
        cloth="#5A1A2C", second="#5A1A2C", trim="#17121A", thread="#D9B878", leather="#17121A", metal="#D9B060", fabric="velvet", fabric2="velvet", pattern=["diamonds:#2A0E1A:21.33:0.34"], neck="low:22", collar="#D9B878", folds=0.5,
        torso=["corset:#17121A:44:112", "beads:#D9B060:42:4"], sleeve=["lace:#D9B878:30:94:1", "cuff:#17121A:10"], legs=["boots:#17121A:48:buttoned", "skirt:74:slant:#5A1A2C:#D9B878"], hem=None),
    "Temple": dict(name="Lumengard Day-robe", group="City", text="White for the morning, gold for the oath. The hem is let down each year you keep it.",
        cloth="#E9E2D0", second="#D9CFB8", trim="#C89A3C", thread="#B98A34", leather="#8A6A42", metal="#E0B048", fabric="linen", fabric2="linen", neck="round:18:12", collar="#C89A3C", folds=1.5,
        torso=["stole:#F4EEDF:#C89A3C:140", "sash:#C89A3C:92:10:0", "emblem:sun:#D9A83E:b:44:20"], sleeve=["cuff:#C89A3C:12:tri:#F4EEDF"], legs=["sandals:#8A6A42:100", "skirt:96:plain:#E9E2D0:#C89A3C"], hem=None),
    "Deephall": dict(name="Astorre Deep-hall Tunic", group="City", text="Wool thick enough for the under-roads. The knot on the chest is a clan's whole address.",
        cloth="#8A4A2C", second="#38342F", trim="#2E3A40", thread="#E0C080", leather="#4A3222", metal="#D0A858", fabric="wool", fabric2="wool", neck="square:15:18", collar="#2E3A40", folds=0.7,
        torso=["yoke:#2E3A40:26:5", "border:#2E3A40:118:12:key:#E0C080", "emblem:knot:#E0C080:fb:52:17", "belt:#4A3222:94:12"], sleeve=["band:#2E3A40:34:12:key:#E0C080", "bracer:#4A3222:70:106"],
        legs=["cross:#5C4030:64:112:#6A6258", "skirt:44:plain:#8A4A2C:#E0C080"], hem=None),
    # ---------------------------------------------------------------- lore sets
    "Unug": dict(name="Fleece of the Unug", group="Lore", text="Combed wool in tiers, the way kings were carved before anyone wrote why.",
        cloth="#C8A678", second="#C8A678", trim="#24407A", thread="#E8C468", leather="#7A5230", metal="#E0B04A", fabric="linen", fabric2="linen", neck="boat:32:12", collar="#24407A", folds=0.8,
        torso=["border:#24407A:30:13:tri:#E8C468", "strap:#A8342E", "fringe_tier:#DCC9A0:84", "belt:#24407A:80:9"], sleeve=["short:30:#24407A", "bangle:#E0B04A:90:6"],
        legs=["sandals:#7A5230:78", "fringe:#CDB98E:46:28", "fringe:#DCC9A0:22:28", "fringe:#E6D6B0:-2:28"], hem=None),
    "Leafsong": dict(name="Leaf-song Shift", group="Lore", text="One leaf sewn on for every verse still remembered. There is room left on purpose.",
        cloth="#3C4A36", second="#2C362C", trim="#7A8A4E", thread="#C9C68A", leather="#4A3E2C", metal="#B8A860", fabric="linen", fabric2="linen", neck="vee:24:24", folds=1.1,
        torso=["leaves", "sash:#59643A:92:12:-1"], sleeve=["torn:80", "leafy"], legs=["wraps:#6E7048:74:112", "skirt:50:petals:#3C4A36", "skirt:26:petals:#59643A"], hem=None),
    "Runeweave": dict(name="Aesir Runeweave", group="Lore", text="Close-woven and wasteless. Where it was torn by a better fighter, the seam was filled with gold.",
        cloth="#59646C", second="#3A434A", trim="#2A3036", thread="#C8D0D4", leather="#2A3036", metal="#D9A848", fabric="ribbed", fabric2="ribbed", neck="stand", collar="#2A3036", collar_h=14, folds=0.3,
        torso=["plates:#465058:46:86:3", "gold"], sleeve=["band:#2A3036:26:10:key:#D9A848", "elbow:#2A3036", "cuff:#2A3036:20"], legs=["knees:#2A3036:point", "stripe:#2A3036:12", "boots:#2A3036:84"], hem=None),
    # ---------------------------------------------------------------- Steel, all four weights (the heavy one = Knight's Pourpoint)
    "SteelMed": dict(name="Squire's Half-quilt", group="Steel", text="Padding where the blows land, plain wool where they do not.",
        cloth="#7E8FA6", second="#2A3148", trim="#26335A", thread="#E2E4DC", leather="#4A3626", metal="#D0D4D8", fabric="wool", fabric2="wool", neck="round:19:14", folds=0.9,
        torso=["quilted_chest:#26335A:62", "belt:#4A3626:96:8", "emblem:star4:#D0AC58:b:32:13"], sleeve=["quilted_top:#26335A:46", "bracer:#4A3626:72:106"], legs=["knees:#4A3626:box", "boots:#4A3626:80:laced", "skirt:22:plain:#7E8FA6:#26335A"], hem=None),
    "SteelDex": dict(name="Fencer's Shirt", group="Steel", text="Full sleeves hide the wrist. The wrist is the whole secret.",
        cloth="#E4E0D4", second="#26335A", trim="#26335A", thread="#8A94A8", leather="#3A2C24", metal="#D0AC58", fabric="linen", fabric2="twill", neck="vee:23:44", folds=1.4,
        torso=["laces:36:60:#26335A:3", "sash:#7A2A32:98:13:1", "backlace:14:60"], sleeve=["full", "cuff:#26335A:14:dot:#D0AC58"], legs=["stripe:#D0AC58:4", "boots:#3A2C24:56:plain:#5A4636"], hem=None),
    "SteelArc": dict(name="Star-reader's Under-robe", group="Steel", text="A knight's blue, cut long for someone who fights standing still.",
        cloth="#2C3A66", second="#1E2747", trim="#C9CDD6", thread="#C8A860", leather="#2A2430", metal="#D8C48A", fabric="silk", fabric2="silk", pattern=["ombre:#141A34:40:128", "stars:#D8DCE8:44"], pattern2=["stars:#D8DCE8:20"], neck="round:17:14", collar="#C9CDD6", folds=1.3,
        torso=["wrap:#C9CDD6:104", "sash:#C9CDD6:98:11:0", "emblem:moon:#D8DCE8:b:44:19"], sleeve=["under:#C9CDD6:70", "stars"], legs=["skirt:98:points:#1E2747:#C9CDD6"], hem=None),
}
