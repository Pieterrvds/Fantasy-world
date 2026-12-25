# Fantasy World

Een 3D-avontuur op een nagebouwd Gran Canaria. Pieter en Hilke landen op de luchthaven, stappen in hun camper en moeten
levend het hele eiland rond, tot het plein van Santa Ana in Las Palmas. Onderweg wachten tibicena's, reuzenhagedissen,
trollen en draken.

**Spelen:** https://pieterrvds.github.io/Fantasy-world/ (computer of telefoon in liggende stand)

## Het spel

- **De kaart is echt.** Hoogtes, kustlijn, wegen, dorpen en begroeiing komen uit open kaartdata, op schaal 1:8.
- **36 plekken in 7 dagen.** Elke plek heeft een gebeurtenis en een weetje over de echte plaats. Alles komt in het reisboek.
- **10 tankstations.** Verdedig de camper terwijl de tank volloopt. Daarna volgen een tip, een wist-je-dat, een quizvraag
  en de garage. Hier wordt je voortgang ook bewaard.
- **Punten** verdien je door beesten te verslaan of te overrijden. Je koopt er een beter geweer, dakkanon, raketten, schild,
  pantser, ramkoevanger, motor of tank mee.
- **Magische watervallen** herstellen de camper.

## Besturing

| | Toetsen |
|---|---|
| Rijden en lopen | ZQSD (azerty), WASD (qwerty) of pijltjes |
| Kijken en schieten | muis en linkermuisknop |
| Inzoomen | rechtermuisknop |
| Raket | R of middelste muisknop |
| In- en uitstappen | E |
| Tanken, garage | F |
| Handrem, springen | spatie |
| Turbo, rennen | shift |
| Wisselen tussen Pieter en Hilke | tab |
| Kaart, reisboek, pauze | M, L, P |
| Vast? Terug naar de weg | backspace |

De turbo laadt op door te driften en beesten te overrijden.

**Gsm en tablet** (Android, iPhone, iPad): hou je toestel liggend. Stuur met je linkerduim, kijk rond en vuur met rechts.
Wie VUUR vasthoudt, volgt vanzelf het dichtste beest. Op een iPhone of iPad speel je op het volledige scherm via
Deel > Zet op beginscherm.

Het spel past de beeldkwaliteit zelf aan je computer aan. In het pauzemenu (P) kies je bij "Beeld" zelf een niveau.

## Zelf bouwen

Godot 4.7.2, zonder uitbreidingen.

```bash
godot --headless --import
```

```bash
godot --headless --path . -s tests/run.gd -- 0 4100 1
```

De tweede opdracht laat een testspeler een stuk van de ringweg spelen (van meter, tot meter, toeval). `tests/play.gd` maakt
foto's van het spel en `tests/touch.gd` test de aanraakbediening. Een push naar `main` test en publiceert het spel automatisch (`.github/workflows/pages.yml`).

| Map | Inhoud |
|---|---|
| `scripts/main.gd` | spelverloop, wapens, gebeurtenissen, tanken |
| `scripts/story.gd` | plekken, weetjes, tips, quizvragen en prijzen |
| `scripts/hud.gd` | meters, kaart en menu's |
| `scripts/world.gd` e.a. | eiland, weg, zee, lucht, huizen, planten, bezienswaardigheden |
| `scripts/camper.gd`, `walker.gd`, `beast.gd` | camper, mensen en wezens |
| `tools/` | de Python-scripts die kaart, modellen en geluid maken |

Bronnen en licenties staan in [CREDITS.md](CREDITS.md).
