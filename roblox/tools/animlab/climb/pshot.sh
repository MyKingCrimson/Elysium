# pshot.sh JSON OUT stills az [dist] [el]
cd /home/user/Elysium/roblox/tools/animlab; export THREE_DIR=/tmp/w/three/node_modules/three MODELS=/tmp/w/models.json NODE_PATH=/opt/node22/lib/node_modules
node render.cjs $2 "{\"files\":[\"$1\"],\"w\":480,\"h\":480,\"behind\":$4,\"at\":${7:-0},\"dist\":${5:-12},\"el\":${6:-8},\"rise\":1,\"ty\":3.2,\"stills\":[$3],\"cols\":4}"
