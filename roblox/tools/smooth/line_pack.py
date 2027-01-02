import hashlib,json,shutil,re
I='/tmp/in/N/'; B='/tmp/blobs/'
# n, source, name, commit, kind(install / mode / asis)
L=[
('1-01','lev9','install_leviathans','PR 72 4b600a6e','planned'),('1-02','levm9','install_leviathan_moves','PR 72 4b600a6e',''),
('1-03',B+'shaqum','install_leviathan_living_shaqum','PR 72 4b600a6e',''),('1-04',B+'kishar','install_leviathan_living_kishar','PR 72 4b600a6e',''),
('1-05',B+'nuru','install_leviathan_living_nuru','PR 72 4b600a6e',''),('1-06',B+'labbu','install_leviathan_living_labbu','PR 72 4b600a6e',''),
('1-07','us14','14_library_winch','PR 79 7534f0b6',''),('1-08','us15','15_cliff_and_ground','PR 79 7534f0b6',''),('1-09','us16','16_winch_hall','PR 79 7534f0b6',''),('1-10','us17','17_check_winch','PR 79 7534f0b6',''),('1-11','roof8','18_living_roof','PR 79 7534f0b6',''),
('1-12','sea9','update_sea_playtest','PR 71 2271db60',''),('1-13','dwater','install_diving_water','PR 74 7e62b23a',''),('1-14','ash','install_ashroof','PR 69 575e14f6',''),
('1-15',B+'divepics','studio_pictures','PR 74, ids filled in',''),('1-16',B+'mouth.lua','install_mouth_edge','sea/mouth-edge, Jan 2','mode'),('1-17',B+'mouth_bed_src.lua','install_mouth_bed','sea/mouth-edge, Jan 2, c8f48cd7','mode'),('1-18',B+'one_vault.lua','19_one_vault','PR 79 e25135e4',''),('1-19',B+'rim_src.lua','20_rim_and_arch','PR 79 32db6048',''),('1-20',B+'mirtri_src.lua','install_mirror_and_triangles','sea/mirror-and-triangles, 201a6e77','mode'),('1-21',B+'lamp_path.lua','21_lamp_path','PR 79 19460ae5',''),('1-22',B+'murk.lua','install_mouth_murk','sea/mouth-murk, Jan 2, 1608cd23','mode'),('1-23',B+'ceil3_line.lua','picture_living_ceiling','World, Jan 2, 9cd5f0c3','mode-build'),('1-24',B+'anew.lua','install_draw_anew','sea/draw-anew, Jan 2, dfda897f','mode'),('1-25',B+'steady_swim.lua','install_steady_swimming','diving/steady-swimming, Jan 2','mode'),('1-26',B+'no_flash.lua','install_no_flash','sea/no-flash, Jan 2, a118d5bc','mode'),('1-27',B+'foam.lua','install_foam_cheaper','sea/foam-cheaper, Jan 2, 677094eb','mode'),
('2-01','weapons7','install_weapon_styles','PR 53 25c102c4','mode'),('2-02','wcamp3','install_weapons_and_camp','PR 54 19197d06','mode'),('2-03','wounds','install_limb_wounds','PR 51 cae9766f','mode'),
('2-04','card_deeds8','install_card_deeds','PR 81 2b0820cc',''),('2-05','gear8','install_gear','PR 81 91ea3662',''),('2-06','cook10','install_cook','PR 81 b7fa41fe',''),
('2-07','sty3','install_weapon_styles_2','PR 53 dfbb00c5','mode'),('2-08','soft','install_weapon_styles_softer','PR 53 622d14f3','mode'),('2-09','strikes7','install_strike_schools','PR 55 d5c399e9',''),
('2-10','low5','install_low_stances','PR 85 a766f4a0',''),('2-11','crouch8','install_crouch_walk','PR 75 2421dcf2','mode'),
('2-12',B+'strikeids_real.lua','strike_picture_ids','PR 55, ids to fill in',''),('2-13',B+'resting_src.lua','install_resting_sword','PR 53 c082f667','mode'),('2-14',B+'close_src.lua','install_close_blows','PR 53 6ce573f0','mode'),
('3-01','people','install_town_people','PR 49 a11eda9e',''),('3-02','crews','install_ship_crews','PR 70 d0d45052',''),
('3-03',B+'great','2_setup_great_ships','PR 70','mode-build'),('3-04',B+'partsset','1_setup_ship_parts','PR 70','mode-build'),
('3-05','parts9','install_ship_parts','PR 70 5ddef433','mode'),('3-06','shipw3','install_ship_water','PR 70 5204d133','mode'),('3-07','rigging9','install_rigging','PR 75 3551f29b','mode'),('3-08',B+'rw4_src.lua','install_ship_rework','PR 70 2cc363e4','mode'),
('3-09',B+'li_src.lua','install_ship_lighter','PR 70 2c376c85','mode'),
('4-01',B+'abod','install_amaria_bodies','PR 73 04ab7072',''),('4-02','amaria2b','install_amaria','PR 73 04ab7072',''),('4-03','amaria3b','install_amaria_life','PR 73 04ab7072',''),('4-04',B+'asigns','install_amaria_signs','PR 73 04ab7072',''),
('4-05','wolves','install_werewolves','PR 57 95816974, hair id and BodyTag in',''),('4-06',B+'corner','install_kobold_corner','PR 73 a0532b73',''),('4-07','k_kobold_home','install_kobold_home','PR 73 a0532b73',''),
('4-08',B+'dbody','install_drake_body','project file, tolerance 0.06',''),('4-09','k_drake','install_drake','PR 73 a0532b73',''),('4-10','boulder9','install_boulder_living','PR 73 a0532b73',''),
('4-11',B+'hunt_animals.lua','install_hunt_animals','PR 83, Jan 2, bf558a88',''),('4-12','cover2','1-install-cover-and-trail','8c56fe19',''),('4-13','hunt9','install_hunt','PR 83 a9008bad',''),
('4-14','oil','install_oilfire','PR 69 020e5304',''),('4-15','horse','horse-movement-install','project file',''),
('4-17',B+'creup.lua','install_creature_update_2','PR 54 eb81a9d9','check'),('4-18',B+'skin.lua','install_creatures_skin','PR 54',''),('4-19',B+'creup.lua','install_creature_update_2','PR 54 eb81a9d9','install'),
('4-20',B+'mesh_room.lua','install_mesh_room','PR 77','mode'),('4-21',B+'drakepics.lua','repair_drake_pictures','PR 73 6cf73c7d',''),('4-22',B+'skyedge_src.lua','install_town_sky_edge','sky-town-edge, Jan 2','mode'),('4-23',B+'crep_src.lua','install_creature_repairs','PR 54 35dd5273','mode'),
('4-24',B+'pic_sirens_end.lua','picture_sirens_end','World, Jan 2','mode-build'),('4-25',B+'pic_wine_terraces.lua','picture_wine_terraces','World, Jan 2','mode-build'),('4-26',B+'pic_wine_mouth.lua','picture_wine_mouth','World, Jan 2','mode-build'),('4-27',B+'pic_aurumvale.lua','picture_aurumvale','World, Jan 2','mode-build'),('4-28',B+'eyel_src.lua','install_elder_eye_lights','PR 54, Jan 2','mode'),('4-29',B+'soft_src.lua','install_elder_soft_lights','PR 54 0bd4e2e4','mode'),('4-30',B+'vinewood_line.lua','picture_vine_wood','World, Jan 2, fb086082','mode-build'),('4-31',B+'wine3_line.lua','picture_wine_terraces_2','World, Jan 2, 58a1d2f3','mode-build'),
('4-32',B+'arrive_wood.lua','arrive_in_the_wood','World, Jan 2, 55368bc4','mode-build'),('4-33',B+'flicker.lua','install_flicker','PR 77, Jan 2','mode'),('4-34',B+'flicker_2.lua','install_flicker_2','PR 77, Jan 2','mode'),('4-35',B+'travel_line.lua','install_travel_spots','World, Jan 2, 9ed7e437','mode-build'),('4-36',B+'cave_doors.lua','install_cave_doors','PR 78 a4de045e','mode'),('4-37',B+'water_stays.lua','install_ship_water_stays','Master 3, Jan 2, path of DiveScene put right','mode'),('4-38',B+'first_word.lua','install_first_word','PR 53 56422f4b','mode'),('4-39',B+'opener.lua','install_faster_opener','PR 53 219a2c50','mode'),('4-40',B+'ready_react.lua','install_ready_reactions','PR 53 4afe7e20','mode'),('4-42',B+'cave_doors_2.lua','install_cave_doors_2','PR 78 2370fbe6','mode'),('4-43',B+'harbours_check.lua','install_ship_harbours','PR 70 4ce76ee7','mode'),('4-44',B+'true_ground.lua','install_true_ground','Master 3, Jan 2, 68acc549','mode'),('4-45',B+'channel.lua','install_channel_ground','Master 3, Jan 2, 8bf5c428','mode'),('4-46',B+'vgates.lua','vessina_gates','World, Jan 2, f66ae49e','mode-build'),('4-47',B+'city_steps.lua','install_city_in_steps','PR 77, Jan 2','mode'),('4-41',B+'grass_flash2.lua','install_grass_flash2','grass thread, Jan 2, 3a28f4f9',''),('4-51',B+'recoil.lua','install_recoil','PR 53, 428d1b70, one place refitted over 4-13','mode'),('3-12',B+'landings.lua','install_ship_landings','PR 70, 3076c9aa','mode'),('3-13',B+'ship_down.lua','install_ship_down','PR 70, 464ba6bc','mode'),('4-48',B+'open_sea.lua','install_diving_open_sea','PR 74, 98ce2165, fitted over 4-43',''),('4-55',B+'clams.lua','install_clams_and_shards','PR 74, Jan 2, e3d98c33','mode'),('4-61',B+'heaps.lua','install_sand_heaps','PR 74, Jan 2, 576d7f70','mode'),('4-49',B+'grass_look.lua','install_grass_look','grass thread, Jan 2, d9cbbd47',''),('4-52',B+'plant_layer.lua','install_plant_layer','grass thread, Jan 2, 3fcfff00',''),('4-57',B+'elven_shapes.lua','elven_shapes','World, Jan 2, c6787e07','mode-place'),('4-58',B+'elven_wood.lua','elven_wood','World, Jan 2, version 2, 607395bd','mode-build'),('4-59',B+'wood_air.lua','wood_air','style thread, Jan 2, b1f85a09','mode-build'),('4-60',B+'run_jump.lua','install_run_and_jump','PR 53, Jan 2, 1b2c2169','mode'),('4-53',B+'alchemy.lua','install_alchemy_plants','3D models a4712987 + two lines',''),('4-54',B+'geode.lua','install_amethyst_mouth','PR 78, Jan 2, 79c82f2a + the newer GeodeGlow','mode'),('4-56',B+'three_repairs.lua','wharf_hut_stones','World, Jan 2, 30b3c1a3 without the fields','mode-build'),('4-62',B+'diamond.lua','install_diamond_cave','mines, Jan 2','mode'),('4-63',B+'sapphire.lua','install_sapphire_mouth','mines, Jan 2','mode'),('4-64',B+'fields.lua','install_vessina_fields','World + smoothness, Jan 2','mode-build'),('4-50',B+'vgates_small.lua','vessina_gates_small','World, Jan 2, 2fe38e5b','mode-build'),
]
M=[]
def put(fn,d):
    open('/tmp/pack/'+fn,'wb').write(d)
    return dict(file=fn,bytes=len(d),md5=hashlib.md5(d).hexdigest())
for n,src,name,c,kind in L:
    d=open(src if src[0]=='/' else I+src+'.lua','rb').read()
    e=dict(step=n,name=name,commit=c,source_bytes=len(d),source_md5=hashlib.md5(d).hexdigest(),runs=[])
    if kind.startswith('mode'):
        k=b'local MODE = "check"'; assert d.count(b'\n'+k)+d.startswith(k)==1,(name,d.count(k))
        real=b'place' if 'place' in kind else b'build' if 'build' in kind else b'install'
        e['runs']=[put(f'{n}a_{name}.check.lua',d),put(f'{n}b_{name}.{real.decode()}.lua',d.replace(k,b'local MODE = "'+real+b'"',1))]
    elif kind in('check','install'):
        k=b'local MODE = "check"'; assert d.count(k)==1
        e['runs']=[put(f'{n}_{name}.{kind}.lua',d.replace(k,b'local MODE = "'+kind.encode()+b'"'))]
    elif kind=='planned':
        k=b'-- 2. back up what will change'; assert d.count(k)==1
        e['runs']=[put(f'{n}_{name}.lua',d.replace(k,b'planned = {}',1))]
    else: e['runs']=[put(f'{n}_{name}.lua',d)]
    M.append(e)
json.dump(M,open('/tmp/pack/manifest.json','w'),indent=1)
print(len(M),sum(len(e['runs']) for e in M))

put('4-11c_check_hunt_pictures.lua',open(B+'check_hunt_pictures.lua','rb').read()) # looks only
put('4-38c_check_first_word.lua',open(B+'check_first_word.lua','rb').read()) # looks only
put('4-39c_check_answer_server.lua',open(B+'check_answer_server.lua','rb').read()) # looks only
put('4-39c_check_answer_client.lua',open(B+'check_answer_client.lua','rb').read()) # looks only
put('4-41a_check_grass_flash2.lua',open('/mnt/project-files/grass-carpet/repair-2jan/flash/0-check-grass-flash2.lua','rb').read())
put('4-41u_undo_grass_flash2.lua',open('/mnt/project-files/grass-carpet/repair-2jan/flash/2-undo-grass-flash2.lua','rb').read())
put('4-49a_check_grass_look.lua',open('/mnt/project-files/grass-carpet/repair-2jan/look/0-check-grass-look.lua','rb').read())
put('4-49u_undo_grass_look.lua',open('/mnt/project-files/grass-carpet/repair-2jan/look/2-undo-grass-look.lua','rb').read())
_g=open('/tmp/blobs/geode.lua','rb').read(); assert _g.count(b'local MODE = "check"\n')==1
put('4-54u_undo_amethyst_mouth.lua',_g.replace(b'local MODE = "check"\n',b'local MODE = "undo"\n'))
put('4-53a_check_alchemy_plants.lua',open('/tmp/blobs/alchemy_check.lua','rb').read())
put('4-53u_undo_alchemy_plants.lua',open('/mnt/project-files/alchemy/models-v3/install/2-undo-alchemy-plants.lua','rb').read())
put('4-52a_check_plant_layer.lua',open('/mnt/project-files/grass-carpet/plant-layer/install/0-check-plant-layer.lua','rb').read())
put('4-52u_undo_plant_layer.lua',open('/mnt/project-files/grass-carpet/plant-layer/install/2-undo-plant-layer.lua','rb').read())
put('3-12u_undo_ship_landings.lua',open('/mnt/project-files/ships/rework/undo_ship_landings.lua','rb').read())
put('3-13u_undo_ship_down.lua',open(B+'ship_down_undo.lua','rb').read())
_c=open(B+'clams.lua','rb').read()
put('4-55u_undo_clams_and_shards.lua',_c.replace(b'local MODE = "check"',b'local MODE = "undo"',1))
_t=open(B+'three_repairs.lua','rb').read()
put('4-56u_undo_wharf_hut_stones.lua',_t.replace(b'local MODE = "check"',b'local MODE = "undo"',1))
for _n,_f in(('4-57u_undo_elven_shapes','elven_shapes'),('4-58u_undo_elven_wood','elven_wood'),('4-59u_undo_wood_air','wood_air'),('4-60u_undo_run_and_jump','run_jump'),('4-61u_undo_sand_heaps','heaps'),('4-62u_undo_diamond_cave','diamond'),('4-63u_undo_sapphire_mouth','sapphire'),('4-64u_undo_vessina_fields','fields')):
    put(_n+'.lua',open(B+_f+'.lua','rb').read().replace(b'local MODE = "check"',b'local MODE = "undo"',1))
put('C-1_same_texts.lua',open('/home/user/Elysium/roblox/tools/smooth/same-texts/C-1_same_texts.lua','rb').read())
put('S-1_old_versions.lua',open('/home/user/Elysium/roblox/tools/smooth/old-versions/S-1_old_versions.lua','rb').read())
put('M-2_memory.lua',open('/home/user/Elysium/roblox/tools/smooth/flicker/5_memory.lua','rb').read()) # looks only
put('4-43u_undo_ship_harbours.lua',open(B+'harbours_undo.lua','rb').read())
