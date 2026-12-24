#!/bin/bash
# Draft renders of the given styles (all by default), four at a time.
cd "$(dirname "$0")"; PY=${PY:-/tmp/bv/bin/python}
N=${*:-$($PY -c "import styles;print(*styles.STYLES)")}
echo $N | tr ' ' '\n' | xargs -P4 -n 6 env HAIR_SAMPLES=${HAIR_SAMPLES:-8} HAIR_SIZE=${HAIR_SIZE:-220} $PY render.py ${OUT:-/tmp/hair} 2>&1 | grep -E "RENDERED|Error|line [0-9]+"
