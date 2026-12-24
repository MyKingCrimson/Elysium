cd /tmp/film
T="fontfile=fonts/Gelasio-Italic.ttf:fontcolor=0xE9E3D9:shadowcolor=black@.7:shadowx=1:shadowy=1:x=40"
ffmpeg -y -v error -framerate 24 -start_number 22 -i out/D_%04d.jpg -framerate 24 -i out/P_%04d.jpg -framerate 24 -i out/H_%04d.jpg -filter_complex "\
[0]select='between(n+22,25,389)+between(n+22,408,451)+between(n+22,474,540)',setpts=N/24/TB,eq=gamma=1.16:enable='between(n,175,244)+between(n,365,408)',eq=gamma=1.34:enable='between(n,245,364)',drawtext=$T:y=40:fontsize=26:text='The Broken Jaeger':enable='between(n,12,130)',fade=in:0:12,fade=out:461:14[b];\
[1]setpts=PTS-STARTPTS,trim=end_frame=236,eq=gamma=1.14,fade=in:0:10,fade=out:224:12,drawtext=$T:y=40:fontsize=26:text='The Pearl Gardens at dusk'[p];\
[2]setpts=PTS-STARTPTS,eq=gamma=1.10,fade=in:0:14,fade=out:273:16,drawtext=$T:y=40:fontsize=26:text='The Toll Fleet, while Lotan still holds it'[c];\
[b][p][c]concat=n=3,drawtext=$T:y=h-40:fontsize=17:alpha=.7:textfile=cap.txt,format=yuv420p" -c:v libx264 -crf 21 -preset veryfast -movflags +faststart $1
