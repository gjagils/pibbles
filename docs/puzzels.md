# Puzzels: regels, generator, gegevens

Alle puzzels staan in `Packages/PibblesCore`, met tests, en volgen deze afspraken.

Zeven soorten, in vier kramen: Blocks (Blocks), Logic (Duo = `logic`, Stars), Patterns
(Pixels = `patterns`, Links), Numbers (Signs = `numbers`, Sums).

## Gemeenschappelijk

- **Dag**: `PuzzleCalendar.dayNumber` telt dagen sinds maandag 5 januari 2026 (dag 0).
  Weekdag = dag mod 7, maandag 0, zondag 6. Datumsleutel `yyyy-MM-dd`.
- **Moeilijkheid** loopt op van maandag naar zondag; per soort een tabel van zeven niveaus.
- **Seed**: Blocks gebruikt de datumsleutel (gelijk aan het prototype); de andere soorten
  `"<soort>|<datumsleutel>"`, bijvoorbeeld `logic|2026-11-23`.
- **Zelfde seed, zelfde puzzel op iOS en Android.** Alleen `SeededRandom` gebruiken; geen
  `Set`/`Dictionary`-volgorde laten meetellen (Swift husselt die per proces); geen
  `Double`-rekenwerk behalve `random.next() < x` en `random.nextInt(n)`. Een test legt
  per soort en niveau de uitkomst van een vaste seed vast; die test draait ook in Kotlin.
- **Precies één oplossing**, bewezen door de eigen oplosser van de soort.
- **Ranglijstscore**: tijd in ms + 30 000 per hint (`Ranking.score`).
- **JSON** (weekpakket, server): elk puzzeltype is `Codable` met precies de velden
  hieronder; cellen rij voor rij, index = rij × breedte + kolom.

## Editie 2: beredeneerbaar (vanaf 26 november 2026)

`PuzzleEdition.of(day:)` kiest de generator: editie 1 tot en met 25 november 2026, daarna
editie 2. `Daily` geeft de editie door; roep generators niet rechtstreeks aan met een dag.
Editie 2 gebruikt per soort een eigen seed-voorvoegsel (`logic2|`, `patterns2|`, …).

Elke soort heeft een `…Reasoner` met `next` (de volgende zet als `HintStep`, met uitleg in
twee talen; een fout wordt eerst hersteld met de reden) en `grade` (lost op vanaf het begin
tot een maximaal niveau). De generator laat alleen puzzels door die de redeneerder oplost
binnen de grenzen van de weekdag:

| Soort | Niveau 1 | Niveau 2 | Grens per weekdag (ma … zo) |
|---|---|---|---|
| Duo, 6×6 | paar, gat, helft van een kleur vol | één lijn afmaken kan maar op één manier | niveau 1 t/m vrijdag, weekend 2; extra gegevens 6, 4, 2, 0 … |
| Pixels | lege, volle of passende lijn, overlap in een lege lijn | lijn met al iets erin | hooguit 0, 1, 1, 2, 2, 3, 4 stappen van niveau 2 |
| Signs | één getal past, of een getal kan op één plek, van het bord af te lezen | hetzelfde na het volgen van de tekens | niveau 2 hooguit 0, 0, 1, 2, 3, 6, 12 keer |
| Sums | blok van één, laatste vak van blok of lijn, som met één combinatie | combinaties van het blok tegen rij en kolom | boven niveau 1 hooguit 0, 0, 1, 2, 3 keer; zondag hooguit 2 keer niveau 3 |
| Stars | lijn of gebied met één vrij vak | gebied in één lijn, vak dat een gebied of lijn blokkeert | boven niveau 1: 1, 2, 2–3, 3–4, 3–5, 4–6, 5–8; zondag hooguit 1 keer niveau 3 |
| Blocks | blok heeft één plek, alleen dit blok bereikt een lijn, tellen wat de andere blokken kunnen vullen | de som van een lijn, of één stap vooruit: elke andere plek loopt meteen vast | niveau 2 hooguit 0, 0, 1, 1, 2, 3, 8 keer; de generator bouwt het bord blok voor blok op |
| Links | lijn kan één kant op, doorgang, aansluiten | één stap vooruit kijken: de andere kant loopt meteen vast | niveau 2 hooguit 0, 0, 1, 2, 3, 4, 6 keer |

### Editie 3 (vanaf 29 november 2026)

Dezelfde redeneerders, lagere grenzen en borden die hooguit één keer groeien (Links twee
keer). `PuzzleEdition.of(day:)` geeft 3; elke generator leest zijn tabel op plek 7…13.

| Soort | Maten (ma … zo) | Stappen boven niveau 1, hooguit |
|---|---|---|
| Blocks | 5, 5, 5, 6, 6, 6, 6 met 4, 4, 5, 5, 6, 6, 7 blokken | 0, 0, 1, 1, 2, 2, 3 |
| Duo | 6 | 0 t/m vrijdag, 2, 3; extra gegevens 12, 9, 5, 3, 1, 0, 0 |
| Pixels | 5, 5, 5, 6, 6, 6, 6 | 0, 0, 1, 1, 2, 2, 3 |
| Signs | 4, 4, 4, 5, 5, 5, 5 | 0, 0, 1, 1, 2, 3, 4; altijd minstens één gegeven getal |
| Sums | 4, 4, 4, 5, 5, 5, 5 | 0, 0, 1, 1, 2, 3, 4 |
| Stars | 5, 5, 5, 6, 6, 6, 6 | 1, 1, 1–2, 2, 2–3, 2–3, 3–4 |
| Links | 5, 5, 6, 6, 6, 7, 7 | 0, 0, 1, 1, 2, 2, 3 |

Niveau 3 komt in editie 3 niet voor.

Wie een redeneerder of zijn volgorde van stappen wijzigt, verandert de puzzels van editie 2
(de generator hangt ervan af) en moet de vingerafdrukken in de tests opnieuw vastleggen en
de weekpakketten op de server vervangen.

## Blocks (Randsom)

Zie `HANDOFF.md`. JSON: `{"size":5,"pieces":["I4v",...],"rows":[...],"cols":[...],"solution":[...]}`.
Controle: elk blok ligt binnen het veld op `solution[i]`, geen overlap, tellingen kloppen.

## Logic (binaire puzzel)

Vul elk vak met 0 of 1. Per rij en kolom evenveel nullen als enen; nergens drie gelijke
naast of onder elkaar. Niveaus: 6, 6, 8, 8, 8, 8, 8 (editie 2: altijd 6). JSON:
`{"size":6,"givens":[-1,0,1,...],"solution":[0,1,...]}` (`-1` = leeg).

## Patterns (plaatjespuzzel)

Kleur vakken; per rij en kolom staan de lengtes van de aaneengesloten gekleurde stukken,
op volgorde. Niveaus (vierkant): 5, 5, 6, 6, 6, 6, 6. JSON:
`{"size":5,"rowClues":[[2,1],[5],[]...],"colClues":[...],"solution":[0,1,...]}`.
Een lege rij heeft `[]`.

## Numbers (getallenvierkant met tekens)

Vul een n×n-veld met 1..n, in elke rij en kolom elk getal één keer. Tussen sommige
buurvakken staat een teken: `{"lo":3,"hi":4}` betekent waarde(vak 3) < waarde(vak 4).
Niveaus: 4, 4, 5, 5, 5, 6, 6. JSON:
`{"size":4,"givens":[0,2,0,...],"relations":[{"lo":3,"hi":4}],"solution":[...]}` (`0` = leeg).

Notities: met het potlood naast de cijfers aan gaan getallen als kleine notities in een
leeg vak (`NumbersNotes`, per vak een som van 2^(getal − 1)). Een ingevuld getal haalt de
notities van dat vak weg en dat getal uit de notities van zijn rij en kolom. Notities tellen
niet mee voor de oplossing, gaan mee met "Stap terug" en "Opnieuw" en worden met het
onderbroken spel bewaard (`SavedGame.lists`).

## Stars

Zet in elke rij, elke kolom en elk gebied precies één ster; sterren raken elkaar nergens,
ook niet schuin. Het veld is n×n met n gebieden. Niveaus: 5, 5, 6, 6, 6, 7, 7. JSON:
`{"size":6,"regions":[0,0,1,...],"solution":[5,2,4,1,3,0]}` (`regions`: gebied per vak,
0..n-1; `solution`: de kolom van de ster per rij).

## Links

Verbind de twee stippen van elke kleur met een pad van buurvakken (horizontaal of
verticaal); paden kruisen niet en vullen samen het hele veld. Niveaus: 5, 5, 6, 6, 6, 7, 7.
JSON: `{"size":6,"ends":[-1,0,...],"solution":[[9,3,4,5],[7,13,...],...]}` (`ends`: kleur
van de stip per vak, -1 = geen stip, elke kleur precies twee keer; `solution`: per kleur de
vakken van het pad, van stip tot stip).

## Sums

Vul een n×n-veld met 1..n, in elke rij en kolom elk getal één keer; de getallen in een
omlijnd blok tellen op tot de som van dat blok, en in een blok staat elk getal hooguit één
keer (sinds 25 november 2026). Niveaus: 4, 4, 5, 5, 5, 6, 6. JSON:
`{"size":5,"cages":[4,4,9,...],"sums":[11,4,...],"solution":[...]}` (`cages`: bloknummer
per vak, 0..k-1; `sums`: som per blok).
