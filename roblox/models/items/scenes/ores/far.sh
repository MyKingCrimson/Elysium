# far.sh light stage "ores" : panels f/<light><stage>_<ore>.png, four at a time
cd /tmp/ck2; mkdir -p f; for n in $3; do echo $n; done | xargs -P 4 -L 1 sh -c 'timeout 200 python3 far.py f/$0$1_$2.png $1 $0 $2 >f/$2.log 2>&1 || echo FAIL $2' $1 $2
