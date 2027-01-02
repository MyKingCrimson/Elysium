export PX=1900
PITCH=.55 bash grid.sh s1.png near 3.9 2.6 11 ShieldSun{1,2,3,4} ShieldTree{1,3} ShieldOchre{2,4} Helmet{1,2,3}
bash grid.sh s1b.png near 3.8 4.4 9 Sword{1,2,3} SpearBroken{1,2} Arrow1 ArrowGroup1 RedFlower1 WhiteFlower1
PITCH=.6 bash grid.sh s3.png near 13 10 6 BannerFallen{Sun1,Tree1,Ochre2,Tree2,Sun3,Ochre3}
bash grid.sh s3b.png near 15.5 7.5 5 Wagon{1,2,3,4} Wheel1
for l in near mid far;do python3 look.py l_$l.png $l 21 18.5 Gate1,Shrine1,StoneThrower2,BannerStandingTree1,Wagon1,StoneLantern1 .5 1900 >/dev/null 2>&1;done
python3 place.py lod 2>&1|tail -1
