# source me: a file server for this command only
python3 -m http.server 8123 --bind 127.0.0.1 --directory $HOME/w/film >/dev/null 2>&1 & SRV=$!
trap 'kill $SRV 2>/dev/null' EXIT
sleep 0.6
