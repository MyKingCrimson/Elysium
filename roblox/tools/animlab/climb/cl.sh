cd /tmp/w; timeout 280 python3 climb.py "$@" 2>&1 | tail -45 | cut -c1-420
