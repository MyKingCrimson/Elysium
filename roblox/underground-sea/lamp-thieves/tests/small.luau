-- the smaller hulls (plain boxes with a lantern post): the same three questions as seat, coil and reach
local Road=require("../LampThiefRoad")
Road.use({ Lamps={ Jaeger={stern={x=0,y=27,z=48}}, WhiteOak={stern={x=0,y=22.7,z=40}}, Longship={stern={x=0,y=9,z=30}}, Coaster={stern={x=0,y=6,z=11}} },
	LampPosts={ Jaeger={{6,-29},{7,-18},{8,-9},{8,-3},{6,3},{2.5,5},{0,3}}, Longship={{6,-22},{7,-14},{8,-6},{8.5,-1},{7,3},{3,5},{0,3}} } })
