# Från garaget till månen

Se [genomgången av spelglädje](SPELGLADJE.md) för de elva etapperna, jämförelsen av servorecept, rådgivaren och prioriteringar inför 1.0.

## Första halvtimmen

23 december 2026. Jag jämförde två skriptade vägar från ett nytt garage vid ×1. Tiderna mäter speltid. En ny spelare behöver också tid för att läsa, fundera och bygga om. Inga resurser, forskningsprojekt eller färdiga linjer lades till utifrån.

I den vanliga kampanjrutten kom lärlingsforskningen först efter 42 min 6 s. Det fanns tid att prova den långt tidigare medan motorerna samlades. Därför visar rådgivaren en frivillig väg till lärlingen. Rådet väntar tills spelaren har råd och kan avvara motorerna som behövs till vindkraft. Ingen tidsgräns styr förslaget.

| Speltid | Den alternativa vägen | Vad spelaren får syn på |
| --- | --- | --- |
| 1 min 3 s | Första ordern klar | Genvägen till borren finns kvar tidigt. |
| 5 min 50 s | 20 motorer klara, första linjen förseglas | Tidigare dolde forskningstipset nästa handling. Nu syns förseglingen först och den kostnadsfria kopian förklaras. |
| 10 min 37 s | Två motorer har nått lagret | Den första bekräftelsen kommer när en motor lämnar containern. En kö bakom en stängd utport räcker inte. |
| 12 min 40 s | Lärling färdigforskad | Rådgivarens genväg byts från forskning till placering när byggmaterialet finns. |
| 12 min 58 s | Lärlingen har lämnat metall två gånger | Tre metall per vända, i samma lager som i demonstrationen. |
| 14 min 11 s | Två linjer har fått ytterligare en press var | Kapaciteten ökar från 30 till 60 plåtar/min per kopia. Notisen väntar tills båda har bytt version. |
| 30 min | Fabriken har gått vidare efter sparning och laddning | 212 motorer i lager och 400 plåtar i lagret på lärlingens linje. |

Vid 14 min 11 s sparade och laddade provet fabriken och lät den arbeta ostört för att kontrollera att sysslan fortsatte. En spelare kan använda tiden till att koppla in kajen eller förbereda kretskort. I kontrollkörningen med oförändrad byggordning gick de tre första kampanjetapperna på exakt 50 912 simuleringssteg före och efter ändringarna.

Kör båda proven från spelmappen med Godot 4.7. Lägg till `--capture=<befintlig katalog>` efter `--` för att spara kontrollpunkter i en egen katalog.

```text
godot --headless --path . -s res://tests/first_shift.gd -- --timings
godot --headless --path . -s res://tests/campaign.gd -- --overlap --until=3 --timings
```

Nästa speltest med en ny spelare bör visa om spelaren själv upptäcker att den andra plåtlinjen kan använda samma ritning och hur skillnaden mellan kapacitet och verklig takt uppfattas.

## Från en linje till ett fabriksområde

23 december 2026. Två skriptade vägar från ett nytt garage till samma delmål efter utbyggnaden i väster. Båda använder ×1 och avslutar med 20 forskningsprojekt, 164 byggdelar och samma fem första beställningar avklarade. Spelaren bryter 205 enheter för hand i båda fallen.

| Händelse | Befintlig byggordning | Tidigt sammankopplade linjer |
| --- | ---: | ---: |
| Första förseglingen | 5:50 | 5:50 |
| Motorbeställningen klar | 32:00 | 31:57 |
| Kretskortsbeställningen klar | 37:26 | 34:59 |
| Kretskort och stål, etapp 3 | 42:25 | 38:06 |
| Utbyggnaden klar, etapp 4 | 58:06 | 51:55 |
| Gångsträcka i rutor | 3 800 | 4 220 |
| Handlingar | 459 | 466 |

Tiderna visar minuter och hela sekunder på spelklockan. Skillnaden blev 7 410 simuleringssteg, alltså 6 minuter och 10,5 sekunder. Den uttryckliga väntan minskade med ungefär 7 minuter och 14 sekunder. En del av tiden gick åt till att gå längre och bygga tidigare. Rådgivaren följdes med stickprov var tionde spelsekund. Testet mäter byggordningen. En ny spelare behöver också tid för val, läsning och ombyggnad.

1. Under motorordern fick ugnen och monteringen varsin fast plats. Ett band matade wafer direkt till monteringen och en separat inport fick tråd. Samma två linjer gjorde två omgångar à 80 kretskort. Efter andra omgången fick de egna lager så att wafer också kunde gå till sensorer.
2. En andra kopia av motorritningen vid rikare fält hjälpte till att fylla bufferten. Rådgivaren räknar vad som kan tas från flera lager och visar när det räcker att samla motorerna vid kajen.
3. Medan kajen tog emot motorer forskade fabriken fram smältverket och började göra stål. Den som bara vill fortsätta med nästa order kan låta rådet ligga.

![Kretskortslinjen får wafer från en annan container och tråd från ett lager](screenshots/produktionskedja.png)

Jag fortsatte kontrollen till och med sondmodulerna. Den sjätte beställningen blev klar vid 1:08:26. Väntan under den etappen ledde till [provet med mindre omgångar](#sondmoduler-i-mindre-omgångar).

Kör från spelmappen med Godot 4.7. Använd separata kataloger för de två provens kontrollpunkter. Med `--capture=<befintlig katalog>` och `--resume=2` återupptogs den andra körningen efter motorordern och nådde samma 62 313 steg.

```text
godot --headless --path . -s res://tests/campaign.gd -- --overlap --until=4 --timings
godot --headless --path . -s res://tests/campaign.gd -- --link-lines --until=4 --timings
```

## Sondmoduler i mindre omgångar

23 december 2026. Jag spelade två skriptade omgångar från ett nytt garage till månen på ×1. Båda använder samma byggordning fram till 51:55. Båda tillverkar 25 sondmoduler till sjätte beställningen med ordinarie kostnader, recept och leveranskrav. Väntan mäts när skriptet uttryckligen inväntar ett resultat. Tiden för mänskliga beslut och för att lära sig spelet ingår inte.

| Händelse | Hela satser | Mindre omgångar |
| --- | ---: | ---: |
| Sondmodul färdigforskad | 57:24 | 53:47 |
| Sjätte beställningen klar | 1:08:26 | 59:41 |
| Tid i etapp 5 | 16 min 31,5 s | 7 min 46,4 s |
| Varav väntan | 14 min 49,8 s | 5 min 27,3 s |
| Hallen färdigforskad | 1:41:03 | 57:49 |
| Tio plåtar på månen | 2:51:31 | 2:42:54 |
| Simuleringssteg vid provets slut | 205 936 | 195 581 |

Kontrollfabriken gjorde redan sensorer och servon samtidigt. Den väntade ändå på alla 35 sensorer före forskningen och alla 25 sondmoduler före första leveransen. Så här användes väntetiden i det andra provet.

1. De första 80 kretskorten räckte för att börja. Kortlinjen fyllde på under arbetet. En tredje arbetsplats gjorde ramar medan de två andra gjorde servon och sensorer.
2. De första 10 servona och 10 sensorerna gick till verkstaden. Spelaren bytte till Servopar på ritbordet och återanvände ramarnas plats för sondmoduler. Monteringen fick delar i tre omgångar för 6, 6 och 13 moduler.
3. Vid 55:50 kopplades lagret med sex moduler till kajen med ett band. Linjen fortsatte fylla på med 6/min. Leveranstakten höll hela nedräkningen. Under tiden blev Större ram II och Hallen klara.

![Delarna räcker till första minuten. Den fjärde rutan visar färdiga sondmoduler.](screenshots/sondminut.png)

Väntan i etapp 5 minskade med 63 procent. Den snabbare vägen krävde 11 extra byggdelar och 23 fler handlingar totalt. I båda omgångarna avslutades 29 projekt och spelaren bröt 226 enheter för hand. Den största återstående väntan i den nya omgången låg i optik och navigering, 31 min 28 s av 35 min 13 s.

Kör från spelmappen. Lägg till `--until=5` för att avsluta efter sondmodulerna. Med `--capture=<befintlig katalog>` sparas kontrollpunkter och råd var tionde spelsekund. Jag återupptog även den andra vägen med `--resume=4` från den första vägens fabrik. Sondetappen slutade vid samma 71 642 steg.

```text
godot --headless --path . -s res://tests/campaign.gd -- --link-lines --timings
godot --headless --path . -s res://tests/campaign.gd -- --probe-flow --timings
```

## Optik och navigering

23 december 2026. Två skriptade omgångar från ett nytt garage till månen med ordinarie recept och kostnader på ×1. Vägarna är identiska till 59:42 när sondordern är klar. Väntan är den tid skriptet står stilla för att invänta ett resultat. Att välja ritningar, fundera över placering och lära sig spelet tar också tid för en mänsklig spelare.

| Händelse | Hela satser efter sondordern | Parallell optik |
| --- | ---: | ---: |
| Navigator färdigforskad | 1:24:24 | 1:03:33 |
| Slutmontering färdigforskad | 1:32:20 | 1:15:17 |
| Tid i etapp 6 | 35 min 13 s | 17 min 18,7 s |
| Varav väntan | 31 min 28 s | 10 min 23,8 s |
| Tio plåtar på månen | 2:42:54 | 2:24:53 |
| Simuleringssteg vid provets slut | 195 581 | 173 963 |

1. Efter sondordern fick [laser och sensor](screenshots/optik.png) dela på de första kretskorten. Tio av varje gick till Uppfinnarverkstaden medan wafer, kort, linser och kolfiber fortsatte att produceras.
2. De första tolv uppsättningarna med laser, sensor och tryckkärl startade navigatorlinjen. Sexton till fylldes på under gång. En del av monteringsplatserna kunde nu göra ramar, servopar och sensorer till fler sondmoduler.
3. I provet skickades 13 navigatorer till lagret vid kajen för uppstart och två minuters leverans med en enhets marginal. Bergslagets takt höll utan avbrott. Tio andra navigatorer gick till forskningen och fem till landarna. En navigator som blev kvar på kajbandet togs tillbaka. Med löpande produktion kan [en matad montering ge 6/min medan lagret skickar 4/min](screenshots/navigatortakt.png).

Väntan i etapp 6 minskade med 67 procent. Den snabbare vägen använde två extra arbetsplatser. Över hela kampanjen gick det åt 17 fler byggdelar, 61 fler handlingar och 1 244 extra rutor till fots. I båda fallen slutfördes 29 projekt och spelaren bröt 226 enheter för hand. Den längsta kvarvarande väntan är i odling och biodrivmedel, 18 min 49,5 s av 23 min 59,3 s.

Kör från spelmappen. Lägg till `--until=6` för att avsluta efter optik och navigering. Använd `--capture=<befintlig katalog>` för kontrollpunkter, sparningar och råd. Från etapp 5 kan du jämföra båda vägarna med samma fabrik. Vid `--resume=6` väljer du samma flagga som skapade kontrollpunkten. Jag startade om med `--optics --resume=6` och fick identiska sparfiler efter etapp 7, 9, 10 och 11.

```text
godot --headless --path . -s res://tests/campaign.gd -- --probe-flow --timings
godot --headless --path . -s res://tests/campaign.gd -- --optics --timings
```

## Odling och biodrivmedel

23 december 2026. Två skriptade omgångar från nytt garage på ×1 med samma regler, karta, recept och kostnader. Båda vägarna nådde slutet av etapp 6 efter 1:17:00. Väntan avser tiden som skriptet uttryckligen väntar på ett resultat. Mätningen säger inget om hur lång tid det tar en ny spelare att lära sig bygga linjen.

| Händelse | Handplockning med `--optics` | Återplantering med `--biofuel` |
| --- | ---: | ---: |
| Etapp 7, månlandare | 6 min 13,4 s | 6 min 32,4 s |
| Etapp 8, odling och biodrivmedel | 23 min 59,3 s | 3 min 29,7 s |
| Varav väntan i etapp 8 | 18 min 49,5 s | 1 min 19,5 s |
| Etapp 9, fältprov och transporter | 17 min 3,6 s | 17 min 10,3 s |
| Etapp 10, batterier och lastning | 20 min 11,0 s | 20 min 10,8 s |
| Tio plåtar på månen | 2:24:53 | 2:04:49 |
| Simuleringssteg vid provets slut | 173 963 | 149 884 |

Den manuella vägen inväntade fjorton skördar och alla 86 drivceller före avfärd. I den andra omgången fick stål och kolfiber ett försprång under månlandarordern. Efter en handskörd och en återplantering tog [skördaren och plantskolan](screenshots/skordare-retur.png) över alla åtta bäddarna. Plantskolan och [bränslelinjen](screenshots/drivcellslinje.png) byggdes med samma redigerbara exempel som spelaren har i receptboken. En separat montering matade in tryckkärl. Aluminiumtransporten fick svänga söder om den nya fabriken.

Vid avfärd fanns fyra drivceller i lager. Vid hemkomsten fanns 77. De första 60 gick till lagret vid kajen och ytterligare 26 fylldes på medan batterierna laddades. Utmatningen hölls på 6/min. Beställningar, forskning och lastning slutfördes med ordinarie leveranskrav. Efter omstart från etapp 6 blev sparfilerna för etapp 7, odlingen, etapp 9, 10 och 11 identiska med den obrutna körningens.

Väntan under odlingen minskade med 17 min 30 s, cirka 93 procent. Hela vägen till månen sparade 20 min 4 s. Den nya fabriken hade 39 fler byggdelar och krävde ett forskningsprojekt till. Skriptet gjorde 193 färre handlingar och gick 767 färre rutor. Båda omgångarna innehöll 226 handbrutna enheter. Störst kvarvarande väntan är i etapp 10 med 15 min 0,3 s, bland annat batteriladdning och Frostvikens leveranser.

Kör från spelmappen. Lägg till `--capture=<befintlig katalog>` för råd, sparfiler och kontrollpunkter. Från `--resume=6` kan du välja båda vägarna. Från etapp 7 behöver du fortsätta med samma flagga. `--until=8` avslutar när odlingen och bränslelinjen är igång.

```text
godot --headless --path . -s res://tests/campaign.gd -- --optics --timings
godot --headless --path . -s res://tests/campaign.gd -- --biofuel --timings
```

## Batteriladdning, kraftmoduler och Frostviken

23 december 2026. Två skriptade genomspelningar från ett nytt garage på ×1. Båda avslutade odlingen efter 1:27:02. Den nya vägen nådde tio plåtar på månen **13 min 6 s tidigare**. Väntan avser tiden när skriptet står still och inväntar ett resultat. Hur lång tid en ny spelare behöver för att planera och bygga ingår inte i mätningen.

| Händelse | En laddare och delserier med `--biofuel` | Sammanhängande linje med `--charging` |
| --- | ---: | ---: |
| Etapp 9, fältprov och transporter | 17 min 10,3 s | 18 min 34,3 s |
| Varav väntan i etapp 9 | 8 min 15,8 s | 8 min 2,0 s |
| Etapp 10, kraftmoduler och lastning | 20 min 10,8 s | 5 min 40,6 s |
| Varav väntan i etapp 10 | 15 min 0,3 s | 5 min 18,8 s |
| Väntan i etapp 9 och 10 tillsammans | 23 min 16,1 s | 13 min 20,8 s |
| Tio plåtar på månen | 2:04:49 | 1:51:43 |
| Simuleringssteg vid provets slut | 149 884 | 134 160 |

**Fältresan.** Vi startade isrutten före bygget av raffinaderiet. Medan Bergslaget tog emot aluminium hämtade vi 21 litium från det lilla fältet söder om garaget, forskade fram kolkraft och förberedde material till laddningslinjen. Drivcellslagret innehöll då 67. Vi skickade 60 till kajen och fyllde på med 26 under lastningen. Is och drivceller hade separata band med full fart. Kajen portionerade ut varorna efter efterfrågan.

**Laddningen.** I den första fabriken väntade vi på 20 tomma batterier och flyttade tio laddade åt gången. I den nya använde vi [provritningen i receptboken](README.md#batteriladdning-kraftmoduler-och-frostviken) och anslöt utporten direkt till kajen. Ett kolkraftverk på 240 kW täckte linjens 220 kW. [Frostviken](screenshots/frostviken-kaj.png) blev klar 1:49:27 och landaren var full 1:51:17. De fem obligatoriska spelminuterna för lastning ingår i tiden. Fabriken krävde 21 fler byggdelar och ett extra forskningsprojekt. Spelaren gick 1 273 färre rutor och gjorde 13 färre handlingar.

**Kontroll av materialet.** Två laddare kan fylla på sex batterier per minut medan monteringen tar fem. När kön växte under provet räknades den som bestående förbrukning. Material till 20 moduler gav då bara 16 i kopian. Vid försegling av en ren laddningslinje med en utport för kraftmoduler och en inport per vara beräknas nu mängderna från receptet och den uppmätta utmatningen. Testet matar kopian med exakt en sats och kräver 20 färdiga moduler. Äldre ritningar behåller sina sparade värden tills de förseglas på nytt.

**Omstart.** Vi laddade om mitt i lastningen och på månen. En separat omstart från etapp 8 gav identiska sparfiler för isrutten, etapp 9, materialet före bygget, laddningslinjen, lastningen, etapp 10, månlandningen och etapp 11. Även den tidigare vägen gick att upprepa från samma utgångsläge.

Kör från spelmappen. Använd separata befintliga kataloger med `--capture=<katalog>` för kontrollpunkter, sparfiler och rådgivarens förslag. Vid `--resume=8` kan du välja båda vägarna. Från etapp 9 behövs samma flagga som när du sparade.

```text
godot --headless --path . -s res://tests/campaign.gd -- --biofuel --timings
godot --headless --path . -s res://tests/campaign.gd -- --charging --timings
```

## Aluminiumraffinaderiet och Bergslagets leveranser

23 december 2026. Vi körde två skriptade kampanjer från ett nytt garage till tio plåtar på månen med spelhastighet ×1. Båda lämnade odlingen efter 1:27:02. Den nya vägen minskade väntan i etapp 9 med **3 min 8 s**. Väntan avser stillastående tid i skriptet. Spelarens tid för att läsa, planera och välja plats tillkommer.

| Händelse | Ett fordon per linje med `--charging` | Två bärare på aluminiumlinjen med `--aluminium` |
| --- | ---: | ---: |
| Första aluminiumlasset vid kajlagret | 1:39:59 | 1:39:03 |
| Etapp 9, fältprov och transporter | 18 min 34,3 s | 15 min 26,3 s |
| Varav väntan i etapp 9 | 8 min 2,0 s | 4 min 54,0 s |
| Etapp 10, kraftmoduler och lastning | 5 min 40,6 s | 5 min 40,6 s |
| Varav väntan i etapp 10 | 5 min 18,8 s | 5 min 2,5 s |
| Väntan i båda etapperna | 13 min 20,8 s | 9 min 56,5 s |
| Frostviken klar | 1:49:27 | 1:47:48 |
| Tio plåtar på månen | 1:51:43 | 1:48:34 |
| Simuleringssteg vid provets slut | 134 160 | 130 399 |

**Första lasset.** Vi lät samma raffinaderi göra 46 i stället för 60 tackor före avfärd. Det sparade 56 s vid gruvan. [Kajlagret](screenshots/bergslaget-kaj.png) fick mata ut i full fart. Kajen tog emot 20 direkt och begränsade sedan takten till 12/min. Den första bäraren hämtade 25 medan vi ordnade litium och kolkraft. Två separata tester med exakt 68 tackor klarade båda beställningarna utan tappad takt, både i ett lass och med en påfyllning på 22 efter de första 46.

**Nästa bygge.** När den första bäraren närmade sig kajen satte vi en till på samma linje. Den kostade 30 plåt, 10 stål och 6 motorer. Vi tog 20 aluminium ur lagret och använde också belöningen på 20. Batterilogistik och bygget av laddningslinjen tog 12 vardera. Vi startade monteringen med 16 och fyllde på med 24 från nästa transport. De sista 26 drivcellerna kom i omgångar på 18 och 8. Ett tidigare försök med för lite i första omgången fick Frostvikens klocka att börja om. Den valda vägen höll båda kundernas takt hela vägen och krävde fem extra handlingar och 108 fler rutor till fots. Antalet byggdelar och forskningsprojekt var oförändrat.

**Omstart.** Laddning under fältprovet, lastningen och på månen ingick i båda körningarna. Vid omstart från etapp 8 blev tio sparfiler identiska på den nya vägen, från isrutten till etapp 11. Även den tidigare vägen gick att upprepa från samma utgångsläge.

Kör från spelmappen. Använd separata befintliga kataloger med `--capture=<katalog>` för kontrollpunkter, sparfiler och rådgivarens förslag. Vid `--resume=8` kan du välja väg. Från etapp 9 krävs samma flagga som när du sparade.

```text
godot --headless --path . -s res://tests/campaign.gd -- --charging --timings
godot --headless --path . -s res://tests/campaign.gd -- --aluminium --timings
```

Se [guiden till raffinaderiet och Bergslaget](README.md#aluminiumraffinaderiet-och-bergslagets-leveranser).

## Från sista lastningen till Industriepoken

Den 25 december körde vi en automatisk spelare från ett tomt garage till industrinivå 2. Alla tider nedan är speltid vid ×1. Målet var att se vad spelaren kan göra medan landaren lastas och om det går att fortsätta direkt med samma fabrik.

| Tid | Händelse |
| --- | --- |
| 01:46:28 | 17 av 20 kraftmoduler hade kommit till kajen. Vi förberedde 250 stål i ett nytt lager med ett eget band medan Frostviken fortfarande tog emot drivceller. |
| 01:47:48 | Frostviken var klar. Stålet väntade kvar och det återstod 21 sekunder av lastningen. |
| 01:48:09 | Landaren hade fått 50 is, 30 drivceller och 20 kraftmoduler. Månresan startade automatiskt. |
| 01:48:34 | Lärling 1 hade byggt en kopia av Plåt v1. Vi laddade om efter den tredje plåten och kopian levererade alla tio. Vid målgången hade fabriken gjort 21 817 varor, varav 1 865 plåtar på jorden. |
| 01:48:39 | Efter ett fritt bygge och en rivning tog vi Bergslagets projekt **Elektrifieringen av Norrland**. Först 500 stål, sedan 100 motorer. |

**Två sätt att leverera stålet.** I kontrollen fanns 636 stål i ryggsäcken och inget i lager. Vi återanvände Frostvikens lager och kajband. Först fick vi ta tillbaka en drivcell ur lagret och en från sista bandrutan. I den andra körningen delade vi stålet mellan samma band och det vi förberett under lastningen. Båda körningarna innehöll fem sekunders fritt bygge, sparning och omladdning vid 120 levererade stål.

| Leverans till Bergslaget | 500 stål klara | Nivå 2 öppen | Tid för hela projektet |
| --- | ---: | ---: | ---: |
| Ett band för stål | 01:52:54 | 01:53:44 | 5 min 4,8 s |
| Två band för stål | 01:50:49 | 01:51:39 | 2 min 59,8 s |

Ett lager och en extra bandruta sparade **2 min 5 s** i den här fabriken. Motorerna tog 50 sekunder på ett band i båda fallen. Samma krav, samma målgång och samma antal forskningsprojekt. Efter omladdning på nivå 2 fanns kampanjens slutstatistik kvar och kajen väntade på ett nytt val.

Två fulla körningar med två band gav 34 identiska textsparningar. Vid omstart från etapp 9 blev alla elva jämförda sparningar identiska. I ett separat spelprov med en annan produktionsväg klarade vi även industrinivå 6. I Godot kontrollerade vi att månfilmen tar över när orderboken är öppen i ×4 och att kartnålen för motorerna fungerar medan stål levereras.

Kör från spelmappen. Använd en separat befintlig katalog per väg med `--capture=<katalog>`. Du kan jämföra båda vägarna från `--resume=9`. Från etapp 10 måste valet av band stämma med sparningen.

```text
godot --headless --path . -s res://tests/campaign.gd -- --handoff --one-belt --timings
godot --headless --path . -s res://tests/campaign.gd -- --handoff --timings
```

Se [guiden till lastningen](README.md#jordens-sista-order), [månbygget](README.md#tio-plåtar-till) och [Industriepoken](README.md#industriepoken).

## Industriepoken till och med nivå 6 · 20 december 2026

Nivå 7 öppnades efter **2 h 26 min 57 s** i normal spelhastighet. Vid konstant fyrdubbel fart motsvarar det ungefär 37 minuter. Den automatiska spelaren började i samma sparning som klarade månen, gick mellan lagren, flyttade uttömda borrar, betalade för byggen och lät fabriken tillverka och leverera varorna. Målgången på månen fanns kvar efter varje omladdning.

| Nivå och projekt | Speltid | Väntan | Längsta uppehåll | Vad spelaren gjorde |
| --- | ---: | ---: | ---: | --- |
| 1 · Arktiska forskningsbasen | 9 min 54 s | 5 min 21 s | 46 s | Skördade medan kolfiber och tryckkärl tillverkades. |
| 2 · Kustjärnvägen | 10 min 03 s | 8 min 44 s | 5 min 13 s | Lagade ett band och flyttade borrar medan tryckkärlen blev klara. |
| 3 · Satellitnätet | 16 min 12 s | 14 min 57 s | 5 min 04 s | Körde servon och sensorer parallellt. Förberedde nästa omgång kretskort. |
| 4 · En ny rymdstation | 36 min 02 s | 29 min 29 s | 2 min 41 s | Byggde en fast sensorlinje kopplad till sondmonteringen vid kajen. |
| 5 · Kustjärnvägen | 20 min 06 s | 16 min 38 s | 2 min 41 s | Gjorde 120 servon och sparade 120 kretskort inför nästa nivå. |
| 6 · Satellitnätet | 54 min 41 s | 47 min 56 s | 9 min 43 s | Lät samma montering fortsätta över etappbytet. Matade på motorer och is. |

Väntan omfattar varje period då skriptet inväntade ett villkor i simuleringen. Tiderna är avrundade. Den sista väntan på 9 min 43 s omfattar 2 min 43 s före och 7 min efter omladdningen. Sammanlagt väntade skriptet i **2 h 03 min 05 s**. Det fattar beslut direkt och gör inga frivilliga utflykter. En mänsklig spelares upplevelse av tempot återstår att prova.

### Vad som gjorde skillnad

- **Första stoppet.** Bandet mellan aluminiumlagret och kajen saknade en ruta. Även efter lagningen tog det 33 min 52 s att leverera 1 000 aluminium och 80 tryckkärl. Med samma arbetsordning tog 480 aluminium och 60 tryckkärl 9 min 59 s. Rådgivaren kan nu visa en enstaka lucka på en rak lagerförbindelse till kajen.
- **Exakt mängd.** I en sparning med 60 sensorer stannade klockan vid 4 min 54 s av fem minuter. Samma sparning gick i mål när kajen började spara varje varas återstående drifttid. Alla varor måste finnas för att nästa sekund ska räknas.
- **Tid att förbereda.** En första körning av nivå 5 hade 21 min 09 s i ett enda uppehåll. Med förhandsvisningen i F4 kan man planera nästa projekt och utnyttja leveranstiden. I omspelningen blev det längsta uppehållet 2 min 41 s.
- **Bygg ut där det lönar sig.** Med det tidigare dubbelkravet och tillverkning i följd tog sista nivån nästan tre timmar. Efter balansering och förberedelser tog den 1 h 40 min 50 s med separat tillverkning av sondmoduler. Genom att först montera vid kajen och sedan koppla på sensorer direkt kom tiden ned till 55 minuter. Att korta leveranskraven och att ändra fabrikens layout bidrog båda.
- **Kvar att hålla ögonen på.** Tillverkningen av kretskort, servon och sensorer tar fortfarande längst tid. Samdriftens tio minuter är en naturlig punkt att titta på nästa nivå. Den som vill avsluta där får en längre väntan när allt fungerar.

![Samdrift med tre samtidiga leveranser efter omladdning](screenshots/industridrift.png)

### Upprepa spelprovet

Kör från projektmappen med Godot 4.7.2. Ange en skrivbar provmapp. Skriptet är anpassat efter kampanjprovets byggplatser och ritningar.

```powershell
New-Item -ItemType Directory -Force -Path C:/tmp/skala-kampanj
godot --headless -s res://tests/campaign.gd -- --overlap --timings --capture=C:/tmp/skala-kampanj
godot --headless -s res://tests/industry_campaign.gd -- --victory=C:/tmp/skala-kampanj/stage-11.txt --capture=C:/tmp/skala-industri
```

[Spelprovet](tests/industry_campaign.gd) sparar en kontrollpunkt efter varje nivå, en under samdriften och en logg över rådgivarens förslag. Med `--resume=5` kan du köra om nivå 6 från provmappen. Ett separat kontrollprov matade kajen med exakta antal för samtliga 18 erbjudanden och klarade 39 etapper. Den kompletta genomspelningen följde projekten i tabellen.

## Automatisk månlandning · 20 december 2026

En skriptad omgång i Godot 4.7.2 med `tests/campaign.gd -- --overlap --timings` tog 2 h 58 min 7 s från nytt garage till den tionde plåten på månen i normal spelhastighet. Alla åtta huvudbeställningar, Bergslaget, Frostviken och 29 forskningsprojekt blev klara. Testspelaren placerade de fasta linjerna norr om garageväggen och gick genom öppningarna.

Landaren lyfte när den sista lasten var ombord. [Kopian på månen](screenshots/manbygge.png) fortsatte leverera efter en omladdning vid tre plåtar. Efter tio plåtar sparades [statistiken vid målgången](screenshots/manfinal.png). Efter ännu en omladdning satte testspelaren ett nytt band på jorden och fortsatte bygga.

Nedan beskrivs äldre omgångar. Det separata jordprovet och det manuella valet av besättning har utgått.

## Under tiden · 19 december 2026

Från ett nytt garage till lärlingens tionde plåt på månen med Godot 4.7.2. Båda strategierna klarade åtta huvudorder, Bergslaget, Frostviken och 29 forskningsprojekt. Båda använde Servopar och fasta linjer för stål, wafer och kretskort. I kontrollen gjorde spelaren en sak i taget. I den andra omgången fick nästa bygge börja så snart det fanns material.

| Simulerad speltid och arbete | I följd | Parallellt |
|---|---:|---:|
| Första plåtordern | 1 min 38 s | 1 min 03 s |
| Kretskortsordern klar | 47 min 03 s | 37 min 26 s |
| Månlandarna levererade | 2 h 26 min 57 s | 1 h 56 min 12 s |
| Tionde plåten i månlagret | 4 h 05 min 06 s | 2 h 58 min 28 s |
| Hela provet med återgång och byggkontroll | 294 225 steg | 214 279 steg |
| Väntan på villkor, cirka | 3 h 26 min 04 s | 2 h 16 min 22 s |
| Enskilda väntesteg på minst fem minuter | 10 | 2 |
| Längsta enskilda väntan | 12 min 20 s på is | 6 min 01 s på stål |
| Byggdelar | 235 | 246 |
| Rutor till fots | 12 066 | 13 273 |
| Rutor med bil | 2 026 | 2 026 |

Kampanjprovet styr spelaren med ett skript. Tiderna för order och plåtar visas i hela sekunder. Väntan är summan av tiden som skriptet står kvar i `wait_for` i de elva etapperna. Att gå, köra, bygga och lasta för hand räknas separat. Provet mäter varken mänsklig betänketid eller hur roligt en ny spelare har. De två strategierna skiljer cirka 67 spelminuter. Kontrollomgången tog exakt lika många steg före och efter ändringarna.

### Vad spelaren gjorde under väntan

1. Mata pressen först och hämta koppar medan plåten tillverkas. Använd det befintliga dragverket och låt linjerna dela sista rutan in till Förråd.
2. [Bevaka motorlagret](screenshots/bevaka-lager.png) medan du förbereder wafer. Börja med kretskort när motorerna går till kajen. I spelprovet följde skriptet saldot direkt. Knappar och påminnelser kontrollerades separat.
3. Hämta de första 24 kretskorten till Slipverk och dess bygge. Låt resten gå klart medan du slipar linser. Låt två arbetsstationer göra olika delar till sonder och navigering. Den andra stationen betalas med vanliga byggmaterial.
4. Förbered odling under månlandarleveransen. Ta med färdiga tryckkärl till tappverket på skörderundorna och starta nästa serie kretskort i förväg.
5. Starta islinjen under aluminiumleveransen. Hämta litium och ladda batterier medan isen kommer in. Börja montera efter tio laddade batterier. Skicka kraftmodulerna på ett eget band till samma kaj medan Frostviken tar emot drivceller.
6. [Kör jordprovet medan landaren lastas](screenshots/jordprov-lastning.png). Spelet nekade tidig uppskjutning. En omladdning behöll det godkända provet. Efter full last startade resan på spelarens kommando. Skriptet sparade och laddade om mitt i månbygget, återvände efter [tionde plåten](screenshots/manen-under-tiden.png) och kontrollerade att det gick att bygga och riva på jorden.

## Fasta linjer och delmål · 19 december 2026

Två omgångar från tomt garage klarade alla åtta huvudorder och tillverkade tio plåtar på månen med lärling 1. Båda använde Servopar, gick till fots, bar material, betalade för byggen, forskade på 29 projekt och läste tillbaka sparningar. Kraven är oförändrade.

| Mått | Byt ritning mellan serier | Behåll tre linjer |
|---|---:|---:|
| Till tio plåtar på månen | 4 h 55 min 49 s | 4 h 05 min 11 s |
| Väntan på villkor | 4 h 18 min 26 s | 3 h 26 min 04 s |
| Väntesteg på minst 30 s för stål, wafer och kretskort | 23 st, 97 min 07 s | 10 st, 39 min 33 s |
| Tid från order 6 till order 7 | 1 h 19 min 38 s | 56 min 25 s |
| Gångsträcka | 11 374 rutor | 12 066 rutor |
| Byggdelar vid målgång | 213 | 235 |

**Vad som gjorde skillnad.** I den andra omgången fick stål, wafer och kretskort varsin linje med vindkraft och separata lager för råvaror och färdiga varor. Målet var 100 av varje färdig vara. Spelaren bar dit råvaror i förväg så att exempelvis stål kunde bli klart under ett annat bygge. Det gav 50 min 38 s kortare simulerad speltid. Skillnaden avser hela arbetssättet, inklusive att testet vet vilka mängder som kommer att behövas. Hur mycket en ny spelare vinner på rådet återstår att prova.

**Upprepa provet.** Kör `godot --headless --path . -s res://tests/campaign.gd -- --timings` och lägg till `--steady` andra gången. Använd olika tomma kataloger för `--capture=<katalog>` om kontrollpunkter behövs. Använd samma produktionsval vid återstart efter etapp 3.

**Gränsprov.** Vid [basproduktion](screenshots/basproduktion.png) med målet 20 stannade vara 21 på bandet och gick in efter ett uttag även efter omladdning. Ett nätkommando gav samma resultat på två kopior av fabriken. För [navigatorn](screenshots/delmal.png) räknas sensorn och tryckkärlet som redan matats in. Det saknas en laser. Rådgivaren visar att laserlinjen väntar på en lins. Vid [lastningen](screenshots/lastminut.png) räknas förskottsleveranser av från kommande minuter.

## Kajen, elnäten och väntetiderna · 18 december 2026

**Vid kajen.** När Norrsken gick över till kretskort [stannade motorn synligt på sista bandrutan](screenshots/kajstopp.png). Under kampanjen plockade testspelaren tillbaka sju olika varor från kajbandet vid orderbyten. På ett blandat band kan den första varan hålla kvar resten. Välj **Kaj · Behov** för att se kön, klicka på varan för att ta den eller använd en sorterare. Vid en full minutkvot kommer bandet i gång av sig självt när det finns plats igen. I ett separat prov tog Bergslaget emot exakt 68 aluminium över sina två beställningar. Efter ytterligare 65 sekunder låg nästa enhet fortfarande på bandet.

**Vid elbygget.** En stolpe mellan en vindsnurra och en annan stolpe [kopplar ihop två nät](screenshots/elnat-ledningar.png). Flyttar man den [en ruta för långt bort](screenshots/elnat-avstand.png) ersätts den gröna ledningen av en orange streckad linje med avståndet som fattas. Det gula fältet visar vilka maskiner stolpen når.

### Ett nytt spel med samma byggstrategi före och efter ändringarna

| Mätpunkt i spelet | Före | Efter |
|---|---:|---:|
| Från garaget till tio plåtar på månen | 5 h 36 min 02 s | 4 h 55 min 44 s |
| Etapp 6, optik och navigering | 96 min 56 s | 70 min 33 s |
| Etapp 8, odling och biodrivmedel | 72 min 14 s | 57 min 16 s |
| Uttrycklig väntan under alla elva etapper | 4 h 58 min 20 s | 4 h 18 min 26 s |
| Rådgivaren visade en tom borr | 1 060 av 2 016 avläsningar | 9 av 1 774 avläsningar |

- Slutmontering kostar nu 20 sondmoduler och 10 navigatorer. Spelaren behöver fortfarande konstruera linjen och klara samma kundorder. Vid handplantering sparas skott till nästa bädd. Spelaren kan välja att mylla ner dem separat.
- I sista leveransetappen ökade tiden med ungefär en minut. Leveranser till en fast beställning ger inte längre försprång i nästa taktbeställning för samma vara.
- En tömd borr finns kvar bland driftstoppen. Efter 30 spelsekunder kan rådgivaren gå vidare och exempelvis visa vilka delar som behövs till nästa forskningsprojekt.

[Testspelaren](tests/campaign.gd) återanvände samma yta för flera serier och klarade 29 forskningsprojekt i båda körningarna. Den sista körningen tog 354 984 spelsteg inklusive kontrollen av sparning och återkomst till jorden. Väntan omfattar tid då testspelaren inväntade ett mål eller en tillverkningsserie. Gång och manuellt arbete räknas separat. En människa kan bygga flera linjer parallellt och behöver också tid för beslut. Mätningen säger därför hur den här strategin påverkades av ändringarna.

Kör från projektmappen med en befintlig separat katalog för sparpunkterna. Med `--timings` och `--capture` skrivs rådgivarens förslag var tionde spelsekund till `advice-00.tsv`.

```text
godot --headless --path . -s res://tests/campaign.gd -- --timings --capture=<katalog>
```

## Nytt spel utan extern guide · 18 december 2026

Jag började i huvudmenyn med svenska standardinställningar och spelets inbyggda rådgivare. Jag styrde med simulerade tangenttryck och musklick i Godot och läste av spelbilden. Autosparning var avstängd i testkopian. Mitten av kampanjen kördes automatiskt. Jag använde dess sparpunkter för att spela vidare och kontrollera uppdrag och menyer. En förstagångsspelare återstår att observera.

- **Garaget.** Ett klick på det kända metallfältet gav först ett fel om ett fältrelä. Nu går det att följa en pil dit och hitta hem med E. Jag bröt metall och koppar, fyllde luckorna och fick fram 10 plåtar och 30 tråd.
- **[Motorstoppet](screenshots/motorstopp.png).** Trots 43 plåt och 36 tråd i ryggsäcken stod ordern kvar på 0/20. Pressen matade Förråd förbi monteringen. Jag öppnade samma sparning igen på natten. Arbetsljuset höll bänken ljus. Visa stopp pekade ut svängen och valde riktning. Efter mitt klick sa rådgivaren att 20 metall saknades. Påfyllningen gav 20/20 och jag kunde försegla linjen. [Prova stoppet](Prova/Prova-motorstopp.cmd) med all malm i ryggsäcken.
- **Från första containern till navigatorer.** Jag ställde ut den fria kopian och anslöt vindkraft. Rådgivaren föreslog bandbron trots att råvarorna saknades. Nu kommer rådet om borr och rätt ingång först. Från senare sparpunkter öppnade jag kretskortets recept och kontrollerade att forskningsknapparna ledde till Sondmodul och Navigator.
- **[Söka efter is](screenshots/sokriktning.png).** Rådgivaren öppnade en karta med noll kända isfält. Visa riktning gav ett ungefärligt väderstreck. Antalet utforskade rutor var oförändrat vid båda proven. Jag backade ut från kajen, styrde flakbilen runt sjön och berget och nådde [isfältet](screenshots/vid-isfaltet.png). Där bad infotexten mig först att bryta från förarsätet. I omprovet visade den G, rådgivaren förklarade transporten och jag kunde kliva ur och bryta fyra is till.
- **[Månbasen](screenshots/uppdrag-manbas.png).** Från den färdiglastade landaren valde jag Plåt v1, två band och lärling 1. Jag startade jordprovet, inväntade godkänt resultat och valde uppskjutning. Kopian gjorde tio plåtar på månen. När jag stängde Expedition visades först gamla sondrekord. Efter ändringen gick det att följa provet och öppna månbasen direkt från uppdragsrutan.
- **Automatisk kontroll.** Från nytt spel till tio plåtar på månen och tio till efter omladdning. 11 etapper, 29 projekt och 403 345 spelsteg. Därtill 1 772 speltester och 461 gränssnittskontroller per språk på svenska och engelska.

## Byggraden och månbygget · 18 december 2026

- **Garaget.** I 1366 × 768 behöll [Välj och Rullband](screenshots/byggrad-start.png) sina platser genom de tre beställningarna. Plats 4 gav Borr ute och Press vid bänken. Visa alla, anpassad rad 1, radbyte och återställning kontrollerades på svenska och engelska.
- **[Förkontroll](Prova/Prova-manbygge.cmd).** Vid 3:00 av 5:00 gav Gryning plåt men hade en utport på norrsidan. [Ritbordet](screenshots/manbygge-port.png) visade rätt port och östväggen. Efter flytten kostade kopian 16 plåt inklusive två band. Ritningsbytet behöll last, tid och lärling. Jordprovet gick att starta först vid full last.
- **Sparningar.** Tre sparningar från 08c9633 gav samma kontrollsummor vid garaget, i avbruten lastning och i pågående jordprov.
- **Hela kampanjen.** 11 etapper och 403 345 spelsteg från garaget till månen. Lärlingen levererade ytterligare tio plåtar efter omladdning.

## Leveranstakt och navigatorer · 18 december 2026

- **[Sista sekunden](screenshots/ordertakt.png).** När en sondmodul föll ur den senaste minuten vid 2:59 visade panelen i förväg att en modul behövdes. Utan den började tiden om vid 5/6. Ett prov med leverans i rätt sekund behöll takten. Jordens sista order behöll sin lastningstid vid ett avbrott.
- **[Navigatorer](Prova/Prova-navigator.cmd).** Visa stopp hittade avbrottet vid (32, 12) på linsbandet, två produktionssteg före navigatorerna. Efter lagning nådde fyra navigatorer/min kajen från en linje på sex/min. Överskottet stannade i lagret vid (48, 17).
- **Hel kampanj.** Samma 11 etapper, 29 projekt och 403 345 spelsteg som före ändringarna. Efter omladdning på månen gjorde lärlingen tio plåtar till.

## Ingenjörsprov · 18 december 2026

- **[Motorpar](Prova/Prova-ingenjorsprov.cmd).** Starten gav 20 motorer/min. Dragverket gav 60 tråd/min och monteringen behövde 72. [Ett extra dragverk och fem banddelar](screenshots/ingenjorsprov.png) gav 24 motorer/min under åtta mätminuter. Avbrott på utbandet och en borttagen press gav olika råd vid omprov.
- **[Färdig container](screenshots/motorpar.png).** Lösningen blev 5 × 3 rutor och kostade 36 plåt och 10 tråd. En kopia byggdes i demofabriken. Två kopior med full el och fri matning lämnade tillsammans 48 motorer under en minut efter uppvärmning.
- **Utkast och äldre sparningar.** En sparfil från 10d6f81 med ett borttaget band i Motorlinje gick att ladda, starta provet i och spara igen. Efter laddning och paus var den ursprungliga ritningen identisk. Det gick att återuppta ett eget försök med ett nytt dragverk kvar.
- **Hel kampanj utan ingenjörsprovet.** Testföraren klarade alla 11 etapper och 29 projekt på 403 345 spelsteg. Efter omladdning på månen gjorde lärlingen tio plåtar till.

## Fältforskning · 18 december 2026

- **[Bauxitprovet](Prova/Prova-faltforskning.cmd).** Testföraren byggde en bil, kopplade på flaket och hämtade stationen vid garaget. En omladdning efter åtta borrprov bevarade arbetet. Föraren lämnade 20 borrprov med 40 bauxit vid garaget. Prototypen tillverkade tio tackor vid gruvan med vattenpump och vindkraft. Därefter fortsatte samma raffinaderi på malm från borrarna.
- **[Station på skåplastbil](screenshots/provstation.png).** I demofabriken fungerade båda fordonstyperna. Utan vatten låg provlådans innehåll kvar. Efter en flytt mitt i andra satsen var en tacka klar och 36 bauxit fanns kvar i lådan. Alla tio tackor gick till lagret och Batterilogistik började från kön.
- **Äldre spel.** En sparfil från 0dc098d med fyra motorer och fyra stål bearbetade, fyra motorer och sex stål i verkstaden och Batterilogistik i kö fortsatte på samma villkor.
- **Hel kampanj.** Från garaget till tio plåtar på månen med 11 etapper, 29 projekt och 213 byggdelar. Testspelaren färdades 11 536 rutor till fots och 2 026 med bil under 403 345 spelsteg.

## Lärlingarnas idéer · 18 december 2026

- **[Två lärlingar och tre idéer](Prova/Prova-ideer.cmd).** Lärling 1 levererade tre fulla lass plåt. Lärling 2 bröt 20 metall. Efter en omladdning mellan fjärde och femte banddelen blev även idén till Ritningsstämpeln klar. Med de tre idéerna räckte 52 motorer, 24 kretskort och 8 linser i ryggsäcken samt 20 motorer från bandet till hela kön.
- **Sen rabatt.** Verkstaden hade bearbetat 26 motorer och 10 kretskort. Fyra motorer väntade. När spelaren använde idén för Snabbare lärlingar gick 24 motorer och 8 kretskort åt. Resterande 6 motorer och 2 kretskort gick att hämta en gång.
- **Äldre spel.** En sparfil från b902d43 behöll tre lärlingar, tio bearbetade motorer, tio bearbetade kretskort och tjugo väntande motorer. Verkstaden gjorde klart Snabbare lärlingar till ordinarie pris och startade Bärsele från kön.
- **Hel kampanj.** Den automatiska genomspelningen gick från garaget till tio plåtar på månen utan att använda någon idé. Den klarade 11 etapper och 29 projekt på 397 905 spelsteg.

## Prototyper i fabriken · 18 december 2026

Hela kampanjen gick från garaget till tio plåtar på månen med 29 forskningsprojekt och 213 byggdelar. Det blev 397 905 spelsteg, 11 401 rutor till fots och 891 rutor med bil.

- **Före Lager.** Bandbron fick ett utgående band åt öster och ett åt söder. De två medföljande plåtarna passerade. Spelaren rev sedan provbanan och använde materialet igen.
- **Borr II.** Spelaren monterade prototypen på en befintlig metallborr och lät den bryta 50 enheter. I [demofabriken](Prova/Prova-prototyper.cmd) blev motorlinjen först en flaskhals. Två delare släpper nu fram överskottet till kajen.
- **Äldre sparning.** En sparfil från e95611f behöll Borr II samt 12 bearbetade och 28 väntande plåtar till bron. När verkstaden hade använt alla 40 fick spelaren en bandbro att prova.

## Tre spelprov inför 1.0 · 18 december 2026

- **Lagerskydd.** Av 21 plåtar med lägsta saldo 20 kunde en transport ta en. Nästa transport och bandet fick inga. När första varan var skyddad släppte bandet fram tråd. Centrallagrets båda portar delade på den sista fria plåten.
- **Byggpaus.** Den sista lärlingen på en gruvrunda byggde ett band av en fri plåt, sparade 20 och återgick efter omladdning till samma fyndighet. En sparning från version 2da1abf behöll sina tre utförare och sex fria plåtar för transport.
- **Tips för motorleveransen.** [Sandlådan](screenshots/motorsandlada.png) gav 12, 24, 36 och 48 motorer per minut med en till fyra linjer. Fabrikens klocka stod still och sparläget var identiskt efter provet. I provfabriken gav ritningen 12 motorer per minut och två kopior klarade tillsammans 24. [Fyra kopior ger 48](screenshots/motorplan.png) med tillräcklig matning och el. Kampanjen använde den andra vägen. Den samlade 138 motorer och ställde utgången på 45/min. Samtliga elva etapper gick igenom till tio plåtar på månen.

## Med vindkraft och dygn · 18 december 2026

Kampanjprovet gick från ett nytt garage till tio plåtar på månen med 29 forskningsprojekt och 213 byggdelar. Det blev 398 122 spelsteg, 11 349 rutor till fots och 891 rutor med bil.

Först fick plåt och tråd varsin startsnurra. Spelaren flyttade sedan snurrorna till borrarna på motorlinjen och band ihop nätet med tre av fem startstolpar. Två borrar och tre maskiner gick på full fart innan verkstaden fick materialen för Vindkraft. Vid bauxitgruvan och batteriladdaren behövde snurrorna stå längre isär och lämna vägen till lastplatsen fri.

I [eldemot](Prova/Prova-el.cmd) delar två motorlinjer på ett nät. På dagen ger en snurra och en solpanel tillsammans 140 kW. I mörker ger snurran och vedpannan bara 120 kW. Välj den sista startsnurran och leta upp en plats där nätet vinner minst 20 kW. Vid fyrdubbel fart tar det ungefär 25 sekunder till solnedgången.

## Med Uppfinnarverkstaden · 16 december 2026

Testspelaren i `tests/campaign.gd` hämtar nu delar, går tillbaka till garaget och lämnar dem till varje projekt. I omgången med Servopar nådde den månen och tillverkade tio plåtar. Den klarade 28 forskningsprojekt, 211 byggdelar och 393 203 spelsteg. Resorna blev 10 689 rutor till fots och 886 med bil. Det är 940 fler rutor till fots än i den tidigare omgången med Servopar nedan.

I [verkstadsdemot](Prova/Prova-verkstad.cmd) går det att göra samma leveranser med band och lärlingar. De separata testerna kontrollerar att lagren får behålla sitt eget behov och att överflödig last kommer tillbaka om spelaren lämnar delarna medan lärlingen är på väg.

## Före Uppfinnarverkstaden

**Skala 3D · 13 december 2026 · Godot 4.7.2 på Windows**

Två körningar från ett helt nytt garage nådde alla åtta huvudorder, sex order från Bergslaget och fyra från Frostviken. Lärling 1 byggde en kopia av den egna plåtlinjen på månen. Tio plåtar nådde lager B. Efteråt gick det att ladda om, bygga vidare på jorden och riva det nya bandet igen.

![Den genomspelade fabrikens egen plåtlinje efter landningen](screenshots/kampanj-mane.png)

## Från kretskort till sondmoduler

Den första omgången i version `8de2b74` gjorde **75 sondmoduler före första leveransen**. Bara 25 gick till kajen. De andra 50 behövdes först senare, 40 till forskning och 10 till fem månlandare. I båda nya provomgångarna levererades de första 25 direkt. Fabriken gjorde resten efter sondordern.

| Speltid vid ×1 | Förra provet | Ny ordning med vanliga servon | Ny ordning med Servopar |
| --- | ---: | ---: | ---: |
| Kretskortsorder klar | 00:44:14 | 00:44:14 | 00:44:14 |
| Sondorder klar | 02:40:58 | 01:43:57 | 01:38:07 |
| **Tid mellan orderna** | **1:56:44** | **59:43** | **53:53** |
| Månlandarorder klar | 03:43:04 | 03:41:23 | 03:23:53 |
| Tionde plåten på månen | 05:45:25 | 05:43:43 | 05:26:13 |

**Vad sparar receptet?** Jämför de två högra kolumnerna. Båda fick 20 kretskort för order fem och forskade fram Sondmodul med de första 10 servona och 10 sensorerna. I den högra kolumnen fick originalritningen därefter receptet Servopar. Det sparade 75 kretskort och lika många wafers för de följande 150 servona. Samma väg och samma leveranser tog 5 minuter och 50 sekunder mindre fram till sondordern och 17 minuter och 30 sekunder mindre fram till månen.

**Vad flyttades fram?** Den större skillnaden mot det första provet beror främst på att fabriken väntade med lagret för månlandarna. Båda nya omgångarna innehåller fortfarande drygt 31 minuter med bland annat Bergslagets order, kristaller och utbyggnad mellan kretskortsordern och de första sensorerna. Parallella fabriker eller en annan ordning kan ge andra tider.

[Prova samma förbättring i en färdig fabrik](README.md#från-kretskort-till-sondmoduler). I det separata demot gör en servolinje 10 servon i minuten och kajen får fem moduler. Efter omförsegling med samma portar och band håller kajen sex moduler i minuten under tre minuter. En sparning från före bytet får det nya receptet och behåller den gamla servoritningen.

## Så gick omgången med Servopar

[Testrutinen](tests/campaign.gd) kör spelreglerna steg för steg utan att invänta realtid. Den går mellan byggplatser, bryter malm, ritar på bänken, betalar för forskning och byggnader och kör flakbil med gas och ratt. Den använder två fordonsrutter och återanvänder samma produktionsyta för olika serier. Ingen demofabrik, förfylld ryggsäck eller gratis forskning används. Spelets ordinarie första gratiskopia ingår.

Tiderna nedan är simuleringstid vid normal fart. De omfattar transporter, tillverkning, väntan och forskning. Testet känner till recepten, fyndigheterna och vägen i förväg. Tiden för att tänka, välja i menyer och rita med musen ingår inte.

| Tid | Händelse |
| --- | --- |
| 00:01:38 | 10 plåtar från garaget |
| 00:03:13 | 30 tråd från kopparluckan och dragverket |
| 00:07:10 | 20 motorer och den första motorritningen |
| 00:30:15 | 45 motorer per minut i två minuter vid kajen |
| 00:44:14 | Kretskortsordern klar |
| 01:38:07 | Sondmoduler i rätt takt efter utbyggnad och kristallbrytning |
| 03:23:53 | Månlandarordern klar med egen hall och slutmontering |
| 04:48:11 | Bergslagets sjätte order klar efter förädling i nordväst |
| 05:20:02 | Frostvikens fjärde order klar efter is och drivceller |
| 05:21:37 | Sparning och omladdning under lastning |
| 05:25:07 | 50 is, 30 drivceller och 20 kraftmoduler ombord |
| 05:25:19 | Jordprovet godkänt med plåtritning version 1 |
| 05:25:57 | Paus och omladdning efter tre plåtar i lager B på månen |
| 05:26:13 | Tionde plåten från kopian och sparad första landning |
| 05:26:18 | Tillbaka på jorden, omladdat och fortsatt bygge kontrollerat |

Omgången med Servopar avslutades efter **391 563 spelsteg**. Kontrollomgången med vanliga servon tog **412 563 steg**. Båda slutade med 28 genomförda forskningsprojekt och 211 byggdelar. Testspelaren färdades ungefär 9 749 rutor till fots och 886 med bil. På aluminiumrutten föll 42 träd och på isrutten 5.

## Det som ändrades under provet

- Vid 60 motorer per minut tog ett lager på 132 slut för tidigt. Nu kan både lager och centrallager mata ut exakt 45 per minut. Omgången klarade ordern med en buffert på 138. En månlandare per minut finns också som eget val.
- 160 kisel gav bara 79 av 80 wafers. Den sista blev kvar i containern som ett värde strax under ett. Nu får en avrundningsrest passera och ofärdiga varor ligger kvar. I expeditionsdemot kommer därför ytterligare en kraftmodul fram innan det trasiga bandet stoppar lastningen vid 2:00.
- Uppdragen visar den senaste minutens leveranser och tiden som återstår. Råden följer bland annat upptäckterna av kol, kristall och skott samt den vara som landaren väntar på.
- Träd fälls av bilen, flaket och skåplastbilen. Samma stubbe finns kvar efter omladdning. Last och ryggsäck påverkas inte.
- [Lagrets behov](screenshots/behov-liten.png) visar hur mycket andra lager kan avvara. [Cirkeln på kartan](screenshots/behov-karta.png) har samma radie som lärlingens uppdrag. Testerna omfattar 60 och 61 rutor, befintliga reservationer och lärlingens avstånd till hämtningen.

## Flyt och nätspel

**Sondlinjen** provades i 1 600 × 900 på RTX 2070 SUPER. Efter 120 uppvärmningsbilder mättes 600 bilder per vy. I provfabriken var 95:e percentilen 5,02 ms med beställningen öppen, 4,76 ms i receptboken och 2,66 ms på ritbordet. Vid ×4 med 5 238 byggdelar och öppen receptbok blev motsvarande tid 15,98 ms, längsta bilden 22,00 ms och fyra bilder över 20 ms. Simuleringen nådde 80,2 spelsteg/s med ett överskridande av bildens tidsbudget.

**Tidigare transportprov och nätprov i `8de2b74`**

Samma provfabrik med 5 320 byggdelar, sex bärare och öppet transportfönster. RTX 2070 SUPER, 1 600 × 900, 600 mätta bilder per fart efter uppvärmning. 95:e percentilen är den tid som 95 procent av bilderna höll sig inom.

| Fart | Bildtid p95 | Längsta bild | Bilder över 20 ms | Spelsteg/s |
| --- | ---: | ---: | ---: | ---: |
| ×1 | 13,97 ms | 23,22 ms | 3 | 20,1 |
| ×2 | 14,01 ms | 20,03 ms | 1 | 40,1 |
| ×4 | 15,19 ms | 18,72 ms | 0 | 80,1 |

Vid ×4 tog simuleringens tidsbudget slut under en bild. Medelfarten höll målet. Mätningen gäller provdatorn och just den här fabriken.

I ett separat lokalt nätprov körde en engelskspråkig gäst på ett träd. Värden och gästen registrerade stubben vid steg 5 692. Gästen startade jordprovet, åkte till månen, kopplade från och återanslöt under bygget. Båda fick samma slutresultat utan fel i kontrollsummorna.

## Kör om provet

Kör från projektmappen med Godot på sökvägen. Utan argument efter skriptnamnet skriver kampanjprovet inga kontrollpunkter. Med `--capture` väljer du en befintlig separat katalog för provets filer. Samma filnamn återanvänds i den katalogen.

```powershell
godot --headless --path . -s res://tests/campaign.gd
godot --headless --path . -s res://tests/campaign.gd -- --steady --timings
godot --headless --path . -s res://tests/campaign.gd -- --overlap --timings
godot --headless --path . -s res://tests/campaign.gd -- --single-servos
godot --path . --disable-vsync --resolution 1600x900 -s res://tests/frame_times.gd -- --demo=sond --lang=sv --mute --tid=0.3 --prof --samples=600
godot --headless --path . -s res://tests/run_tests.gd
godot --path . --disable-vsync --resolution 1600x900 -s res://tests/frame_times.gd -- --demo=transport --large --lang=sv --mute --tid=0.3 --prof --samples=600
```

Nästa spelprov bör låta en ny spelare hitta vägen själv. Följ om spelaren upptäcker forskningsgenvägen, hittar den begränsande delen och förseglar om servolinjen. En hel gemensam kampanj på två datorer och en ren Windows-installation återstår att prova.
