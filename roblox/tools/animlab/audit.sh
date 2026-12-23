#!/bin/bash
# audit.sh LUAU SRC_ROOT OUT.tsv [GRADE]: the attack audit, one process per weapon
here=$(cd "$(dirname "$0")"; pwd); d=$(mktemp -d)
printf '%s\n' Dagger Karambit Sword Rapier Longsword Katana Sabre Gladius Greatsword Spear Qiang Hoplite Bo Greataxe Battleaxe VikingAxe Mace Kali TwinBlades Twinsun Moonglaive Fists | xargs -P $(nproc) -I{} sh -c "python3 $here/run.py $1 $2 audit.luau {} ${4:-1} > $d/{}.tsv"
cat $d/*.tsv > $3
