cd /tmp/film
T="fontfile=fonts/Gelasio-Italic.ttf:fontcolor=0xE9E3D9:shadowcolor=black@.7:shadowx=1:shadowy=1:x=40"
ffmpeg -y -v error -framerate 24 -i out/S_%04d.jpg -framerate 24 -i out/D_%04d.jpg -framerate 24 -i out/H_%04d.jpg -filter_complex "\
[0]trim=end_frame=124,fade=in:0:10,drawtext=$T:y=40:fontsize=26:text='Swimming out from the ship',setpts=PTS-STARTPTS[a];\
[1]eq=gamma=1.22:enable='between(n,366,408)',drawtext=$T:y=40:fontsize=26:text='The Broken Jaeger':enable='between(n,60,200)',fade=out:532:15,setpts=PTS-STARTPTS[b];\
[2]fade=in:0:14,fade=out:238:16,drawtext=$T:y=40:fontsize=26:text='The Toll Fleet, while Lotan still holds it',setpts=PTS-STARTPTS[c];\
[a][b][c]concat=n=3,drawtext=$T:y=h-40:fontsize=17:alpha=.7:textfile=cap.txt,format=yuv420p" -c:v libx264 -crf 21 -preset veryfast -movflags +faststart $1
