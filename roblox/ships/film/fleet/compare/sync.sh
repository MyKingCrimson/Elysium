cd /home/user/Elysium/roblox/ships
cp film/fleet/*.js film/night/{crew,shots}.js ~/w/film/; cp film/fleet/washrun.luau film/fleet/splash.luau film/night/ride.luau ~/w/
cp film/whirl/ShipSplash.lua ~/w/ships/ShipSplash.luau; for f in *.lua; do cp $f ~/w/ships/${f%.lua}.luau; done
