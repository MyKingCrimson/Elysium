# Hunting

Follow three signs, stalk the animal, loose the hunting bow, cut the seam, see the count. Rules and numbers: `shared/HuntConfig.lua`. Registry: `../SYSTEMS.md`, "Hunting".

    python3 roblox/hunting/build_install.py --dry <folder with the live scripts> --out <folder>   # does every patch still fit?
    LUAU=<luau> python3 roblox/hunting/tests/run.py rules        # the rules and the experience curve
    LUAU=<luau> python3 roblox/hunting/tests/run.py server <out folder> <live folder>   # whole hunts through the patched scripts
    LUAU=<luau> python3 roblox/hunting/tests/run.py syntax
    python3 roblox/hunting/build_install.py                     # writes install/install_hunt.lua and install/undo_hunt.lua

Before an install: read the live scripts out of the place again and run the dry run, other threads change HuntingService, SkillService, GameServer and AdminServer too. No uploads are needed.

Not checked outside Studio: bow in the hand, place of the ring, sounds, phone, gamepad, two players, frame rate, memory and network.
