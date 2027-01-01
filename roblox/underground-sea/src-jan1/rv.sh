W=$1; shift
cd /tmp/r2; python3 bview.py w$W "$@" > /tmp/r2/log_$1.txt 2>&1; grep -A6 -i "error\|Trace" /tmp/r2/log_$1.txt
