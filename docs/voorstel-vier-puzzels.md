# Voorstel: terug naar vier puzzels

Status: **besloten op 29 december 2026: Links, Stars, Pixels en Duo** (beslissing 28). Blocks, Signs en
Sums staan in het archief; dat is op de Mac gecompileerd en getest (zie "Wat er op de branch staat").
De richttijden en editie 4 hieronder zijn nog een voorstel. De tekst tot en met "Niet alleen de puzzels"
is het voorstel zoals het in een cloudsessie is geschreven.

## Aanleiding

Twee testers (vrienden) vinden Pibbles niet makkelijk of intuïtief genoeg om dagelijks te gebruiken.
Gerd-Jan wil terug naar vier puzzels die goed werken, snel op te lossen zijn en door de week netjes
moeilijker worden, zodat hij en de twee testers er enthousiast over zijn. Daarna langzaam uitbreiden, in
aantal of in moeilijkheid (idee: na de lancering elk kwartaal een puzzel erbij). De eerste puzzel, Blocks,
is te moeilijk en gaat naar het archief; de code blijft.

## Wat de ranglijst laat zien

De openbare ranglijst (`GET /api/scores/<datum>/<soort>`) geeft per puzzel de tijd en het aantal hints.
Steekproef uit de week van 30 november tot 6 december 2026 (editie 3), op 29 december opgehaald. Per
puzzel staan er hooguit twee uitslagen; van wie ze zijn is niet te zien. Niet elke dag is opgehaald: de
ophaaldienst liet maar een deel van de verzoeken door.

| Soort | Begin van de week | Midden | Weekend | Hints |
| --- | --- | --- | --- | --- |
| Blocks | di 22 s | wo 140 s | zo 153 s | wo 3, zo 3 |
| Duo | ma 34 s, di 36 en 55 s | wo 36 s | zo 13 dec 35 s | 0 |
| Pixels | | wo 13 s | za 34 en 40 s | 0 |
| Stars | | wo 9 s | zo 17 s | 0 |
| Links | | wo 9 en 12 s | zo 31 s | 0 |
| Signs | ma 40 s, di 36 s | | zo 83 s | 0 |
| Sums | | wo 39 s | zo 89 s | 0 |

Zonder uitslag in de steekproef: Blocks ma en za, Duo vr, Signs wo, Sums za. Op maandag 21 december stond
er bij Links niets.

Wat dat zegt, met de kanttekening dat het om één of twee spelers gaat en dat wie afhaakt niet op de
ranglijst komt:

- **Blocks** is de enige puzzel waar hints nodig waren en de enige die boven de twee minuten komt, al op
  woensdag. Dat past bij het besluit.
- **Stars, Links en Pixels** zijn snel (rond 10 seconden midden in de week) en worden in het weekend
  duidelijk zwaarder zonder lang te duren (17 tot 40 seconden).
- **Duo** duurt de hele week ongeveer even lang (rond 35 seconden): snel genoeg, maar zonder opbouw. Dat
  klopt met de instelling: tot en met vrijdag alleen niveau 1 (`docs/puzzels.md`).
- **Signs en Sums** zijn na Blocks de traagste: rond 40 seconden aan het begin van de week en bijna
  anderhalve minuut op zondag.

## Voorstel: deze vier

**Links, Stars, Pixels en Duo.** Blocks, Signs en Sums naar het archief.

| Puzzel | Waarom erin |
| --- | --- |
| Links | Uit te leggen zonder woorden: verbind de stippen. Snel, en het weekend is merkbaar lastiger |
| Stars | Eén regel, kort, met opbouw door de week |
| Pixels | Bekend genre, de kleine borden van 5 en 6 gaan snel; de opbouw in de steekproef is het mooist |
| Duo | Bekend genre, vaste maat 6×6; heeft wel een opbouw nodig (zie hieronder) |

Waarom Signs en Sums eruit: ze vragen rekenen of het lezen van tekens bovenop een getallenvierkant, zijn
het traagst, en bij Signs las Nelleke de tekens eerder verkeerd (beslissing 24). Daarmee verdwijnt de kraam
Numbers voorlopig helemaal. Wil je toch één getallenpuzzel houden, dan is Sums op 4×4 de kandidaat en zou
ik Duo ervoor inruilen; dat is een smaakkeuze die de testers beter kunnen maken dan ik.

Dit is een oordeel op genre en op een kleine steekproef. De testers zelf zijn de beste bron: vraag ze welke
puzzels ze uit zichzelf nog een keer zouden doen.

## Doel voor tijd en opbouw

Voorstel om op te sturen, per puzzel, voor iemand die het genre kent:

| | ma | di | wo | do | vr | za | zo |
| --- | --- | --- | --- | --- | --- | --- | --- |
| Richttijd per puzzel | 15 s | 15 s | 25 s | 25 s | 35 s | 45 s | 60 s |

Vier puzzels samen: ongeveer een minuut op maandag, drie tot vier minuten op zondag. Wat er dan nog moet
gebeuren:

- **Duo**: opbouw aanbrengen. Nu is het elke dag ongeveer even zwaar. De knop bestaat al: het aantal extra
  gegeven vakken per weekdag (nu 12, 9, 5, 3, 1, 0, 0). Maandag en dinsdag mogen makkelijker.
- **Stars en Links**: midden in de week mogelijk te licht (9 tot 12 seconden); pas beoordelen als de
  testers gespeeld hebben. Voor hen kan dit juist goed zijn.
- **Pixels**: laten zoals het is.
- Een wijziging in een tabel met instellingen is een nieuwe editie (4), zoals bij editie 2 en 3: oude dagen
  houden hun puzzels, de vingerafdrukken in de tests en de weekpakketten op de server gaan opnieuw.

## Niet alleen de puzzels

"Niet intuïtief genoeg om dagelijks te gebruiken" kan ook over de app gaan, niet alleen over de
moeilijkheid. Met vier puzzels kan het beginscherm eenvoudiger: vier tegels in één oogopslag in plaats van
vier kramen met zeven puzzels. Vragen voor de testers:

- Waar haakten ze af: bij het begrijpen van de regels, bij de bediening (bijvoorbeeld dubbeltikken voor
  een ster in Stars), of omdat het te lang duurde?
- Welke puzzels deden ze uit zichzelf nog eens?

## Antwoord van de testers

Gerd-Jan, 29 december: de testers haakten af omdat het **te moeilijk** was (niet de regels of de
bediening). Zelf merkt hij dat Duo anders aanvoelt dan de vergelijkbare puzzel van LinkedIn: die voelt
natuurlijker. Zie "Duo: bediening" hieronder.

## Wat er op de branch staat

Blocks, Signs en Sums zijn gearchiveerd, zonder code te verwijderen:

- `PuzzleKind.archived` en `PuzzleKind.active` in `PuzzleCalendar.swift`. Actief zijn, in deze volgorde,
  Duo, Pixels, Stars en Links. Een soort terughalen is hem uit `archived` halen.
- Beginscherm, uitslag ("Volgende"), Ranglijst en Statistiek tonen alleen de actieve soorten
  (`HomeView`, `SolvedView`, `RankingStats`); een kraam zonder actieve puzzel verdwijnt
  (`KindInfo.stalls`). Er blijven twee kramen over: Logic (Duo, Stars) en Patterns (Pixels, Links). De
  teller Vandaag telt tot 4.
- Generator, redeneerder, bord, tests, `Tools/PackBuilder` en de server blijven zoals ze zijn: het
  weekpakket bevat nog alle zeven soorten en de server neemt nog uitslagen van de gearchiveerde soorten
  aan, zodat een oudere build blijft werken.
- De reeks hangt niet aan het aantal soorten: een dag telt zodra één puzzel van die dag is opgelost
  (`ProgressBook.add`).
- Test `PuzzleKindTests`.

Gecontroleerd op de Mac (29 december): `swift test --package-path Packages/PibblesCore` (347 tests, Swift
en de Kotlin-vertaling), de iOS-build, `./gradlew assembleDebug` voor Android, en in de iOS-simulator het
beginscherm (0/4, twee kramen), Ranglijst en Statistiek met de vier soorten, en Duo in licht en donker.
Niet gecontroleerd: de app is op Android alleen gebouwd, niet gestart; de uitslag met "Volgende" is niet
geopend; niets staat op een echte telefoon.

Bekend gevolg: eerdere uitslagen van Blocks, Signs en Sums staan niet meer in Statistiek en hun archief
is in de app niet meer te openen; de gegevens zelf blijven bewaard. Teksten die nog "zeven puzzels"
zeggen: `README.md`, `docs/winkelteksten.md` (ondertitel en beschrijving in de winkels) en
`docs/beeldmateriaal.md`.

## Duo: bediening

De tikvolgorde is volgens speluitleg van anderen dezelfde als bij LinkedIn: leeg, eerste symbool, tweede
symbool, leeg. LinkedIns spel zelf is hier niet bekeken, dus wat daar natuurlijker voelt is niet
vastgesteld. Wat in Pibbles opviel in de simulator, en als beste gok is aangepast in `LogicBoardView`:

- **Vaste vakken staan op een getinte tegel** (donkerder in het lichte thema, lichter in het donkere).
  Ze verschilden alleen door een wit stipje van je eigen vakken; wie er een aantikte zag niets gebeuren.
- **Een fout wordt pas rood als het bord 0,7 seconde stil ligt.** Op weg naar paars kom je langs groen;
  dat flitste rood als groen daar niet kon. Een herstelde fout verdwijnt meteen.
- **De regels zeggen hoe je tikt** (één keer groen, twee keer paars, nog een keer wissen) en dat vakken
  met een stip vaststaan.

Vraag aan Gerd-Jan: wat voelt er precies anders? Daar hangt van af of dit genoeg is.

Niet gedaan, wel het overwegen waard: de twee waarden verschillen alleen in kleur (twee rondjes). Een
dichte stip en een open ring, zoals in het icoon van Duo, zijn ook zonder kleur uit elkaar te houden.

## Volgende stappen

1. Editie 4: opbouw voor Duo en de richttijden hierboven; weekpakketten vervangen. "Te moeilijk" pleit
   ervoor om maandag en dinsdag ruim onder de richttijd te beginnen.
2. Beginscherm: vier tegels in één oogopslag in plaats van twee kramen met elk twee puzzels.
3. Build naar Test, de twee testers een week laten spelen en de tijden op de ranglijst naast de
   richttijden leggen.
