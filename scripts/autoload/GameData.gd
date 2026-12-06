extends Node
## Static database for Hellish Ambitions:
## - 25 Layer 1 main missions + 25 Layer 2 main missions + 4 Layer 2 NPC sidequests
## - Enemies, Materials, Weapons, Armor, Bombs, Base Buildings, NPCs, Hell Atlas lore, Story Cutscenes

var missions: Array[Dictionary] = []
var mission_by_id: Dictionary = {}

const MATERIALS := {
	"rat_pelt": {"name": "Rat Pelt", "tier": 1, "icon": "res://assets/art/icons/mat_rat_pelt.svg", "desc": "Coarse soot-stained fur from a Layer 1 Hellrat. Used in early leatherwork and Sanctuary camp repairs."},
	"cracked_fang": {"name": "Cracked Fang", "tier": 1, "icon": "res://assets/art/icons/mat_cracked_fang.svg", "desc": "Jagged canine tooth prized by Vex for studded brass knuckles and crude spikes."},
	"scrap_wire": {"name": "Scrap Wire", "tier": 1, "icon": "res://assets/art/icons/mat_scrap_wire.svg", "desc": "Late-90s copper cabling scavenged from Hell Raccoons and Raiders. Essential for traps, bombs, and gear."},
	"ash_feather": {"name": "Ash Feather", "tier": 1, "icon": "res://assets/art/icons/mat_ash_feather.svg", "desc": "Scorched wing plumage dropped by diving Hell Gulls. Mirella distills it into potent healing tonics."},
	"wolf_fang": {"name": "Werewolf Fang", "tier": 2, "icon": "res://assets/art/icons/mat_wolf_fang.svg", "desc": "Razor-sharp fang from Valkra's werewolf pack. Forges savage high-crit weaponry."},
	"torn_leather": {"name": "Torn Leather", "tier": 2, "icon": "res://assets/art/icons/mat_torn_leather.svg", "desc": "Thick biker & scavenger hide used by Bram to stitch reinforced jackets and camp walls."},
	"hell_iron": {"name": "Hell Iron", "tier": 2, "icon": "res://assets/art/icons/mat_hell_iron.svg", "desc": "Dense black-red rebar warped by Hell's heat. The backbone of Layer 2 weapons, armor, and barricades."},
	"brimstone_shard": {"name": "Brimstone Shard", "tier": 2, "icon": "res://assets/art/icons/mat_brimstone_shard.svg", "desc": "Volatile glowing sulfur crystal used in firebombs, alchemy brews, and hell-iron gauntlets."},
	"gothic_stone": {"name": "Gothic Stone", "tier": 3, "icon": "res://assets/art/icons/mat_gothic_stone.svg", "desc": "Carved spire masonry from Layer 2's ruins. Builds Watchtowers, Barricades, and Gothic Plate."},
	"cinder_core": {"name": "Cinder Core", "tier": 3, "icon": "res://assets/art/icons/mat_cinder_core.svg", "desc": "Smoldering ember-heart pulsing with dark heat. Powers endgame Infernal weapons, armor, and cluster bombs."},
	"black_powder": {"name": "Hell Powder", "tier": 3, "icon": "res://assets/art/icons/mat_black_powder.svg", "desc": "Unstable blasting grit Krag swears by. Required to build the Bomb Shed and craft combat grenades."}
}

const ENEMIES := {
	"hellrat": {
		"name": "Hellrat",
		"hp": 42, "atk": 7, "speed": 105.0, "range": 74.0, "atk_cd": 1.65,
		"telegraph": 0.45, "xp": 14, "hc": 12, "scale": 1.0,
		"drops": [["rat_pelt", 0.55], ["cracked_fang", 0.35]]
	},
	"hell_raccoon": {
		"name": "Hell Raccoon",
		"hp": 62, "atk": 10, "speed": 122.0, "range": 78.0, "atk_cd": 1.45,
		"telegraph": 0.42, "xp": 22, "hc": 18, "scale": 1.08,
		"drops": [["scrap_wire", 0.55], ["torn_leather", 0.30], ["cracked_fang", 0.25]]
	},
	"hell_gull": {
		"name": "Hell Gull",
		"hp": 50, "atk": 12, "speed": 145.0, "range": 115.0, "atk_cd": 1.75,
		"telegraph": 0.50, "xp": 25, "hc": 20, "scale": 1.0, "flying": true,
		"drops": [["ash_feather", 0.60], ["brimstone_shard", 0.22]]
	},
	"werewolf_scout": {
		"name": "Werewolf Scout",
		"hp": 110, "atk": 16, "speed": 148.0, "range": 86.0, "atk_cd": 1.35,
		"telegraph": 0.40, "xp": 42, "hc": 34, "scale": 1.15,
		"drops": [["wolf_fang", 0.55], ["torn_leather", 0.42]]
	},
	"werewolf_brute": {
		"name": "Pack Enforcer",
		"hp": 175, "atk": 24, "speed": 108.0, "range": 96.0, "atk_cd": 1.90,
		"telegraph": 0.55, "xp": 65, "hc": 50, "scale": 1.32,
		"drops": [["wolf_fang", 0.65], ["hell_iron", 0.45]]
	},
	"alpha_wolf": {
		"name": "Valkra, Pack Alpha",
		"hp": 520, "atk": 32, "speed": 132.0, "range": 105.0, "atk_cd": 1.55,
		"telegraph": 0.48, "xp": 240, "hc": 260, "scale": 1.42, "boss": true,
		"drops": [["wolf_fang", 1.0], ["hell_iron", 1.0], ["brimstone_shard", 0.85]]
	},
	"ash_hound": {
		"name": "Ash Hound",
		"hp": 165, "atk": 26, "speed": 158.0, "range": 86.0, "atk_cd": 1.32,
		"telegraph": 0.40, "xp": 72, "hc": 58, "scale": 1.12,
		"drops": [["brimstone_shard", 0.58], ["cinder_core", 0.30]]
	},
	"gothic_gargoyle": {
		"name": "Gothic Gargoyle",
		"hp": 220, "atk": 32, "speed": 135.0, "range": 118.0, "atk_cd": 1.75,
		"telegraph": 0.50, "xp": 92, "hc": 76, "scale": 1.25, "flying": true,
		"drops": [["gothic_stone", 0.62], ["hell_iron", 0.42]]
	},
	"cinder_brute": {
		"name": "Cinder Brute",
		"hp": 310, "atk": 40, "speed": 98.0, "range": 102.0, "atk_cd": 2.05,
		"telegraph": 0.58, "xp": 115, "hc": 92, "scale": 1.38,
		"drops": [["hell_iron", 0.65], ["cinder_core", 0.48], ["gothic_stone", 0.35]]
	},
	"iron_raider": {
		"name": "Hellish Raider",
		"hp": 210, "atk": 30, "speed": 136.0, "range": 90.0, "atk_cd": 1.50,
		"telegraph": 0.44, "xp": 88, "hc": 75, "scale": 1.16,
		"drops": [["scrap_wire", 0.55], ["black_powder", 0.52], ["hell_iron", 0.40]]
	},
	"spire_warden": {
		"name": "Spire Warden",
		"hp": 1250, "atk": 54, "speed": 112.0, "range": 118.0, "atk_cd": 1.65,
		"telegraph": 0.52, "xp": 600, "hc": 650, "scale": 1.55, "boss": true,
		"drops": [["cinder_core", 1.0], ["gothic_stone", 1.0], ["hell_iron", 1.0], ["black_powder", 1.0]]
	}
}

const WEAPONS := [
	{
		"id": "bare_fists", "name": "Bare Fists", "atk": 0, "crit": 0.0, "crit_mult": 0.0,
		"visual": "none", "req_building": "", "req_level": 0,
		"cost_hc": 0, "cost_mats": {}, "desc": "Just Neil's bruised knuckles."
	},
	{
		"id": "scrap_knuckles", "name": "Scrap Brass Knuckles", "atk": 12, "crit": 0.05, "crit_mult": 0.10,
		"visual": "knuckles", "req_building": "weapons_foundry", "req_level": 1,
		"cost_hc": 120, "cost_mats": {"scrap_wire": 4, "cracked_fang": 3},
		"desc": "Welded 90s car parts wrapped around Neil's fists."
	},
	{
		"id": "rebar_bat", "name": "Spiked Rebar Club", "atk": 24, "crit": 0.08, "crit_mult": 0.18,
		"visual": "rebar", "req_building": "weapons_foundry", "req_level": 1,
		"cost_hc": 280, "cost_mats": {"hell_iron": 5, "wolf_fang": 4},
		"desc": "Twisted concrete rebar studded with werewolf fangs."
	},
	{
		"id": "hell_gauntlets", "name": "Hell-Iron Gauntlets", "atk": 40, "crit": 0.12, "crit_mult": 0.28,
		"visual": "gauntlets", "req_building": "weapons_foundry", "req_level": 2,
		"cost_hc": 520, "cost_mats": {"hell_iron": 8, "brimstone_shard": 5},
		"desc": "Heavy crimson-hot forged gauntlets built for brawling."
	},
	{
		"id": "gothic_cleaver", "name": "Gothic Spire Cleaver", "atk": 62, "crit": 0.16, "crit_mult": 0.42,
		"visual": "cleaver", "req_building": "weapons_foundry", "req_level": 3,
		"cost_hc": 950, "cost_mats": {"hell_iron": 10, "gothic_stone": 6, "cinder_core": 4},
		"desc": "Jagged dark-fantasy blade forged from a shattered Layer 2 spire."
	}
]

const ARMORS := [
	{
		"id": "torn_jeans", "name": "Scavenged Torn Jeans", "def": 0, "hp": 0,
		"visual": "jeans_only", "req_building": "", "req_level": 0,
		"cost_hc": 0, "cost_mats": {}, "desc": "Pulled from a Layer 1 dumpster. Better than nothing."
	},
	{
		"id": "patched_jacket", "name": "Patched Biker Jacket", "def": 6, "hp": 45,
		"visual": "jacket", "req_building": "armor_workshop", "req_level": 1,
		"cost_hc": 140, "cost_mats": {"torn_leather": 5, "rat_pelt": 5},
		"desc": "Reinforced 90s leather jacket stitched with rat pelts."
	},
	{
		"id": "chainlink_vest", "name": "Chainlink Street Vest", "def": 14, "hp": 110,
		"visual": "chain_vest", "req_building": "armor_workshop", "req_level": 1,
		"cost_hc": 320, "cost_mats": {"hell_iron": 6, "scrap_wire": 6},
		"desc": "Salvaged fence steel riveted over thick hide."
	},
	{
		"id": "gothic_coat", "name": "Gothic Iron-Plate Coat", "def": 24, "hp": 210,
		"visual": "gothic_plate", "req_building": "armor_workshop", "req_level": 2,
		"cost_hc": 620, "cost_mats": {"hell_iron": 10, "gothic_stone": 6, "wolf_fang": 5},
		"desc": "Spiked dark shoulder plates over a scorched trenchcoat."
	},
	{
		"id": "infernal_hauberk", "name": "Infernal Emberskin", "def": 38, "hp": 360,
		"visual": "infernal_armor", "req_building": "armor_workshop", "req_level": 3,
		"cost_hc": 1100, "cost_mats": {"cinder_core": 6, "gothic_stone": 8, "hell_iron": 12},
		"desc": "Bram's masterpiece: blackened gothic plate humming with Hellfire."
	}
]

const BOMBS := [
	{
		"id": "scrap_frag", "name": "Scrap Frag Grenade", "dmg": 85, "radius": 170.0,
		"color": Color(0.95, 0.55, 0.2), "req_level": 1,
		"cost_hc": 45, "cost_mats": {"scrap_wire": 1, "black_powder": 1},
		"desc": "Cheap tin-can shrapnel bomb. Great for packs."
	},
	{
		"id": "brimstone_molotov", "name": "Brimstone Firebomb", "dmg": 145, "radius": 210.0,
		"color": Color(1.0, 0.30, 0.14), "req_level": 1,
		"cost_hc": 85, "cost_mats": {"brimstone_shard": 2, "black_powder": 1},
		"desc": "Blazing sulfur bottle that scorches every foe in blast range."
	},
	{
		"id": "hellfire_cluster", "name": "Hellfire Cluster Charge", "dmg": 240, "radius": 260.0,
		"color": Color(0.98, 0.16, 0.36), "req_level": 2,
		"cost_hc": 155, "cost_mats": {"cinder_core": 1, "black_powder": 2},
		"desc": "Krag's prized gothic cluster bomb. Massive shockwave & stagger!"
	}
]

const NPCS := {
	"vex": {
		"name": "Vex", "role": "Weapons Engineer", "building": "weapons_foundry",
		"portrait": "res://assets/art/portraits/weapons_eng_portrait.png",
		"sidequest_id": "2-1A",
		"quote": "Bare knuckles in Layer 2? Bold. Stupid, but bold. Build my Foundry and I'll forge you real steel."
	},
	"bram": {
		"name": "Bram", "role": "Armor Engineer", "building": "armor_workshop",
		"portrait": "res://assets/art/portraits/armor_eng_portrait.png",
		"sidequest_id": "2-4A",
		"quote": "Torn jeans won't stop a Gargoyle talon, kid. Give me an Armor Workshop and I'll keep you breathing."
	},
	"mirella": {
		"name": "Mirella", "role": "Alchemist", "building": "alchemy_lab",
		"portrait": "res://assets/art/portraits/alchemist_portrait.png",
		"sidequest_id": "2-9A",
		"quote": "Hell's strange flora makes astonishing tonics. Set up my Alchemy Lab and your healing flasks will double in bite."
	},
	"krag": {
		"name": "Krag", "role": "Bomb Engineer", "building": "bomb_workshop",
		"portrait": "res://assets/art/portraits/bomb_eng_portrait.png",
		"sidequest_id": "2-15A",
		"quote": "HEH! Why punch five monsters when one glorious grenade paints the whole street?! Build my Bomb Shed!"
	}
}

const BUILDINGS := [
	{
		"id": "sanctuary_hq", "name": "Sanctuary Camp", "npc": "", "max_level": 3,
		"base_hc": 80, "base_mats": {"torn_leather": 3, "scrap_wire": 3},
		"defense_per_lv": 15, "bonus_desc": "+25 Max HP & +15 Base Defense per level."
	},
	{
		"id": "weapons_foundry", "name": "Weapons Foundry", "npc": "vex", "max_level": 3,
		"base_hc": 120, "base_mats": {"hell_iron": 3, "scrap_wire": 4},
		"defense_per_lv": 10, "bonus_desc": "Unlocks weapon crafting tiers (Lv1-3) via Vex."
	},
	{
		"id": "armor_workshop", "name": "Armor Workshop", "npc": "bram", "max_level": 3,
		"base_hc": 140, "base_mats": {"torn_leather": 4, "hell_iron": 3},
		"defense_per_lv": 15, "bonus_desc": "Unlocks armor tiers (Lv1-3) via Bram."
	},
	{
		"id": "alchemy_lab", "name": "Alchemy Lab", "npc": "mirella", "max_level": 3,
		"base_hc": 150, "base_mats": {"ash_feather": 4, "brimstone_shard": 3},
		"defense_per_lv": 5, "bonus_desc": "Boosts Heal Flask potency (+30%/lv) & reduces cooldown."
	},
	{
		"id": "bomb_workshop", "name": "Bomb Shed", "npc": "krag", "max_level": 3,
		"base_hc": 180, "base_mats": {"black_powder": 3, "scrap_wire": 5},
		"defense_per_lv": 15, "bonus_desc": "Unlocks combat Bombs/Grenades (E key) & stronger blasts."
	},
	{
		"id": "spiked_barricade", "name": "Spiked Barricade", "npc": "", "max_level": 3,
		"base_hc": 110, "base_mats": {"hell_iron": 4, "gothic_stone": 2},
		"defense_per_lv": 35, "bonus_desc": "Blocks & damages raiders during Base Raids (+35 Defense/lv)."
	},
	{
		"id": "watchtower", "name": "Gothic Watchtower", "npc": "", "max_level": 3,
		"base_hc": 160, "base_mats": {"gothic_stone": 4, "hell_iron": 4},
		"defense_per_lv": 40, "bonus_desc": "Fires iron bolts at raiders during Base Raids (+40 Defense/lv)."
	}
]

const HELL_ATLAS_NODES := [
	{"layer": 1, "name": "Layer 1: Abandoned 90s Sprawl", "links": ["Layer 2 (Sequential Descent)"], "status": "Explored"},
	{"layer": 2, "name": "Layer 2: Warped Gothic Ruins", "links": ["Layer 1", "Layer 3 (Sequential)"], "status": "Active Base"},
	{"layer": 3, "name": "Layer 3: Neon Mire [Coming Soon]", "links": ["Layer 2", "Layer 4", "DIRECT RIFT -> Layer 67!"], "status": "Rumor"},
	{"layer": 67, "name": "Layer 67: Shattered Clockwork Sea [Rift Lore]", "links": ["DIRECT RIFT <- Layer 3", "Layer 68"], "status": "Mythic Rift"}
]

const CUTSCENES := {
	"intro_awakening": [
		{"speaker": "Narrator", "portrait": "", "text": "You died. One heartbeat you were alive — the next, massive chained iron Gates yawned open in front of you."},
		{"speaker": "Narrator", "portrait": "", "text": "Stepping through, the floor vanished. You plummeted through a bottomless crimson abyss until cracked asphalt broke your fall."},
		{"speaker": "Neil", "portrait": "res://assets/art/portraits/neil_portrait.png", "text": "Ugh... my ribs... Where the hell am I? An abandoned city? Looks straight out of 1998... if vines and brimstone ate it."},
		{"speaker": "Neil", "portrait": "res://assets/art/portraits/neil_portrait.png", "text": "Wait — seriously?! Not even clothes?! ...Hold on, there's a rusted dumpster over there."},
		{"speaker": "Narrator", "portrait": "", "text": "Scrambling behind the dumpster, Neil fishes out a dusty, torn pair of blue jeans and pulls them on just as red eyes glint in the alley."},
		{"speaker": "Neil", "portrait": "res://assets/art/portraits/neil_portrait.png", "text": "Giant rats with glowing eyes... Yeah, this is definitely Hell. Guess my fists will have to do. Time to search this place!"}
	],
	"mission_5_werewolves": [
		{"speaker": "Narrator", "portrait": "", "text": "As the last beast drops, deep guttural laughter echoes down the cracked boulevard. Neil dives behind a crumbled brick wall."},
		{"speaker": "Narrator", "portrait": "", "text": "A pack of hulking werewolves prowls past broken storefront glass — led by a towering, muscular wolf-woman draped in jagged leather straps and bone trophies."},
		{"speaker": "Valkra (Wolf-Woman)", "portrait": "res://assets/art/portraits/alpha_wolf_portrait.png", "text": "Fan out, runts! That stray human bled right past the video store. Her scent's still fresh in this rot."},
		{"speaker": "Valkra (Wolf-Woman)", "portrait": "res://assets/art/portraits/alpha_wolf_portrait.png", "text": "...Wait. Sniff the air. Another fresh soul? Barely smells like ash yet. He's hiding behind that brick pile—"},
		{"speaker": "Narrator", "portrait": "", "text": "Before Neil can brace himself, two gloved hands burst through a shattered shop window behind him and yank him inside into the shadows!"},
		{"speaker": "Socia", "portrait": "res://assets/art/portraits/socia_portrait.png", "text": "Shut up and keep your head down, idiot! Do you WANT Valkra's pack ripping you into ribbons?!"},
		{"speaker": "Neil", "portrait": "res://assets/art/portraits/neil_portrait.png", "text": "Whoa— thanks! You're human too! I'm Neil. Just fell through the Gates."},
		{"speaker": "Socia", "portrait": "res://assets/art/portraits/socia_portrait.png", "text": "...Socia. Look, don't get the wrong idea. Newbies are a massive nuisance down here in Layer 1."},
		{"speaker": "Socia", "portrait": "res://assets/art/portraits/socia_portrait.png", "text": "Tch... still, you're shirtless in ripped jeans fighting Hellrats with your bare hands. You'll be dead in ten minutes without me watching your back. Fine. I'm tagging along."},
		{"speaker": "Narrator", "portrait": "", "text": "Socia joined your party! She now backs you up in combat and unlocked the SOCIA ASSIST skill [Q]!"}
	],
	"layer1_boss_intro": [
		{"speaker": "Valkra (Wolf-Woman)", "portrait": "res://assets/art/portraits/alpha_wolf_portrait.png", "text": "There you are, little stray! And you brought the bare-knuckle rookie right to the Layer 2 Rift!"},
		{"speaker": "Socia", "portrait": "res://assets/art/portraits/socia_portrait.png", "text": "Stay sharp, Neil! Watch her golden eyes — when she flashes red, PARRY her lunge and hit back with everything!"},
		{"speaker": "Neil", "portrait": "res://assets/art/portraits/neil_portrait.png", "text": "Bring it on, Alpha! We're breaking through to Layer 2!"}
	],
	"layer2_arrival": [
		{"speaker": "Narrator", "portrait": "", "text": "With Valkra defeated, Neil and Socia descend through the jagged crack into Layer 2 of Hell."},
		{"speaker": "Narrator", "portrait": "", "text": "The late-90s streets here are almost completely shattered — apartment towers twist into black gothic spires, iron spikes jut from broken overpasses, and orange fires burn across the skyline."},
		{"speaker": "Socia", "portrait": "res://assets/art/portraits/socia_portrait.png", "text": "Welcome to Layer 2. Hell's infinite, Neil — some layers warp straight into crazy places like Layer 67 if you find a Rift, but right here? It's pure gothic ruin."},
		{"speaker": "Neil", "portrait": "res://assets/art/portraits/neil_portrait.png", "text": "Look at that hollowed courtyard surrounded by iron fences. If we clear it out... we could build a real Base here."},
		{"speaker": "Socia", "portrait": "res://assets/art/portraits/socia_portrait.png", "text": "Not the worst idea you've had. I've heard rumors of skilled humans trapped in side alleys — smiths, an alchemist, even a crazy demolitions guy. Let's recruit them and gear you up properly!"},
		{"speaker": "Narrator", "portrait": "", "text": "LAYER 2 UNLOCKED! Visit your new SANCTUARY BASE to construct buildings, craft Weapons & Armor, brew Potions, buy Bombs, and shore up defenses against Hellish Raids!"}
	],
	"recruit_vex": [
		{"speaker": "Vex (Weapons Engineer)", "portrait": "res://assets/art/portraits/weapons_eng_portrait.png", "text": "Ha! Nice timing! Those Ash Hounds nearly chewed through my favorite wrench. You two building a fortified camp?"},
		{"speaker": "Neil", "portrait": "res://assets/art/portraits/neil_portrait.png", "text": "Yeah — and I could really use something harder than my knuckles."},
		{"speaker": "Vex (Weapons Engineer)", "portrait": "res://assets/art/portraits/weapons_eng_portrait.png", "text": "Count me in! Build my Weapons Foundry at Sanctuary Base and I'll turn Hell Iron into brawling art!"}
	],
	"recruit_bram": [
		{"speaker": "Bram (Armor Engineer)", "portrait": "res://assets/art/portraits/armor_eng_portrait.png", "text": "Solid footwork, lad. Watching you parry a Gargoyle wearing only ripped jeans gave me gray hairs."},
		{"speaker": "Socia", "portrait": "res://assets/art/portraits/socia_portrait.png", "text": "Tell him that again! He never listens to me."},
		{"speaker": "Bram (Armor Engineer)", "portrait": "res://assets/art/portraits/armor_eng_portrait.png", "text": "Lead me to your Sanctuary. Once my Armor Workshop is up, I'll rivet you real protection."}
	],
	"recruit_mirella": [
		{"speaker": "Mirella (Alchemist)", "portrait": "res://assets/art/portraits/alchemist_portrait.png", "text": "Splendid rescue! Not a single vial cracked! Wait — are those Hellfire burns on your sleeves?"},
		{"speaker": "Neil", "portrait": "res://assets/art/portraits/neil_portrait.png", "text": "Comes with the job. Can you really upgrade our healing supplies?"},
		{"speaker": "Mirella (Alchemist)", "portrait": "res://assets/art/portraits/alchemist_portrait.png", "text": "Give me an Alchemy Lab at your base and I'll distill brews that knit bones mid-punch!"}
	],
	"recruit_krag": [
		{"speaker": "Krag (Bomb Engineer)", "portrait": "res://assets/art/portraits/bomb_eng_portrait.png", "text": "WOOHOO! Did you SEE that last Cinder Brute fly?! Wait — you're inviting me to a base with UNLIMITED scrap and sulfur?!"},
		{"speaker": "Socia", "portrait": "res://assets/art/portraits/socia_portrait.png", "text": "Just don't blow up our own walls, maniac."},
		{"speaker": "Krag (Bomb Engineer)", "portrait": "res://assets/art/portraits/bomb_eng_portrait.png", "text": "No promises! Build my Bomb Shed and I'll load Neil up with grenades and brimstone firebombs!"}
	],
	"raid_intro": [
		{"speaker": "Socia", "portrait": "res://assets/art/portraits/socia_portrait.png", "text": "Raiders at the outer perimeter! They smelled our forge smoke!"},
		{"speaker": "Neil", "portrait": "res://assets/art/portraits/neil_portrait.png", "text": "Good thing we shored up the defenses! Let's hold the line and send them packing!"}
	],
	"layer2_victory": [
		{"speaker": "Narrator", "portrait": "", "text": "The Spire Warden collapses in a shower of embers, exposing a crackling multi-layered Rift pulsing with strange violet light."},
		{"speaker": "Socia", "portrait": "res://assets/art/portraits/socia_portrait.png", "text": "We actually took down Layer 2's Warden... Look at that Rift. Could go to Layer 3... or straight to Layer 67 for all we know."},
		{"speaker": "Neil", "portrait": "res://assets/art/portraits/neil_portrait.png", "text": "Heh. Whatever crazy layer is waiting down there, we've got a crew, a base, and plenty of firepower. Let's keep climbing — or dropping — through Hell!"}
	]
}


const GRADES := [
	{"grade": "SSS", "min_score": 95.0, "mult": 3.00, "color": Color(1.0, 0.24, 0.36), "desc": "OVERWHELMING PERFECTION!"},
	{"grade": "SS",  "min_score": 86.0, "mult": 2.60, "color": Color(1.0, 0.78, 0.20), "desc": "HELLISH MASTERY!"},
	{"grade": "S",   "min_score": 76.0, "mult": 2.25, "color": Color(1.0, 0.62, 0.16), "desc": "BRUTAL EFFICIENCY!"},
	{"grade": "A",   "min_score": 65.0, "mult": 1.90, "color": Color(0.95, 0.44, 0.22), "desc": "SHARP EXECUTION"},
	{"grade": "B",   "min_score": 52.0, "mult": 1.60, "color": Color(0.55, 0.82, 0.98), "desc": "SOLID CLEAR"},
	{"grade": "C",   "min_score": 38.0, "mult": 1.35, "color": Color(0.68, 0.85, 0.62), "desc": "SCRAPPY SURVIVOR"},
	{"grade": "D",   "min_score": 24.0, "mult": 1.15, "color": Color(0.76, 0.70, 0.72), "desc": "ROUGH BRAWL"},
	{"grade": "F",   "min_score": 0.0,  "mult": 1.00, "color": Color(0.56, 0.48, 0.52), "desc": "BARELY MADE IT"}
]

const GRADE_ORDER := ["F", "D", "C", "B", "A", "S", "SS", "SSS"]


func get_grade_info(grade: String) -> Dictionary:
	for g in GRADES:
		if g["grade"] == grade:
			return g
	return GRADES[GRADES.size() - 1]


func is_grade_better(new_grade: String, old_grade: String) -> bool:
	return GRADE_ORDER.find(new_grade) > GRADE_ORDER.find(old_grade)


func evaluate_mission_grade(
	elapsed_sec: float,
	par_sec: float,
	dmg_taken: int,
	max_hp: int,
	dmg_dealt: int,
	parries: int,
	dodges: int,
	heals_used: int
) -> Dictionary:
	# Calibrated so normal on-level play scores C..A, skillful parry play scores S..SS,
	# and SSS (>= 95) demands blazing clear speed (<45% par), tiny damage taken, and massive DPS!
	var time_ratio := elapsed_sec / maxf(10.0, par_sec)
	var speed_pts := clampf((1.45 - time_ratio) / 1.05, 0.0, 1.0) * 44.0

	var hp_loss_ratio := float(dmg_taken) / maxf(1.0, float(max_hp))
	var survival_pts := clampf(1.0 - hp_loss_ratio * 0.72, 0.0, 1.0) * 32.0

	var dps := float(dmg_dealt) / maxf(4.0, elapsed_sec)
	var target_dps := maxf(25.0, float(dmg_dealt) / maxf(8.0, par_sec * 0.52))
	var offense_pts := clampf(dps / target_dps, 0.0, 1.0) * 16.0

	var style_pts := minf(12.0, float(parries) * 2.5 + float(dodges) * 1.2 + (4.0 if heals_used == 0 and dmg_taken < int(max_hp * 0.25) else 0.0))

	var total := speed_pts + survival_pts + offense_pts + style_pts
	for g in GRADES:
		if total >= float(g["min_score"]):
			return {
				"grade": g["grade"],
				"mult": g["mult"],
				"color": g["color"],
				"desc": g["desc"],
				"score": int(round(total)),
				"dps": int(round(dps))
			}
	return {"grade": "F", "mult": 1.0, "color": Color(0.56, 0.48, 0.52), "desc": "BARELY MADE IT", "score": int(round(total)), "dps": int(round(dps))}


func _ready() -> void:
	_build_missions()


func _expand_waves(base_waves: Array, is_boss: bool) -> Array:
	# Expands 2-3 wave templates into rich ~3x longer 7-9 wave Postknight-style stage runs!
	var out: Array = []
	if is_boss:
		var pre := base_waves.slice(0, max(1, base_waves.size() - 1))
		var boss_wave: Array = base_waves[base_waves.size() - 1]
		for r in range(3):
			for w in pre:
				out.append(w.duplicate())
		out.append(boss_wave.duplicate())
		return out
	# 3 full escalating cycles (6 to 9 waves)
	for r in range(3):
		for w in base_waves:
			var wave_copy: Array = w.duplicate()
			# Slight escalation on final cycle
			if r == 2 and wave_copy.size() < 4:
				wave_copy.append(wave_copy[0])
			out.append(wave_copy)
	return out


func _build_missions() -> void:
	missions.clear()
	mission_by_id.clear()
	var mission_num := 1

	# ---------------- LAYER 1: 25 MAIN MISSIONS ----------------
	var l1_names := [
		"Dumpster Alley", "Cracked Asphalt", "Rusted Laundromat", "Overgrown Strip Mall", "Video Store Ambush",
		"Shattered Apartment Block", "Thorny Fire Escape", "Abandoned Arcade", "Subway Stairs", "Crumbling Overpass",
		"Vined Parking Garage", "Broken Diner", "Ash-Choked Park", "Biker Alley", "Wolf Pack Outpost",
		"Collapsed Mall Atrium", "Rail Yard Ruins", "Neon Sign Graveyard", "Howling Boulevard", "Pack Hunting Grounds",
		"Crumbling Clocktower", "Blood-Stained Subway", "Feral Barricade", "Alpha's Courtyard", "Valkra's Rift Gate"
	]

	for i in range(1, 26):
		var code := "1-%d" % i
		var base_waves: Array = []
		var music := "layer1_ruins"
		var pre_cutscene := ""
		var post_cutscene := ""
		var is_boss := (i == 25)

		if i == 1:
			pre_cutscene = "intro_awakening"
			base_waves = [["hellrat", "hellrat"], ["hellrat", "hellrat", "hellrat"]]
		elif i == 2:
			base_waves = [["hellrat", "hellrat"], ["hellrat", "hellrat", "hellrat"]]
		elif i == 3:
			base_waves = [["hellrat", "hell_raccoon"], ["hell_raccoon", "hellrat"], ["hell_raccoon", "hell_raccoon"]]
		elif i == 4:
			base_waves = [["hellrat", "hell_gull"], ["hell_raccoon", "hell_gull"], ["hell_gull", "hell_raccoon", "hellrat"]]
		elif i == 5:
			post_cutscene = "mission_5_werewolves"
			base_waves = [["hellrat", "hell_raccoon", "hell_gull"], ["hell_raccoon", "hell_gull", "hell_gull"], ["hell_raccoon", "hell_raccoon", "hell_gull"]]
		elif i <= 10:
			base_waves = [
				["hellrat", "hell_raccoon", "werewolf_scout"],
				["hell_gull", "werewolf_scout", "hell_raccoon"],
				["werewolf_scout", "werewolf_scout", "hell_gull"]
			]
		elif i <= 17:
			base_waves = [
				["werewolf_scout", "hell_gull", "hell_raccoon"],
				["werewolf_scout", "werewolf_brute"],
				["werewolf_scout", "hell_gull", "werewolf_brute"]
			]
		elif i < 25:
			base_waves = [
				["werewolf_scout", "werewolf_scout", "hell_gull"],
				["werewolf_brute", "werewolf_scout", "hell_gull"],
				["werewolf_brute", "werewolf_brute", "werewolf_scout"]
			]
		else:
			music = "boss_werewolf"
			pre_cutscene = "layer1_boss_intro"
			post_cutscene = "layer2_arrival"
			base_waves = [
				["werewolf_scout", "werewolf_scout", "hell_gull"],
				["werewolf_brute", "werewolf_scout"],
				["alpha_wolf", "werewolf_scout"]
			]

		var waves := _expand_waves(base_waves, is_boss)
		var m := {
			"id": code,
			"mission_num": mission_num,
			"display_title": "Mission %d: Layer %s" % [mission_num, code],
			"subtitle": l1_names[i - 1],
			"layer": 1,
			"index": i,
			"is_sidequest": false,
			"is_boss": is_boss,
			"scale_mult": 1.0 + float(i - 1) * 0.085,
			"waves": waves,
			"par_time": float(waves.size()) * 9.5 + (22.0 if is_boss else 0.0),
			"bonus_hc": 45 + i * 14 + (200 if is_boss else 0),
			"bonus_xp": 35 + i * 12 + (160 if is_boss else 0),
			"music": music,
			"pre_cutscene": pre_cutscene,
			"post_cutscene": post_cutscene,
			"recruit_npc": "",
			"unlock_req": "" if i == 1 else "1-%d" % (i - 1)
		}
		missions.append(m)
		mission_by_id[code] = m
		mission_num += 1

	# ---------------- LAYER 2: 25 MAIN MISSIONS + 4 NPC SIDEQUESTS ----------------
	var l2_names := [
		"Shattered Gothic Arch", "Burning Overpass", "Iron-Spiked Alley", "Collapsed Cathedral Plaza", "Ember Subway",
		"Brimstone Boulevard", "Gargoyle Rooftops", "Cinder Factory", "Scorched Arcade Ruins", "Spiked Barricade Row",
		"Hellfire Crossroads", "Black Iron Bridge", "Ruined Gothic Mall", "Ash Hound Kennel", "Raider Checkpoint",
		"Shattered Belltower", "Molten Expressway", "Obsidian Tenements", "Gothic Viaduct", "Furnace Alley",
		"Spire Approaches", "Cinder Bastion", "Iron Thorns Courtyard", "Warden's Gauntlet", "The Spire Warden's Rift"
	]

	var sidequests_after := {
		1: {
			"code": "2-1A", "subtitle": "Sidequest: Rescue Vex (Weapons Engineer)",
			"npc": "vex", "post_cutscene": "recruit_vex",
			"waves": [["ash_hound", "iron_raider"], ["ash_hound", "ash_hound", "iron_raider"]]
		},
		4: {
			"code": "2-4A", "subtitle": "Sidequest: Rescue Bram (Armor Engineer)",
			"npc": "bram", "post_cutscene": "recruit_bram",
			"waves": [["gothic_gargoyle", "iron_raider"], ["gothic_gargoyle", "cinder_brute"]]
		},
		9: {
			"code": "2-9A", "subtitle": "Sidequest: Rescue Mirella (Alchemist)",
			"npc": "mirella", "post_cutscene": "recruit_mirella",
			"waves": [["ash_hound", "gothic_gargoyle", "iron_raider"], ["cinder_brute", "gothic_gargoyle", "ash_hound"]]
		},
		15: {
			"code": "2-15A", "subtitle": "Sidequest: Rescue Krag (Bomb Engineer)",
			"npc": "krag", "post_cutscene": "recruit_krag",
			"waves": [["iron_raider", "iron_raider", "ash_hound"], ["cinder_brute", "iron_raider", "gothic_gargoyle"]]
		}
	}

	for j in range(1, 26):
		var code2 := "2-%d" % j
		var is_boss2 := (j == 25)
		var base_waves2: Array = []
		var music2 := "boss_werewolf" if is_boss2 else "layer2_inferno"
		var post_cs := "layer2_victory" if is_boss2 else ""

		if j <= 6:
			base_waves2 = [
				["ash_hound", "iron_raider"],
				["ash_hound", "gothic_gargoyle"],
				["iron_raider", "ash_hound", "gothic_gargoyle"]
			]
		elif j <= 14:
			base_waves2 = [
				["ash_hound", "gothic_gargoyle", "iron_raider"],
				["cinder_brute", "ash_hound"],
				["cinder_brute", "gothic_gargoyle", "iron_raider"]
			]
		elif j < 25:
			base_waves2 = [
				["cinder_brute", "ash_hound", "gothic_gargoyle"],
				["iron_raider", "cinder_brute", "gothic_gargoyle"],
				["cinder_brute", "cinder_brute", "ash_hound"]
			]
		else:
			base_waves2 = [
				["cinder_brute", "gothic_gargoyle", "iron_raider"],
				["cinder_brute", "ash_hound", "gothic_gargoyle"],
				["spire_warden", "gothic_gargoyle"]
			]

		var waves2 := _expand_waves(base_waves2, is_boss2)
		var m2 := {
			"id": code2,
			"mission_num": mission_num,
			"display_title": "Mission %d: Layer %s" % [mission_num, code2],
			"subtitle": l2_names[j - 1],
			"layer": 2,
			"index": j,
			"is_sidequest": false,
			"is_boss": is_boss2,
			"scale_mult": 1.0 + float(j - 1) * 0.08,
			"waves": waves2,
			"par_time": float(waves2.size()) * 10.5 + (28.0 if is_boss2 else 0.0),
			"bonus_hc": 140 + j * 24 + (500 if is_boss2 else 0),
			"bonus_xp": 115 + j * 18 + (420 if is_boss2 else 0),
			"music": music2,
			"pre_cutscene": "",
			"post_cutscene": post_cs,
			"recruit_npc": "",
			"unlock_req": "1-25" if j == 1 else "2-%d" % (j - 1)
		}
		missions.append(m2)
		mission_by_id[code2] = m2
		mission_num += 1

		if sidequests_after.has(j):
			var sq: Dictionary = sidequests_after[j]
			var sq_code: String = sq["code"]
			var sq_waves := _expand_waves(sq["waves"], false)
			var m_sq := {
				"id": sq_code,
				"mission_num": mission_num,
				"display_title": "Mission %d: Layer %s" % [mission_num, sq_code],
				"subtitle": sq["subtitle"],
				"layer": 2,
				"index": j,
				"is_sidequest": true,
				"is_boss": false,
				"scale_mult": 0.95 + float(j - 1) * 0.075,
				"waves": sq_waves,
				"par_time": float(sq_waves.size()) * 10.0,
				"bonus_hc": 160 + j * 18,
				"bonus_xp": 130 + j * 15,
				"music": "layer2_inferno",
				"pre_cutscene": "",
				"post_cutscene": sq["post_cutscene"],
				"recruit_npc": sq["npc"],
				"unlock_req": code2
			}
			missions.append(m_sq)
			mission_by_id[sq_code] = m_sq
			mission_num += 1


func get_missions_for_layer(layer: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for m in missions:
		if int(m["layer"]) == layer:
			out.append(m)
	return out


func get_weapon(id: String) -> Dictionary:
	for w in WEAPONS:
		if w["id"] == id:
			return w
	return WEAPONS[0]


func get_armor(id: String) -> Dictionary:
	for a in ARMORS:
		if a["id"] == id:
			return a
	return ARMORS[0]


func get_bomb(id: String) -> Dictionary:
	for b in BOMBS:
		if b["id"] == id:
			return b
	return BOMBS[0]


func get_building(id: String) -> Dictionary:
	for b in BUILDINGS:
		if b["id"] == id:
			return b
	return {}
