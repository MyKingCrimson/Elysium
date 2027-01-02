j=/tmp/mv; mkdir -p /tmp/fv$2; cd /tmp/fv$2; rm -rf *; T="drawtext=x=24:y=24:fontsize=26:fontcolor=white:shadowcolor=black:shadowx=2:shadowy=2:text"
rm -rf $j/fa$2; mkdir -p $j/fa$2; k=0; for f in $j/$2/*.jpg $j/$2b/*.jpg; do ln -s $f $j/fa$2/$(printf %04d $k).jpg; k=$((k+1)); done
E="-c:v libx264 -crf 19 -preset veryfast -pix_fmt yuv420p -r 60 -y -loglevel error"
ffmpeg -framerate 60 -i $j/fa$2/%04d.jpg -vf "$T='$3, full speed'" $E a.mp4 &
ffmpeg -framerate 20 -i $j/fa$2/%04d.jpg -vf "crop=832:468:224:110,scale=1280:720:flags=lanczos,$T='One third speed, closer'" $E b.mp4 &
ffmpeg -framerate 30 -i $j/$2v/%04d.jpg -vf "$T='Half speed, from the side'" $E c.mp4 &
ffmpeg -framerate 60 -i $j/$2n/%04d.jpg -vf "$T='Night, full speed'" $E d.mp4 & wait
printf "file '%s'\n" a.mp4 b.mp4 c.mp4 d.mp4 > l; ffmpeg -loglevel error -y -f concat -i l -c copy $1
