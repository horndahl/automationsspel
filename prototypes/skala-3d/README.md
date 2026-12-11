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
| `testa.cmd` | kör testerna av spelreglerna utan fönster (742 stycken) |
| `modeller.cmd` | genererar om modellerna i `models/` från `blender/make_models.py` |

Spelet sparas automatiskt var tionde sekund och när fönstret stängs. Filen heter `skala3d.sav` och ligger i Godots användarmapp. **Huvudmenyn** (Esc, eller *Meny* i menyraden) visas när spelet startar och har *Nytt spel*, *Ladda spel*, *Spara spel*, *Inställningar*, *Spela tillsammans*, *Hjälp* och *Avsluta*. Spelet står still medan den är framme. Sparade spel är kopior med namn i mappen `sparade` bredvid `skala3d.sav`. *Nytt spel* och *Ladda spel* lägger först undan spelet som är igång som `Auto <datum>`, så inget skrivs över.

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
   - byta vara på en inport: klicka på porten och välj varan i panelen till höger (där går den också att göra om till utport),
   - försegla igen. Förhandsvisningen visar ny takt, kostnad per kopia och portar som flyttas. *Uppdatera alla* skickar en våg över kopiorna, och *Förgrena* gör en ny modul.
7. **Insyn:** peka på en container och tryck **I**. Då syns originalet arbeta inne i en glaslåda.

**Ryggsäcken** öppnas med **Q** (eller *Öppna* under ryggsäcken). Där syns allt du bär med en bild av varje vara, och hovrar du över en vara står det vad den används till.

**Förädla för hand:** i ryggsäcksfönstret finns en rad för varje vara du kan göra för hand, med knapparna *+5* och *Allt*, och *×* som avbryter och tömmer kön för den varan. Inget material går förlorat vid ett avbrott, eftersom råvaran dras först när en omgång är klar. Från början är det plåt och tråd. Fler rader kommer när maskinen eller receptet låses upp: wafer, stål, grafit, kolfiber, folie och alla komponenter upp till sondmodulen. Det tar lika lång tid som i en maskin och räknas inte till beställningarna. Knapparna *Pressa plåt* och *Dra tråd* finns kvar under ryggsäcken.

**Lager och ryggsäck är skilda saker.** Ryggsäcken rymmer **200 av varje vara**. När den är full av en vara går det inte att bryta, hugga, ta ur lager eller ta emot mer av den från bänkens Förråd (bandet dit stannar). Det som redan låg över taket i en äldre sparning ligger kvar. Du förädlar för hand ur ryggsäcken. Byggen och köp betalas ur ryggsäcken först, sedan ur lager inom räckhåll och ur flaket om du sitter i lastbilen. Forskningen dras ur ryggsäcken och ur alla lager, var de än står. Det som når **lastkajen** är sålt: det räknas som levererat men hamnar inte i ryggsäcken. Vill du ha motorer att forska för leder du en del av dem till ett lager med en delare och hämtar dem där. Verktyget **Lager** (6 plåt) ställer ut en låda i världen med **20 platser**. På varje plats ligger en bunt om högst 20 av samma vara, så ett lager rymmer 400 av en sort men bara 20 sorter:

- Band och lärlingar lämnar varor i lagret. De stannar där, de hamnar inte i ryggsäcken. Ett fullt lager stoppar bandet.
- Klicka på lagret (verktyget *Välj*) för att öppna det. Panelen visar de tjugo platserna med en bunt på varje, och ryggsäcken under. Ett klick på en bunt tar den, ett klick på en vara i ryggsäcken lägger i en bunt om 20. *Ta allt* och *Lägg i allt* flyttar allt som får plats. Du måste stå inom räckhåll för att flytta något.
- En ny sort behöver en tom plats. Är alla platser upptagna tar lagret bara emot varor som fyller på en påbörjad bunt.
- Lagret har en framsida (pilen när du ställer ut det, **R** vrider). Leder ett band rakt bort från framsidan lämnar lagret ut sina varor på det, sorterna i tur och ordning. Så blir ett lager en buffert mitt i en linje, eller platsen där lärlingarnas kristall kommer in på bandet.
- River du lagret hamnar innehållet i ryggsäcken.

**Ångra rivning:** **Ctrl+Z** ställer tillbaka det du rev senast. Ett högerdrag räknas som en rivning, så hela draget kommer tillbaka. Tryck igen för rivningen före den. Du måste stå inom räckhåll, och det som låg på banden kommer inte tillbaka.

**Biblioteket** i panelen till höger visar varje modul med bilder av vad den ger, vad den drar och vad den kostar. Knappen *Dölj* fäller ihop det, *Visa* fäller ut det.

Beställningarna 1–6 leder fram till sondmodulen. Efter det räknas rekord: bästa takt, minsta yta och lägsta kostnad.

### Recept och skyltar

- **Receptboken** öppnas med **K**. Välj en vara till vänster, så visas hela kedjan ner till råvarorna som ett träd: vad som krävs, i vilken maskin och hur lång tid det tar. Under trädet står råvarorna per styck, ritningar (alternativa recept) och vad varan används till. Det som inte är upplåst än är nedtonat.
- **Skylten ovanför en montering** visar receptet med bilder: vad som går in och vad som kommer ut. Smältverket har samma skylt, och pressar, dragverk och ugnar får en när de gör något annat än det vanliga.
- **När en montering är vald** visar panelen till höger receptet med bilder, takten per minut och en knapp till receptboken. Receptlistan visar insatsvarorna i klartext.
- **Verktygsraden** längst ner har en bild på varje verktyg.

### Större karta, malm som tar slut

- Världen är 640 × 528 rutor, sexton gånger den förra ytan, så att det lönar sig att köra. I de nya markerna finns skog, blomsterängar och 54 nya fält som blir större och rikare ju längre bort de ligger. Den sträcker sig västerut, norrut och söderut från garaget. Lastkajen ligger kvar vid östra kanten, och det som redan var byggt står kvar.
- **Malmen tar slut.** Varje ruta har en mängd. Fälten nära garaget har ungefär 150 per ruta, mellanfälten 400 och de stora fälten långt i väster 700–900.
- En borr tömmer de fyra rutorna under sig och stannar när de är slut. Granskaren visar hur mycket som finns kvar och ungefär hur länge det räcker. Stenarna försvinner när rutan är tom.
- **Dygnet** går runt på 12 minuter: soluppgång, dag, varm skymning och en blå natt med måne och stjärnor. På natten tänds lyktstolparna, bilens strålkastare och en pannlampa. Det är bara stämning: reglerna och solpanelerna märker inget. Stäng av det under **Meny → Inställningar** om du vill ha dag hela tiden.
- **Malmen** syns i stenen: blanka järnklumpar, kopparklumpar med grön ärg, blå kiselskärvor, blanka kolstycken och violetta kristallklungor. Stenen krymper när rutan töms.
- **Skogen** har granar av två slag, tallar, björkar, breda lövträd och torrfuror, och på marken bärbuskar, stubbar med flugsvamp och timmertravar. Stammarna har fårad bark, kronorna består av många små lövklungor och granarna av taggiga grenkransar. Sten och berg har kornig yta.
- **Hugga träd:** håll vänster musknapp på ett träd. Ett litet träd tar 4 hugg och ger 3 ved, ett stort 8 hugg och 8 ved. Trädet lämnar en stubbe och växer upp igen efter ett dygn (12 minuter), om du inte har byggt på rutan.
- **Berg och sjöar** finns i de nya markerna. Där går det inte att bygga, gå eller köra, så du får bygga och köra runt dem. Den gamla världen och marken runt varje malmfält är alltid fri, och alla fält går att nå med bil.
- **Kartan** öppnas med **M**. Den visar hela världen: fälten, skogen, bergen, sjöarna, det du har byggt och var du står. **Zooma in** visar trakten runt dig, **Hela världen** går tillbaka.

### Forskning

Forskningen öppnas med **F** när du har förseglat din första container. Den är ett träd som växer nedåt från förseglingen. Där låser du upp nya byggnader, farkoster, recept och uppgraderingar. Det som ligger längre ner kräver det ovanför. Ett projekt forskas i taget. Pågår något kan du ställa fler i **kö** (*Lägg i kö*), även sådant som bygger på något som redan står i kön, och de tar vid i tur och ordning. *Forska nu i stället* ställer det som pågår först i kön. Knappen i menyraden visar vad som forskas, hur långt det har kommit, om det väntar på varor och hur många som står i kö.

Klicka på ett projekt för att se vad det ger och vad det kostar, och tryck *Forska*. Ett projekt är aktivt i taget, och varorna dras ur ryggsäcken medan det pågår. Avbryter du eller byter projekt kommer varorna tillbaka.

Beställningarna 1–3 låser fortfarande upp borren, monteringen, delaren och förseglingen. Efter det ger beställningarna varor, och allt nytt kommer ur forskningen.

| Gren | Projekt (uppifrån och ner) | Ger |
| --- | --- | --- |
| Band | Snabbband I → Snabbband II | banden går 150/min, sedan 240/min |
| Logistik | Bandbro → Lager → Sorterare | tre byggnader |
| Utvinning | Borr II → Borr III → Sparsam borrning | 45/min, 60/min, var tredje malm kostar inget av fältet |
| Utvinning | Borr II → Handverktyg → Stövlar och kikare | dubbelt så fort för hand, sedan fortare gång och längre räckhåll |
| Elektronik | Ugn → Sensor → Servo → Sondmodul | ugnen med kretskort och ramar, sedan ett recept per steg |
| Stål | Smältverk → Kolkraftverk | smältverket (kräver att du har hittat kol), sedan kraftverket |
| Stål | Smältverk → Tryckkärl → Motor av stål → Tråd av folie | ett recept eller en ritning per steg |
| Farkoster | Bilen → Starkare motor | bilen går att bygga, sedan 22 rutor i sekunden i stället för 16 |
| Robotar | Lärling → Snabbare lärlingar → Bärsele | lärlingen går att bygga, sedan dubbla farten, sedan bär den 20 i taget |
| Optik | Slipverk → Solpanel → Laser → Navigator | slipverket (kräver att du har hittat kristall), solpanelen, sedan ett recept per steg |
| Skala | Större ram I → Större ram II | ramen kan bli 12 × 9, sedan 14 × 10 |
| Skala | Större ram I → Två fria kopior | två containrar utan kostnad |
| Bilen | Starkare motor → Lastbilen → Bäraren | ett flak på bilen för 8 buntar, sedan en lastrobot som kör rutten åt dig |
| Skala | Större ram II → Hallen | en fabrik av containrar, ram upp till 30 × 24 |
| Robotar | Lärling → Ritningsstämpeln | mallar av världen som lärlingarna bygger |

En sparning från före trädet behåller det som redan var upplåst, och bil, lager och kolkraftverk om de redan var byggda.

Snabbare band ändrar inte de containrar som redan står ute. Deras takt mättes när de förseglades, så försegla om originalet för att de ska dra nytta av de nya banden.

### Hallen: en fabrik av containrar

En container är en fabrik av maskiner. **Hallen** är nästa nivå: en fabrik av containrar. Den låses upp med forskningsprojektet Hallen (60 motorer, 30 kretskort, efter Större ram II).

1. Gå in på ritbordet (Tab) och tryck **Ny hall**. Ramen är 20 × 16 från början och kan bli 30 × 24.
2. Verktygsraden har band, delare, sorterare, bandbro och dina förseglade containrar, men inga maskiner. Ställ containrar i ramen. De kostar ingenting på ritbordet.
3. Dra band mellan containrarnas portar och hallens portar i den mörka kanten. Containrarna går medan du bygger, så du ser om de får det de behöver.
4. Försegla. Hallen hamnar i biblioteket med ett eget kort: vad den ger, vad den behöver och vad den kostar (summan av containrarna och banden).
5. Ställ ut den i världen som en container. Lådan är som alltid halva ramen, så en hall på 20 × 16 blir en byggnad på 10 × 8 rutor. Den drar el för alla maskiner i alla sina containrar.

- **Vågen går genom nivåerna.** Ändrar du en container och förseglar om den får varje hall som innehåller den en ny version, mäts om, och hallarna i världen uppgraderas mot mellanskillnaden. Fungerar hallen inte med den nya containern (den får inte plats, eller portarna har flyttat så att inget kommer ut) står hallen kvar på sin gamla version, och du får ett besked.
- **Insyn (I)** i en hall visar containrarna och banden mellan dem.
- **Slutmonteringen** är hallens egen maskin (forskning under Hallen: 40 sondmoduler, 20 navigatorer). Den står bara i en hall, tar 4 × 4 rutor och sätter ihop en **månlandare** av 2 sondmoduler, 1 navigator och 4 ramar på 30 s. Sista beställningen, Månlandare 1/min i 3 min, går därför bara att klara med en hall. `spela.cmd -- --demo=landare --insyn` visar en.
- En hall kan inte stå i en hall. **Nytt utkast** ger ett vanligt ritbord för en container igen.

`spela.cmd -- --demo=hall` visar en hall med två motorcontainrar som matas från lager. Lägg till `--ritbord` för hallen på ritbordet eller `--insyn` för insynen.

### Lastbilen: ett flak på bilen

Lager och ryggsäck är skilda saker, och de stora fälten ligger långt bort. **Lastbilen** flyttar buntar mellan lager utan band. Den låses upp med forskningsprojektet Lastbilen (30 motorer, 20 stål, efter Starkare motor).

1. Bygg bilen som förut. Under ryggsäcken kommer knappen **Bygg flak** (40 plåt, 10 stål, 4 motorer). Bilen får ett släp med 8 platser, en bunt om 20 på varje. Släpet hänger i en dragkrok: det viker sig i svängarna, och åt fel håll när du backar.
2. Sätt dig i lastbilen (G) och kör fram till ett lager, inom 4 rutor. Panelen till höger visar flaket och lagret intill.
3. Ett klick på en bunt i lagret lastar den på flaket, och ett klick på en bunt på flaket lossar den i lagret. **Lasta på allt** och **Lossa allt** tar så mycket som får plats.
4. Står du inte vid ett lager går bunten på flaket till ryggsäcken i stället, och du kan lägga buntar ur ryggsäcken på flaket.

- Lasten syns som lådor på flaket, en per bunt, i varans färg.
- Lastbilen går lika fort som bilen.
- I nätspel har varje spelare sitt eget flak.

`spela.cmd -- --demo=lastbil` visar lastbilen vid ett lager med last på flaket.

### Bäraren: en lastrobot som kör din rutt

**Bäraren** gör lastbilens arbete åt dig. Du kör rutten en gång själv, och sedan kör bäraren den om och om igen. Den låses upp med forskningsprojektet Bäraren (40 motorer, 30 stål, efter Lastbilen).

1. Sätt dig i lastbilen (G). Överst i panelen finns knappen **Spela in en rutt åt en bärare**.
2. Kör till ett lager och lasta på, kör till ett annat och lossa. Varje gång du lastar eller lossar blir det ett stopp, och vägen du kör däremellan blir bärarens väg. Trycker du Klar långt från det första lagret (mer än 6 rutor) kör bäraren samma väg tillbaka, utan att stanna vid stoppen på hemvägen. Kör du själv tillbaka till det första lagret innan du trycker Klar går rutten runt, och bäraren följer din hemväg.
3. Tryck **Klar: bygg bärare** (30 plåt, 10 stål, 6 motorer). Bäraren ställs där rutten börjar och sätter igång.

- Bäraren bär 4 buntar om 20 och kör 7 rutor i sekunden. Du går 6 och bilen kör 16.
- Den lastar de sorter du lastade vid stoppet. Använde du **Lasta på allt** tar den allt som finns. Detsamma gäller när den lossar.
- Finns det inget att hämta väntar den vid lagret i stället för att köra tom. Är lagret fullt där den ska lossa väntar den där med lasten.
- Rivs ett lager på rutten står den kvar vid stoppet och säger det. Ställ ett lager på samma ruta eller spela in rutten på nytt.
- Klicka på en bärare med Välj för att se vad den gör och rutten utritad på marken. Därifrån kan du **spela in om rutten** (sätt dig i lastbilen först) eller **skrota** den. Skrotning ger tillbaka materialet, och lasten hamnar i ryggsäcken.
- Du kan ha högst 6 bärare. De kör rakt mellan vägpunkterna och krockar inte med något.

`spela.cmd -- --demo=barare` visar en bärare som kör motorer mellan två lager.

### Ritningsstämpeln: mallar av världen

Förseglingen gör en container av det som står på ritbordet. **Ritningsstämpeln** gör samma sak med världen utanför: borrar, band, delare, sorterare, bandbroar, stolpar, kraftverk, lager och containrar. Den låses upp med forskningsprojektet Ritningsstämpeln (40 motorer, 20 kretskort, efter Två fria kopior).

1. Tryck **Markera område** under Mallar i panelen till höger, håll vänster musknapp och dra över det du vill spara. Släpp. Det som står helt inom området blir en mall, och stämpeln hamnar i handen.
2. Klicka där mallen ska stå. Spökbilden är grön när allt får plats, blå när en del får plats och röd när inget gör det. Varje del som får plats blir en **byggplats**. Borrar behöver malm under sig. Stämplingen kostar ingenting.
3. **Lediga lärlingar** (de utan syssla) bygger byggplatserna. Lärlingen hämtar det delen kostar i lagren, går till platsen och bygger. Materialet får ligga i olika lager: plåten i ett och tråden i ett annat går bra, och då går lärlingen till båda. Ryggsäcken rörs inte.
4. Har lagren tillsammans inte materialet väntar lärlingen, och skylten säger det. Fyll på ett lager, så fortsätter den.

- Ett klick på en byggplats med verktyget *Välj* bygger den själv ur ryggsäcken. Högerklick tar bort den. *Ta bort alla* i panelen tömmer listan.
- En mall kan vara högst 24 rutor på en sida, och du kan ha 12 mallar.
- Mallen står åt samma håll som originalet. Den går inte att vrida än.

`spela.cmd -- --demo=mall` visar två lärlingar som bygger en stämplad borr med band ur två lager.

### Lärlingar

En lärling är en robot som upprepar en syssla du har visat den. Den forskas fram under Bilen i trädet (40 plåt, 10 motorer) och kostar sedan 10 plåt, 2 motorer och 10 tråd styck. Du kan ha högst tolv.

1. Välj verktyget **Lärling** (sist i verktygsraden) och klicka där den ska stå.
2. Välj den med ett klick (verktyget *Välj*) och tryck **Visa en syssla** i panelen till höger.
3. Gör arbetet själv: bryt malm, eller klicka på ett kolkraftverk för att fylla på det. Panelen visar stegen medan du gör dem.
4. Tryck **Klar**. Lärlingen går dit du stod och gör samma sak i samma ordning, om och om igen.

- Lärlingen bär det den bryter, 10 i taget. När den har fullt går den till närmaste lager som har plats och lastar av. Finns inget lager står den kvar med fullt i famnen, och skylten säger det.
- Ett kolkraftverk fyller lärlingen på med kol den själv har brutit och bär, inte ur ryggsäcken. Visa först kolbrytningen, sedan klicket på kraftverket.
- Det är lärlingarna som hämtar **kristall**, som inte går att borra. Se Optikgrenen nedan.
- Klickar du på ett lager medan du visar sysslan lastar lärlingen av just där i stället för i närmaste. Den går 4 rutor i sekunden och bryter 40 malm i minuten när den står vid malmen.
- Tar rutan slut letar den upp samma malm inom sex rutor. Finns ingen går den vidare till nästa steg.
- **Flera lärlingar kan dela en syssla** (*Gör som Syssla 1*). Visar du om sysslan ändras den för alla som delar den, på samma sätt som när du förseglar om en modul. *Egen syssla* tar en lärling ur den delade sysslan.
- *Skrota* ger kostnaden tillbaka.
- Projektet **Snabbare lärlingar** gör att de går och arbetar dubbelt så fort.
- Lärlingen är en liten rund robot med en skärm till ansikte. Den bär lasten i en kartong i famnen, med en etikett i varans färg, och lutar sig bakåt och hoppar lite i stegen. Ansiktet är glatt när den arbetar eller bär, lugnt när den väntar och ledset när den inte hittar malm, lager eller material. De fyra färgerna på detaljerna visar vilken lärling det är.
- `spela.cmd -- --demo=larling` visar tre lärlingar vid metallfältet.

### Optikgrenen

En nivå ovanpå stålet. Den börjar med **kristall**, som växer i små lila fyndigheter (den närmaste ligger strax söder om garaget). Kristall spricker under borren. Den bryts för hand eller av lärlingar.

1. Bryt en kristall för hand. Då öppnas **Slipverk** i forskningsträdet.
2. Projektet ger **slipverket** på ritbordet: 2 kristall blir en lins på 4 sekunder.
3. Ställ ett lager vid fyndigheten med framsidan mot ett band, och dra bandet till en container med ett slipverk. Lagret lämnar ut kristallen på bandet.
4. Visa en lärling sysslan: bryt kristall, tryck Klar. Den lastar av i lagret när den har fullt. Fler lärlingar på samma syssla ger mer kristall i minuten, och avståndet till lagret avgör hur mycket varje lärling hinner.

| Projekt | Ger |
| --- | --- |
| Slipverk (kräver att du har hittat kristall) | slipverket |
| Solpanel | solpanelen: 100 kW utan bränsle, kostar bland annat 8 linser |
| Laser | recept i monteringen: 1 lins + 1 kretskort + 1 stål |
| Navigator | recept i monteringen: 1 laser + 1 sensor + 1 tryckkärl |
| Bärsele (under Snabbare lärlingar) | lärlingarna bär 20 i taget |

Bergslaget har två nya beställningar efter tryckkärlen: 20 linser, och sedan navigator 4/min i 2 minuter.

`spela.cmd -- --demo=kristall` visar två lärlingar som bär kristall till ett lager, som lämnar ut den på ett band. Lägg till `--select=lager` för lagrets panel eller `--ritbord` för slipverket.

### Kolgrenen

Norr om garaget och långt i sydost finns **kol**, de svarta stenarna. Första gången du bryter kol öppnas grenen:

- **Smältverket** (2×2) gör stål av 2 metall och 1 kol, 15 stål/min.
- **Maskinerna är verb.** En tom press, ugn eller dragverk ställer om sig efter råvaran som kommer in. Dragverket drar kolfiber av kol, och ugnen bränner grafit av kol. En skylt på maskinen visar vad den gör när det inte är det vanliga.
- **Biblioteket (B)** är ett eget fönster med alla containrar, hallar och mallar som kort i ett rutnät, med flikar. Högerkolumnen visar bara en knapp dit och det du håller i handen.
- **Verktygsraden** visar priset som varuikoner med antal. Det du inte har råd med är rött, räknat på ryggsäcken och lager inom räckhåll. Håll pekaren över ett verktyg så står det vad det gör, vad det kostar och vad som fattas.
- **Strand.** Runt sjöarna ligger en remsa sand, blöt närmast vattnet, och skummet slår in i en smal rand. Strandlinjen är ojämn och följer inte rutorna (`strand.png`).
- **Menyraden** har en ikon framför varje knapp. **Borrarna** får på håll en list runt överkanten i lägets färg, som containrarna: grön arbetar, röd fullt ut, orange tomt fält, blinkande gul ingen el (`menyrad_ikoner.png`). Varje maskin i verktygsraden har en egen hjälptext som räknas fram ur dess recept.
- **Språk.** Spelet finns på engelska (förvalt) och svenska. Språket väljs under Meny → Inställningar och byts direkt. Koden står på engelska och varje text går genom `B.t("…")`; svenskan ligger i `scripts/sim/lang_sv.gd` (engelsk text → svensk). Ett språk till är en fil till och en rad i `B.LANGS`. Spelläget och sparfilerna innehåller ingen översatt text, så två spelare kan ha olika språk. `--lang=sv` eller `--lang=en` väljer språk för en körning utan att spara valet.
- **Ett fönster åt gången.** Det fönster du öppnar stänger de andra, så inget hamnar ovanpå något annat.
- **Läsliga skyltar.** Skyltarna i världen är lika stora på skärmen hur långt du än zoomar ut. På håll (från zoom 1,9) visas bara containrarnas namn; portskyltar, lagersiffror och lärlingarnas skyltar kommer tillbaka när du zoomar in. Den lärling eller bärare du har valt behåller sin skylt.
- **Ett utseende.** Alla knappar, fält och hjälprutor delar ett tema: svag ram på vanliga knappar, orange på det som är valt, röd på det som tar bort något. Varorna visas med sina ikoner i ryggsäcken, beställningarna och rutan för det du pekar på.
- **Status på håll.** När du zoomar ut (från zoom 1,9) får varje container en list runt taket i statusfärgen: grön arbetar, orange väntar på en vara, röd fullt ut, gul som blinkar ingen el. I närbild är det lampan på taket som visar samma sak.
- **Sliten mark.** Där du bygger blir marken packad jord, med ojämn kant ut i gräset: stråk längs banden och en plätt runt varje byggnad. Rutnätet syns tydligt bara när du håller ett byggverktyg.
- **Städad skärm.** Beställningsrutan visar vara, takt och mätare; *Visa uppdragstexten* fäller ut resten. Meddelanden tonar bort av sig själva och finns kvar i loggen (J). Raden under verktygen visar bara det som gäller verktyget du håller; alla tangenter står i hjälpen (H).
- **Odling.** Varje fällt träd ger ett skott. Det första öppnar forskningen *Odling*, som ger odlingsbädden (3×3) och plantskolan. Ett skott växer till ett savträd på 48 sekunder och ger 3 savbark. Klicka på bädden för att skörda och plantera; skott som blir över myllas ner. Skörden tär på jorden: under 50 % bördighet växer träden hälften så fort, och jorden bleknar. Pressen gör harts av bark, plantskolan gör 2 skott av 1 bark, så en del av skörden måste tillbaka. Visa en lärling bädden och ett lager, så hämtar den skott i lagren själv. Forskningen *Hartskort* ger kretskort av wafer och harts, utan koppar. Prova med `--demo=odling`.
- **Vätskor.** Forska fram Vätskor (efter Odling). Rör, tankar och pumpar som rör vid varandra delar på en vätska, och två olika vätskor går inte att koppla ihop. Vattenpumpen står vid en sjö. Extraktorn pressar råsav ur savbark, destillatorn gör biodrivmedel av saven och biokraftverket eldar det (360 kW). Vattenposten vattnar bäddar så att jorden återhämtar sig fortare. Alla delar ligger under verktyget Rör, där delen väljs i rutan. Prova med `--demo=vatskor`.
- **Fraktionering.** Forska fram Fraktionering (efter Vätskor). Fraktionatorn får ut tjärharts, biodrivmedel och näring ur råsav och vatten på en gång, men står när någon av de tre inte får plats. Överflödesventilen släpper fram det en tank inte rymmer, och spjälkaren gör om det: tjärharts till biodrivmedel eller fast harts, biodrivmedel till näring. Näring i vattenposten får träden att växa dubbelt så fort. Tomma rör märks för en vätska i rutan. Issmältaren gör vatten av is. Prova med `--demo=fraktion`.
- **Drivceller åt Frostviken.** Efter isen beställer Frostviken drivceller: först 30 stycken, sedan 6 i minuten i tre minuter. Tappverket fyller ett tryckkärl med 6 liter biodrivmedel. Prova med `--demo=drivcell`.
- **Lärlingar hugger träd.** Fäll ett träd medan lärlingen tittar, så blir det ett steg i sysslan. Den fäller det visade trädet och sedan närmaste som står kvar inom 12 rutor, och bär ved och skott till lagret. Träden växer upp igen efter ett dygn, så en dunge räcker inte hur länge som helst. Prova med `--demo=vedhuggare`.
- **Ihopkopplade lager.** Öppna ett lager och välj under *Ha i det här lagret* hur mycket det ska ha av en vara (Lägg till, −20, +20, ×). Lediga lärlingar bär dit det som fattas från andra lager inom 60 rutor. Ett lager utan önskemål för varan lämnar ifrån sig allt, ett lager med önskemål bara det som ligger över. Byggplatser går före. Längre sträckor är bärarens jobb. Kartan (M) visar överst summan av varje vara i alla lager; klicka på en vara så märks lagren som har den ut med vit ram och antalen skrivs ut. Prova med `--demo=lagernat`.
- **Lärlingsfönstret (L)** listar alla lärlingar: syssla, vad de gör just nu, vad de bär och hur långt bort de är. De som har problem står överst. *Visa* flyttar kameran till lärlingen och följer den, och lärlingen blir vald. Gå själv eller tryck Esc så kommer kameran tillbaka.
- **Lärlingar bygger ur biblioteket.** Tre vägar: knappen *Lärling bygger* på kortet, *Låt bygga ur biblioteket* när du har klickat på en lärling, eller Shift+klick med en container, borr, kraftkälla, lager, delare eller sorterare i handen. Det blir en byggplats, och en lärling utan syssla hämtar materialet i närmaste lager som har det. Peka på en byggplats för att se vad den kostar och vad som saknas i lagren.
- **Skyltarna över det som står still** går att växla mellan symbol, text och av med knappen under felraden.
- **Det som står still syns på håll.** En container som väntar på en vara, en borr eller container utan el, en borr på tomt fält och en bärare som inte hittar sitt lager får en skylt som är lika stor hur långt du än zoomar ut. Under beställningarna står samma sak i klartext ("Står still: 1 container väntar på koppar · 1 borr på tomt fält") med riktning och avstånd till det närmaste, och ett klick öppnar kartan där felen är utmärkta i rött och orange. En container som är full ut räknas inte. `spela.cmd -- --demo=fel` visar en fabrik med två fel.
- **Frostviken Drivmedel** är en tredje kund, som öppnar när bilen finns. Den vill ha **is**, och is finns bara på ett fält cirka 180 rutor norr om garaget, i snön bakom berg och sjö. Först 200 is, sedan 30/min i 3 minuter, räknat vid lastkajen. Den andra går bara med en linje som går av sig själv: borrar med egen el där uppe, och band eller bärare hem. `spela.cmd -- --demo=is` ställer dig vid fältet.
- **Bergslaget** är en andra kund. Dess beställningar står under Norrskens och löper bredvid dem:
  1. *Leverera 20 stål.* Smältverket forskas fram först.
  2. *Tryckkärl 6/min i 2 min.* Receptet tryckkärl (2 stål + 1 kolfiber) forskas fram först.
  - Ritningarna **Motor (stål)** (1 stål + 2 tråd) och **Tråd av folie** (pressen gör folie av koppar, dragverket drar 3 tråd av varje folie) ligger under Tryckkärl i forskningsträdet.
- Ritningarna är alternativ, inte uppgraderingar. Stålmotorn sparar koppar men kräver kol, och den behöver andra portar på modulen. Då får du välja mellan *Uppdatera alla* och *Förgrena*.

Designen bakom står i `coordination/projects/automationsspel/design/foradlingsstruktur.md`.

### Kontroller

| Tangent | Gör |
| --- | --- |
| W A S D / pilar | gå (i kamerans riktning) |
| vänster musknapp | bygga, välja, bryta malm (håll), fylla en lucka; dra för att lägga band |
| högerklick | riva (håll och dra för att riva flera), full återbetalning |
| Ctrl+Z | ställa tillbaka det du rev senast |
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
- Borren har dessutom en grön pil på taket och en grön lucka i väggen där malmen kommer ut. De syns alltid, också när du inte bygger.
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
- **Bilen:**
  - Knappen "Bygg bil" under ryggsäcken bygger en terrängbil av 30 plåt, 6 motorer och 20 tråd. Den ställs bredvid dig. Du kan ha en bil.
  - **G** kliver i och ur när du står intill bilen. Knappen under ryggsäcken gör samma sak.
  - I bilen är **W** gas, **A** och **D** ratt och **S** broms och back. Bilen svänger bara när den rullar. Toppfarten är 16 rutor per sekund framåt och 7 bakåt (till fots går du 6). Kameran backar lite så att du ser längre.
  - Du kan inte bryta eller bygga från bilen. Kliv ur först.
  - Bilen kör över band men stannar mot borrar, containrar, arbetsbänken och lastkajen.
  - Bilen syns som en orange ruta på kartan och följer med i sparningen.
- **El:**
  - El är ett krav från den första förseglingen: utan el står borrar och containrar i världen still. Före förseglingen går borrarna utan el. Maskinerna på arbetsbänken drar ingen el.
  - Tre nya verktyg i världen, upplåsta efter den första förseglingen:
    - **Vindsnurra** (2 plåt, 4 motorer, 10 tråd): 40 kW, går alltid.
    - **Vedpanna** (12 plåt, 6 tråd): 80 kW när den eldar. Finns från början, utan forskning. Klicka på den för att lägga i ved ur ryggsäcken, eller dra ett band med ved dit. Den rymmer 30 ved, och en ved räcker 10 sekunder vid full last. Ved får du genom att hugga träd.
    - **Kolkraftverk** (20 plåt, 10 stål, 4 motorer, 20 tråd): 240 kW när det eldar. Klicka på det för att lägga i kol ur ryggsäcken, eller dra ett band med kol dit. Det rymmer 20 kol. Ett kol räcker 5 sekunder vid full last och längre när lasten är liten. Det tar också ved (40 stycken, 2 sekunder per ved): har du inget kol i ryggsäcken lägger klicket i ved. Veden eldas före kolet. Det tänds bara när vinden inte räcker.
    - **Elstolpe** (4 tråd): för elen vidare.
  - Stolpar och kraftverk hänger ihop om det är högst 8 rutor mellan dem. Då dras en svart ledning.
  - En borr eller container får el om den står inom 3 rutor från en stolpe eller ett kraftverk. Då dras en kopparfärgad ledning till den. När du håller ett elverktyg visar en gul yta hur långt det når.
  - En borr vill ha 20 kW. En container vill ha 10 kW per maskin i den.
  - Räcker elen inte delas den lika: med 40 kW till 60 kW behov går alla i två tredjedelar av farten.
  - Ryggsäckspanelen visar hur mycket el som används och hur många borrar och containrar som står utan el. Peka på en borr, container, stolpe eller ett kraftverk för att se nätet.
- **Spela tillsammans (P eller knappen Tillsammans):**
  - Upp till fyra spelar i samma värld. Ryggsäcken, forskningen, handförädlingen och ritbordet är gemensamma. Var och en har sin egen gubbe och sin egen bil.
  - **Värd:** tryck Starta som värd. De andra går med i världen du spelar nu. Världen sparas hos värden, som vanligt. En kopia av sparningen från precis innan läggs i `skala3d.fore-natspel.sav` bredvid sparfilen.
  - **Gäst:** skriv adressen som värden ser i sin ruta och tryck Anslut. Ditt eget spel sparas först och väntar på dig tills du lämnar.
  - Det fungerar i samma nätverk. Över internet behöver ni ett gemensamt VPN-nätverk, eller port 3220 (UDP) öppnad i värdens router. Första gången frågar Windows om spelet får ta emot anslutningar.
  - Ni måste ha samma version av spelet. Annars nekas gästen med ett meddelande.
  - Bara värden kan pausa och ändra farten. Nytt spel går inte medan nätspelet är igång.
  - En gäst som kommer tillbaka med samma namn står där hen stod sist, med bilen kvar.
  - Raden överst på skärmen visar läget. Var 40:e steg jämför gästen en kontrollsumma med värden; skiljer den sig hämtas världen om, och raden säger hur många gånger det har hänt.
  - Inte provat: två olika datorer, fördröjning över ett riktigt nät, och mus och tangentbord i två fönster samtidigt. Det som är provat är två och tre fönster på samma dator som spelar efter ett manus.
  - För kontroll utan att röra sparningen: `spela.cmd -- --host --demo=golv` och `spela.cmd -- --join` i två fönster. `--host=lan` öppnar för hela nätverket, `--join=adress` ansluter till en annan dator, `--name=namn` sätter namnet, `--save=fil` använder en annan sparfil och `--netdemo` låter båda spela efter ett manus.
  - Så fungerar det: värden är klockan. Allt som ändrar världen är ett kommando (`Game.exec_cmd`) som alla kör på samma steg. Gubbarnas och bilarnas lägen skickas vid sidan av och påverkar inte reglerna.
- **In- och utgångar när du ställer ut något:**
  - En container visar alla sina portar på spökbilden: en blå ruta med pil in och skylten "Metall IN", en orange ruta med pil ut och skylten "Motor UT". Rutan ligger där bandet ska ligga.
  - Maskiner och borrar visar på samma sätt rutan där varorna kommer ut. Maskiner tar emot varor från alla sidor.
  - Markeringarna följer med när du vrider (R) och syns också bakom spökbilden.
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
  - **Egen musik:** lägg mp3- eller ogg-filer i mappen `music`. `main` spelas när inget annat passar och räcker ensam. Finns `ritbord` (eller `build`), `bil`, `skymning`, `natt` eller `problem` (elbrist) tonar musiken över till dem när läget byter, och `framgang` spelas en gång när en beställning blir klar. Filerna läses som de är när spelet startar, utan import.
  - **Meny → Inställningar** har reglage för Musik, Effekter och Miljö. Inställningarna sparas i `user://skala3d_ljud.cfg`.
  - Alla ljud syntetiseras av `tools/make_sounds.py`, och modellerna skapas av `blender/make_models.py` och `blender/models_v3.py`.

## Struktur

```
scripts/sim/balance.gd   speltal, recept, maskiner, beställningar (samma som webbversionen)
scripts/sim/grid.gd      rutnätssimulering, geometri, mätning vid försegling, bandböjar
scripts/sim/game.gd      spelets tillstånd: bänk, värld, gubbe, beställningar, försegling, våg, sparning
scripts/grid_view.gd     ritar ett rutnät i 3D (världen, bänkens insida och insyn i skala 0,5)
scripts/daylight.gd      dygnet: solens gång, himlens färger och natten
scripts/scenery.gd       gräs, buskar, träd, stenar, berg och vatten, byggda i bitar runt det kameran ser
scripts/main.gd          kamera, gubbe, inmatning, bänkens bord, insyn, ljud, sparning, självtest
scripts/hud.gd           verktygsrad, ryggsäck, beställning, bänk/ritbord, bibliotek, granskare, förhandsvisning
scripts/models.gd        modellregister
scripts/icons.gd         ikoner av modellerna (varor, verktyg) och receptskyltar
scripts/audio.gd         ljudbussar, effekter i världen, loopar för brum, band, miljö och musik, volym
scripts/demo.gd          demolägen och testfixturer
shaders/                 mark och rullband (raka och böjda, chevroner som rör sig)
blender/make_models.py   skapar alla modeller (.glb); models_v3.py, models_kol.py och models_v4.py körs sist i den
blender/models_bil.py    bilen (SKALA_SKIP=bil bygger bara den)
blender/models_el.py     elstolpe, vindsnurra och kolkraftverk (SKALA_SKIP=el bygger bara dem)
blender/models_v4.py     de detaljerade maskinerna och föremålen till världen (SKALA_SKIP=v4 bygger bara dem)
tools/make_sounds.py     syntetiserar ljuden (.wav) med Pythons standardbibliotek
tests/run_tests.gd       742 tester
```

Spelets argument skrivs efter `--`:

- `--demo[=golv|bank|bryt|ga|kol|stal|skar|bil|el]` startar ett demoläge (`bryt`: gubben bryter malm, `ga`: gubben går österut, `kol`: gubben bryter kol, `stal`: bänken med en stållinje, `skar`: gubben bryter på avstånd med malmskäraren, `bil`: gubben kör bilen, `el`: en fabrik med vindsnurra, kolkraftverk och stolpar).
- `--bag`, `--research`, `--map` och `--book[=vara]` öppnar ryggsäcken, forskningen, kartan eller receptboken direkt. `--select=montering` markerar första maskinen av den typen.
- `--new` startar ett nytt spel.
- `--selftest` spelar igenom brytning, bänken, borr, böjar, bandbro, försegling, insyn, ritbordet och vågen utan mus och skriver ut resultatet.
- `--tid=0..1` låser tiden på dygnet (0 soluppgång, 0.35 mitt på dagen, 0.7 solnedgång, 0.85 natt).
- `--glid=vx,vy` låter gubben glida så många rutor i sekunden (för att mäta hack under färd, t.ex. `--glid=-16,0`).
- `--shot=fil.png --frames=N` sparar en skärmbild och avslutar. Skriver också ut `PRESTANDA` (bilder/s, ritanrop, trianglar) och `BILDTID` (längsta bilden och hur många som tog över 20 ms).
- `--zoom=Z` och `--yaw=grader` sätter kamerans startläge. `--at=x,y` ställer gubben på en plats. `--car` ger honom en bil, `--car=in` sätter honom i den.
- `--ghost=copy|drill|pole|vind|kolkraft|maskintyp`, `--hover=x,y` och `--rot=0..3` håller ett verktyg över en ruta, för skärmbilder av spökbilden.
- `--load=fil` visar en kopia av en sparning utan att spara något.

## Kända begränsningar

- Mätloggen för speltestet (*Exportera logg* i webbversionen) finns inte än. Händelserna sparas i `log` i sparfilen.
- Förseglingen provkör modulen i tio simulerade minuter. Det tar någon sekund i GDScript, och spelet står still under tiden.
