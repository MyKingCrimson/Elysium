# the ship's hired hands, in the game's own bodies and clothes: run inside road_people.py
CAST={
'ShWright':(DW,'#c58f6c',W,'#6e655c',('SlickBack','ash'),'ShipwrightRig#ffffff+LeatherBreeches#a08c74',None,'OnePlait',[]),
'ShCaller':(H,'#d8a07c',W,'#a8a094',('SidePart','ash'),'StormwallOilskin#ffffff+ClothTrousers#5a5348',None,'Full',[]),
'ShMender':(H,'#8a5c3e',W,'#6e655c',('Balding','snow'),'TownLinenShirt#c9b993+DeckSlops#ffffff',None,'Boxed',[]),
'ShAesir':(AE,'#d8b898','#4a4038','#b8863c',('LowTied','blond'),'DeckhandStripes#ffffff+ClothTrousers#5a5348','Aesir','Full',[]),
'ShWoman':((.98,1.02,1.,1.),'#5a3a26',W,'#1a1412',('SlickBack','black'),'TownWoolShirt#4e6a78+ClothTrousers#6e6252',None,None,[]),
'ShMate':((1.03,1.,1.,1.),'#e2b48f',W,'#4f3220',('LowTied','brown'),'CaptainsCoat#ffffff+LeatherBreeches#6a5848',None,None,[]),
'ShScarf':((1.,1.02,1.02,1.),'#a87650',W,'#4f3220',('LowBun','brown'),'TownLinenShirt#9fb0a8+DeckSlops#ffffff',None,None,[]),
'ShFisher':(H,'#7c5233',W,'#2a2420',('Crew','black'),'JumperShirt#ffffff+JumperLegs#ffffff',None,'Boxed',[]),
'ShOrc':(ORC,'#8a9668','#efe4cc','#2a2a1c',('NapeTail','black'),'LinenShirt#c8b48c+SmockLegs#d8ccb4','Orc',None,[]),
'ShTief':((1.,.98,.98,1.),'#8f6474','#5e4e52','#2a1c1c',('Pixie','auburn'),'NoNameWaistcoat#ffffff+DeckSlops#a89a84','Tiefling',None,[])}
CG={'ShWright':['NpcPaverBelt:LowerTorso'],'ShCaller':['NpcAuSweepCap:Head'],'ShMender':[],'ShAesir':['NpcFisherCap:Head'],'ShWoman':['NpcFisherBelt:LowerTorso'],'ShMate':[],'ShScarf':['NpcSefaScarf:Head'],'ShFisher':['NpcFisherBelt:LowerTorso'],'ShOrc':['NpcPaverBelt:LowerTorso'],'ShTief':[]}
C|=CAST; GEAR|={k:[tuple(x.split(':')) for x in v]+[('NpcShoe','Foot')] for k,v in CG.items()}; RP.DEFAULTS['ShOrc']={'Tusks':'Tusks_Lip'}
POSE|={k:{} for k in CAST}
