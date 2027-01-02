# Beslissingen

Keuzes die zonder de eigenaar zijn gemaakt (nacht van 22 op 23 november 2026). Elk punt
mag worden teruggedraaid; de reden staat erbij.

1. **"netflix" gelezen als Android.** De opdracht zei "ios als netflix"; `HANDOFF.md`
   noemt App Store en Google Play. Er is gebouwd voor iOS en Android.
2. **Zeven puzzels in vier kramen.** De eigenaar speelde zes opties (`docs/keuze/`) en
   koos ze alle zes. De kramen van het stijlbord zijn groepen: Blocks (Blocks), Logic
   (Duo, Stars), Patterns (Pixels, Links), Numbers (Signs, Sums). Het zijn bekende genres
   (binaire puzzel, Star Battle, plaatjespuzzel, Numberlink, getallenvierkant met tekens of
   sommen) met eigen namen, eigen uiterlijk en eigen code. Duo lijkt op LinkedIns Tango en
   Stars op LinkedIns Queens: spelregels zijn niet beschermd, namen en vormgeving wel, dus
   die zijn eigen (geen zon/maan, geen kroontjes). Geen juridisch advies; laat dit nakijken
   voor de lancering. Details in `docs/puzzels.md`.
3. **App-taal Engels** (de naam en het stijlbord zijn Engels); documentatie Nederlands.
4. **Bundle-id en applicationId `app.pibbles`**, afgeleid van het domein pibbles.app.
5. **Puzzel van de dag volgt uit de datum**: zelfde datum, zelfde puzzel op elk toestel,
   ook zonder internet. De server kent dezelfde puzzels via een weekpakket dat
   `Tools/PackBuilder` maakt; de beheerder bekijkt het vooraf op
   `/admin/week/<maandag>?key=…`. De app haalt nog niets van de server op behalve de
   ranglijst: dezelfde datum geeft toch dezelfde puzzel. Het automatisch maken op zondag
   (een geplande taak op de Mac of in CI) is nog niet ingericht.
6. **Reeks**: een dag telt als je minstens één puzzel van die dag oplost.
7. **Blocks: slepen, met tikken als reserve** (aangepast 23 november op verzoek). Eén
   sleepgebaar over veld en bak, het blok zweeft boven de vinger; werkt op iOS en Android.
8. **Poppins en Inter** (aangepast 23 november): de bestanden uit `docs/brand/` staan in
   de pakketbronnen en op de website.
9. **Eén Cloudflare Worker voor pibbles.app**: website, API (`/api/...`) en ranglijst
   in D1. Niet uitgerold: uitrollen naar het echte domein laat ik aan de eigenaar.
10. **Geen advertenties en geen aankoop in deze ronde**; het onderzoek daarnaar staat in
    `docs/verdienmodel.md` (aparte sessie).
11. **App-icoon en logo: het icoon dat de eigenaar stuurde** (`docs/brand/`); de hoeken
    zijn door mij met paars opgevuld. De overige iconen en het landschap zijn vormen in
    code, tot er echt ontwerp is (`docs/beeldmateriaal.md`).
12. **Links: een lijn mag zichzelf niet raken** (geen 2×2-blok van één kleur). Zo is de
    oplossing uniek; een volle maar "kronkelende" lijn telt niet als oplossing.
13. **Ranglijstnaam standaard "Player"/"Speler"**; aanpasbaar op het tabblad Ranglijst.
    Uitslagen die niet verstuurd konden worden, gaan later alsnog (alleen vandaag/gisteren
    telt voor de server).
14. **Hint = één goed stuk erbij** (Blocks: een blok op een goede plek; Stars: een ster;
    Links: een hele lijn; de rest: één vak). Elke hint kost 30 s in de ranglijst.
15. **Kleuren in donkere modus** volgen het stijlbord (donkere kolom). Kraam Numbers en
    Signs zijn blauw, zoals de Numbers-tegel op het stijlbord.
16. **Gepusht en de website uitgerold op verzoek van de eigenaar** (23 november); de
    winkels blijven bij hem.
17. **Regels alleen de eerste keer per puzzelsoort**; daarna via de knop Regels. De klok
    loopt pas als de regels dicht zijn en staat stil zolang ze open zijn.
18. **Een begonnen puzzel wordt bewaard** (bord, hints en tijd per soort en dag). Weggaan of
    de app op de achtergrond zetten pauzeert de klok; terugkomen gaat verder.
19. **Stars: dubbeltik is een ster, enkel tikken of slepen zet een stip** (op verzoek).
20. **Eén beginscherm Vandaag, geen tab Markt** (23 november, met de eigenaar). Het scherm houdt
    het panorama en de kraamkaarten uit de markt; in elke kaart staan de puzzels van vandaag
    met hun stand (Speel, Verder, tijd). De kaart "Puzzel van vandaag" is weg: de puzzel om
    mee verder te gaan (begonnen, anders de eerste open) krijgt een rand en een gevulde knop.
    "Week ›" opent de kraam met weekoverzicht en regels. Puzzeltegels krijgen hier de kleur
    van hun kraam. Reeks en jokers blijven één geheel voor de hele app.
21. **Eerste testversies 0.1 (1)** (23 november, op verzoek van de eigenaar).
    - App Store Connect: app "Pibbles", bundle-ID `app.pibbles`, SKU `pibbles`, hoofdtaal
      Engels (VS); Nederlands komt als vertaling. Upload naar TestFlight via Xcode (Apple-account
      in Xcode → Settings → Accounts).
    - Google Play: app "Pibbles", pakket `app.pibbles`, Game, kosteloos (past bij het
      verdienmodel: gratis met advertenties of aankoop), Engels (VS). Interne test met de
      testerslijst "Pibbles". Uploadsleutel `~/.android-keys/pibbles-upload.jks`, wachtwoorden
      in `~/.gradle/gradle.properties` (zoals Hoeveelishet). Bewaar die sleutel: zonder kan er
      geen update meer naar Google Play.
    - Persoonlijk Play-account: openbaar publiceren vraagt eerst een gesloten test van 14 dagen
      met minstens 12 testers.
22. **Na het oplossen: uitslag met penseelcirkel en ranglijst** (23 november, met de eigenaar).
    De penseelring uit het logo schildert zich (masker dat met de klok mee groeit vanaf
    linksonder), met je plaats van vandaag erin; daaronder tijd, hints, reeks en de top 4
    (of top 3 plus jouw rij). Offline staat je tijd in de ring. Knoppen: "Hele ranglijst"
    (opent die puzzel op het tabblad Ranglijst) en "Volgende: …". "Bekijk bord" sluit de
    uitslag; een balk opent hem weer. Archiefdagen hebben geen ranglijst.
23. **Beveiliging van de ranglijst** (24 november, op verzoek van de eigenaar).
    - Top, totaal en eigen plaats komen uit één batch: geen "plaats 2 van 1" meer.
    - Snelste geloofwaardige tijd per puzzel: zetten × een snelle hand (Blocks 0,6 s per stuk,
      Duo 0,15 s per leeg vak, Pixels 0,1 s per zwart vak, Signs en Sums 0,25 s per vak,
      Stars 0,3 s per rij, Links 0,05 s per vak), minstens 3 s. Ruim gekozen: het houdt
      scripts tegen, geen snelle spelers. Werkt alleen als het weekpakket op de server staat.
    - Hooguit 20 uitslagen of naamwijzigingen per IP-adres per minuut, geteld in D1. De
      rate-limit-binding van Cloudflare hield in een test 60 snelle verzoeken niet tegen
      (benadering per locatie), daarom een eigen teller.
    - Grove namen worden "Player"; moderatiepagina `/admin/scores/<datum>` om een naam te
      verbergen of een uitslag te verwijderen.
    - Weekpakketten moeten elke week op de server: zonder pakket wordt geen antwoord
      nagerekend. Ontdekt op 24 november: er stond nog geen enkel pakket.
24. **Feedback van Nelleke** (25 november, op verzoek van de eigenaar).
    - Signs: de tekens tussen de vakken zijn dikke getekende pijlpunten die naar het kleinere
      getal wijzen, met meer ruimte tussen de vakken. De dunne < > ∧ ∨ las ze steeds verkeerd.
    - Sums: in een blok staat elk getal hooguit één keer, zoals in killer sudoku. Meteen
      ingevoerd, ook voor deze week (er zijn twee spelers): alle Sums-puzzels zijn veranderd
      (dinsdag 24 november toevallig niet). De weekpakketten van 23 en 30 november op de server
      zijn vervangen; de server keurt een blok met een dubbel getal af. Een toestel met een
      oude versie krijgt een ander Sums-bord dan de server en zijn uitslag wordt afgekeurd.
25. **Kleinere borden: een tussendoortje** (25 november, met de eigenaar, na feedback dat de
    borden later in de week te groot, te moeilijk en te lang werden).
    - Elk bord groeit hooguit twee keer in de week en blijft klein: Patterns 5, 5, 6, 6, 6, 6, 6
      (was tot 10), Stars en Links 5, 5, 6, 6, 6, 7, 7 (was tot 8), Logic 6, 6, 8, 8, 8, 8, 8
      (was tot 10), Blocks hooguit 6×6 (zaterdag 7 stukken, zondag 8). Signs en Sums blijven.
    - Links op vrijdag en zondag minder kleuren (4–5 en 5–6), zodat die dagen lastiger blijven
      dan de dag ervoor zonder groter bord.
    - De puzzels tot en met woensdag 25 november zijn gelijk gebleven; vanaf donderdag 26
      november zijn Patterns, Stars, Links, Logic (za/zo) en Blocks (za/zo) anders. De
      weekpakketten van 23 en 30 november op de server zijn vervangen. Het prototype en de
      vingerafdrukken in de tests zijn bijgewerkt.
26. **Editie 2: beredeneerbaar, makkelijker, hint met uitleg, stap terug** (26 november, na
    feedback van de eigenaar: "donderdag is zondagniveau", "puzzels moeten logisch op te lossen
    zijn", "een hint moet de volgende te beredeneren zet zijn met uitleg", "reset en één stap
    terug").
    - Elke soort heeft een redeneerder in Core (`LogicReasoner`, `PatternsReasoner`,
      `NumbersReasoner`, `SumsReasoner`, `StarsReasoner`, `LinksReasoner`, `BlocksReasoner`). Die
      geeft vanaf het bord zoals het is de volgende zet (`HintStep`) met de reden in het Engels
      en Nederlands en een niveau: 1 direct te zien, 2 één stap verder kijken, 3 het zwaarste.
    - De generator gebruikt dezelfde redeneerder: een puzzel komt er alleen door als hij stap
      voor stap op te lossen is binnen het niveau van de weekdag (`docs/puzzels.md`). Maandag
      en dinsdag alleen niveau 1; het weekend hooguit niveau 2 met een enkele keer 3.
    - **Editie** (`PuzzleEdition`): dagen tot en met 25 november 2026 houden de oude generator
      (editie 1), zodat archief en oude weekpakketten kloppen. Vanaf donderdag 26 november
      geldt editie 2. De eigenaar wilde de dag zelf al meenemen om te oefenen; een toestel met
      build 2 krijgt die dag andere puzzels dan de server en zijn uitslag wordt afgekeurd.
      Een opgeslagen spel van editie 1 op die dag wordt niet over de nieuwe puzzel gelegd
      (`SavedGame.key`).
    - Duo is de hele week 6×6 (de eigenaar: "8 was te groot, hou de hele week maar op 6").
    - Hint: vult de zet in, markeert de vakken (mosterd rand) en de reden (mosterd vlak) en
      toont de uitleg op de plek van de knoppen tot de volgende zet. Een fout op het bord
      wordt eerst hersteld, met de reden waarom het niet kan: de regel die breekt, of waar het
      verderop vastloopt als je de redeneerder vanaf die fout volgt. "Klopt niet, moet X zijn"
      zonder reden vond de eigenaar niet genoeg.
    - Onder elk bord: Opnieuw, Stap terug, Hint, met tekst erbij. Opnieuw is zelf ook terug te
      draaien. Stap terug bewaart tot 200 standen per puzzel, niet over een herstart heen.
    - Blocks, editie 2, volgt het prototype niet meer: `prototype/logic.js` blijft gelijk aan
      editie 1 (de tests met prototypewaarden bewaken dat), editie 2 bestaat alleen in Swift.
    - De vijf andere soorten dan Duo en Pixels zijn door deelagenten in eigen werkmappen
      gebouwd en daarna samengevoegd; de Kotlin-tests draaien op het geheel.
27. **Editie 3: nog makkelijker, borden groeien hooguit één keer** (28 november, voorstel
    goedgekeurd door de eigenaar; gaat in op zondag 29 november, zodat de puzzels en de
    ranglijst van zaterdag blijven staan).
    - Aanleiding: "de moeilijkheid moet omlaag, maandag en dinsdag makkelijker en zaterdag en
      zondag dus ook; de velden hoeven vrijwel niet te groeien, hooguit één keer, op Links na".
    - Maten: Blocks, Stars en Pixels 5, 5, 5, 6, 6, 6, 6; Signs en Sums 4, 4, 4, 5, 5, 5, 5;
      Duo 6; Links blijft 5, 5, 6, 6, 6, 7, 7. Blocks heeft 4, 4, 5, 5, 6, 6, 7 blokken.
    - Stappen boven niveau 1 per weekdag: zie de tabel in `docs/puzzels.md`. Niveau 3 komt
      niet meer voor. Maandag en dinsdag krijgen extra hulp: Duo 12 en 9 extra gegeven vakken,
      Signs meer getallen en tekens (elke dag minstens één getal), Sums meer blokken van één
      vak, Links meer kleuren.
    - Techniek: dezelfde generators en redeneerders als editie 2; elke instellingentabel
      heeft de waarden van editie 2 op plek 0…6 en die van editie 3 op 7…13 (`setting`).
      Editie 2 geeft daardoor nog precies dezelfde puzzels (26–28 november).
    - Blocks op zondag kost in het slechtste geval ongeveer 250 ms om te maken op de Mac.
28. **Terug naar vier puzzels: Duo, Pixels, Stars en Links** (29 december, besluit van de eigenaar op
    het voorstel in `docs/voorstel-vier-puzzels.md`).
    - Aanleiding: twee testers vonden Pibbles niet makkelijk genoeg om dagelijks te doen; op de vraag
      waar ze afhaakten was het antwoord "te moeilijk".
    - Blocks, Signs en Sums staan in `PuzzleKind.archived`: de app toont ze niet meer, de code, de
      tests, de weekpakketten en de server blijven. Terughalen is één regel.
    - Duo, bediening (de eigenaar: "LinkedIn voelt natuurlijker"): vaste vakken op een getinte tegel,
      een fout wordt pas rood na 0,7 seconde rust, en de regels zeggen hoe je tikt. Zonder de eigenaar
      gekozen en een gok: LinkedIns spel is niet bekeken. Terug te draaien in `LogicBoardView.swift`.
    - De moeilijkheid zelf is hiermee niet veranderd: de vier puzzels zijn even zwaar als voorheen.
    - Nog open: editie 4 met richttijden (15 seconden op maandag tot een minuut op zondag) en een
      beginscherm met vier tegels.
29. **Pibbles op de iPad** (2 januari 2027, op verzoek van de eigenaar).
    - Eén app voor iPhone en iPad (`TARGETED_DEVICE_FAMILY` 1,2). De iPad draait alle kanten op en
      kan het scherm delen; de iPhone blijft staand.
    - Spelen: vanaf 600 punten breed wordt het bord hooguit 640 in plaats van 460 breed en staat het
      in het midden; de getallen van Pixels groeien mee. Dit geldt ook op een Android-tablet.
    - Vandaag: de kramen naast elkaar als er ruimte is. Alle pagina's blijven leesbaar smal
      (`pageWidth`, alleen iOS).
    - Na de eerste uitgave in de App Store is de iPad niet meer weg te halen: Apple staat niet toe
      dat een update een ondersteund toestel laat vallen.
