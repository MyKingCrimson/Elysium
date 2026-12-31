# steps.sh samples px "ores" moments
cd /tmp/ck2; mkdir -p st; for n in $3; do for m in $4; do echo "$n $m"; done; done | xargs -P 4 -L 1 sh -c 'timeout 200 python3 step.py st/$2_$3.png $0 $1 $2 $3 >st/$2_$3.log 2>&1 || echo FAIL $2 $3' $1 $2
