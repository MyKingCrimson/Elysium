D=/mnt/project-files/smooth/flicker
{ echo 'return {'; for f in 1_server 2_client 3_read; do echo "[====["; cat $D/$f.lua; echo "]====],"; done; echo '}'; } > flick_src.luau
