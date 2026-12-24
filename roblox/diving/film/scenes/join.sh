cd /tmp/film
T="fontfile=fonts/Gelasio-Italic.ttf:fontcolor=0xE9E3D9:shadowcolor=black@.7:shadowx=1:shadowy=1:x=40"
ffmpeg -y -v error -framerate 24 -i out/S_%04d.jpg -framerate 24 -i out/D_%04d.jpg -framerate 24 -i out/P_%04d.jpg -framerate 24 -i out/H_%04d.jpg -filter_complex "\
[0]trim=end_frame=124,fade=in:0:10,drawtext=$T:y=40:fontsize=26:text='Swimming out from the ship',setpts=PTS-STARTPTS[a];\
[1]trim=start_frame=22,select='not(between(n,466,488))',setpts=N/24/TB,eq=gamma=1.16:enable='between(n,200,418)',drawtext=$T:y=40:fontsize=26:text='The Broken Jaeger':enable='between(n,40,170)',fade=in:0:8,fade=out:490:12[b];\
[2]trim=end_frame=196,setpts=PTS-STARTPTS,eq=gamma=1.12,fade=in:0:10,fade=out:186:10,drawtext=$T:y=40:fontsize=26:text='The Pearl Gardens at dusk'[p];\
[3]setpts=PTS-STARTPTS,eq=gamma=1.10,fade=in:0:14,fade=out:276:16,drawtext=$T:y=40:fontsize=26:text='The Toll Fleet, while Lotan still holds it'[c];\
[a][b][p][c]concat=n=4,drawtext=$T:y=h-40:fontsize=17:alpha=.7:textfile=cap.txt,format=yuv420p" -c:v libx264 -crf 21 -preset veryfast -movflags +faststart $1
