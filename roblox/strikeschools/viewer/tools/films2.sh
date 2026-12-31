#!/bin/bash
# films2.sh dir school... on the new greatsword chain
d=$1; shift; mkdir -p $d; A="--look heavy --weapon GreatswordChain"
for s in "$@"; do
 (bash /tmp/part_snap.sh $s $s 0.75 2.9 $A; bash /tmp/part_snap.sh ${s}b $s 2.9 4.9 $A) &
 (bash /tmp/part_snap.sh ${s}v $s 0.9 4.3 $A --cam side; bash /tmp/part_snap.sh ${s}n $s 2.5 4.5 $A --night) & wait
 bash /tmp/film.sh $d/$s.mp4 $s "${s^}, new greatsword movements"
done; echo FILMS DONE
