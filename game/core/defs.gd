class_name Defs
## All balance data. Nothing here knows about presentation.

const AP := 8
const TURNS := 5
const BANG_MAX := 8
## Duel: the first turn is short, so that moving first is not an advantage.
const DUEL_FIRST_AP := 5
const DUEL_ROUNDS := 12
const DUEL_COCOON_HP := 3

const HEROES := {
	"rhino": {
		"role": "Beranidlo", "name": "Nosorožík", "latin": "Trypoxylus dichotomus", "hp": 6,
		"skills": ["horn", "flip"], "ult": "bulldoze",
		"blurb": "Beranidlo party. Odhodí soupeře daleko, nebo si ho přehodí přes hřbet.",
	},
	"stag": {
		"role": "Jeřáb", "name": "Roháč", "latin": "Lucanus cervus", "hp": 5,
		"skills": ["grab", "crush"], "ult": "whirl",
		"blurb": "Kusadla jako jeřáb. Chytí souseda a postaví ho přesně tam, kam chceš.",
	},
	"bombardier": {
		"role": "Dostřel", "name": "Prskavec", "latin": "Brachinus crepitans", "hp": 4,
		"skills": ["spray", "lob"], "ult": "bigbang",
		"blurb": "Chodící chemička. Z dálky rozhazuje skupiny a zapaluje pole.",
	},
	"scout": {
		"role": "Rychlost", "name": "Svižník", "latin": "Cicindela campestris", "hp": 6,
		"skills": ["dash", "swap"], "ult": "blur",
		"blurb": "Nejrychlejší nohy v trávě. Čím delší rozběh, tím tvrdší kousnutí.",
	},
	"dung": {
		"role": "Koule a mosty", "name": "Vruboun", "latin": "Scarabaeus sacer", "hp": 5,
		"skills": ["roll_ball", "heap"], "ult": "avalanche",
		"blurb": "Kuželkář. Koule dojede přes celé pole a z vody udělá most.",
	},
	"diver": {
		"role": "Pán vody", "name": "Potápník", "latin": "Dytiscus marginalis", "hp": 5, "swim": true,
		"skills": ["harpoon", "surge"], "ult": "vortex",
		"blurb": "Voda je jeho hřiště: plave v ní a soupeře si tam přitáhne.",
	},
	"ladybird": {
		"role": "Podpora", "name": "Slunéčko", "latin": "Coccinella septempunctata", "hp": 4, "fly": true,
		"skills": ["balm", "goo"], "ult": "swarm",
		"blurb": "Létající zdravotník. Přeletí vodu i srázy, léčí a lepí nohy.",
	},
	"click": {
		"role": "Skokan", "name": "Kovařík", "latin": "Ampedus sanguineus", "hp": 4,
		"skills": ["leap", "snap"], "ult": "quake",
		"blurb": "Lupne a letí. Skáče přes překážky a vystřelí i souseda.",
	},
}

const ENEMIES := {
	"ant": {"name": "Mravenec", "hp": 2, "move": 3, "attack": "bite", "cost": 2,
		"info": "Kousne sousední pole za 1."},
	"soldier": {"name": "Mravenčí voják", "hp": 3, "move": 3, "attack": "slam", "cost": 4,
		"info": "Udeří sousední pole za 2 a odstrčí cíl."},
	"stinkbug": {"name": "Kněžice", "hp": 2, "move": 2, "attack": "shot", "cost": 3,
		"info": "Střílí v přímce. Zasáhne první věc v cestě, i vlastního."},
	"wasp": {"name": "Vosa", "hp": 2, "move": 5, "attack": "sting", "fly": true, "cost": 4,
		"info": "Létá nad vodou i svahy. Bodne za 2."},
	"tick": {"name": "Klíště", "hp": 1, "move": 2, "attack": "blast", "cost": 3,
		"info": "Jakmile má někoho vedle sebe, po tahu vybuchne: 2 poškození všem okolo."},
	"pillbug": {"name": "Svinka", "hp": 3, "move": 2, "attack": "roll", "armor": 1, "cost": 4,
		"info": "Pancíř snižuje každé poškození o 1. Valí se rovně, dokud do něčeho nenarazí."},
	"mantis": {"name": "Kudlanka", "hp": 12, "plate": 4, "move": 3, "attack": "scythe", "heavy": true, "cost": 20,
		"info": "Kosí oblouk za 2. Má tři krunýře a za tah praskne nejvýš jeden. S každým prasklým je rychlejší a kosí širší oblouk. Odhodíš ji nejvýš o pole, voda ji neutopí, jen zraní za 3."},
}

const PROPS := {
	"cocoon": {"name": "Kukla", "hp": 2, "fixed": true, "info": "Budoucnost kolonie. Braň ji."},
	"puffball": {"name": "Pýchavka", "hp": 1, "info": "Po zásahu praskne: 1 poškození a odhození všech sousedů."},
	"cap": {"name": "Víčko od limonády", "hp": 99, "info": "Po strčení klouže, dokud do něčeho nenarazí. Ve vodě z něj bude most."},
	"ball": {"name": "Koule", "hp": 99, "info": "Po strčení se valí a prvnímu v cestě dá 2 poškození. Ve vodě z ní bude most."},
	"nail": {"name": "Hřebík", "hp": 99, "fixed": true, "info": "Náraz do něj bolí o 2 víc."},
	"rock": {"name": "Kámen", "hp": 99, "fixed": true, "info": "Pevná překážka. Náraz stojí 1 život."},
}

const TERRAIN := {
	"dirt": "Hlína",
	"moss": "Mech · tlumí nárazy a pády",
	"water": "Voda · kdo neumí létat, utone",
	"burrow": "Nora · vyhodí tě ven druhým koncem",
	"sap": "Míza · přilepí každého, kdo do ní dopadne, a hoří",
	"ice": "Led · odstrčený klouže, dokud led neskončí nebo do něčeho nenarazí",
}

## target: adjacent | dir | cell | grab | self
const SKILLS := {
	"horn": {"name": "Odhoz", "cost": 2, "target": "adjacent", "text": "1 poškození a odhození o 2 pole."},
	"flip": {"name": "Přes hřbet", "cost": 2, "target": "adjacent", "text": "Přehodí souseda na pole za sebou. 1 poškození."},
	"bulldoze": {"name": "Buldozer", "cost": 0, "target": "dir", "ult": true, "text": "Řítí se až 5 polí a všechno hrne před sebou. 2 poškození."},
	"grab": {"name": "Jeřáb", "cost": 2, "target": "grab", "text": "Chytí souseda a položí ho na jiné sousední pole. 1 poškození."},
	"crush": {"name": "Stisk", "cost": 3, "target": "adjacent", "text": "3 poškození, kukle 2. Bez posunu."},
	"whirl": {"name": "Větrný mlýn", "cost": 0, "target": "self", "ult": true, "text": "Všechny sousedy: 1 poškození a odhození o 3 pole."},
	"spray": {"name": "Výstřik", "cost": 2, "target": "dir", "text": "Přímka 3 polí: 1 poškození a odstrčení každému."},
	"lob": {"name": "Tlaková kapka", "cost": 3, "target": "cell", "min": 2, "max": 3, "text": "Dostřel 2–3. Cíl 1 poškození, jeho sousedy rozhodí."},
	"bigbang": {"name": "Velký třesk", "cost": 0, "target": "cell", "min": 2, "max": 5, "ult": true, "text": "Střed 3, okolí 1 poškození, odhození a oheň."},
	"dash": {"name": "Výpad", "cost": 2, "target": "dir", "text": "Rozběh až 4 pole, 1 poškození. Po 2 polích 2, po 3 a více 3."},
	"swap": {"name": "Záměna", "cost": 1, "target": "swap", "max": 3, "text": "Vymění si místo s kýmkoli do 3 polí. I se spojencem."},
	"blur": {"name": "Šmouha", "cost": 0, "target": "self", "ult": true, "text": "Nepřátelé do 2 polí: 1 poškození a zmaří jejich útok."},
	"roll_ball": {"name": "Koule", "cost": 3, "target": "dir", "text": "Valí se rovně, kam až to jde. Prvnímu v cestě 2 poškození a odstrčí ho."},
	"heap": {"name": "Zátaras", "cost": 1, "target": "place", "max": 1, "text": "Postaví kouli na volné sousední pole. Rozjede ji každé strčení."},
	"avalanche": {"name": "Lavina", "cost": 0, "target": "dir", "ult": true, "text": "Tři koule naráz do vějíře. Každá 2 poškození a odstrčení."},
	"harpoon": {"name": "Harpuna", "cost": 2, "target": "pull", "max": 4, "text": "Přímka 4 polí: prvního přitáhne až k sobě. 1 poškození."},
	"surge": {"name": "Vlna", "cost": 2, "target": "dir", "text": "Tři pole před sebou odplaví o 2 a uhasí. Z vody i 1 poškození."},
	"vortex": {"name": "Vír", "cost": 0, "target": "self", "ult": true, "text": "Soupeře do 3 polí stáhne o 2 pole k sobě. 1 poškození."},
	"balm": {"name": "Ošetření", "cost": 2, "target": "ally", "max": 1, "text": "Soused z tvého týmu nebo tvoje kukla: +2 životy."},
	"goo": {"name": "Hořká krev", "cost": 2, "target": "shot", "max": 3, "text": "Dostřel 3: 2 poškození a přilepí nohy. Příští tah se nepohne."},
	"swarm": {"name": "Hejno", "cost": 0, "target": "self", "ult": true, "text": "Celý tým: +1 život a štít, který pohltí příští zásah."},
	"leap": {"name": "Výskok", "cost": 2, "target": "jump", "min": 2, "max": 3, "text": "Skok na volné pole 2–3 daleko. Dopad rozhodí všechny okolo."},
	"snap": {"name": "Katapult", "cost": 2, "target": "adjacent", "text": "Vymrští souseda o 3 pole přes překážky. 1 poškození."},
	"quake": {"name": "Zemětřas", "cost": 0, "target": "jump", "min": 1, "max": 4, "ult": true, "text": "Skok až 4 pole. Okolo dopadu 2 poškození a odhození o 2."},
	"brace": {"name": "Zapřít se", "cost": 1, "target": "self", "text": "Do dalšího tahu: nepohne s ním nic a každý zásah bolí o 1 méně."},
}

## Workshop parts. `for` limits a part to one species.
const PARTS := {
	"horn_long": {"name": "Pruhované T", "slot": "roh", "for": "rhino", "price": 60, "text": "Odhoz posouvá o 3 pole."},
	"horn_low": {"name": "Nízká patka", "slot": "roh", "for": "rhino", "price": 60, "text": "Přes hřbet hází o 2 pole dál za sebe."},
	"jaw_saw": {"name": "Pilová čelist", "slot": "roh", "for": "stag", "price": 60, "text": "Stisk stojí jen 2 AB."},
	"jaw_reach": {"name": "Dlouhá kusadla", "slot": "roh", "for": "stag", "price": 60, "text": "Jeřáb klade i o pole dál."},
	"vent_wide": {"name": "Široká tryska", "slot": "roh", "for": "bombardier", "price": 60, "text": "Výstřik má dosah 4 a zapálí první pole."},
	"vent_heavy": {"name": "Hustá směs", "slot": "roh", "for": "bombardier", "price": 70, "text": "Tlaková kapka má uprostřed 2 poškození."},
	"fang": {"name": "Srpovitá kusadla", "slot": "roh", "for": "scout", "price": 70, "text": "Výpad má o 1 poškození víc."},
	"spur": {"name": "Ostruhy", "slot": "roh", "for": "scout", "price": 50, "text": "Záměna zraní soupeře za 1."},
	"ball_big": {"name": "Tvrdé jádro", "slot": "roh", "for": "dung", "price": 70, "text": "Koule má o 1 poškození víc."},
	"ball_light": {"name": "Lehká směs", "slot": "roh", "for": "dung", "price": 60, "text": "Koule stojí jen 2 AB."},
	"hook_long": {"name": "Dlouhý háček", "slot": "roh", "for": "diver", "price": 50, "text": "Harpuna dosáhne na 6 polí."},
	"fins": {"name": "Plovací brvy", "slot": "roh", "for": "diver", "price": 60, "text": "Vlna má 1 poškození i na suchu."},
	"balm_rich": {"name": "Hustý balzám", "slot": "roh", "for": "ladybird", "price": 60, "text": "Ošetření vrátí o 1 život víc."},
	"goo_far": {"name": "Dlouhý chrlič", "slot": "roh", "for": "ladybird", "price": 50, "text": "Hořká krev dostřelí na 5 polí."},
	"spring": {"name": "Tvrdší pružina", "slot": "roh", "for": "click", "price": 50, "text": "Výskok dosáhne o 2 pole dál."},
	"hammer": {"name": "Kovaný hřbet", "slot": "roh", "for": "click", "price": 70, "text": "Dopad výskoku má 1 poškození."},
	"plate": {"name": "Tlusté krovky", "slot": "krovky", "price": 50, "text": "+2 životy."},
	"mirror": {"name": "Leštěný smalt", "slot": "krovky", "price": 70, "text": "První zásah v boji neublíží."},
	"spikes": {"name": "Trnitý lem", "slot": "krovky", "price": 60, "text": "Kdo tě zraní zblízka, dostane 1."},
	"wax": {"name": "Voskový povlak", "slot": "krovky", "price": 50, "text": "Oheň, míza ani voda ti neuškodí."},
	"legs": {"name": "Pružné kyčle", "slot": "bio", "price": 60, "text": "První 2 pole pohybu v tahu jsou zdarma."},
	"claws": {"name": "Drápky", "slot": "bio", "price": 40, "text": "Výstup do svahu nestojí nic navíc."},
	"gland": {"name": "Adrenalin", "slot": "bio", "price": 70, "text": "Vyřazení soupeře vrátí 1 AB."},
	"antenna": {"name": "Citlivá tykadla", "slot": "bio", "price": 50, "text": "Boj začínáš se 3 body Třesku."},
}
const SLOTS := {"roh": "Roh a kusadla", "krovky": "Krovky", "bio": "Biologické"}

const BIOMES := [
	{"id": "yard", "name": "Zahradní cestička"},
	{"id": "pond", "name": "Okraj jezírka"},
	{"id": "stump", "name": "Starý pařez"},
	{"id": "sand", "name": "Pískoviště"},
	{"id": "frost", "name": "Zamrzlá kaluž"},
	{"id": "embers", "name": "Dohořelé ohniště"},
]
## Which of them an expedition visits in each column: the harsher ones come later.
const BIOME_COLUMNS := [["yard", "pond"], ["yard", "pond", "sand", "stump"], ["pond", "stump", "sand", "frost"],
	["stump", "sand", "frost", "embers"], ["frost", "embers", "stump"], ["yard", "stump", "frost", "embers"]]
## Coals burn for good, unless a wave puts them out.
const COALS := 999

## Difficulty of an expedition. `budget` and `wave` buy enemies, `whim` is how random
## their choices are, `wit` whether they coordinate, `rest` heals after every battle.
const LEVELS := [
	{"name": "Klidná", "budget": -2, "wave": -1, "boss_wave": 0, "plate": 2, "nests": 3, "whim": 2.4, "wit": false, "rest": 3,
		"text": "Méně nepřátel a ti ještě váhají. Na seznámení."},
	{"name": "Ostrá", "budget": 0, "wave": 0, "boss_wave": 1, "plate": 3, "nests": 3, "whim": 0.9, "wit": false, "rest": 1,
		"text": "Jak je hra zamýšlená."},
	{"name": "Divoká", "budget": 3, "wave": 1, "boss_wave": 4, "plate": 4, "nests": 3, "whim": 0.3, "wit": true, "rest": 1,
		"text": "Je jich víc a domlouvají se na jednom cíli."},
	{"name": "Královská", "budget": 5, "wave": 2, "boss_wave": 4, "plate": 5, "nests": 2, "whim": 0.0, "wit": true, "rest": 0,
		"text": "Nechybují, kudlanka má tvrdší krunýř a rány se samy nehojí."},
]
## The first two are open from the start, each next one after a won expedition.
const LEVELS_OPEN := 2

## The computer in a duel. `walks`: thinks about moving and attacking together,
## `blind`: how much it overlooks, `whim`: how much it guesses, `wary`: minds danger.
const RIVALS := [
	{"name": "Učeň", "walks": false, "blind": 0.35, "whim": 9.0, "wary": 0.0, "text": "Útočí na to, co má před sebou, a leccos přehlédne."},
	{"name": "Závodník", "walks": true, "blind": 0.6, "whim": 7.0, "wary": 0.0, "text": "Dojde si pro útok, ale na obranu nemyslí."},
	{"name": "Mistr", "walks": true, "blind": 0.0, "whim": 0.0, "wary": 0.4, "text": "Hledá nejlepší tah, drží se dál od vody a zapírá se."},
]
