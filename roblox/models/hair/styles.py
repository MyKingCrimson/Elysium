"""The register of the hairstyles and the builder that turns one into meshes.

Purpose: STYLES[name] = { label, group, fn, dye and skin (preview only) }; the shapes live in long_styles, tied_styles, short_styles
and curl_styles. Dependencies: kit.py, those four modules. API: STYLES, GROUPS, MAX_TRIS, build(name) -> kit.Hair.
"""
from __future__ import annotations

import curl_styles
import long_styles
import short_styles
import tied_styles
from kit import Hair

GROUPS = ["Cropped", "Short", "Medium", "Long", "Tails", "Buns", "Braids", "Curls", "Locs", "Warrior"]
MAX_TRIS = 4000

# The order is the order of the picker in the game; the names are saved with characters, so never rename one.
STYLES: dict = {
    "Buzz": dict(label="Buzz cut", group="Cropped", dye="brown"),
    "BuzzPeak": dict(label="Widow's crop", group="Cropped", dye="black"),
    "Crew": dict(label="Crew cut", group="Cropped", dye="brown"),
    "Caesar": dict(label="Caesar", group="Cropped", dye="chestnut"),
    "FrenchCrop": dict(label="Textured crop", group="Cropped", dye="black", skin="#a87650"),
    "Tonsure": dict(label="Monk's tonsure", group="Cropped", dye="ash", skin="#c79a6e"),
    "Balding": dict(label="Old soldier's fringe", group="Cropped", dye="silver"),
    "SidePart": dict(label="Side part", group="Short", dye="brown"),
    "SlickBack": dict(label="Slicked back", group="Short", dye="black"),
    "Quiff": dict(label="Quiff", group="Short", dye="chestnut"),
    "Pompadour": dict(label="Pompadour", group="Short", dye="black"),
    "SweptUndercut": dict(label="Swept undercut", group="Short", dye="blond"),
    "Spiky": dict(label="Short spikes", group="Short", dye="brown"),
    "Tousled": dict(label="Tousled", group="Short", dye="chestnut"),
    "Bedhead": dict(label="Bedhead", group="Short", dye="red"),
    "BowlCut": dict(label="Bowl cut", group="Short", dye="brown", skin="#f1d3b8"),
    "EmoFringe": dict(label="Heavy side fringe", group="Short", dye="raven"),
    "Fauxhawk": dict(label="Fauxhawk", group="Short", dye="black", skin="#c79a6e"),
    "FlatTop": dict(label="Flat top", group="Short", dye="black", skin="#4e321f"),
    "Pixie": dict(label="Pixie cut", group="Short", dye="auburn", skin="#f1d3b8"),
    "Curtains": dict(label="Curtains", group="Medium", dye="chestnut"),
    "Shag": dict(label="Shag", group="Medium", dye="ash"),
    "WolfCut": dict(label="Wolf cut", group="Medium", dye="raven"),
    "Mullet": dict(label="Mullet", group="Medium", dye="blond"),
    "ChinBob": dict(label="Chin-length bob", group="Medium", dye="black"),
    "BobBangs": dict(label="Bob with bangs", group="Medium", dye="crimson"),
    "AsymBob": dict(label="Slanted bob", group="Medium", dye="silver"),
    "Lob": dict(label="Shoulder-length", group="Medium", dye="brown"),
    "Waves": dict(label="Shoulder waves", group="Medium", dye="auburn"),
    "HimeShort": dict(label="Court cut", group="Medium", dye="black", skin="#f1d3b8"),
    "Tucked": dict(label="Tucked behind the ears", group="Medium", dye="red"),
    "LongStraight": dict(label="Long and straight", group="Long", dye="black"),
    "LongBangs": dict(label="Long with bangs", group="Long", dye="blond"),
    "Hime": dict(label="Princess cut", group="Long", dye="raven", skin="#f1d3b8"),
    "LongWaves": dict(label="Long waves", group="Long", dye="chestnut"),
    "SideSwept": dict(label="Swept over one shoulder", group="Long", dye="crimson"),
    "Layered": dict(label="Long layers", group="Long", dye="ash"),
    "WaistLength": dict(label="Waist-length", group="Long", dye="silver"),
    "SlickLong": dict(label="Swept back and long", group="Long", dye="white", skin="#f1d3b8"),
    "LooseMane": dict(label="Wild mane", group="Long", dye="red"),
    "LowTail": dict(label="Low ponytail", group="Tails", dye="chestnut"),
    "HighTail": dict(label="High ponytail", group="Tails", dye="red"),
    "SideTail": dict(label="Side ponytail", group="Tails", dye="blond"),
    "TwinTails": dict(label="Twin tails", group="Tails", dye="black"),
    "LowTwins": dict(label="Low twin tails", group="Tails", dye="ash", skin="#a87650"),
    "NapeTail": dict(label="Nape tail", group="Tails", dye="silver"),
    "HalfUp": dict(label="Half-up", group="Tails", dye="brown", skin="#f1d3b8"),
    "Topknot": dict(label="Topknot", group="Buns", dye="black"),
    "HalfKnot": dict(label="Half topknot", group="Buns", dye="chestnut"),
    "LowBun": dict(label="Low bun", group="Buns", dye="brown"),
    "MessyBun": dict(label="Messy bun", group="Buns", dye="blond"),
    "SpaceBuns": dict(label="Twin buns", group="Buns", dye="crimson"),
    "Chignon": dict(label="Netted chignon", group="Buns", dye="auburn"),
    "SingleBraid": dict(label="Single braid", group="Braids", dye="brown"),
    "TwinBraids": dict(label="Twin braids", group="Braids", dye="red", skin="#f1d3b8"),
    "SideBraid": dict(label="Braid over the shoulder", group="Braids", dye="blond"),
    "CrownBraid": dict(label="Crown braid", group="Braids", dye="chestnut"),
    "Raider": dict(label="Raider's braid", group="Braids", dye="blond"),
    "Shieldmaiden": dict(label="Shieldmaiden", group="Braids", dye="ash", skin="#f1d3b8"),
    "ElvenHalf": dict(label="Elven half braid", group="Braids", dye="white", skin="#f1d3b8"),
    "BoxBraids": dict(label="Box braids", group="Braids", dye="black", skin="#7c5233"),
    "BraidBob": dict(label="Braided bob", group="Braids", dye="black", skin="#4e321f"),
    "Cornrows": dict(label="Cornrows", group="Braids", dye="black", skin="#7c5233"),
    "CornrowTails": dict(label="Cornrows with tails", group="Braids", dye="black", skin="#4e321f"),
    "Afro": dict(label="Afro", group="Curls", dye="black", skin="#4e321f"),
    "ShortAfro": dict(label="Short natural", group="Curls", dye="black", skin="#7c5233"),
    "AfroPuffs": dict(label="Afro puffs", group="Curls", dye="black", skin="#7c5233"),
    "CurlyTop": dict(label="Curly top fade", group="Curls", dye="chestnut", skin="#a87650"),
    "CurlyCrop": dict(label="Curly crop", group="Curls", dye="auburn", skin="#e2b48f"),
    "CurlyBob": dict(label="Curly bob", group="Curls", dye="brown", skin="#7c5233"),
    "Ringlets": dict(label="Ringlets", group="Curls", dye="auburn", skin="#f1d3b8"),
    "LongCurls": dict(label="Long curls", group="Curls", dye="black", skin="#a87650"),
    "BantuKnots": dict(label="Bantu knots", group="Curls", dye="black", skin="#4e321f"),
    "ShortLocs": dict(label="Short locs", group="Locs", dye="black", skin="#7c5233"),
    "LongLocs": dict(label="Long locs", group="Locs", dye="brown", skin="#4e321f"),
    "LocTail": dict(label="Tied locs", group="Locs", dye="black", skin="#7c5233"),
    "LocFade": dict(label="Locs over a fade", group="Locs", dye="chestnut", skin="#a87650"),
    "Mohawk": dict(label="Mohawk", group="Warrior", dye="crimson"),
    "LibertySpikes": dict(label="Spiked crest", group="Warrior", dye="moss"),
    "WarHawk": dict(label="Long warhawk", group="Warrior", dye="black", skin="#a87650"),
    "HalfShaved": dict(label="Half shaved", group="Warrior", dye="silver", skin="#c79a6e"),
    "Chonmage": dict(label="Shaven-crown topknot", group="Warrior", dye="black", skin="#e2b48f"),
    "WarBraids": dict(label="War braids", group="Warrior", dye="red", skin="#e2b48f"),
    "DreadHawk": dict(label="Loc crest", group="Warrior", dye="black", skin="#4e321f"),
    "BeadedElder": dict(label="Elder's beaded locks", group="Warrior", dye="white", skin="#7c5233"),
    "Shaggy": dict(label="Over the eyes", group="Short", dye="ash", skin="#a87650"),
    "Feathered": dict(label="Feathered wings", group="Medium", dye="blond", skin="#e2b48f"),
    "SpikyLong": dict(label="Long wild spikes", group="Long", dye="black", skin="#e2b48f"),
    "LowTied": dict(label="Tied low and long", group="Tails", dye="black", skin="#f1d3b8"),
    "BubbleTail": dict(label="Banded ponytail", group="Tails", dye="raven", skin="#e2b48f"),
    "HighBraid": dict(label="High braided tail", group="Tails", dye="crimson", skin="#7c5233"),
    "CurlyTail": dict(label="Curly ponytail", group="Tails", dye="chestnut", skin="#7c5233"),
    "SideBun": dict(label="Side bun", group="Buns", dye="chestnut", skin="#4e321f"),
    "BunUndercut": dict(label="Undercut with a knot", group="Buns", dye="blond", skin="#c79a6e"),
    "DutchBraids": dict(label="Boxer braids", group="Braids", dye="blond", skin="#e2b48f"),
    "RowsLoose": dict(label="Side rows, loose top", group="Braids", dye="red", skin="#a87650"),
    "FroHawk": dict(label="Coiled crest", group="Curls", dye="black", skin="#a87650"),
    "DrillCurls": dict(label="Noble ringlets", group="Curls", dye="blond", skin="#f1d3b8"),
    "Twists": dict(label="Two-strand twists", group="Locs", dye="chestnut", skin="#4e321f"),
    "RatTail": dict(label="Prentice's lock", group="Cropped", dye="brown", skin="#e2b48f"),
    "Halo": dict(label="Seer's drape", group="Long", dye="silver", skin="#4e321f"),
    "DruidMane": dict(label="Hedge-witch's tangle", group="Warrior", dye="moss", skin="#c79a6e"),
}

for _module in (long_styles, tied_styles, short_styles, curl_styles):
    for _name, _fn in _module.LOOKS.items():
        STYLES[_name]["fn"] = _fn


def build(name: str) -> Hair:
    """The style at full detail, or with fewer rings along its locks until it fits the triangle budget."""
    detail = 1.0
    while True:
        hair = Hair(name, detail)
        STYLES[name]["fn"](hair)
        if hair.tris() <= MAX_TRIS or detail < .4:
            return hair
        detail -= .06
