# grid.sh out lod spacing height perrow names...
o=$1;l=$2;s=$3;h=$4;n=$5;shift 5;i=0;F=()
while [ $# -gt 0 ];do r=$(echo "${@:1:$n}"|tr ' ' ',');shift $(( $#<n?$#:n ));python3 look.py g$i.png $l $s $h $r ${YAW:-.5} ${PX:-1500} >/dev/null 2>&1;F+=(g$i.png);i=$((i+1));done
python3 - $o "${F[@]}" <<'P'
import sys;from PIL import Image
I=[Image.open(f).convert('RGB') for f in sys.argv[2:]];W=max(i.width for i in I);S=Image.new('RGB',(W,sum(i.height+4 for i in I)));y=0
for i in I:S.paste(i,(0,y));y+=i.height+4
S.save(sys.argv[1],quality=90)
P
