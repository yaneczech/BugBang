# Bug Bang

![Titul hry a čtyři závodní brouci na zahradě](docs/titul.jpg)

**Tahová taktika se závodními brouky na zahradě.** Strč, chyť, odpal. Nejlepší zbraní je hřebík, louže nebo soused.

**▶ Teaser se zvukem.** Klikni na obrázek, přehraje se na [stránce hry](https://yaneczech.github.io/BugBang/):

[![Přehrát teaser](docs/web/plakat.jpg)](https://yaneczech.github.io/BugBang/)

- **Osm brouků,** každý s jinými útoky a vlastním Třeskem. Do boje jdou tři.
- **Každý tah vidíš předem.** Hra ukáže zranění i to, kam kdo odletí. Nic se nehází kostkou.
- **Terén je zbraň.** Voda topí, led klouže, uhlíky pálí, pýchavka bouchne a nora tě vyplivne jinde.
- **Zápas pro dva, výprava s kudlankou na konci a 24 hlavolamů.**

| | |
|---|---|
| ![Bitva s ukazatelem, co útok udělá](docs/tah.jpg) | ![Velký třesk prskavce](docs/tresk.jpg) |
| ![Jezírko, zamrzlá kaluž, pískoviště a ohniště](docs/bojiste.jpg) | ![Přehled hlavolamů](docs/hlavolamy.jpg) |

## Jak si zahrát
Ve [vydání 1.0](https://github.com/yaneczech/BugBang/releases/tag/v1.0) jsou dva balíčky a teaser. Instalovat se nic nemusí.

| Počítač | Soubor | První spuštění |
|---|---|---|
| Mac (Apple i Intel) | `BugBang-1.0-mac.zip` | Rozbal, přetáhni do Aplikací a potvrď otevření. Hra je ověřená u Applu. |
| Windows (64 bitů) | `BugBang-1.0-windows.zip` | Rozbal a spusť. Na modrém okně dej „Další informace“ a „Přesto spustit“, hra tam není podepsaná. |

První start chvíli trvá, připravuje se grafika.

## Režimy
- **Zápas pro dva** u jednoho počítače: každý si vybere tři brouky. Vyhrává, kdo vyřadí celou trojici, nebo zničí obě kukly soupeře.
- **Online zápas:** stejná hra na dvou počítačích.
- **Proti počítači:** úrovně Učeň, Závodník a Mistr.
- **Výprava** pro jednoho: větvená mapa, dílna s vylepšeními, čtyři obtížnosti.
- **Hlavolamy:** 24 bojišť, na každé jediný tah.

Rozehraný zápas u jednoho počítače i výprava se ukládají samy.

## Jak se hraje
- Celá trojice má na tah dohromady **8 akčních bodů**. Každý brouk jednou zaútočí nebo se zapře.
- Ve výpravě nepřátelé předem ukazují, co udělají. Strkej je tak, aby zasáhli sebe navzájem, a braň kukly.
- Zásahy, nárazy a výbuchy nabíjejí **Třesk**, největší ránu, která nestojí žádné body.

Ovládání: myš, `1` až `4` útoky, `Tab` další brouk, mezerník konec tahu, `Z` zpět, `Q`/`E` a kolečko kamera, `F11` celá obrazovka, `Esc` pauza.

### Online zápas
Jeden hráč zápas založí a druhému řekne svou adresu. Oba potřebují stejnou verzi hry. V domácí síti to stačí. Kdo je každý jinde, zapne si s druhým stejnou VPN (třeba Tailscale, ZeroTier nebo Hamachi), nebo zakladatel přesměruje na routeru UDP port 47350. Hostitel musí hru pustit přes firewall.

## Ze zdrojových souborů
Otevři projekt v Godotu 4.8 a dej F5, nebo ze složky projektu na Macu:
```bash
/Applications/Godot.app/Contents/MacOS/Godot --path .
```
Pravidla do detailu, popis kódu a testy jsou v [game/README.md](game/README.md).

## Licence
Všechna práva vyhrazena. Hru smíš zdarma hrát, natáčet a sdílet v nezměněných balíčcích, celé znění je v [LICENSE.md](LICENSE.md). Vlastní licence mají:
- Godot Engine: MIT, plné znění včetně částí třetích stran je v každém balíčku v `LICENCE.txt`.
- Písma Sansation a Saira Condensed: SIL OFL.

Všichni sponzoři na krovkách jsou vymyšlení. Sesterská hra: [Clawsh of the Seaborgs](https://github.com/yaneczech/ClawshOfTheSeaborgs).
