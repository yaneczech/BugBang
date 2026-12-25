# Bug Bang: taktická 3D verze

Spuštění: dvojklik na `build/Bug Bang.app`, nebo otevři projekt v Godotu 4.8 a dej F5. Původní prototyp běží dál ze scény `game/prototype.tscn` (F6).

## Režimy
- **Zápas pro dva** u jednoho počítače: žlutí proti modrým, každý si vybere tři z osmi brouků a střídají se. Vyhrává, kdo vyřadí celou trojici, nebo obě kukly soupeře; po 12 kolech rozhodnou zbylé životy. Deska je středově souměrná a první tah má jen 5 AB. Soupeřovu kuklu zraní Odhoz (1), Stisk (2), Výpad, střelba, Buldozer i náraz; zvednout ani posunout nejde.
- **Online zápas:** stejná hra na dvou počítačích, přímé spojení na UDP portu 47350. Obě strany musí mít stejnou verzi hry. V jedné síti stačí zadat adresu. Přes internet musí mít zakladatel port přesměrovaný; server pro párování hráčů zatím není.
- **Proti počítači:** stejný zápas, modré vede počítač na úrovni Učeň, Závodník nebo Mistr. Zná jen to, co vidíš i ty.
- **Výprava** pro jednoho hráče, úrovně Klidná, Ostrá, Divoká a Královská. První dvě jsou otevřené, další se otevře výhrou na té předchozí.
- **Hlavolamy:** 24 bojišť na jeden tah, tři pro každého brouka. První hvězda je za vyřešení, druhá za nejmenší možný počet bodů. Poradit napoví postupně, Znovu (`R`) začne od začátku.

Rozehraný zápas u jednoho počítače i proti počítači se ukládá po každé akci a v menu na tebe čeká jako Dohrát zápas.

## O co jde
Tři brouci brání kukly na hexovém bojišti. Nepřátelé dopředu ukazují, co udělají; ty je strkáš, házíš a přemisťuješ tak, aby zasáhli sebe navzájem.

- **8 akčních bodů** na tah má celá trojice dohromady. Každý brouk jednou zaútočí nebo se zapře.
- **Terén je zbraň:** voda topí, hřebík přidá 2 poškození, nora vyplivne druhým koncem, míza lepí a hoří, pýchavka vybuchne, víčko klouže a ve vodě udělá most.
- **Třesk:** zásahy, nárazy a výbuchy nabíjejí zvláštní útok zdarma.
- **Výprava:** 6 sloupců mapy, větvení, 24 dílů do dílny, 6 prostředí (drsnější přicházejí později), 7 druhů nepřátel, finále s kudlankou (3 krunýře, za tah praskne nejvýš jeden).

## Prostředí
| Prostředí | Čím se liší |
|---|---|
| Zahradní cestička (`yard`) | Od všeho trochu. |
| Okraj jezírka (`pond`) | Hodně vody. |
| Starý pařez (`stump`) | Míza, mech a vyšší kopce. |
| Pískoviště (`sand`) | Duny, skoro žádná voda, víc víček a hřebíků. |
| Zamrzlá kaluž (`frost`) | Led: odstrčený po něm klouže až na konec. Kdo jde sám, neklouže. |
| Dohořelé ohniště (`embers`) | Uhlíky pálí každé kolo, uhasí je Vlna. |

## Obtížnost
Všechna čísla jsou v `core/defs.gd`: `LEVELS` (výprava), `RIVALS` (počítač v zápase) a `BIOME_COLUMNS` (co kdy přijde). Nepřátele ve výpravě vede `enemy_ai.gd`, od úrovně Divoká se domlouvají na cílech a hlídají si, kde stojí. Soupeře v zápase vede `rival.gd`.

## Brouci
| Brouk | Role | Útoky | Třesk |
|---|---|---|---|
| Nosorožík | Beranidlo | Odhoz, Přes hřbet | Buldozer |
| Roháč | Jeřáb | Jeřáb, Stisk | Větrný mlýn |
| Prskavec | Dostřel | Výstřik, Tlaková kapka | Velký třesk |
| Svižník | Rychlost | Výpad, Záměna | Šmouha |
| Vruboun | Koule a mosty | Koule, Zátaras | Lavina |
| Potápník | Pán vody (plave) | Harpuna, Vlna | Vír |
| Slunéčko | Podpora (létá) | Ošetření, Hořká krev | Hejno |
| Kovařík | Skokan | Výskok, Katapult | Zemětřas |

Ovládání: myš, `1–4` schopnosti, `Tab` další brouk, mezerník konec tahu, `Z` zpět, `Q/E` a kolečko kamera, `C` vystředit, `F11` celá obrazovka, `Esc` pauza.

## Kde co je
| Složka | Obsah |
|---|---|
| `core/` | Pravidla bez grafiky. Čísla k ladění jsou v `defs.gd`, skladba bojů a souměrné desky v `level_gen.gd`, síť v `link.gd`. |
| `view/`, `shaders/` | Bojiště, animace nohou, efekty, kamera. Přehrávají události z pravidel. |
| `ui/` | Menu, sestava, mapa, dílna, HUD. |
| `assets/fonts/` | Sansation (texty) a Saira Condensed (nadpisy a čísla), obě pod licencí SIL OFL. Licence musí zůstat u hry. |
| `source/` | Generátory: `build_bugs.py` (modely), `build_liveries.gd` (závodní polepy, všichni sponzoři jsou vymyšlení), `build_audio.py` (zvuk a hudba), `process_textures.gd`, `build_icon.gd` (ikona), `mine_puzzles.gd` (hlavolamy); původní textury a zadání v `textures/`. |
| `tests/` | Viz níže. |

## Aplikace
```bash
godot --headless --path . --export-release "macOS" "build/Bug Bang.app"
mkdir -p build/windows && godot --headless --path . --export-release "Windows" "build/windows/Bug Bang.exe"
```
Složka `build/` není v gitu. Aplikace používá stejné nastavení a postup jako hra spuštěná z Godotu.

## Vydání
`source/build_release.sh` vyrobí z posledního commitu `dist/BugBang-<verze>-mac.zip` a `-windows.zip` s návodem (`source/release_readme.txt`) a licencemi a k nim kontrolní součty. Číslo verze je v `project.godot` a v `export_presets.cfg`. Bez dalšího je hra pro Mac podepsaná jen ad hoc. `NOTARY=<profil>` ji podepíše certifikátem Developer ID a nechá ověřit u Applu; profil ukládá `xcrun notarytool store-credentials`. Verze pro Windows zatím nebyla vyzkoušená na skutečných Windows.

Stránka hry je v `docs/`, GitHub Pages ji berou z větve `main`.

Teaser hraje hra sama podle svých pravidel. Záběry jsou v `source/teaser/shots.gd`, střih, délky a titulky v `plan.json`:
```bash
FILM=/tmp/film game/source/teaser/film.sh
swiftc -O game/source/teaser/encode.swift -o /tmp/film/encode
python game/source/teaser/build.py /tmp/film /tmp/film/encode teaser.mp4 1280 720 2800000   # chce numpy, má ho Python v Blenderu
```

## Hlavolamy
Hledá je `source/mine_puzzles.gd`, hotové jsou v `core/puzzle_book.gd`, řeší je `core/solver.gd`. Kdo změní pravidla nebo čísla v `defs.gd`, musí pustit `puzzle_test.gd`: pozná hlavolam, který přestal vycházet.

## Výkon
Volby hráče (Nastavení → Grafika) drží `view/graphics.gd`: stíny, vyhlazení hran, stíny v koutech, rozostření, ostrost, strop snímků a celá obrazovka. Při ostrosti „Podle výkonu“ `view/pace.gd` měří grafickou kartu a podle ní volí rozlišení 3D obrazu, písmo a tlačítka zůstávají ostré. Co kolik stojí, vypíše `tests/speed.gd`.

## Testy
```bash
GAMES=4 SLOPPY=12 godot --headless --path . -s res://game/tests/rules_test.gd   # pravidla + bot hraje výpravy
GAMES=12 godot --headless --path . -s res://game/tests/duel_test.gd               # souboje dvou botů, vyváženost, shoda po síti
godot --headless --path . -s res://game/tests/blast_test.gd                     # koho výbuch rozmetá na kousky
godot --headless --path . -s res://game/tests/roster_test.gd                    # co slibují schopnosti Vrubouna, Potápníka, Slunéčka a Kovaříka
GAMES=60 godot --headless --path . -s res://game/tests/balance.gd                # jak často vyhrává tým s kterým broukem
HARD=2 SLOPPY=6 GAMES=8 godot --headless --path . -s res://game/tests/campaign.gd # jak často bot dohraje výpravu na dané úrovni
A=2 B=1 GAMES=12 godot --headless --path . -s res://game/tests/rivals.gd         # úrovně počítače proti sobě
godot --headless --path . -s res://game/tests/levels_test.gd                    # led, uhlíky, úrovně a uložená výprava
godot --headless --path . -s res://game/tests/ai_test.gd                        # počítač neútočí naprázdno a najde cestu kolem překážek
MODE=raid LEVEL=3 STRICT=1 godot --headless --path . -s res://game/tests/wits.gd # kolik útoků která jednotka promarní; MODE=duel LEVEL=0..2 pro zápas
godot --headless --path . -s res://game/tests/raid_test.gd                      # kdo a jak smí zranit kuklu
START=0 GAMES=24 godot --headless --path . -s res://game/tests/puzzle_test.gd    # každý hlavolam má řešení za daný počet bodů a žádné levnější
godot --path . -s res://game/tests/keep_test.gd                                 # hlavolamy, uložený zápas a přizpůsobení rozlišení v aplikaci
godot --path . -s res://game/tests/speed.gd                                     # rychlost startu, otevření bitvy a snímků
godot --path . -s res://game/tests/settings_test.gd                             # každá volba v nastavení se projeví a uloží
ROLE=hotseat godot --path . -s res://game/tests/duel_play.gd                    # celý zápas v aplikaci; ROLE=host a ROLE=guest ve dvou procesech; ROLE=cpu LEVEL=2 proti počítači
DIR=/tmp godot --path . -s res://game/tests/clicks.gd                           # průchod skutečnými kliknutími
DIR=/tmp STEPS=menu,map,battle godot --path . -s res://game/tests/tour.gd       # snímky obrazovek
DIR=/tmp SHOTS=surge,vortex godot --path . -s res://game/tests/film.gd            # průběh útoků po políčkách
DIR=/tmp godot --path . -s res://game/tests/tunnel.gd                            # průchod norou vede pod zemí, snímky po políčkách
godot --path . -s res://game/tests/covered_start.gd                             # start se skrytým oknem
```
`SLOPPY` určuje, jak nedbale bot hraje (0 = nejlépe, 45 = skoro náhodně).
