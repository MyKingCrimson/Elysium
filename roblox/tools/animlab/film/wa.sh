cd /tmp/w/climb; L=/home/user/Elysium/roblox/tools/animlab/climb
python3 $L/wallpose.py /tmp/w/wa.json ${1:-none} $4; bash $L/pshot.sh /tmp/w/wa.json /tmp/w/wa.jpg ${2:-60,66,72,78,84,90,96,102} ${3:-25} 11 5 $5
