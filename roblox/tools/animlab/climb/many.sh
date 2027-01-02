# many.sh old|new  N
cd /tmp/w; python3 climb/patch.py; cp /home/user/Elysium/roblox/src/shared/WallScale.lua climb/WS.lua
while read n x z r w; do
 [ $1 = old ] && A="p1/StarterPlayer.StarterPlayerScripts.ParkourClient.lua p1/ReplicatedStorage.Parkour.lua" || A="climb/PC2.lua climb/PK2.lua climb/WS.lua"
 (timeout 500 python3 climb.py $n$1 $x $z $r $A n=$2 $w ${3:-} > climb/out_$n.$1 2>&1; echo "$n: $(grep 'by height' climb/out_$n.$1)") &
 while [ $(jobs -r | wc -l) -ge 4 ]; do sleep .2; done
done <<S
harbour -5800 2050 220 water=66
roofs -6840 1327 160 water=40
wineriver -5851 3004 200 water=40
hearthholm -6006 3998 200 water=40
aurumvale -3698 -326 200 water=40
kairos 12206 7854 200 water=40
astorre -5394 -7122 200 water=40
stormwall -17027 -4994 200 water=40
fishing 661 -2956 200 water=-5
sirens 4317 -3860 200 water=20
elven 81 2585 150 water=0
timber -7637 -5060 180 water=0
coil 12900 -600 200 water=-2999 deep=1
falls 5900 -1000 250 water=-2999 deep=1
halfway 1050 -2600 200 water=-2999 deep=1
longwall 9604 3760 220 water=-2999 deep=1
spine -8459 1427 220 water=-2999 deep=1
S
wait
