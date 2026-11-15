# Skala 3D

Skala i Godot 4.7. Det är samma spel som webbversionen v0.2, men i en vinklad 3D-värld med modeller som ett Blender-skript skapar.

Spelets regel: **en färdig fabrik blir en maskin.** Det du bygger i arbetsbänken förseglas till en container som du ställer ut i världen. Förbättrar du originalet på ritbordet följer alla kopior med i en våg.

- Projekt: P-0031, uppgifterna T-0006 (motorprov) och T-0007 (hela spelet)
- Webbversionen finns i `../skala/`. Spelreglerna i `scripts/sim/` är en direkt port av den, och testerna gör samma kontroller.

![Världen](screenshots/demo-golv.png)

## Starta

| Fil | Gör |
| --- | --- |
| `spela.cmd` | startar spelet, eller fortsätter det sparade |
| `spela.cmd -- --new` | startar ett nytt spel. Det skriver över det sparade efter tio sekunder, precis som *Nytt spel*. |
| `spela.cmd -- --demo` | startar med en färdig fabrik: två Motorlinjer som ger 24 motorer/min (sparar inte) |
| `spela.cmd -- --demo=bank` | öppnar arbetsbänken med motorlinjen byggd (sparar inte) |
| `redigera.cmd` | öppnar projektet i Godot-editorn (F5 kör spelet) |
| `testa.cmd` | kör 77 tester av spelreglerna utan fönster |
| `modeller.cmd` | genererar om modellerna i `models/` från `blender/make_models.py` |

Spelet sparas automatiskt var tionde sekund och när fönstret stängs. Filen heter `skala3d.sav` och ligger i Godots användarmapp. *Nytt spel* i menyraden börjar om från början.

## Spela

1. **Bryt malm.** Gå med **WASD** till de grå stenarna (metall) och håll **vänster musknapp** på dem.
2. **Arbetsbänken.** Gå tillbaka till garaget och tryck **E** vid bänken. Klicka på metalluckan, så blir metallen plåt i pressen och hamnar i ryggsäcken.
3. **Borrar** låses upp efter 10 plåt. Ställ en borr på malm och dra band till bänkens luckor. De färgade pilarna på bänkens vänstra sida i garaget visar var banden ska in.
4. **Bygg inne i bänken:** dragverk, montering (välj recept i panelen), band, delare, sorterare och bandbroar. Det som når *Förråd* hamnar i ryggsäcken.
5. **Försegla** när 20 motorer är levererade. Allt på bänken blir en container, och den första är gratis. Ställ ut den i världen, mata den med borrar och dra motorerna till **lastkajen** i öster.
6. **Ritbordet** öppnas med **Tab** var som helst. Där kan du:
   - öppna en modul från biblioteket och bygga om den,
   - ändra ramen (B± och H±),
   - flytta portar med Inport och Utport på den mörka kanten,
   - försegla igen. Förhandsvisningen visar ny takt, kostnad per kopia och portar som flyttas. *Uppdatera alla* skickar en våg över kopiorna, och *Förgrena* gör en ny modul.
7. **Insyn:** peka på en container och tryck **I**. Då syns originalet arbeta inne i en glaslåda.

**Ryggsäcken** öppnas med **Q** (eller *Öppna* under ryggsäcken). Där syns allt du bär med en bild av varje vara, och hovrar du över en vara står det vad den används till.

**Förädla för hand:** knapparna *Pressa plåt* och *Dra tråd* (under ryggsäcken och i ryggsäcksfönstret, där *Allt* förädlar all malm) gör plåt och tråd av malm du har brutit, långsamt (2 s styck). Det räknas inte till beställningarna, men du kan aldrig fastna utan byggmaterial.

Beställningarna 1–6 leder fram till sondmodulen. Efter det räknas rekord: bästa takt, minsta yta och lägsta kostnad.

### Recept och skyltar

- **Receptboken** öppnas med **K**. Välj en vara till vänster, så visas hela kedjan ner till råvarorna som ett träd: vad som krävs, i vilken maskin och hur lång tid det tar. Under trädet står råvarorna per styck, ritningar (alternativa recept) och vad varan används till. Det som inte är upplåst än är nedtonat.
- **Skylten ovanför en montering** visar receptet med bilder: vad som går in och vad som kommer ut. Smältverket har samma skylt, och pressar, dragverk och ugnar får en när de gör något annat än det vanliga.
- **När en montering är vald** visar panelen till höger receptet med bilder, takten per minut och en knapp till receptboken. Receptlistan visar insatsvarorna i klartext.
- **Verktygsraden** längst ner har en bild på varje verktyg.

### Större karta, malm som tar slut

- Världen är 160 × 132 rutor, ungefär tio gånger den gamla ytan. Den sträcker sig västerut, norrut och söderut från garaget. Lastkajen ligger kvar vid östra kanten, och det som redan var byggt står kvar.
- **Malmen tar slut.** Varje ruta har en mängd. Fälten nära garaget har ungefär 150 per ruta, mellanfälten 400 och de stora fälten långt i väster 700–900.
- En borr tömmer de fyra rutorna under sig och stannar när de är slut. Granskaren visar hur mycket som finns kvar och ungefär hur länge det räcker. Stenarna försvinner när rutan är tom.
- **Kartan** öppnas med **M**. Den visar fälten, det du har byggt och var du står.

### Forskning

Forskningen öppnas med **F** när du har förseglat din första container. Ett projekt är aktivt i taget, och varorna dras ur ryggsäcken medan det pågår. Avbryter du projektet kommer varorna tillbaka.

| Spår | Projekt | Kostar | Ger |
| --- | --- | --- | --- |
| Logistik | Snabbband I | 40 motor | banden går 150/min |
| Logistik | Snabbband II | 80 motor, 40 stål | banden går 240/min |
| Logistik | Stövlar och kikare | 60 plåt, 40 tråd | du går fortare och når längre |
| Utvinning | Handverktyg | 40 plåt, 20 tråd | du bryter och förädlar för hand dubbelt så fort |
| Utvinning | Borr II | 30 motor | borrarna ger 45/min |
| Utvinning | Borr III | 60 motor, 40 stål | borrarna ger 60/min |
| Utvinning | Sparsam borrning | 60 stål | var tredje malm kostar inget av fältet |
| Skala | Större ram I | 50 motor, 100 plåt | ramen kan bli 12 × 9 |
| Skala | Större ram II | 100 motor, 60 stål | ramen kan bli 14 × 10 |
| Skala | Två fria kopior | 60 motor | två containrar utan kostnad |

Snabbare band ändrar inte de containrar som redan står ute. Deras takt mättes när de förseglades, så försegla om originalet för att de ska dra nytta av de nya banden.

### Kolgrenen

Norr om garaget och långt i sydost finns **kol**, de svarta stenarna. Första gången du bryter kol öppnas grenen:

- **Smältverket** (2×2) gör stål av 2 metall och 1 kol, 15 stål/min.
- **Maskinerna är verb.** En tom press, ugn eller dragverk ställer om sig efter råvaran som kommer in. Dragverket drar kolfiber av kol, och ugnen bränner grafit av kol. En skylt på maskinen visar vad den gör när det inte är det vanliga.
- **Bergslaget** är en andra kund. Dess beställningar står under Norrskens och löper bredvid dem:
  1. *Leverera 20 stål.* Det ger receptet tryckkärl (2 stål + 1 kolfiber) och ritningen **Motor (stål)**: 1 stål + 2 tråd i stället för 1 plåt + 3 tråd.
  2. *Tryckkärl 6/min i 2 min.* Det ger ritningen **Tråd av folie**: pressen gör folie av koppar, och dragverket drar 3 tråd av varje folie i stället för 2 av varje koppar.
- Ritningarna är alternativ, inte uppgraderingar. Stålmotorn sparar koppar men kräver kol, och den behöver andra portar på modulen. Då får du välja mellan *Uppdatera alla* och *Förgrena*.

Designen bakom står i `coordination/projects/automationsspel/design/foradlingsstruktur.md`.

### Kontroller

| Tangent | Gör |
| --- | --- |
| W A S D / pilar | gå (i kamerans riktning) |
| vänster musknapp | bygga, välja, bryta malm (håll), fylla en lucka; dra för att lägga band |
| högerklick | riva (håll och dra för att riva flera), full återbetalning |
| 1–9, 0 | välja verktyg |
| R / Shift+R | vrida det du bygger |
| **Z / X**, mittenknappen | vrida kameran; **N** ställer norr uppåt |
| Q | öppna eller stänga ryggsäcken |
| K | receptboken: vad leder till vad |
| F | forskning |
| M | karta |
| E | gå in i eller ut ur arbetsbänken |
| Tab | ritbordet (efter första förseglingen) |
| I | insyn i containern under muspekaren |
| Delete | riva det markerade |
| hjulet | zooma |
| mellanslag | pausa |
| H | hjälp |

**Riktningar:**
- När ett byggverktyg är valt visar gula pilar åt vilket håll varje band går.
- Gröna pilar visar var maskiner och borrar lämnar ut sina varor.
- Spöket har en stor pil åt det håll du har vridit det.
- Inne i bänken syns pilarna alltid.

**Böjar:** ett band som bara matas från sidan ritas som en böj, och varorna följer kurvan. Drar du ett band tvärs över en linje läggs en bandbro automatiskt.

## Grafik och ljud

- **Gubben:**
  - Han har ansikte, hjälm med kam, pannlampa, hörselkåpor och uppfällda glasögon, overall med fickor, blixtlås och reflexband, bälte med väskor och hammare, knäskydd, kängor och handskar.
  - Ryggsäcken har lock, sidofickor, liggunderlag, termos, spade och en antenn som svajar. Malmen han bär syns överst i ryggsäcken och får färg efter det han har mest av.
  - **Nära malmen** slår han med en hacka: bredbent ställning, kroppen vrids bakåt i uppsvinget och följer med i slaget. Stenen trycks ihop och skakar, det flyger flisor, gnistor och damm, och malmbiten flyger i en båge upp i ryggsäcken, som rycker till.
  - **På avstånd** (mer än två rutor) använder han en malmskärare. Strålen går från mynningen till malmen med glöd och gnistor vid träffen.
  - Stenarna krymper i takt med att rutan töms.
- **Grafik:**
  - Maskinerna har detaljer: pressen har pelare, hydraulcylinder, slangar och styrskåp, dragverket har motor med kylflänsar och en trådrulle med ekrar, ugnen har stålband, nitar, lucka och skorsten, monteringen har robotarm med gripklo, verktygslådor och signaltorn, och smältverket har degel med ribbor, fläkt och slaggkärl.
  - Borren har kryssstag, bränsletank, avgasrör, stege och varningsljus. Banden har rullar, kantskydd och bultar.
  - Containrarna har dörrar med låsstänger, hörnbeslag, stege, kylaggregat, kabel och en skärmpanel.
  - Arbetsbänken har verktygstavla, lådor, pall och verktygslåda. Lastkajen har takbalkar, lampor, rullbana och våg.
  - Det ryker ur ugnens och smältverkets skorstenar och ur borrens avgasrör när de arbetar.
  - I världen växer buskar, småträd och björkar, och det ligger stubbar och timmer. De göms när du bygger på rutan. Marken skiftar mellan torrt gräs, mossa och bar jord.
  - Vid garaget står lagerhyllor, pallar, lådor, tunnor och lyktstolpar. Från lastkajen går en väg med lyktstolpar till uppskjutningsplatsen, och längs östra kanten står ett staket. Vid lastkajen står en truck.
  - Varje vara har en egen modell: malmklumpar, kiselkristaller, plåtar, trådrullar, wafers, motorer, ramar, kretskort, sensorer, servon och sondmoduler.
  - Himlen har moln som driver, berg ligger vid horisonten och gräs och blommor vajar i vinden.
  - Borrar dammar, monteringen gnistrar, pressen ångar, ugnen glöder och containrarna släpper ut ånga när de arbetar.
  - Lastbilen vid lastkajen kör iväg efter var tjugonde leverans och kommer tillbaka.
  - Öster om lastkajen ligger Norrsken Rymdtekniks uppskjutningsplats. Raketen skjuts upp varje gång en beställning blir klar.
  - Där finns också en radarantenn och vindkraftverk.
  - Gubben har knän och armbågar. Han svajar med höfterna när han går, andas och ser sig omkring när han står still, och dammet yr om stegen. Hackslaget går i takt med brytningen: han lyfter långsamt och slår snabbt. När han bygger gör han en kort rörelse.
  - Ljuset använder ACES och indirekt ljus (SSIL), skuggorna är mjuka och kameran har en lätt tilt-shift-oskärpa.
- **Ljud:**
  - Effekterna har flera varianter. Brytning, byggen och uppgraderingar hörs från rätt håll i världen.
  - Fotstegen låter olika på gräs och på betong.
  - Maskinbrum och bandskrammel blir starkare ju mer som arbetar nära kameran.
  - Miljöljudet består av vind och fåglar, och bakgrundsmusiken är en lugn loop på 48 sekunder.
  - **Ljud** i menyraden har reglage för Musik, Effekter och Miljö. Inställningarna sparas i `user://skala3d_ljud.cfg`.
  - Alla ljud syntetiseras av `tools/make_sounds.py`, och modellerna skapas av `blender/make_models.py` och `blender/models_v3.py`.

## Struktur

```
scripts/sim/balance.gd   speltal, recept, maskiner, beställningar (samma som webbversionen)
scripts/sim/grid.gd      rutnätssimulering, geometri, mätning vid försegling, bandböjar
scripts/sim/game.gd      spelets tillstånd: bänk, värld, gubbe, beställningar, försegling, våg, sparning
scripts/grid_view.gd     ritar ett rutnät i 3D (världen, bänkens insida och insyn i skala 0,5)
scripts/main.gd          kamera, gubbe, inmatning, bänkens bord, insyn, ljud, sparning, självtest
scripts/hud.gd           verktygsrad, ryggsäck, beställning, bänk/ritbord, bibliotek, granskare, förhandsvisning
scripts/models.gd        modellregister
scripts/icons.gd         ikoner av modellerna (varor, verktyg) och receptskyltar
scripts/audio.gd         ljudbussar, effekter i världen, loopar för brum, band, miljö och musik, volym
scripts/demo.gd          demolägen och testfixturer
shaders/                 mark och rullband (raka och böjda, chevroner som rör sig)
blender/make_models.py   skapar alla modeller (.glb); models_v3.py, models_kol.py och models_v4.py körs sist i den
blender/models_v4.py     de detaljerade maskinerna och föremålen till världen (SKALA_SKIP=v4 bygger bara dem)
tools/make_sounds.py     syntetiserar ljuden (.wav) med Pythons standardbibliotek
tests/run_tests.gd       77 tester
```

Spelets argument skrivs efter `--`:

- `--demo[=golv|bank|bryt|ga|kol|stal|skar]` startar ett demoläge (`bryt`: gubben bryter malm, `ga`: gubben går österut, `kol`: gubben bryter kol, `stal`: bänken med en stållinje, `skar`: gubben bryter på avstånd med malmskäraren).
- `--bag`, `--research`, `--map` och `--book[=vara]` öppnar ryggsäcken, forskningen, kartan eller receptboken direkt. `--select=montering` markerar första maskinen av den typen.
- `--new` startar ett nytt spel.
- `--selftest` spelar igenom brytning, bänken, borr, böjar, bandbro, försegling, insyn, ritbordet och vågen utan mus och skriver ut resultatet.
- `--shot=fil.png --frames=N` sparar en skärmbild och avslutar.
- `--zoom=Z` och `--yaw=grader` sätter kamerans startläge. `--at=x,y` ställer gubben på en plats.
- `--load=fil` visar en kopia av en sparning utan att spara något.

## Kända begränsningar

- Mätloggen för speltestet (*Exportera logg* i webbversionen) finns inte än. Händelserna sparas i `log` i sparfilen.
- Förseglingen provkör modulen i tio simulerade minuter. Det tar någon sekund i GDScript, och spelet står still under tiden.
