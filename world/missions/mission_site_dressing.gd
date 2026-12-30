extends RefCounted
## Deterministic native stage architecture. No mission RNG draw, no
## extra spawn or objective. Supply post is the first authored location.
const ROOT:="res://assets/missions/sites/"
const SUPPLY_PARTS:=[
	{"role":"shelter","art":"compound_logistics_hall.svg","at":Vector2(85,-179),"width":228.,"foot":Vector2(156,80),"anchor":.72,"shadow_kind":"hut"},
	{"role":"stores","art":"supply_crate_rack.svg","at":Vector2(-164,-12),"width":92.,"foot":Vector2(70,36),"anchor":.75,"shadow_kind":"samples"},
	{"role":"water","art":"supply_water_rack.svg","at":Vector2(72,145),"width":86.,"foot":Vector2(67,36),"anchor":.76,"shadow_kind":"samples"},
	{"role":"sign","art":"supply_sign.svg","at":Vector2(-109,137),"width":43.,"foot":Vector2(10,9),"anchor":.88,"shadow_kind":"flag"}
]
const OUTPOST_PARTS:=[
	{"role":"lean_to","art":"compound_supply_office.svg","at":Vector2(-195,174),"width":165.,"foot":Vector2(113,64),"anchor":.72,"shadow_kind":"hut"},
	{"role":"sandbags_north","art":"site_sandbags.svg","at":Vector2(-95,-155),"width":106.,"foot":Vector2(79,26),"anchor":.76,"shadow_kind":"sandbags"},
	{"role":"sandbags_east","art":"site_sandbags.svg","at":Vector2(182,45),"width":106.,"foot":Vector2(79,26),"anchor":.76,"shadow_kind":"sandbags","flip_h":true}
]
const CAPTURE_PARTS:=[
	{"role":"journal_kiosk","art":"capture_signal_hall.svg","at":Vector2(-208,-116),"width":200.,"foot":Vector2(136,70),"anchor":.80,"shadow_kind":"hut"},
	{"role":"banner_store","art":"capture_textile_bay.svg","at":Vector2(185,126),"width":158.,"foot":Vector2(107,58),"anchor":.79,"shadow_kind":"hut"},
	{"role":"signal_platform","art":"capture_watch.svg","at":Vector2(132,-183),"width":106.,"foot":Vector2(67,50),"anchor":.86,"shadow_kind":"hut"},
	{"role":"sandbags_post","art":"site_sandbags.svg","at":Vector2(-91,157),"width":88.,"foot":Vector2(63,24),"anchor":.76,"shadow_kind":"sandbags"},
	{"role":"sandbags_signal","art":"site_sandbags.svg","at":Vector2(186,-25),"width":82.,"foot":Vector2(59,24),"anchor":.76,"shadow_kind":"sandbags","flip_h":true}
]
const ARCHIVE_PARTS:=[
	{"role":"archive_hall","art":"archive_registry_hall.svg","at":Vector2(-35,-206),"width":222.,"foot":Vector2(151,79),"anchor":.73,"shadow_kind":"hut"},
	{"role":"journal_chest","art":"archive_receiving_porch.svg","at":Vector2(-192,145),"width":166.,"foot":Vector2(111,58),"anchor":.79,"shadow_kind":"hut"},
	{"role":"map_record","art":"archive_map_table.svg","at":Vector2(-176,-25),"width":83.,"foot":Vector2(66,33),"anchor":.79,"shadow_kind":"samples"},
	{"role":"file_record","art":"archive_file_rack.svg","at":Vector2(178,-37),"width":74.,"foot":Vector2(53,34),"anchor":.82,"shadow_kind":"samples"},
	{"role":"cabinet_record","art":"archive_record_cabinet.svg","at":Vector2(98,171),"width":75.,"foot":Vector2(57,32),"anchor":.80,"shadow_kind":"samples"},
	{"role":"archive_bags","art":"site_sandbags.svg","at":Vector2(174,100),"width":86.,"foot":Vector2(62,24),"anchor":.76,"shadow_kind":"sandbags"}
]
const RESCUE_PARTS:=[
	{"role":"rescue_intake","art":"rescue_registration_hall.svg","at":Vector2(-197,-128),"width":200.,"foot":Vector2(137,73),"anchor":.80,"shadow_kind":"hut"},
	{"role":"rescue_route","art":"rescue_route_board.svg","at":Vector2(154,-94),"width":72.,"foot":Vector2(46,27),"anchor":.82,"shadow_kind":"samples"},
	{"role":"rescue_keys","art":"rescue_key_cabinet.svg","at":Vector2(154,108),"width":65.,"foot":Vector2(47,30),"anchor":.81,"shadow_kind":"samples"},
	{"role":"rescue_rest","art":"rescue_recovery_hall.svg","at":Vector2(-168,193),"width":208.,"foot":Vector2(142,75),"anchor":.80,"shadow_kind":"hut"},
	{"role":"rescue_bags","art":"site_sandbags.svg","at":Vector2(15,-184),"width":85.,"foot":Vector2(61,24),"anchor":.76,"shadow_kind":"sandbags"}
]
const RADIO_PARTS:=[
	{"role":"radio_power","art":"radio_power_bay.svg","at":Vector2(-188,120),"width":170.,"foot":Vector2(115,63),"anchor":.80,"shadow_kind":"hut"},
	{"role":"radio_record","art":"radio_operations_room.svg","at":Vector2(185,126),"width":214.,"foot":Vector2(146,77),"anchor":.80,"shadow_kind":"hut"},
	{"role":"radio_hut","art":"radio_power_store.svg","at":Vector2(-125,-157),"width":95.,"foot":Vector2(70,38),"anchor":.80,"shadow_kind":"samples"},
	{"role":"radio_mast","art":"radio_mast_decor.svg","at":Vector2(116,-155),"width":67.,"foot":Vector2(42,34),"anchor":.91,"shadow_kind":"hut"},
	{"role":"radio_bags","art":"site_sandbags.svg","at":Vector2(173,-12),"width":85.,"foot":Vector2(61,24),"anchor":.76,"shadow_kind":"sandbags"}
]
const POWER_PARTS:=[
	{"role":"power_bay_a","art":"sov_power_bay_a.svg","at":Vector2(-172,110),"width":146.,"foot":Vector2(98,54),"anchor":.80,"shadow_kind":"hut"},
	{"role":"power_bay_b","art":"sov_power_bay_b.svg","at":Vector2(168,105),"width":154.,"foot":Vector2(104,58),"anchor":.80,"shadow_kind":"hut"},
	{"role":"power_control_hall","art":"sov_power_hall.svg","at":Vector2(14,-194),"width":204.,"foot":Vector2(132,70),"anchor":.76,"shadow_kind":"hut"},
	{"role":"power_bags","art":"site_sandbags.svg","at":Vector2(-120,-145),"width":85.,"foot":Vector2(61,24),"anchor":.76,"shadow_kind":"sandbags"}
]
const WRECK_PARTS:=[
	{"role":"module_crate","art":"wreck_module_crate.svg","at":Vector2(165,-35),"width":72.,"foot":Vector2(58,30),"anchor":.79,"shadow_kind":"samples"},
	{"role":"flight_case","art":"wreck_document_case.svg","at":Vector2(-138,83),"width":61.,"foot":Vector2(50,29),"anchor":.82,"shadow_kind":"samples"},
	{"role":"cargo_record","art":"wreck_cargo.svg","at":Vector2(69,157),"width":79.,"foot":Vector2(67,36),"anchor":.79,"shadow_kind":"samples"},
	{"role":"torn_panel","art":"wreck_panel.svg","at":Vector2(-130,-88),"width":73.,"foot":Vector2(57,30),"anchor":.72,"shadow_kind":"samples"},
	{"role":"scattered_skin","art":"wreck_panel.svg","at":Vector2(96,-119),"width":42.,"foot":Vector2(32,18),"anchor":.72,"shadow_kind":"samples","flip_h":true}
]
const WAREHOUSE_PARTS:=[
	{"role":"warehouse_admin","art":"warehouse_receiving_office.svg","at":Vector2(-193,-90),"width":168.,"foot":Vector2(113,64),"anchor":.79,"shadow_kind":"hut"},
	{"role":"lot_crates","art":"warehouse_crate_lot.svg","at":Vector2(-151,104),"width":91.,"foot":Vector2(71,43),"anchor":.80,"shadow_kind":"samples"},
	{"role":"lot_bales","art":"warehouse_bale_lot.svg","at":Vector2(86,158),"width":89.,"foot":Vector2(68,39),"anchor":.80,"shadow_kind":"samples"},
	{"role":"lot_canisters","art":"warehouse_canister_lot.svg","at":Vector2(176,-11),"width":77.,"foot":Vector2(58,38),"anchor":.82,"shadow_kind":"samples"},
	{"role":"warehouse_hall","art":"warehouse_loading_hall.svg","at":Vector2(48,-225),"width":245.,"foot":Vector2(166,84),"anchor":.77,"shadow_kind":"hut"},
	{"role":"warehouse_bags","art":"site_sandbags.svg","at":Vector2(178,111),"width":85.,"foot":Vector2(61,24),"anchor":.76,"shadow_kind":"sandbags"}
]
# Human-scale homes; a village is inhabited architecture, not a
# collection of sheds. The first two homes are actual survey stops.
const VILLAGE_PARTS:=[
	{"role":"village_house","art":"village_family_house.svg","at":Vector2(-288,-68),"width":205.,"foot":Vector2(145,80),"anchor":.72,"shadow_kind":"hut"},
	{"role":"village_longhouse","art":"village_stilt_longhouse.svg","at":Vector2(258,183),"width":224.,"foot":Vector2(160,84),"anchor":.79,"shadow_kind":"hut"},
	{"role":"village_well","art":"village_well.svg","at":Vector2(100,-218),"width":83.,"foot":Vector2(58,38),"anchor":.78,"shadow_kind":"samples"},
	{"role":"village_common","art":"village_common_shelter.svg","at":Vector2(262,-278),"width":156.,"foot":Vector2(109,62),"anchor":.80,"shadow_kind":"hut"},
	{"role":"village_baskets","art":"village_baskets.svg","at":Vector2(-175,187),"width":69.,"foot":Vector2(50,27),"anchor":.80,"shadow_kind":"samples"}
]
const SEARCH_PARTS:=[
	{"role":"search_office","art":"search_survey_house.svg","at":Vector2(-180,-112),"width":200.,"foot":Vector2(137,74),"anchor":.72,"shadow_kind":"hut"},
	{"role":"search_map","art":"search_cartography_pavilion.svg","at":Vector2(182,104),"width":166.,"foot":Vector2(113,64),"anchor":.80,"shadow_kind":"hut"}
]
const ESCORT_PARTS:=[
	{"role":"escort_loading","art":"escort_full_loading_bay.svg","at":Vector2(-233,-163),"width":250.,"foot":Vector2(171,85),"anchor":.80,"shadow_kind":"hut"},
	{"role":"escort_dispatch","art":"escort_dispatch_porch.svg","at":Vector2(205,137),"width":164.,"foot":Vector2(112,60),"anchor":.79,"shadow_kind":"hut"}
]
const TRAINING_PARTS:=[
	{"role":"training_cards","art":"training_card_cabinet.svg","at":Vector2(-172,-62),"width":62.,"foot":Vector2(42,30),"anchor":.87,"shadow_kind":"samples"},
	{"role":"training_class","art":"training_field_classroom.svg","at":Vector2(189,-172),"width":216.,"foot":Vector2(148,78),"anchor":.80,"shadow_kind":"hut"},
	{"role":"training_benches","art":"training_exercise_pavilion.svg","at":Vector2(40,215),"width":166.,"foot":Vector2(113,64),"anchor":.80,"shadow_kind":"hut"}
]
const ROUTE_PARTS:=[
	{"role":"route_sign","art":"breach_waypost.svg","at":Vector2(-218,-72),"width":58.,"foot":Vector2(22,20),"anchor":.91,"shadow_kind":"flag"},
	{"role":"route_milestone","art":"breach_stone_waypoint.svg","at":Vector2(191,109),"width":86.,"foot":Vector2(60,37),"anchor":.83,"shadow_kind":"samples"},
	{"role":"route_office","art":"breach_route_station.svg","at":Vector2(55,-267),"width":220.,"foot":Vector2(151,80),"anchor":.76,"shadow_kind":"hut"}
]
const DEPOT_PARTS:=[
	{"role":"depot_archive_annex","art":"depot_archive_annex_large.svg","at":Vector2(-203,-135),"width":205.,"foot":Vector2(139,73),"anchor":.73,"shadow_kind":"hut"},
	{"role":"depot_receiving_booth","art":"depot_receiving_porch_large.svg","at":Vector2(185,142),"width":166.,"foot":Vector2(112,60),"anchor":.79,"shadow_kind":"hut"},
	{"role":"depot_records_hall","art":"archive_registry_hall.svg","at":Vector2(134,-228),"width":222.,"foot":Vector2(151,79),"anchor":.73,"shadow_kind":"hut"},
	{"role":"depot_papers","art":"archive_file_rack.svg","at":Vector2(-146,133),"width":75.,"foot":Vector2(55,30),"anchor":.80,"shadow_kind":"samples"}
]
const SUPPORT_RELAY_PARTS:=[
	{"role":"support_journal_hall","art":"support_journal_room_large.svg","at":Vector2(-30,-181),"width":210.,"foot":Vector2(145,77),"anchor":.80,"shadow_kind":"hut"},
	{"role":"support_lantern_shelter","art":"support_lantern_pavilion_large.svg","at":Vector2(-169,70),"width":166.,"foot":Vector2(112,60),"anchor":.79,"shadow_kind":"hut"},
	{"role":"support_notice_stand","art":"support_right_notice_stand.svg","at":Vector2(170,111),"width":74.,"foot":Vector2(50,29),"anchor":.86,"shadow_kind":"samples"},
	{"role":"support_record_rack","art":"archive_file_rack.svg","at":Vector2(163,-111),"width":72.,"foot":Vector2(52,30),"anchor":.80,"shadow_kind":"samples"}
]
const NEST_FOREST_PARTS:=[
	{"role":"nest_stump","art":"nest_split_stump.svg","at":Vector2(-168,-58),"width":88.,"foot":Vector2(62,41),"anchor":.81,"shadow_kind":"hut"},
	{"role":"nest_log","art":"nest_fallen_trunk.svg","at":Vector2(156,-132),"width":110.,"foot":Vector2(82,38),"anchor":.81,"shadow_kind":"samples"},
	{"role":"nest_rocks","art":"nest_moss_stones.svg","at":Vector2(28,186),"width":82.,"foot":Vector2(59,38),"anchor":.79,"shadow_kind":"samples"}
]
const SIDE_DELTA_DRYING_PARTS:=[
	{"role":"delta_round_rack","art":"delta_drying_round.svg","at":Vector2(-118,64),"width":64.,"foot":Vector2(45,28),"anchor":.82,"shadow_kind":"samples"},
	{"role":"delta_long_rack","art":"delta_drying_long.svg","at":Vector2(145,52),"width":83.,"foot":Vector2(61,30),"anchor":.82,"shadow_kind":"samples"},
	{"role":"delta_drying_shelter","art":"delta_drying_shelter.svg","at":Vector2(-17,-153),"width":154.,"foot":Vector2(101,58),"anchor":.82,"shadow_kind":"hut"}
]
const SIDE_POSTAL_PARTS:=[
	{"role":"postal_office","art":"postal_office.svg","at":Vector2(-156,-135),"width":188.,"foot":Vector2(122,64),"anchor":.81,"shadow_kind":"hut"},
	{"role":"postal_intake","art":"postal_intake_rack.svg","at":Vector2(148,-109),"width":96.,"foot":Vector2(66,38),"anchor":.82,"shadow_kind":"hut"},
	{"role":"postal_bin_ochre","art":"postal_bin_ochre.svg","at":Vector2(-140,135),"width":66.,"foot":Vector2(45,28),"anchor":.83,"shadow_kind":"samples"},
	{"role":"postal_bin_blue","art":"postal_bin_blue.svg","at":Vector2(145,152),"width":66.,"foot":Vector2(45,28),"anchor":.83,"shadow_kind":"samples"}
]
const SIDE_CACHE_PARTS:=[
	{"role":"cache_lean_to","art":"cache_covered_store.svg","at":Vector2(-153,-110),"width":154.,"foot":Vector2(103,59),"anchor":.82,"shadow_kind":"hut"},
	{"role":"cache_crates","art":"cache_crates_tarp.svg","at":Vector2(110,69),"width":70.,"foot":Vector2(52,30),"anchor":.81,"shadow_kind":"samples"}
]
const SIDE_TRANSCRIPT_PARTS:=[
	{"role":"transcript_shed","art":"transcript_record_house.svg","at":Vector2(-156,-131),"width":174.,"foot":Vector2(114,66),"anchor":.82,"shadow_kind":"hut"},
	{"role":"transcript_crate","art":"transcript_record_crate.svg","at":Vector2(118,-45),"width":63.,"foot":Vector2(48,28),"anchor":.81,"shadow_kind":"samples"},
	{"role":"transcript_stand","art":"transcript_paper_stand.svg","at":Vector2(24,128),"width":71.,"foot":Vector2(48,29),"anchor":.85,"shadow_kind":"samples"}
]
const SIDE_MIA_PARTS:=[
	{"role":"mia_abandoned_kit","art":"mia_abandoned_kit.svg","at":Vector2(-123,-90),"width":82.,"foot":Vector2(59,33),"anchor":.82,"shadow_kind":"samples"},
	{"role":"mia_rest_shelter","art":"mia_patrol_rest_station.svg","at":Vector2(-24,158),"width":158.,"foot":Vector2(103,59),"anchor":.83,"shadow_kind":"hut"}
]
const SIDE_FIELD_PARTS:=[
	{"role":"field_weather_shelter","art":"field_weather_station_large.svg","at":Vector2(-150,-115),"width":150.,"foot":Vector2(102,58),"anchor":.83,"shadow_kind":"hut"},
	{"role":"field_receiver_hut","art":"field_receiving_house_large.svg","at":Vector2(166,151),"width":170.,"foot":Vector2(115,63),"anchor":.83,"shadow_kind":"hut"}
]
const SIDE_INFECTED_PARTS:=[
	{"role":"infected_weathered_hut","art":"camp_abandoned_long_hut.svg","at":Vector2(-157,-131),"width":184.,"foot":Vector2(121,69),"anchor":.83,"shadow_kind":"hut"},
	{"role":"infected_bench","art":"camp_broken_bench.svg","at":Vector2(116,-58),"width":86.,"foot":Vector2(62,31),"anchor":.83,"shadow_kind":"samples"},
	{"role":"infected_store","art":"camp_empty_store.svg","at":Vector2(88,135),"width":70.,"foot":Vector2(46,27),"anchor":.84,"shadow_kind":"samples"}
]
const SIDE_MEDICAL_PARTS:=[
	{"role":"medical_awning","art":"medical_canvas_awning.svg","at":Vector2(-139,-115),"width":122.,"foot":Vector2(82,42),"anchor":.83,"shadow_kind":"hut"},
	{"role":"medical_supply_rack","art":"medical_supply_rack.svg","at":Vector2(139,-74),"width":76.,"foot":Vector2(52,30),"anchor":.85,"shadow_kind":"samples"},
	{"role":"medical_archive_hut","art":"medical_archive_hut.svg","at":Vector2(36,176),"width":108.,"foot":Vector2(72,40),"anchor":.83,"shadow_kind":"hut"}
]
# Retain the existing authored native waypost sprites, but place them
# during map generation so their physical footprints participate in navigation.
const SIDE_WAYPOST_PARTS:=[
	{"role":"waypost_map_lectern","art":"res://assets/missions/waypost/chart_lectern.svg","at":Vector2(-125,-58),"width":79.,"foot":Vector2(60,22),"anchor":.83,"shadow_kind":"samples"},
	{"role":"waypost_radio_bench","art":"res://assets/missions/waypost/recording_bench.svg","at":Vector2(130,61),"width":58.,"foot":Vector2(42,21),"anchor":.83,"shadow_kind":"samples"},
	{"role":"waypost_shelter","art":"res://assets/missions/waypost/nipa_reading_shelter_large.svg","at":Vector2(13,-176),"width":156.,"foot":Vector2(87,48),"anchor":.82,"shadow_kind":"hut"},
	{"role":"waypost_notice","art":"res://assets/missions/waypost/notice_board.svg","at":Vector2(-105,112),"width":64.,"foot":Vector2(42,16),"anchor":.87,"shadow_kind":"samples"}
]
const TERRACE_HALF:=Vector2(230,185)

# A continuous game-elevation profile, with a walkable slope. Height feeds
# the existing camera/surface queries; no arbitrary wall around the yard.
static func height_at(terraces:Array,point:Vector2)->float:
	for terrace in terraces:
		var half:Vector2=terrace.half
		var distance:=((point-Vector2(terrace.pos))/half).length()
		if distance<1.:return float(terrace.height)*(1.-smoothstep(.62,1.,distance))
	return 0.


static func populate(plan:Dictionary)->void:
	var sites:Dictionary={}
	var roads:Array[PackedVector2Array]=[]
	var terraces:Array[Dictionary]=[]
	for station in plan.stations:
		var mode:=str(station.objective.get("mode",""))
		var placement:Dictionary={}
		if mode=="deliver":
			placement=_supply_site(plan,station,true)
			if placement.is_empty():placement=_supply_site(plan,station,true,true)
			if placement.is_empty():placement=_supply_site(plan,station,false)
			if placement.is_empty():placement=_supply_site(plan,station,false,true)
		elif mode=="flag":
			placement=_capture_site(plan,station)
		elif mode=="boss":
			placement=_archive_site(plan,station)
		elif mode=="rescue":
			placement=_rescue_site(plan,station)
		elif mode=="upload":
			placement=_radio_site(plan,station)
		elif mode=="sov_power":
			placement=_power_site(plan,station)
		elif mode=="blackbox_hack":
			placement=_archive_layout(plan,station,Vector2(station.pos),"wreck")
		elif mode=="destroy":
			placement=_warehouse_site(plan,station)
		elif mode=="clear":
			placement=_archive_layout(plan,station,Vector2(station.pos),"village")
		elif mode=="search":
			placement=_search_layout(plan,station)
		elif mode=="nests":
			placement=_nest_forest_layout(plan,station)
		elif mode=="escort":
			placement=_escort_departure_layout(plan,station)
		elif mode=="defuse":
			placement=_archive_layout(plan,station,Vector2(station.pos),"training")
		elif mode=="breach":
			placement=_road_route_layout(plan,station)
		elif mode=="demolition":
			placement=_depot_site(plan,station)
		elif mode=="artillery_battery":
			placement=_archive_layout(plan,station,Vector2(station.pos),"support")
		else:continue
		if placement.is_empty():continue
		var sid:=int(station.index)
		var bounds:=_compound_bounds(placement.anchor,placement.parts)
		var border:Array=[]
		if placement.expanded and mode not in ["blackbox_hack","clear","search","nests","escort","defuse","breach"]:
			border=_compound_border(plan,station,placement,bounds)
			placement.parts.append_array(border)
		sites[sid]={"mode":mode,"anchor":placement.anchor,"parts":placement.parts,"receipt_points":placement.get("receipt_points",[]),"stage_points":placement.get("stage_points",[]),"archive_points":placement.get("archive_points",[]),"rescue_prep_points":placement.get("rescue_prep_points",[]),"plane_record_points":placement.get("plane_record_points",[]),"inventory_points":placement.get("inventory_points",[]),"survey_points":placement.get("survey_points",[]),"trace_points":placement.get("trace_points",[]),"escort_check":placement.get("escort_check",Vector2.INF),"support_points":placement.get("support_points",[]),"sector_paths":placement.get("sector_paths",[]),"expanded":placement.expanded,"access_path":placement.access_path,"compound_bounds":bounds,"border_count":border.size()}
		var anchor:Vector2=placement.anchor
		var expanded:bool=placement.expanded
		if expanded:
			terraces.append({"pos":anchor,"half":placement.terrace_half,"height":.34 if mode=="blackbox_hack" else (.45 if mode in ["clear","search","nests","escort","defuse","breach"] else (.69 if mode=="flag" else .85)),"site_index":sid})
			roads.append(placement.access_path)
			if mode in ["clear","search","nests","escort","defuse","breach"]:
				roads.append_array(placement.get("sector_paths",[]))
				for part in placement.parts:
					var ground_w:=maxf(156.,float(part.width)+36.) if mode=="clear" else 156.
					var footprint:=Rect2(Vector2(part.pos)-Vector2(ground_w*.5,ground_w*.42),Vector2(ground_w,ground_w*.84))
					_paint_compound_soil(plan,footprint,sid)
					plan.props.append({"kind":"site_ground","tex":ROOT+("nest_forest_floor.svg" if mode=="nests" else "village_dirt.svg"),"pos":part.pos,"target_w":112. if mode=="nests" else ground_w,"ground_stretch_y":1.05,"ground_z":-9,"solid":false,"shadow":false,"site_index":sid,"site_role":("village_ground_" if mode=="clear" else ("search_ground_" if mode=="search" else ("escort_ground_" if mode=="escort" else ("training_ground_" if mode=="defuse" else ("route_ground_" if mode=="breach" else "nest_ground_")))))+str(part.role),"ground_art":true})
			elif mode!="blackbox_hack":_paint_compound_soil(plan,bounds,sid)
			else:_paint_compound_soil(plan,bounds,sid,true)
			# The outer, ground-level work yard visually ties all departments
			# together; the stepped earth terrace is its smaller high point.
			if mode!="nests":plan.props.append({"kind":"site_ground","tex":ROOT+("village_dirt.svg" if mode in ["clear","search","escort","defuse","breach"] else ("wreck_scar.svg" if mode=="blackbox_hack" else "compound_yard.svg")),"pos":anchor if mode in ["clear","search","nests","escort","defuse","breach"] else bounds.get_center(),"target_w":176. if mode in ["clear","search","nests","escort","defuse","breach"] else bounds.size.x,"ground_stretch_y":1. if mode in ["clear","search","nests","escort","defuse","breach"] else bounds.size.y/(bounds.size.x*.8),"ground_z":-9,"solid":false,"shadow":false,"site_index":sid,"site_role":"apron","ground_art":true})
		if mode!="nests":plan.props.append({"kind":"site_ground","tex":ROOT+("village_dirt.svg" if mode in ["clear","search","escort","defuse","breach"] else ("wreck_ground_debris.svg" if mode=="blackbox_hack" else ("compound_terrace.svg" if expanded else "supply_yard_ground.svg"))),"pos":anchor,"target_w":float(placement.terrace_half.x)*2. if expanded else 378.,"ground_stretch_y":(float(placement.terrace_half.y)*2.)/(float(placement.terrace_half.x)*2.*.8) if expanded else 1.20,"solid":false,"shadow":false,"site_index":sid,"site_role":"ground","ground_art":true})
		for part in placement.parts:
			var p:Vector2=part.pos
			var foot:Vector2=part.foot
			plan.props.append({"kind":part.shadow_kind,"tex":str(part.art) if str(part.art).begins_with("res://") else ROOT+str(part.art),"pos":p,"target_w":part.width,"solid":true,"shadow":true,"site_index":sid,"site_role":part.role,"site_anchor_y":part.anchor,"site_foot":foot,"flip_h":part.get("flip_h",false)})
			# Physical footprint is centered on the authored ground anchor.
			var col:Dictionary={"kind":"site_structure","type":"rect","pos":p,"size":foot,"radius":foot.length()*.5,"rot":0.,"site_index":sid,"site_role":part.role}
			plan.chunk_colliders.append(col)
			plan.obstacles.append(col)
	plan["mission_sites"]=sites
	_populate_side_sites(plan,roads)
	if str(plan.get("faction",""))==VietnamFaction.ID:_populate_delta_landmarks(plan,roads)
	plan["site_trails"]=roads
	plan["site_terraces"]=terraces

# R-3 is a different physical region, not merely a different board texture.
# These civilian architecture clusters use a private seeded stream, sit off
# existing trails, and have no objectives, rewards, or enemy-spawn rules.
static func _delta_landmark_parts(biome:String)->Dictionary:
	match biome:
		"rice_paddy":
			return {"theme":"granary","title":"ЗЕРНОВОЙ ДВОР","parts":[
				{"role":"granary","art":"delta_granary.svg","width":174.,"foot":Vector2(115,63),"anchor":.82,"shadow_kind":"hut"},
				{"role":"woven_rack","art":"delta_drying_round.svg","width":69.,"foot":Vector2(45,28),"anchor":.82,"shadow_kind":"samples"},
				{"role":"harvest_baskets","art":"delta_drying_baskets.svg","width":59.,"foot":Vector2(38,23),"anchor":.83,"shadow_kind":"samples"}]}
		"swamp":
			return {"theme":"fishing","title":"РЫБАЦКАЯ ЗАИМКА","parts":[
				{"role":"fishing_roof","art":"delta_fishing_roof.svg","width":180.,"foot":Vector2(119,66),"anchor":.81,"shadow_kind":"hut"},
				{"role":"resting_skiff","art":"delta_fishing_skiff.svg","width":101.,"foot":Vector2(79,35),"anchor":.83,"shadow_kind":"samples"},
				{"role":"woven_baskets","art":"delta_drying_baskets.svg","width":60.,"foot":Vector2(38,23),"anchor":.83,"shadow_kind":"samples"}]}
		"rocks":
			return {"theme":"pottery","title":"ГОНЧАРНЫЙ ДВОР","parts":[
				{"role":"clay_house","art":"delta_pottery_court.svg","width":168.,"foot":Vector2(112,60),"anchor":.83,"shadow_kind":"hut"},
				{"role":"ceramic_table","art":"delta_ceramic_rack.svg","width":74.,"foot":Vector2(50,27),"anchor":.83,"shadow_kind":"samples"},
				{"role":"clay_workbench","art":"delta_drying_bench.svg","width":72.,"foot":Vector2(52,23),"anchor":.83,"shadow_kind":"samples"}]}
		_:
			return {"theme":"bamboo","title":"БАМБУКОВАЯ МАСТЕРСКАЯ","parts":[
				{"role":"woven_workshop","art":"delta_bamboo_workshop.svg","width":170.,"foot":Vector2(112,60),"anchor":.82,"shadow_kind":"hut"},
				{"role":"reed_bundles","art":"delta_reed_stack.svg","width":68.,"foot":Vector2(48,27),"anchor":.83,"shadow_kind":"samples"},
				{"role":"woven_screen","art":"delta_bamboo_screen.svg","width":79.,"foot":Vector2(58,15),"anchor":.84,"shadow_kind":"samples"}]}

static func _regional_road_gap(pos:Vector2,pad:float,roads:Array)->bool:
	for road in roads:
		for j in range(road.size()-1):
			if Geometry2D.get_closest_point_to_segment(pos,road[j],road[j+1]).distance_to(pos)<pad+20.:return false
	return true

static func _populate_delta_landmarks(plan:Dictionary,roads:Array[PackedVector2Array])->void:
	var result:Array[Dictionary]=[]
	var catalog:=_delta_landmark_parts(str(plan.biome))
	var candidates:Array[Dictionary]=[]
	var rng:=RandomNumberGenerator.new()
	rng.seed=int(plan.seed)^0x45A8FA32
	# Existing trails only; sample a bounded set once per map. A separate
	# RNG means no change to the original mission, encounter or loot rolls.
	for trail in plan.trails:
		if trail.size()<2:continue
		var stride:=maxi(1,floori(float(trail.size())/12.))
		for j in range(0,trail.size()-1,stride):
			var a:Vector2=trail[j];var b:Vector2=trail[j+1]
			if a.distance_squared_to(b)<4.:continue
			var tangent:=a.direction_to(b);var entry:=a.lerp(b,.55)
			for sign_dir in [-1.,1.]:
				var normal:=tangent.orthogonal()*float(sign_dir)
				candidates.append({"entry":entry,"normal":normal,"order":rng.randi()})
	candidates.sort_custom(func(a,b):return int(a.order)<int(b.order))
	var external:Dictionary={"index":-999,"optional":false}
	# At most two clusters, three or four static colliders each, no per-frame task.
	for candidate in candidates.slice(0,64):
		if result.size()>=2:break
		var mouth:Vector2=candidate.entry
		var normal:Vector2=candidate.normal
		var tangent:=normal.orthogonal()
		for separation in [200.,255.]:
			var center:Vector2=(mouth+normal*float(separation)).snapped(Vector2(.25,.25))
			if not _safe(plan,center,28.,external,false):continue
			if result.any(func(site):return center.distance_to(Vector2(site.center))<720.):continue
			var parts:Array=[]
			var offsets:=[normal*98.,normal*28.+tangent*118.,normal*30.-tangent*118.]
			for i in 3:
				var desc:Dictionary=catalog.parts[i].duplicate()
				var at:Vector2=(center+offsets[i]).snapped(Vector2(.25,.25))
				var foot:Vector2=desc.foot
				var pad:=maxf(foot.length()*.5+12.,float(desc.width)*.5+3.)
				if not _safe(plan,at,pad,external,true) or _overlap_part(at,foot,parts) or not _regional_road_gap(at,pad,roads):break
				desc.pos=at;parts.append(desc)
			if parts.size()!=3:continue
			var path:=PackedVector2Array()
			for bend in [19.,-19.,0.]:
				var middle:=mouth.lerp(center,.52)+tangent*float(bend)
				var trial:=PackedVector2Array([mouth,middle,center])
				var clear:=true
				for leg in 2:
					for n in range(9):
						var at:=trial[leg].lerp(trial[leg+1],float(n)/8.)
						if not _safe(plan,at,18.,external,false) or parts.any(func(p):return at.distance_to(Vector2(p.pos))<Vector2(p.foot).length()*.5+24.):
							clear=false;break
					if not clear:break
				if clear:path=trial;break
			if path.size()!=3:continue
			# One small piece of furniture alongside the building makes the
			# site read as a coherent workplace, only when it fits safely.
			var roof:Vector2=parts[0].pos
			var extra_art:="delta_drying_bench.svg" if catalog.theme in ["granary","fishing","bamboo"] else "delta_drying_baskets.svg"
			var extra:Dictionary={"role":"roof_furniture","art":extra_art,"width":62.,"foot":Vector2(42,22),"anchor":.83,"shadow_kind":"samples"}
			for offset in [tangent*99.,-tangent*99.,tangent*96.+normal*24.,-tangent*96.+normal*24.]:
				var p:Vector2=(roof+offset).snapped(Vector2(.25,.25))
				var foot:Vector2=extra.foot
				var pad:=maxf(foot.length()*.5+12.,float(extra.width)*.5+3.)
				if not _safe(plan,p,pad,external,true) or _overlap_part(p,foot,parts) or not _regional_road_gap(p,pad,roads) or not _regional_road_gap(p,pad,[path]):continue
				extra.pos=p;parts.append(extra);break
			var sid:=2000+result.size()
			var bounds:=_compound_bounds(center,parts).grow(-25.)
			_paint_compound_soil(plan,bounds,sid)
			plan.props.append({"kind":"site_ground","tex":ROOT+"village_dirt.svg","pos":center,"target_w":minf(180.,bounds.size.x*.65),"ground_stretch_y":1.,"ground_z":-9,"solid":false,"shadow":false,"site_index":sid,"site_role":"delta_landmark_yard","ground_art":true})
			for part in parts:
				var at:Vector2=part.pos
				var foot:Vector2=part.foot
				plan.props.append({"kind":"site_ground","tex":ROOT+"village_dirt.svg","pos":at,"target_w":maxf(92.,float(part.width)+18.),"ground_stretch_y":1.,"ground_z":-9,"solid":false,"shadow":false,"site_index":sid,"site_role":"delta_landmark_ground_"+str(part.role),"ground_art":true})
				plan.props.append({"kind":part.shadow_kind,"tex":ROOT+str(part.art),"pos":at,"target_w":part.width,"solid":true,"shadow":true,"site_index":sid,"site_role":"delta_landmark_"+str(part.role),"site_anchor_y":part.anchor,"site_foot":foot})
				var col:Dictionary={"kind":"site_structure","type":"rect","pos":at,"size":foot,"radius":foot.length()*.5,"rot":0.,"site_index":sid,"site_role":"delta_landmark_"+str(part.role)}
				plan.chunk_colliders.append(col);plan.obstacles.append(col)
			roads.append(path)
			result.append({"index":sid,"theme":catalog.theme,"title":catalog.title,"center":center,"parts":parts,"access_path":path})
			break
	plan["delta_landmarks"]=result

# Optional objectives are modest landmarks rather than additional main
# compounds. The actual chest remains at its original side-objective point.
static func _populate_side_sites(plan:Dictionary,roads:Array[PackedVector2Array])->void:
	var sites:Dictionary={}
	for entry in plan.side_objectives:
		var kind:=str(entry.id)
		if kind not in ["side_cache","side_jammer","side_mia","side_sam","side_infected_camp","side_medical_camp","side_waypost","side_postal","side_delta_drying"]:continue
		var definitions:Array=SIDE_DELTA_DRYING_PARTS if kind=="side_delta_drying" else SIDE_POSTAL_PARTS if kind=="side_postal" else SIDE_CACHE_PARTS if kind=="side_cache" else (SIDE_TRANSCRIPT_PARTS if kind=="side_jammer" else (SIDE_MIA_PARTS if kind=="side_mia" else (SIDE_FIELD_PARTS if kind=="side_sam" else (SIDE_INFECTED_PARTS if kind=="side_infected_camp" else (SIDE_MEDICAL_PARTS if kind=="side_medical_camp" else SIDE_WAYPOST_PARTS)))))
		var placement:=_medical_ward_layout(plan,entry) if kind=="side_medical_camp" else _side_site_layout(plan,entry,definitions)
		if placement.is_empty() and kind in ["side_medical_camp","side_cache","side_jammer","side_mia","side_sam","side_infected_camp","side_waypost","side_postal","side_delta_drying"]:placement=_side_site_layout(plan,entry,definitions,true)
		if placement.is_empty():continue
		var sid:=1000+int(entry.index)
		if kind=="side_delta_drying":
			_delta_drying_dress(plan,entry,placement,roads,sid)
		sites[int(entry.index)]=placement
		if placement.access_path.size()>=2:roads.append(placement.access_path)
		if placement.has("ward_center"):
			var center:Vector2=placement.ward_center
			_paint_compound_soil(plan,Rect2(center-Vector2(145,90),Vector2(290,180)),sid)
			plan.props.append({"kind":"site_ground","tex":ROOT+"medical_ward_floor.svg","pos":center,"target_w":260.,"ground_stretch_y":1.,"ground_z":-6,"solid":false,"shadow":false,"site_index":sid,"site_role":"medical_ward_floor","ground_art":true})
			# Rear canvas only; the entire front and side approach stay open.
			var wall_points:=[center+Vector2(-122,1),center+Vector2(-36,-47),center+Vector2(120,21)]
			for j in 2:
				var a:Vector2=wall_points[j];var b:Vector2=wall_points[j+1]
				var col:Dictionary={"kind":"site_ward_wall","type":"rect","pos":(a+b)*.5,"rot":(b-a).angle(),"size":Vector2(a.distance_to(b),5.),"radius":a.distance_to(b)*.5,"a":a,"b":b,"site_index":sid,"site_role":"medical_canvas_wall_"+str(j)}
				plan.chunk_colliders.append(col);plan.obstacles.append(col)
			if placement.has("reception_center"):
				var reception:Vector2=placement.reception_center
				_paint_compound_soil(plan,Rect2(center,Vector2.ZERO).expand(reception).grow(125.),sid)
				plan.props.append({"kind":"site_ground","tex":ROOT+"medical_reception_floor.svg","pos":reception,"target_w":190.,"ground_stretch_y":1.,"ground_z":-6,"solid":false,"shadow":false,"site_index":sid,"site_role":"medical_reception_floor","ground_art":true})
				var back:=[reception+Vector2(-88,10),reception+Vector2(-27,-28),reception+Vector2(89,24)]
				for j in 2:
					var a:Vector2=back[j];var b:Vector2=back[j+1]
					var col:Dictionary={"kind":"site_ward_wall","type":"rect","pos":(a+b)*.5,"rot":(b-a).angle(),"size":Vector2(a.distance_to(b),5.),"radius":a.distance_to(b)*.5,"a":a,"b":b,"site_index":sid,"site_role":"medical_reception_wall_"+str(j)}
					plan.chunk_colliders.append(col);plan.obstacles.append(col)
				if placement.get("reception_path",PackedVector2Array()).size()>=2:roads.append(placement.reception_path)
		if kind in ["side_infected_camp","side_medical_camp","side_waypost","side_postal","side_delta_drying"]:
			# The native foliage scatter respects physical ground art as
			# a small prop exclusion. Keep each broad growth visible and
			# its surrounding ground accessible without a new straight road.
			for i in placement.parcel_points.size():
				var point:Vector2=placement.parcel_points[i]
				plan.props.append({"kind":"site_ground","tex":ROOT+("nest_forest_floor.svg" if kind=="side_infected_camp" else "village_dirt.svg"),"pos":point,"target_w":132.,"ground_stretch_y":1.,"ground_z":-9,"solid":false,"shadow":false,"site_index":sid,"site_role":("infected_growth_ground_" if kind=="side_infected_camp" else ("medical_record_ground_" if kind=="side_medical_camp" else ("postal_action_ground_" if kind=="side_postal" else ("delta_drying_action_ground_" if kind=="side_delta_drying" else "waypost_action_ground_"))))+str(i),"ground_art":true})
		for part in placement.parts:
			var p:Vector2=part.pos
			var foot:Vector2=part.foot
			var ground_w:=maxf(118.,float(part.width)+24.) if str(part.shadow_kind)=="hut" else 118.
			_paint_compound_soil(plan,Rect2(p-Vector2(ground_w*.5,ground_w*.38),Vector2(ground_w,ground_w*.76)),sid)
			plan.props.append({"kind":"site_ground","tex":ROOT+("nest_forest_floor.svg" if kind=="side_infected_camp" else "village_dirt.svg"),"pos":p,"target_w":ground_w,"ground_stretch_y":1.,"ground_z":-9,"solid":false,"shadow":false,"site_index":sid,"site_role":("cache_ground_" if kind=="side_cache" else ("transcript_ground_" if kind=="side_jammer" else ("mia_ground_" if kind=="side_mia" else ("field_ground_" if kind=="side_sam" else ("infected_ground_" if kind=="side_infected_camp" else ("medical_ground_" if kind=="side_medical_camp" else ("postal_ground_" if kind=="side_postal" else ("delta_drying_ground_" if kind=="side_delta_drying" else "waypost_ground_"))))))))+str(part.role),"ground_art":true})
			plan.props.append({"kind":part.shadow_kind,"tex":str(part.art) if str(part.art).begins_with("res://") else ROOT+str(part.art),"pos":p,"target_w":part.width,"solid":true,"shadow":true,"site_index":sid,"site_role":part.role,"site_anchor_y":part.anchor,"site_foot":foot})
			var col:Dictionary={"kind":"site_structure","type":"rect","pos":p,"size":foot,"radius":foot.length()*.5,"rot":0.,"site_index":sid,"site_role":part.role}
			plan.chunk_colliders.append(col)
			plan.obstacles.append(col)
	plan["mission_side_sites"]=sites

# Coherent, human-scale civilian sample yard. Additional furniture must
# leave every interaction and route open; fall back to fewer decorations.
static func _delta_drying_dress(plan:Dictionary,entry:Dictionary,site:Dictionary,roads:Array[PackedVector2Array],sid:int)->void:
	var zone:Vector2=entry.pos
	var parts:Array=site.parts
	var points:Array=site.parcel_points
	_paint_compound_soil(plan,_compound_bounds(zone,parts).grow(-28.),sid)
	for endpoint in points:
		var clear:=true
		for n in 13:
			var at:Vector2=zone.lerp(Vector2(endpoint),float(n)/12.)
			if not _safe(plan,at,12.,entry,false) or parts.any(func(p):return Rect2(Vector2(p.pos)-Vector2(p.foot)*.5,p.foot).grow(13.).has_point(at)):
				clear=false;break
		if clear:roads.append(PackedVector2Array([zone,zone.lerp(Vector2(endpoint),.45),Vector2(endpoint)]))
	var roof:Vector2=parts[2].pos
	var side:=Vector2(1.,0.)
	var defs:=[
		{"role":"delta_drying_baskets","art":"delta_drying_baskets.svg","width":55.,"foot":Vector2(35,21),"anchor":.83,"shadow_kind":"samples"},
		{"role":"delta_drying_bench","art":"delta_drying_bench.svg","width":72.,"foot":Vector2(52,21),"anchor":.83,"shadow_kind":"samples"}
	]
	for i in defs.size():
		var item:Dictionary=defs[i]
		var sign_dir:float=-1. if i==0 else 1.
		for offset in [side*sign_dir*98.+Vector2(0,20),side*sign_dir*110.+Vector2(0,48),side*sign_dir*105.+Vector2(0,-24),Vector2(0,-100)+side*sign_dir*55.]:
			var p:Vector2=(roof+Vector2(offset)).snapped(Vector2(.25,.25))
			var foot:Vector2=item.foot
			if not _safe(plan,p,maxf(foot.length()*.5+12.,float(item.width)*.5+3.),entry,true) or _overlap_part(p,foot,parts):continue
			if points.any(func(v):return p.distance_to(Vector2(v))<foot.length()*.5+45.):continue
			if Geometry2D.get_closest_point_to_segment(p,zone,Vector2(points[2])).distance_to(p)<foot.length()*.5+22.:continue
			item["pos"]=p;parts.append(item);break

# A single fixed-perspective ward, not three unrelated objects.
# The two usable cots and reception desk share one boarded floor.
static func _medical_ward_layout(plan:Dictionary,entry:Dictionary)->Dictionary:
	var zone:Vector2=entry.pos
	var offsets:Array[Vector2]=[Vector2.ZERO]
	for radius in [38.,76.,114.,152.,190.,235.]:
		for step in 16:offsets.append(Vector2.from_angle(float(step)*TAU/16.)*radius)
	var backup:Dictionary={}
	for shift in offsets:
		var center:Vector2=(zone+shift).snapped(Vector2(.25,.25))
		var points:Array[Vector2]=[center+Vector2(-55.,-6.),center+Vector2(32.,29.),center+Vector2(80.,35.)]
		var safe:=true
		for pt in [center+Vector2(-108.,4.),center+Vector2(-30.,-42.),center+Vector2(100.,39.),center+Vector2(35.,70.),center]:
			if not _safe(plan,pt,18.,entry,false):safe=false;break
		if not safe:continue
		for point in points:
			if not _safe(plan,point,28.,entry,false) or not _safe(plan,point+Vector2(0,26),23.,entry,false):safe=false;break
		if not safe:continue
		var parts:Array=[]
		var entrance:=center+Vector2(30,88)
		var base:Dictionary={"anchor":zone,"ward_center":center,"parts":parts,"parcel_points":points,"access_path":_access_path(plan,entry,entrance,parts)}
		if backup.is_empty():backup=base
		# Reception is a second human-scale department, never an isolated
		# prop shed. Connect both public entrances with a safe shared yard.
		for offset in [Vector2(-225,0),Vector2(225,0),Vector2(-230,45),Vector2(230,45),Vector2(-228,95),Vector2(228,95),Vector2(-165,125),Vector2(165,125),Vector2(-115,160),Vector2(115,160),Vector2(0,195),Vector2(-245,-32),Vector2(245,-32),Vector2(0,135)]:
			var reception:Vector2=(center+offset).snapped(Vector2(.25,.25))
			var desk:=reception+Vector2(13,25)
			var exit:=reception+Vector2(24,90)
			var ward_bounds:=Rect2(center-Vector2(123,48),Vector2(246,125))
			var reception_bounds:=Rect2(reception-Vector2(89,29),Vector2(178,108))
			if ward_bounds.grow(8.).intersects(reception_bounds):continue
			var clear:=true
			for pt in [reception+Vector2(-78.,10.),reception+Vector2(-27.,-28.),reception+Vector2(76.,22.),desk,exit]:
				if not _safe(plan,pt,22.,entry,false):clear=false;break
			if not clear:continue
			var route:=PackedVector2Array()
			for bend in [0.,36.,-36.,70.,-70.]:
				var middle:=entrance.lerp(exit,.5)+entrance.direction_to(exit).orthogonal()*float(bend)
				var path:=PackedVector2Array([entrance,middle,exit])
				clear=true
				for j in 2:
					var count:=maxi(1,ceili(path[j].distance_to(path[j+1])/18.))
					for k in count+1:
						var at:=path[j].lerp(path[j+1],float(k)/count)
						if not _safe(plan,at,18.,entry,false) or (k>0 and (ward_bounds.grow(4.).has_point(at) or reception_bounds.grow(4.).has_point(at))):clear=false;break
					if not clear:break
				if clear:route=path;break
			if route.size()<2:continue
			# One supply stack is genuinely useful scenery, not a third
			# building. No prop is required when the clinical rooms fit.
			for pos in [reception+Vector2(-98,5),reception+Vector2(98,5),reception+Vector2(-75,65)]:
				if ward_bounds.grow(35.).has_point(pos) or reception_bounds.grow(16.).has_point(pos) or not _safe(plan,pos,34.,entry,true):continue
				parts.append({"role":"medical_supply_rack","art":"medical_supply_rack.svg","pos":pos,"width":72.,"foot":Vector2(42,25),"anchor":.85,"shadow_kind":"samples"});break
			points[2]=desk
			return {"anchor":zone,"ward_center":center,"reception_center":reception,"parts":parts,"parcel_points":points,"access_path":base.access_path,"reception_path":route}
	return backup

static func _side_site_layout(plan:Dictionary,entry:Dictionary,definitions:Array,compact:=false)->Dictionary:
	var zone:Vector2=entry.pos
	if not _safe(plan,zone,20.,entry,false):return {}
	for step in 24:
		var turn:=float(step)*TAU/24.
		var parts:Array=[]
		var points:Array[Vector2]=[]
		for definition in definitions:
			var item:Dictionary=definition.duplicate()
			if compact:
				var scale:=.90 if str(item.role) in ["cache_lean_to","transcript_shed","mia_rest_shelter","field_weather_shelter","field_receiver_hut","infected_weathered_hut","waypost_shelter","postal_office","postal_intake","delta_drying_shelter"] else .80
				item.width=float(item.width)*scale
				item.foot=Vector2(item.foot)*scale
				item.at=Vector2(item.at)*.85
			var foot:Vector2=item.foot
			var placed:=false
			for turn_offset in ([0.,PI/6.,-PI/6.,PI/3.,-PI/3.,PI/2.,-PI/2.] if compact else [0.]):
				for factor in ([1.,1.16,.85] if compact else [1.]):
					var pos:Vector2=(zone+Vector2(item.at).rotated(turn+float(turn_offset))*float(factor)).snapped(Vector2(.25,.25))
					if not _safe(plan,pos,maxf(foot.length()*.5+12.,float(item.width)*.5+3.),entry,true) or _overlap_part(pos,foot,parts):continue
					item["pos"]=pos;parts.append(item);placed=true;break
				if placed:break
			if not placed:break
		if parts.size()!=definitions.size():continue
		for part in parts:
			var pos:Vector2=part.pos
			var point:Vector2=(pos+pos.direction_to(zone)*(Vector2(part.foot).length()*.5+26.)).snapped(Vector2(.25,.25))
			if str(part.role) in ["cache_lean_to","transcript_shed","field_weather_shelter","waypost_shelter","postal_office","delta_drying_shelter"]:
				point=Vector2.INF
				var gap:=float(part.width)*.5+30.
				for direction in [Vector2(-.42,.91),Vector2(.16,.99),Vector2(-.75,.65),Vector2(.75,.65),Vector2(-1,0),Vector2(1,0)]:
					var trial:Vector2=(pos+direction.normalized()*gap).snapped(Vector2(.25,.25))
					if _safe(plan,trial,20.,entry,false) and trial.distance_to(zone)>=44. and not parts.any(func(p):return trial.distance_to(Vector2(p.pos))<Vector2(p.foot).length()*.5+22.) and not points.any(func(p):return trial.distance_to(p)<60.):
						point=trial;break
				if not point.is_finite():break
			if str(part.role) in ["waypost_map_lectern","waypost_radio_bench"]:
				point=Vector2.INF
				for offset in [Vector2(0,58),Vector2(55,30),Vector2(-55,30),Vector2(65,0),Vector2(-65,0)]:
					var trial:Vector2=(pos+offset).snapped(Vector2(.25,.25))
					if _safe(plan,trial,20.,entry,false) and trial.distance_to(zone)>=44. and not parts.any(func(p):return trial.distance_to(Vector2(p.pos))<Vector2(p.foot).length()*.5+22.) and not points.any(func(p):return trial.distance_to(p)<60.):
						point=trial;break
				if not point.is_finite():break
			if str(entry.id)=="side_medical_camp":
				point=Vector2.INF
				var side_gap:=float(part.width)*.5+43.
				for offset in ([Vector2(side_gap,14),Vector2(-side_gap,14),Vector2(side_gap,35),Vector2(-side_gap,35),Vector2(0,side_gap+12)] if compact else [Vector2(side_gap,14),Vector2(-side_gap,14),Vector2(side_gap,35),Vector2(-side_gap,35)]):
					var trial:Vector2=(pos+offset).snapped(Vector2(.25,.25))
					var approach:=trial+Vector2(0,26.)
					if not _safe(plan,trial,25.,entry,false) or not _safe(plan,approach,25.,entry,false) or trial.distance_to(zone)<45. or trial.distance_to(zone)>245. or parts.any(func(p):return trial.distance_to(Vector2(p.pos))<float(p.width)*.5+35. or approach.distance_to(Vector2(p.pos))<Vector2(p.foot).length()*.5+22.) or points.any(func(p):return trial.distance_to(p)<82.):continue
					point=trial;break
				if not point.is_finite():break
			# The original growth sprites are broad. Place them beside a
			# furnishing on visible ground, not apparently on its surface.
			if str(entry.id)=="side_infected_camp":
				point=Vector2.INF
				var side_gap:=float(part.width)*.5+48.
				for offset in [Vector2(side_gap,18),Vector2(-side_gap,18),Vector2(side_gap,36),Vector2(-side_gap,36),Vector2(0,side_gap*.8)]:
					var trial:Vector2=(pos+offset).snapped(Vector2(.25,.25))
					if not _safe(plan,trial,32.,entry,false) or trial.distance_to(zone)<45. or trial.distance_to(zone)>245. or parts.any(func(p):return trial.distance_to(Vector2(p.pos))<float(p.width)*.5+39.) or points.any(func(p):return trial.distance_to(p)<84.):continue
					point=trial;break
				if not point.is_finite():break
			if str(part.role)=="field_receiver_hut":
				point=Vector2.INF
				var side_gap:=float(part.width)*.5+34.
				for offset in [Vector2(side_gap,0),Vector2(-side_gap,0),Vector2(side_gap*.86,40),Vector2(-side_gap*.86,40),Vector2(0,side_gap)]:
					var trial:Vector2=(pos+offset).snapped(Vector2(.25,.25))
					if _safe(plan,trial,20.,entry,false) and trial.distance_to(zone)>=85. and not parts.any(func(p):return trial.distance_to(Vector2(p.pos))<Vector2(p.foot).length()*.5+18.) and not points.any(func(p):return trial.distance_to(p)<60.):
						point=trial;break
				if not point.is_finite():break
			# The tall meeting sign must sit on visible ground beside the
			# shelter, never appear to be planted on its roof.
			if str(part.role)=="mia_rest_shelter":
				point=Vector2.INF
				var side_gap:=float(part.width)*.5+34.
				for offset in [Vector2(side_gap,0),Vector2(-side_gap,0),Vector2(side_gap*.86,40),Vector2(-side_gap*.86,40),Vector2(0,side_gap)]:
					var trial:Vector2=(pos+offset).snapped(Vector2(.25,.25))
					if not _safe(plan,trial,20.,entry,false) or trial.distance_to(zone)<44. or parts.any(func(p):return trial.distance_to(Vector2(p.pos))<Vector2(p.foot).length()*.5+18.) or points.any(func(p):return trial.distance_to(p)<60.):continue
					var clear_walk:=true
					for j in 17:
						var at:Vector2=(zone+Vector2(70,-22)).lerp(trial,float(j)/16.)
						if not _safe(plan,at,12.,entry,false) or parts.any(func(p):return Rect2(Vector2(p.pos)-Vector2(p.foot)*.5,p.foot).grow(18.).has_point(at)):clear_walk=false;break
					if clear_walk:point=trial;break
				if not point.is_finite():break
			if not _safe(plan,point,20.,entry,false) or point.distance_to(zone)<44. or parts.any(func(p):return point.distance_to(Vector2(p.pos))<Vector2(p.foot).length()*.5+18.) or points.any(func(p):return point.distance_to(p)<60.):break
			points.append(point)
		if points.size()!=definitions.size():continue
		var access:=_access_path(plan,entry,zone,parts)
		# An isolated postal yard still has a worn approach from its own bins.
		# Do not invent a long trail across water or solid props when none connects.
		if str(entry.id) in ["side_postal","side_delta_drying"] and access.size()<2:
			for endpoint in points:
				var clear:=true
				for n in 13:
					var at:Vector2=zone.lerp(endpoint,float(n)/12.)
					if not _safe(plan,at,14.,entry,false) or parts.any(func(p):return Rect2(Vector2(p.pos)-Vector2(p.foot)*.5,p.foot).grow(13.).has_point(at)):
						clear=false;break
				if clear:
					access=PackedVector2Array([endpoint,endpoint.lerp(zone,.45),zone]);break
		return {"anchor":zone,"parts":parts,"parcel_points":points,"access_path":access}
	return {}

# Wear is in the existing terrain material, not an opaque rectangular
# overlay. Soft, noisy edge, deterministic seed and existing ground sources.
static func _paint_compound_soil(plan:Dictionary,bounds:Rect2,sid:int,wreck:=false)->void:
	var splat:Image=plan.get("noise_data",{}).get("splat")
	if splat==null:return
	var sx:=float(splat.get_width())/float(plan.map_width)
	var sy:=float(splat.get_height())/float(plan.map_height)
	var center:=bounds.get_center()
	var half:=bounds.size*.50
	var wear:=FastNoiseLite.new();wear.seed=int(plan.seed)+sid*193;wear.frequency=.027;wear.fractal_octaves=2
	for y in range(maxi(0,floori(bounds.position.y*sy)),mini(splat.get_height(),ceili(bounds.end.y*sy))):
		for x in range(maxi(0,floori(bounds.position.x*sx)),mini(splat.get_width(),ceili(bounds.end.x*sx))):
			var p:=Vector2(float(x)/sx,float(y)/sy)
			var q:Vector2=(p-center)/half
			# A softly squared work yard, with organic boundary and variations.
			var d:=pow(pow(absf(q.x),3.)+pow(absf(q.y),3.),1./3.)
			if wreck:d=Vector2(q.x,(q.y-q.x*.35)*2.1).length()
			var noise:=wear.get_noise_2dv(p)
			var amount:float=(1.-smoothstep(.65,1.02,d+noise*.14))*(.84+noise*.08)
			if amount<.02:continue
			if RiverGenerator.is_in_river_corridor(plan.rivers,p,12.):continue
			if plan.ponds.any(func(pond):return p.distance_to(Vector2(pond.pos))<float(pond.get("radius",120.))+9.):continue
			if plan.rice_paddies.any(func(district):return RicePaddyFields.contains_district(district,p,4.)):continue
			var c:=splat.get_pixel(x,y)
			splat.set_pixel(x,y,c.lerp(Color(.07,.70,.06,.17) if wreck else Color(.12,.67,.06,.15),clampf(amount,0.,1.)))

# Sites are constructed courtyards, not scattered items. Use the actual
# bounds of the authored buildings. The ground edging is purely a surface
# detail; only placed timber modules have matching real collision.
static func _compound_bounds(anchor:Vector2,parts:Array)->Rect2:
	var bounds:=Rect2(anchor-Vector2(70,50),Vector2(140,100))
	for part in parts:
		var foot:Vector2=part.foot
		bounds=bounds.merge(Rect2(Vector2(part.pos)-foot*.5,foot))
	return bounds.grow(58.)

static func _compound_border(plan:Dictionary,station:Dictionary,placement:Dictionary,bounds:Rect2)->Array:
	var result:Array=[]
	# Authored surface's actual retaining edge is inset inside its texture.
	var edge:=Rect2(bounds.position+Vector2(bounds.size.x*.075,bounds.size.y*.09),Vector2(bounds.size.x*.85,bounds.size.y*.77))
	var parts:Array=placement.parts
	var path:PackedVector2Array=placement.access_path
	var points:Array=placement.get("receipt_points",[])+placement.get("stage_points",[])+placement.get("archive_points",[])+placement.get("rescue_prep_points",[])+placement.get("inventory_points",[])+placement.get("support_points",[])+[placement.anchor,station.pos]
	# Long visual runs use the same authored ground axes as the courtyard.
	# Interrupt at existing roads, current interactions and natural terrain.
	for side in 4:
		var horizontal:=side%2==0
		var distance:=edge.size.x if horizontal else edge.size.y
		var count:=maxi(1,floori((distance-16.)/70.))
		var run:Array=[]
		for i in count:
			var along:float=(float(i)+.5)*70.+(distance-float(count)*70.)*.5
			var pos:=Vector2(edge.position.x+along,edge.position.y if side==0 else edge.end.y) if horizontal else Vector2(edge.end.x if side==1 else edge.position.x,edge.position.y+along)
			pos=pos.snapped(Vector2(.25,.25))
			var foot:=Vector2(65,13) if horizontal else Vector2(15,62)
			var reserve:=foot.length()*.5+5.
			var clear:=_safe(plan,pos,reserve,station,true)
			for other in parts:
				if Rect2(pos-foot*.5,foot).grow(10.).intersects(Rect2(Vector2(other.pos)-Vector2(other.foot)*.5,other.foot)):clear=false;break
			for point in points:
				if pos.distance_to(Vector2(point))<reserve+43.:clear=false;break
			for j in range(path.size()-1):
				if Geometry2D.get_closest_point_to_segment(pos,path[j],path[j+1]).distance_to(pos)<reserve+35.:clear=false;break
			for other in result:
				if Rect2(pos-foot*.5,foot).grow(4.).intersects(Rect2(Vector2(other.pos)-Vector2(other.foot)*.5,other.foot)):clear=false;break
			if clear:
				run.append({"role":"compound_border_%d_%d"%[side,i],"art":"compound_fence_h.svg" if horizontal else "compound_fence_v.svg","pos":pos,"width":76. if horizontal else 34.,"foot":foot,"anchor":.78 if horizontal else .65,"shadow_kind":"sandbags"})
			else:
				if run.size()>=2:result.append_array(run)
				run=[]
		if run.size()>=2:result.append_array(run)
	# In a cramped procedural sector, use a short joined run of the same
	# authored modules instead of insisting on full-width wall sections.
	if result.size()<2:
		result.append_array(_compact_border(plan,station,placement,edge,points,result))
	# Find a real crossing of the courtyard edge on the existing tracks.
	# Starting the access segment inside the yard is not an entrance.
	var corners:=[edge.position,Vector2(edge.end.x,edge.position.y),edge.end,Vector2(edge.position.x,edge.end.y)]
	var entrances:Array=[]
	for track in plan.trails+[path]:
		for i in range(track.size()-1):
			for side in 4:
				var hit:Variant=Geometry2D.segment_intersects_segment(track[i],track[i+1],corners[side],corners[(side+1)%4])
				if hit==null:continue
				entrances.append({"pos":Vector2(hit),"dir":Vector2(track[i]).direction_to(Vector2(track[i+1])),"score":Vector2(hit).distance_squared_to(Vector2(path[0]))})
	entrances.sort_custom(func(a,b):return float(a.score)<float(b.score))
	for crossing in entrances:
		var enter:Vector2=crossing.pos
		var dir:Vector2=crossing.dir
		if dir.length_squared()<.1:continue
		var entries:Array=[]
		for side in [-1.,1.]:
			var pos:Vector2=(enter+dir.orthogonal()*48.*float(side)).snapped(Vector2(.25,.25))
			var foot:=Vector2(12,10)
			var clear:=_safe(plan,pos,12.,station,false)
			for other in parts+result:
				if Rect2(pos-foot*.5,foot).grow(12.).intersects(Rect2(Vector2(other.pos)-Vector2(other.foot)*.5,other.foot)):clear=false;break
			for point in points:
				if pos.distance_to(Vector2(point))<42.:clear=false;break
			if clear:entries.append({"role":"compound_entry_"+str(entries.size()),"art":"compound_entry.svg","pos":pos,"width":33.,"foot":foot,"anchor":.91,"shadow_kind":"flag"})
		if entries.size()==2:
			result.append_array(entries)
			break
	return result

static func _compact_border(plan:Dictionary,station:Dictionary,placement:Dictionary,edge:Rect2,points:Array,existing:Array)->Array:
	var parts:Array=placement.parts
	var path:PackedVector2Array=placement.access_path
	for side in 4:
		var horizontal:=side%2==0
		var distance:=edge.size.x if horizontal else edge.size.y
		var foot:=Vector2(32,11) if horizontal else Vector2(10,33)
		for inset in [0.,-23.,23.,-43.,43.]:
			for i in maxi(1,floori((distance-45.)/45.)):
				var along:=36.+float(i)*45.
				var direction:=Vector2.RIGHT if horizontal else Vector2.DOWN
				var center:=Vector2(edge.position.x+along,edge.position.y+float(inset) if side==0 else edge.end.y-float(inset)) if horizontal else Vector2(edge.end.x-float(inset) if side==1 else edge.position.x+float(inset),edge.position.y+along)
				var pair:Array=[]
				for j in 2:
					var pos:Vector2=(center+direction*(float(j)-.5)*35.).snapped(Vector2(.25,.25))
					var clear:=_safe(plan,pos,foot.length()*.5+3.,station,true)
					for other in parts+existing:
						if Rect2(pos-foot*.5,foot).grow(9.).intersects(Rect2(Vector2(other.pos)-Vector2(other.foot)*.5,other.foot)):clear=false;break
					for point in points:
						if pos.distance_to(Vector2(point))<foot.length()*.5+38.:clear=false;break
					for k in range(path.size()-1):
						if Geometry2D.get_closest_point_to_segment(pos,path[k],path[k+1]).distance_to(pos)<foot.length()*.5+35.:clear=false;break
					if not clear:break
					pair.append({"role":"compound_compact_%d_%d"%[side,j],"art":"compound_fence_h.svg" if horizontal else "compound_fence_v.svg","pos":pos,"width":38. if horizontal else 18.,"foot":foot,"anchor":.78 if horizontal else .65,"shadow_kind":"sandbags"})
				if pair.size()==2:return pair
	return []

# The archive has an actual office, separate incoming-journal shelf and
# three record stations. The existing final registry remains at its zone.
static func _archive_site(plan:Dictionary,station:Dictionary)->Dictionary:
	var zone:Vector2=station.pos
	var direct:=_archive_layout(plan,station,zone)
	if not direct.is_empty():return direct
	for radius in [95.,150.,210.]:
		for step in 12:
			var center:Vector2=(zone+Vector2.from_angle(float(step)*TAU/12.)*radius).snapped(Vector2(.25,.25))
			var nearby:=_archive_layout(plan,station,center)
			if not nearby.is_empty():return nearby
	return {}

static func _rescue_site(plan:Dictionary,station:Dictionary)->Dictionary:
	var zone:Vector2=station.pos
	var direct:=_archive_layout(plan,station,zone,"rescue")
	if not direct.is_empty():return direct
	for radius in [85.,130.,165.]:
		for step in 12:
			var center:Vector2=(zone+Vector2.from_angle(float(step)*TAU/12.)*radius).snapped(Vector2(.25,.25))
			var nearby:=_archive_layout(plan,station,center,"rescue")
			if not nearby.is_empty():return nearby
	return {}

static func _radio_site(plan:Dictionary,station:Dictionary)->Dictionary:
	var zone:Vector2=station.pos
	var direct:=_archive_layout(plan,station,zone,"upload")
	if not direct.is_empty():return direct
	for radius in [95.,150.,200.]:
		for step in 12:
			var center:Vector2=(zone+Vector2.from_angle(float(step)*TAU/12.)*radius).snapped(Vector2(.25,.25))
			var nearby:=_archive_layout(plan,station,center,"upload")
			if not nearby.is_empty():return nearby
	return {}

static func _power_site(plan:Dictionary,station:Dictionary)->Dictionary:
	var zone:Vector2=station.pos
	var direct:=_archive_layout(plan,station,zone,"sov_power")
	if not direct.is_empty():return direct
	for radius in [75.,120.,160.]:
		for step in 12:
			var center:Vector2=(zone+Vector2.from_angle(float(step)*TAU/12.)*radius).snapped(Vector2(.25,.25))
			var nearby:=_archive_layout(plan,station,center,"sov_power")
			if not nearby.is_empty():return nearby
	return {}

static func _warehouse_site(plan:Dictionary,station:Dictionary)->Dictionary:
	var zone:Vector2=station.pos
	var direct:=_archive_layout(plan,station,zone,"warehouse")
	if not direct.is_empty():return direct
	for radius in [95.,150.,200.]:
		for step in 12:
			var center:Vector2=(zone+Vector2.from_angle(float(step)*TAU/12.)*radius).snapped(Vector2(.25,.25))
			var nearby:=_archive_layout(plan,station,center,"warehouse")
			if not nearby.is_empty():return nearby
	return {}

# A small permanent survey office on a real trail, not a compound.
# Cache locations remain secret and are still generated independently.
static func _search_layout(plan:Dictionary,station:Dictionary)->Dictionary:
	var zone:Vector2=station.pos
	if not _safe(plan,zone,35.,station,false):return {}
	var half:=Vector2(115,82)
	if not _terrace_clear(plan,zone,station,half):half=Vector2(75,61)
	if not _terrace_clear(plan,zone,station,half):return {}
	for compact in [false,true]:
		for step in 24:
			var turn:=float(step)*TAU/24.
			var parts:Array=[]
			for definition in SEARCH_PARTS:
				var item:Dictionary=definition.duplicate()
				if compact:
					item.width=float(item.width)*.90;item.foot=Vector2(item.foot)*.90
				var foot:Vector2=item.foot
				var placed:=false
				for off in ([0.,PI/6.,-PI/6.,PI/3.,-PI/3.,PI/2.,-PI/2.] if compact else [0.]):
					for factor in ([1.,.92,1.14,1.30] if compact else [1.]):
						var pos:Vector2=(zone+Vector2(item.at).rotated(turn+float(off))*float(factor)).snapped(Vector2(.25,.25))
						if not _safe(plan,pos,maxf(foot.length()*.5+14.,float(item.width)*.5+3.),station,true) or _overlap_part(pos,foot,parts) or pos.distance_to(zone)<foot.length()*.5+42.:continue
						item["pos"]=pos;parts.append(item);placed=true;break
					if placed:break
				if not placed:break
			if parts.size()!=2:continue
			var board:Dictionary=parts[1]
			var point:=Vector2.INF
			var reach:=maxf(Vector2(board.foot).length()*.5+28.,float(board.width)*.5+24.)
			for dir in [Vector2(-.42,.91),Vector2(.16,.99),Vector2(-.75,.65),Vector2(.75,.65),Vector2(-1,0),Vector2(1,0)]:
				var trial:Vector2=(Vector2(board.pos)+dir.normalized()*reach).snapped(Vector2(.25,.25))
				if not _safe(plan,trial,28.,station,false) or parts.any(func(p):return trial.distance_to(Vector2(p.pos))<Vector2(p.foot).length()*.5+23.):continue
				point=trial;break
			if not point.is_finite():continue
			var access:=_access_path(plan,station,zone,parts)
			if access.size()<2:continue
			return {"anchor":zone,"parts":parts,"stage_points":[zone,point],"expanded":true,"access_path":access,"terrace_half":half}
	return {}

# Distinct natural infected habitats, never buildings or fences.
# Trace points are beside the actual stump, log and mossy rocks.
# Roadside loading and dispatch, with a large clear departure area.
# No perimeter fence can close the vehicle approach.
static func _escort_departure_layout(plan:Dictionary,station:Dictionary)->Dictionary:
	var zone:Vector2=station.pos
	if not _safe(plan,zone,55.,station,false):return {}
	var half:=Vector2(128,96)
	if not _terrace_clear(plan,zone,station,half):half=Vector2(80,65)
	if not _terrace_clear(plan,zone,station,half):return {}
	for compact in [false,true]:
		for step in 24:
			var turn:=float(step)*TAU/24.
			var parts:Array=[]
			for definition in ESCORT_PARTS:
				var item:Dictionary=definition.duplicate()
				if compact:
					item.width=float(item.width)*.90;item.foot=Vector2(item.foot)*.90
				var foot:Vector2=item.foot
				var placed:=false
				for off in ([0.,PI/6.,-PI/6.,PI/3.,-PI/3.,PI/2.,-PI/2.] if compact else [0.]):
					for factor in ([1.,.92,1.14,1.30] if compact else [1.]):
						var pos:Vector2=(zone+Vector2(item.at).rotated(turn+float(off))*float(factor)).snapped(Vector2(.25,.25))
						if not _safe(plan,pos,maxf(foot.length()*.5+14.,float(item.width)*.5+3.),station,true) or _overlap_part(pos,foot,parts) or pos.distance_to(zone)<foot.length()*.5+70.:continue
						item["pos"]=pos;parts.append(item);placed=true;break
					if placed:break
				if not placed:break
			if parts.size()!=2:continue
			var actions:Array[Vector2]=[]
			for part in parts:
				var point:=Vector2.INF
				var reach:=maxf(Vector2(part.foot).length()*.5+28.,float(part.width)*.5+22.)
				for dir in [Vector2(-.42,.91),Vector2(.16,.99),Vector2(-.75,.65),Vector2(.75,.65),Vector2(-1,0),Vector2(1,0)]:
					var trial:Vector2=(Vector2(part.pos)+dir.normalized()*reach).snapped(Vector2(.25,.25))
					if not _safe(plan,trial,28.,station,false) or parts.any(func(p):return trial.distance_to(Vector2(p.pos))<Vector2(p.foot).length()*.5+22.) or trial.distance_to(zone)<48.:continue
					point=trial;break
				if not point.is_finite():break
				actions.append(point)
			if actions.size()!=2:continue
			var access:=_access_path(plan,station,zone,parts)
			if access.size()<2:continue
			return {"anchor":zone,"parts":parts,"stage_points":[actions[0]],"escort_check":actions[1],"expanded":true,"access_path":access,"terrace_half":half}
	return {}

static func _nest_forest_layout(plan:Dictionary,station:Dictionary)->Dictionary:
	var zone:Vector2=station.pos
	if not _safe(plan,zone,35.,station,false):return {}
	var half:=Vector2(120,98)
	if not _terrace_clear(plan,zone,station,half):half=Vector2(75,61)
	if not _terrace_clear(plan,zone,station,half):return {}
	for step in 24:
		var turn:=float(step)*TAU/24.
		var parts:Array=[]
		for definition in NEST_FOREST_PARTS:
			var item:Dictionary=definition.duplicate()
			var pos:Vector2=(zone+Vector2(item.at).rotated(turn)).snapped(Vector2(.25,.25))
			var foot:Vector2=item.foot
			if not _safe(plan,pos,maxf(foot.length()*.5+14.,float(item.width)*.5+3.),station,true) or _overlap_part(pos,foot,parts):break
			item["pos"]=pos;parts.append(item)
		if parts.size()!=3:continue
		var points:Array[Vector2]=[]
		for part in parts:
			var pos:Vector2=part.pos
			var point:Vector2=(pos+pos.direction_to(zone)*(Vector2(part.foot).length()*.5+28.)).snapped(Vector2(.25,.25))
			if not _safe(plan,point,28.,station,false) or parts.any(func(p):return point.distance_to(Vector2(p.pos))<Vector2(p.foot).length()*.5+22.):break
			points.append(point)
		if points.size()!=3:continue
		var access:=_access_path(plan,station,zone,parts)
		if access.size()<2:continue
		return {"anchor":zone,"parts":parts,"trace_points":points,"expanded":true,"access_path":access,"terrace_half":half}
	return {}

# Distinct roadside places, with independent safe placement instead of
# requiring a single rigid triangle to fit around the existing game zone.
static func _road_route_layout(plan:Dictionary,station:Dictionary)->Dictionary:
	var zone:Vector2=station.pos
	if not _safe(plan,zone,35.,station,false):return {}
	var half:=Vector2(95,75)
	if not _terrace_clear(plan,zone,station,half):half=Vector2(60,48)
	if not _terrace_clear(plan,zone,station,half):return {}
	for layout in 24:
		var parts:Array=[]
		var actions:Array[Vector2]=[]
		for definition in ROUTE_PARTS:
			var item:Dictionary=definition.duplicate()
			if layout>=12 and str(item.role)=="route_office":
				item.width=float(item.width)*.90;item.foot=Vector2(item.foot)*.90
			var placed:=false
			for turn in [0.,PI/6.,-PI/6.,PI/3.,-PI/3.,PI/2.,-PI/2.,PI]:
				for factor in ([1.,1.24,.90,1.42,1.60,.82] if layout>=12 else [1.,1.24,.90,1.42]):
					var pos:Vector2=(zone+Vector2(item.at).rotated(float(layout)*TAU/12.+float(turn))*float(factor)).snapped(Vector2(.25,.25))
					var foot:Vector2=item.foot
					var reserve:=maxf(foot.length()*.5+14.,float(item.width)*.5+3.)
					if Rect2(zone-Vector2(115,28),Vector2(230,56)).grow(reserve).has_point(pos) or not _safe(plan,pos,reserve,station,true) or _overlap_part(pos,foot,parts):continue
					var point:Vector2=(pos+pos.direction_to(zone)*(foot.length()*.5+28.)).snapped(Vector2(.25,.25))
					if str(item.role)=="route_office":
						point=Vector2.INF
						for dir in [Vector2(-.42,.91),Vector2(.16,.99),Vector2(-.75,.65),Vector2(.75,.65),Vector2(-1,0),Vector2(1,0)]:
							var trial:Vector2=(pos+dir.normalized()*maxf(foot.length()*.5+30.,float(item.width)*.5+22.)).snapped(Vector2(.25,.25))
							if not _safe(plan,trial,28.,station,false) or Rect2(zone-Vector2(128,38),Vector2(256,76)).has_point(trial) or parts.any(func(p):return trial.distance_to(Vector2(p.pos))<Vector2(p.foot).length()*.5+22.) or actions.any(func(p):return trial.distance_to(p)<100.):continue
							point=trial;break
					if not point.is_finite() or Rect2(zone-Vector2(128,38),Vector2(256,76)).has_point(point) or not _safe(plan,point,28.,station,false) or parts.any(func(p):return point.distance_to(Vector2(p.pos))<Vector2(p.foot).length()*.5+22.) or actions.any(func(p):return point.distance_to(p)<100. or pos.distance_to(p)<reserve+18.):continue
					item["pos"]=pos;parts.append(item);actions.append(point);placed=true;break
				if placed:break
			if not placed:break
		if parts.size()!=3:continue
		var access:=_access_path(plan,station,zone,parts)
		var paths:Array[PackedVector2Array]=[]
		for point in actions:
			var branch:=_access_path(plan,station,point,parts)
			if branch.size()>=2:paths.append(branch)
		if access.size()<2 and not paths.is_empty():access=paths[0]
		if access.size()<2:continue
		if paths.size()<2:
			for point in actions:
				var clear:=true
				for j in 13:
					var at:=zone.lerp(point,float(j)/12.)
					if not _safe(plan,at,15.,station,false) or parts.any(func(p):return at.distance_to(Vector2(p.pos))<Vector2(p.foot).length()*.5+18.):clear=false;break
				if clear:paths.append(PackedVector2Array([zone,point]))
				if paths.size()>=2:break
		return {"anchor":zone,"parts":parts,"stage_points":actions,"sector_paths":paths,"expanded":true,"access_path":access,"terrace_half":half}
	return {}

# Some generated stations are beside dense, reserved terrain. Keep both
# archive interactions in a nearby viable yard rather than returning an
# empty field. The smaller variant still contains both actual departments.
static func _depot_site(plan:Dictionary,station:Dictionary)->Dictionary:
	var zone:Vector2=station.pos
	var direct:=_archive_layout(plan,station,zone,"depot")
	if not direct.is_empty():return direct
	for radius in [95.,150.]:
		for step in 8:
			var center:Vector2=(zone+Vector2.from_angle(float(step)*TAU/8.)*radius).snapped(Vector2(.25,.25))
			if not _safe(plan,center,40.,station,false):continue
			var nearby:=_archive_layout(plan,station,center,"depot_compact")
			if not nearby.is_empty():return nearby
	return _archive_layout(plan,station,zone,"depot_compact")

# Join the two porch yards to the village meeting place, following
# the actual walkable terrain rather than drawing a road through a house.
static func _village_track(plan:Dictionary,station:Dictionary,center:Vector2,point:Vector2,parts:Array)->PackedVector2Array:
	var axis:=center.direction_to(point)
	for bend in [0.,36.,-36.,72.,-72.,108.,-108.]:
		var path:=PackedVector2Array([center,center.lerp(point,.5)+axis.orthogonal()*float(bend),point])
		var clear:=true
		for segment in 2:
			var count:=maxi(1,ceili(path[segment].distance_to(path[segment+1])/18.))
			for j in count+1:
				var at:=path[segment].lerp(path[segment+1],float(j)/count)
				if not _safe(plan,at,18.,station,false) or parts.any(func(p):return at.distance_to(Vector2(p.pos))<Vector2(p.foot).length()*.5+22.):clear=false;break
			if not clear:break
		if clear:return path
	return PackedVector2Array()

static func _archive_layout(plan:Dictionary,station:Dictionary,center:Vector2,kind:String="boss")->Dictionary:
	var zone:Vector2=station.pos
	var archive:=kind=="boss"
	var rescue:=kind=="rescue"
	var radio:=kind=="upload"
	var power:=kind=="sov_power"
	var wreck:=kind=="wreck"
	var warehouse:=kind=="warehouse"
	var village:=kind=="village"
	var training:=kind=="training"
	var depot:=kind in ["depot","depot_compact"]
	var depot_compact:=kind=="depot_compact"
	var support:=kind=="support"
	var definitions:Array=POWER_PARTS if power else (RESCUE_PARTS if rescue else (RADIO_PARTS if radio else (WRECK_PARTS if wreck else (WAREHOUSE_PARTS if warehouse else (VILLAGE_PARTS if village else (TRAINING_PARTS if training else ((DEPOT_PARTS.slice(0,2) if depot_compact else DEPOT_PARTS) if depot else (SUPPORT_RELAY_PARTS if support else ARCHIVE_PARTS))))))))
	var action_count:=3 if rescue or wreck or training or support else (2 if radio or village or depot or power else (4 if warehouse else 5))
	var required:=2 if depot_compact else (3 if village or training or depot or support or power else (4 if rescue or radio or wreck else 5))
	if not _safe(plan,center,40.,station,false):return {}
	var half:=Vector2.ZERO
	for candidate in [Vector2(205,170),Vector2(175,144),Vector2(154,125),Vector2(124,100),Vector2(97,80),Vector2(75,61)]:
		if _terrace_clear(plan,center,station,candidate):half=candidate;break
	if half==Vector2.ZERO:return {}
	var fallback:Dictionary={}
	var valid_compounds:=0
	for compact in [false,true]:
		for step in 24:
			var turn:=float(step)*TAU/24.
			var parts:Array=[]
			var valid:=true
			for i in definitions.size():
				var item:Dictionary=definitions[i].duplicate()
				if compact and ((archive or radio or power) and i<2 or warehouse and i in [0,4] or rescue and i in [0,3] or training and i in [1,2] or support and i in [0,1] or depot and not depot_compact and i<3):
					item.width=float(item.width)*.90
					item.foot=Vector2(item.foot)*.90
					item.at=Vector2(item.at)*.93
				if village and compact:
					item.width=float(item.width)*(.89 if i<2 else 1.)
					item.foot=Vector2(item.foot)*(.89 if i<2 else 1.)
					item.at=Vector2(item.at)*.93
				if depot_compact:
					item.width=float(item.width)*.88
					item.foot=Vector2(item.foot)*.88
					item.at=Vector2(item.at)*.85
				var placed:=false
				for deviation in ([0.,PI/12.,-PI/12.,PI/6.,-PI/6.,PI/4.,-PI/4.,PI/2.,-PI/2.] if (village or archive or radio or warehouse or rescue or training or depot or support or power) and compact else ([0.,PI/12.,-PI/12.,PI/6.,-PI/6.,PI/4.,-PI/4.] if compact or i>=required else [0.])):
					for factor in ([1.,1.16,.90,1.26,1.42] if (village or archive or radio or warehouse or rescue or training or depot or support or power) and (compact or i>=required) else ([1.,1.16,.90,1.26] if compact or i>=required else [1.])):
						var pos:Vector2=(center+Vector2(item.at).rotated(turn+float(deviation))*float(factor)).snapped(Vector2(.25,.25))
						var foot:Vector2=item.foot
						var reserve:=maxf(foot.length()*.5+14.,float(item.width)*.5+3.)
						if pos.distance_to(center)<reserve+52. or pos.distance_to(zone)<reserve+(65. if rescue else 44.) or not _safe(plan,pos,reserve,station,true) or _overlap_part(pos,foot,parts):continue
						item["pos"]=pos;parts.append(item);placed=true;break
					if placed:break
				if not placed and i<required:valid=false;break
			if not valid or parts.size()<required:continue
			var actions:Array[Vector2]=[]
			for part in parts.slice(0,action_count):
				var point:Vector2=(Vector2(part.pos)+Vector2(part.pos).direction_to(center)*(Vector2(part.foot).length()*.5+(35. if village else 25.))).snapped(Vector2(.25,.25))
				if radio or power or (warehouse and str(part.role)=="warehouse_admin") or (rescue and str(part.role)=="rescue_intake") or (training and str(part.role) in ["training_class","training_benches"]) or depot or (support and str(part.role) in ["support_journal_hall","support_lantern_shelter"]):
					# An operator stands in front of the work bay, never
					# appears to stand on its roof at the control note.
					point=Vector2.INF
					var reach:=maxf(Vector2(part.foot).length()*.5+30.,float(part.width)*.5+22.)
					for dir in [Vector2(-.42,.91),Vector2(.16,.99),Vector2(-.75,.65),Vector2(.75,.65),Vector2(-1,0),Vector2(1,0)]:
						var trial:Vector2=(Vector2(part.pos)+dir.normalized()*reach).snapped(Vector2(.25,.25))
						if trial.distance_to(zone)>=42. and _safe(plan,trial,28.,station,false) and not parts.any(func(p):return trial.distance_to(Vector2(p.pos))<Vector2(p.foot).length()*.5+22.) and not actions.any(func(p):return trial.distance_to(p)<66.):
							point=trial;break
				if village:
					# Place survey stops in the actual front porch/door yard,
					# never behind the house merely towards a map center.
					var porch:float=Vector2(part.foot).length()*.5+35.
					point=Vector2.INF
					for dir in [Vector2(-.42,.91),Vector2(-.70,.72),Vector2(.16,.99),Vector2(-.91,.42)]:
						var trial:Vector2=(Vector2(part.pos)+dir.normalized()*porch).snapped(Vector2(.25,.25))
						if trial.distance_to(zone)>=120. and _safe(plan,trial,28.,station,false) and not parts.any(func(p):return trial.distance_to(Vector2(p.pos))<Vector2(p.foot).length()*.5+24.) and not actions.any(func(p):return trial.distance_to(p)<120.):
							point=trial;break
				if not point.is_finite() or point.distance_to(zone)<(120. if village else (84. if wreck else (57. if rescue else 42.))) or not _safe(plan,point,28.,station,false) or parts.any(func(p):return point.distance_to(Vector2(p.pos))<Vector2(p.foot).length()*.5+19.) or actions.any(func(p):return point.distance_to(p)<(120. if village else (94. if wreck else 66.))):valid=false;break
				actions.append(point)
			if not valid or actions.size()!=action_count:continue
			var access:=_access_path(plan,station,center,parts)
			if access.size()<2:continue
			var candidate:Dictionary={"anchor":center,"parts":parts,"stage_points":([actions[0],actions[2]] if rescue else ([actions[0]] if wreck or warehouse else actions.slice(0,2))),"archive_points":([] if rescue or radio or wreck or warehouse else actions.slice(2,5)),"rescue_prep_points":(actions.slice(0,2) if rescue else []),"plane_record_points":(actions.slice(1,3) if wreck else []),"inventory_points":(actions.slice(1,4) if warehouse else []),"expanded":true,"access_path":access,"terrace_half":half}
			if wreck:return candidate
			if depot:
				candidate["stage_points"]=[actions[0],actions[0],actions[1]]
				candidate["archive_points"]=[]
				if depot_compact:return candidate
			if support:
				candidate["stage_points"]=[actions[0]]
				candidate["support_points"]=actions.slice(1,3)
				candidate["archive_points"]=[]
			if training:
				candidate["stage_points"]=actions
				candidate["archive_points"]=[]
				return candidate
			if village:
				var extra_paths:Array[PackedVector2Array]=[]
				for point in actions:
					var sector_path:=_village_track(plan,station,center,point,parts)
					if sector_path.size()<2:sector_path=_access_path(plan,station,point,parts)
					if sector_path.size()>=2:extra_paths.append(sector_path)
				if extra_paths.size()!=2:continue
				candidate["stage_points"]=[]
				candidate["archive_points"]=[]
				candidate["survey_points"]=[actions[0],actions[1],zone]
				candidate["sector_paths"]=extra_paths
				return candidate
			var border:=_compound_border(plan,station,candidate,_compound_bounds(center,parts))
			valid_compounds+=1
			if border.size()>=8:return candidate
			if fallback.is_empty() or border.size()>int(fallback.get("border_score",-1)):
				candidate["border_score"]=border.size();fallback=candidate
			if valid_compounds>=8 and int(fallback.get("border_score",0))>=2:return fallback
			if valid_compounds>=14:return fallback
	return fallback

# The pole remains the real, original objective. Two physical work points
# serve the existing journal and folded-banner interactions, not new tasks.
static func _capture_site(plan:Dictionary,station:Dictionary)->Dictionary:
	var zone:Vector2=station.pos
	var direct:=_capture_layout(plan,station,zone)
	if not direct.is_empty():return direct
	# On cramped terrain create an adjoining signal yard instead of
	# overriding the original pole or drawing a slope through scenery.
	for radius in [105.,155.,210.]:
		for step in 12:
			var center:Vector2=(zone+Vector2.from_angle(float(step)*TAU/12.)*radius).snapped(Vector2(.25,.25))
			var nearby:=_capture_layout(plan,station,center)
			if not nearby.is_empty():return nearby
	return {}

static func _capture_layout(plan:Dictionary,station:Dictionary,center:Vector2)->Dictionary:
	var zone:Vector2=station.pos
	if not _safe(plan,center,40.,station,false):return {}
	var half:=Vector2.ZERO
	for candidate in [Vector2(196,166),Vector2(175,144),Vector2(154,125),Vector2(130,105),Vector2(110,90),Vector2(92,78),Vector2(72,59),Vector2(60,48)]:
		if _terrace_clear(plan,center,station,candidate):half=candidate;break
	if half==Vector2.ZERO:return {}
	var fallback:Dictionary={}
	var valid_compounds:=0
	for compact in [false,true]:
		for step in 24:
			var turn:=float(step)*TAU/24.
			var parts:Array=[]
			var valid:=true
			for i in CAPTURE_PARTS.size():
				var definition:Dictionary=CAPTURE_PARTS[i]
				var item:Dictionary=definition.duplicate()
				if compact and i<2:
					item.width=float(item.width)*.90;item.foot=Vector2(item.foot)*.90
				var placed:=false
				var distance_scale:=.93 if compact else 1.
				for turn_off in ([0.,PI/12.,-PI/12.,PI/6.,-PI/6.,PI/4.,-PI/4.] if i>=2 or compact else [0.]):
					for radius_scale in ([1.,1.12,.92,1.22,1.38] if i>=2 or compact else [1.]):
						var pos:Vector2=(center+Vector2(item.at).rotated(turn+float(turn_off))*distance_scale*float(radius_scale)).snapped(Vector2(.25,.25))
						var foot:Vector2=item.foot
						var reserve:=maxf(foot.length()*.5+16.,float(item.width)*.5+4.)
						if pos.distance_to(center)<reserve+70. or pos.distance_to(zone)<reserve+62. or not _safe(plan,pos,reserve,station,true) or _overlap_part(pos,foot,parts):continue
						item["pos"]=pos;parts.append(item);placed=true;break
					if placed:break
				if not placed:
					if i<3 or not compact:valid=false;break
			if not valid or parts.size()<4:continue
			var stage_points:Array[Vector2]=[]
			for part in parts.slice(0,2):
				var point:=Vector2.INF
				var reach:=maxf(Vector2(part.foot).length()*.5+30.,float(part.width)*.5+22.)
				for dir in [Vector2(-.42,.91),Vector2(.16,.99),Vector2(-.75,.65),Vector2(.75,.65),Vector2(-1,0),Vector2(1,0)]:
					var trial:Vector2=(Vector2(part.pos)+dir.normalized()*reach).snapped(Vector2(.25,.25))
					if trial.distance_to(center)>=65. and trial.distance_to(zone)>=58. and _safe(plan,trial,28.,station,false) and not parts.any(func(p):return trial.distance_to(Vector2(p.pos))<Vector2(p.foot).length()*.5+21.) and not stage_points.any(func(p):return trial.distance_to(p)<110.):
						point=trial;break
				if not point.is_finite() or point.distance_to(center)<65. or point.distance_to(zone)<58. or not _safe(plan,point,28.,station,false) or parts.any(func(p):return point.distance_to(Vector2(p.pos))<Vector2(p.foot).length()*.5+21.):valid=false;break
				stage_points.append(point)
			if not valid or stage_points.size()!=2 or stage_points[0].distance_to(stage_points[1])<110.:continue
			var access:=_access_path(plan,station,center,parts)
			if access.size()<2:continue
			var candidate:Dictionary={"anchor":center,"parts":parts,"stage_points":stage_points,"expanded":true,"access_path":access,"terrace_half":half}
			var border:=_compound_border(plan,station,candidate,_compound_bounds(center,parts))
			valid_compounds+=1
			if border.size()>=8:return candidate
			if fallback.is_empty() or border.size()>int(fallback.get("border_score",-1)):
				candidate["border_score"]=border.size();fallback=candidate
			if valid_compounds>=8 and int(fallback.get("border_score",0))>=2:return fallback
			if valid_compounds>=14:return fallback
	return fallback

static func _supply_site(plan:Dictionary,station:Dictionary,expanded:bool,compact_bags:=false)->Dictionary:
	var zone:Vector2=station.pos
	var fallback:Dictionary={}
	var valid_compounds:=0
	# Match the old westward checkpoint preference; allow nearby alternate
	# places on the same station only when a whole yard cannot fit.
	for radius in [310.,365.,265.,232.5,170.5,120.]:
		for step in 24:
			var off:=ceilf(step/2.0)*(1. if step%2 else -1.)*TAU/24.
			var center:Vector2=(zone+Vector2.from_angle(PI+off)*float(radius)).snapped(Vector2(.25,.25))
			if not _safe(plan,center,113.,station,false):continue
			var terrace_half:=Vector2.ZERO
			if expanded:
				for half in [TERRACE_HALF,Vector2(200,165),Vector2(175,145)]:
					if _terrace_clear(plan,center,station,half):terrace_half=half;break
				if terrace_half==Vector2.ZERO:continue
			for turn in [0.,TAU/3.,-TAU/3.]:
				var parts:Array=[]
				var valid:=true
				for definition in SUPPLY_PARTS+(OUTPOST_PARTS if expanded else []):
					var item:Dictionary=definition.duplicate()
					if compact_bags and str(item.role).begins_with("sandbags"):
						item.width=88.;item.foot=Vector2(63,24)
					if compact_bags and str(item.role) in ["shelter","lean_to"]:
						item.width=float(item.width)*.90
						item.foot=Vector2(item.foot)*.90
					if compact_bags:item.at=Vector2(item.at)*.93
					var width:float=float(item.width)
					var foot:Vector2=item.foot
					var extra:bool=definition in OUTPOST_PARTS
					var reserve:=maxf(foot.length()*.5+(15. if extra else 22.),width*.5+5.)
					var placed:=false
					for deviation in ([0.,PI/6.,-PI/6.,PI/3.,-PI/3.,PI/2.,-PI/2.,TAU/3.,-TAU/3.,5.*PI/6.,-5.*PI/6.,PI] if extra else ([0.,PI/12.,-PI/12.,PI/6.,-PI/6.,PI/3.,-PI/3.] if compact_bags else [0.])):
						for scale_factor in ([1.,.88,.75,1.10] if extra else ([1.,.92,1.10,1.20] if compact_bags else [1.])):
							var pos:Vector2=(center+Vector2(item.at).rotated(turn+float(deviation))*float(scale_factor)).snapped(Vector2(.25,.25))
							if pos.distance_to(zone)<reserve+(26. if extra else 44.) or not _safe(plan,pos,reserve,station,true) or _overlap_part(pos,foot,parts):continue
							item["pos"]=pos;parts.append(item);placed=true;break
						if placed:break
					if not placed:
						valid=false;break
				if valid:
					var receipts:=_physical_receipts(plan,station,center,parts)
					if receipts.size()!=3:continue
					var access:=_access_path(plan,station,center,parts) if expanded else PackedVector2Array()
					if expanded and access.size()<2:continue
					var candidate:Dictionary={"anchor":center,"parts":parts,"receipt_points":receipts,"expanded":expanded,"access_path":access,"terrace_half":terrace_half}
					if not expanded:return candidate
					var border:=_compound_border(plan,station,candidate,_compound_bounds(center,parts))
					valid_compounds+=1
					if border.size()>=10:return candidate
					if fallback.is_empty() or border.size()>int(fallback.get("border_score",-1)):
						candidate["border_score"]=border.size();fallback=candidate
					if valid_compounds>=10 and int(fallback.get("border_score",0))>=2:return fallback
					if valid_compounds>=20:return fallback
	return fallback

static func _overlap_part(pos:Vector2,foot:Vector2,parts:Array)->bool:
	for other in parts:
		if pos.distance_to(Vector2(other.pos))<foot.length()*.5+Vector2(other.foot).length()*.5+15.:return true
	return false

static func _terrace_clear(plan:Dictionary,center:Vector2,station:Dictionary,half:Vector2)->bool:
	# Keep the visible slope out of water and incompatible terrain.
	for i in 12:
		var pt:=center+Vector2.from_angle(float(i)*TAU/12.)*half*.90
		if not _safe(plan,pt,18.,station,false):return false
	return true

static func _access_path(plan:Dictionary,station:Dictionary,center:Vector2,parts:Array)->PackedVector2Array:
	var candidates:Array[Dictionary]=[]
	for trail in plan.trails:
		for i in range(trail.size()-1):
			var point:=Geometry2D.get_closest_point_to_segment(center,trail[i],trail[i+1])
			var d:=center.distance_to(point)
			if d<30. or d>620.:continue
			candidates.append({"pos":point,"distance":d})
	candidates.sort_custom(func(a,b):return float(a.distance)<float(b.distance))
	for candidate in candidates.slice(0,12):
		var end:Vector2=candidate.pos
		var direction:=end.direction_to(center)
		for bend in [0.,42.,-42.,82.,-82.]:
			var middle:=end.lerp(center,.48)+direction.orthogonal()*float(bend)
			var points:=PackedVector2Array([end,middle,center])
			var clear:=true
			for i in range(points.size()-1):
				var count:=maxi(1,ceili(points[i].distance_to(points[i+1])/18.))
				for j in count+1:
					var at:=points[i].lerp(points[i+1],float(j)/count)
					if not _safe(plan,at,25.,station,false) or parts.any(func(part):return at.distance_to(Vector2(part.pos))<Vector2(part.foot).length()*.5+26.):
						clear=false;break
				if not clear:break
			if clear:return points
	return PackedVector2Array()

# Receipts belong to their actual physical departments: shelter/med,
# water rack, and ration crates. They stay outside solid footprints.
static func _physical_receipts(plan:Dictionary,station:Dictionary,center:Vector2,parts:Array)->Array[Vector2]:
	var result:Array[Vector2]=[]
	for role in ["shelter","water","stores"]:
		var part:Dictionary={}
		for entry in parts:
			if str(entry.role)==role:part=entry;break
		if part.is_empty():return []
		var at:=Vector2(part.pos)
		var inward:=at.direction_to(center)
		var distance:=Vector2(part.foot).length()*.5+29.
		var point:=Vector2.INF
		var directions:Array[Vector2]=[inward,inward.rotated(PI/6.),inward.rotated(-PI/6.),inward.rotated(PI/3.),inward.rotated(-PI/3.)]
		# The MED receipt belongs to the loading doorway when possible.
		if role=="shelter":directions.push_front(Vector2(-.42,.91).normalized())
		for dir in directions:
			var trial:Vector2=(at+dir*distance).snapped(Vector2(.25,.25))
			if trial.distance_to(center)<48. or not _safe(plan,trial,28.,station,false):continue
			if result.any(func(existing):return trial.distance_to(existing)<58.):continue
			if parts.any(func(structure):return trial.distance_to(Vector2(structure.pos))<Vector2(structure.foot).length()*.5+25.):continue
			point=trial;break
		if not point.is_finite():return []
		result.append(point)
	return result

static func _safe(plan:Dictionary,pos:Vector2,pad:float,station:Dictionary,solid:bool)->bool:
	var margin:=pad+65.
	if not Rect2(Vector2.ONE*margin,Vector2(float(plan.map_width),float(plan.map_height))-Vector2.ONE*margin*2.).has_point(pos):return false
	for landing in plan.get("landing_sites",[plan.landing_pos]):
		if pos.distance_to(Vector2(landing))<pad+120.:return false
	if pos.distance_to(Vector2(plan.extract_pos))<pad+130.:return false
	for group in [plan.stations,plan.side_objectives]:
		for entry in group:
			if group==plan.stations and not bool(station.get("optional",false)) and int(entry.index)==int(station.index):continue
			if group==plan.side_objectives and bool(station.get("optional",false)) and int(entry.index)==int(station.index):continue
			if pos.distance_to(Vector2(entry.pos))<pad+112.:return false
	for trophy in plan.get("trophy_sites",[]):
		if pos.distance_to(Vector2(trophy.pos))<pad+45.:return false
	if RiverGenerator.is_in_river_corridor(plan.rivers,pos,pad):return false
	for pond in plan.ponds:
		if pos.distance_to(Vector2(pond.pos))<pad+float(pond.get("radius",120.)):return false
	for col in plan.chunk_colliders:
		if col.has("a") and col.has("b"):
			if Geometry2D.get_closest_point_to_segment(pos,col.a,col.b).distance_to(pos)<pad+20.:return false
		elif col.has("pos"):
			var r:=float(col.get("radius",0.))
			if col.has("size"):r=maxf(r,Vector2(col.size).length()*.5)
			if pos.distance_to(Vector2(col.pos))<pad+r:return false
	for group in [plan.jungle_massifs,plan.marsh_districts,plan.rocky_districts,plan.shore_margins,plan.plateaus]:
		for district in group:
			if district.has("poly") and JungleMassifs.point_distance(pos,PackedVector2Array(district.poly))<=pad:return false
	for district in plan.rice_paddies:
		if RicePaddyFields.contains_district(district,pos,pad):return false
	# The yard's earth may meet a trail, but physical structures must not
	# block existing through routes. Leave the entire inner receipt area open.
	if solid:
		for trail in plan.trails:
			for i in range(trail.size()-1):
				if Geometry2D.get_closest_point_to_segment(pos,trail[i],trail[i+1]).distance_to(pos)<pad+19.:return false
	return true
