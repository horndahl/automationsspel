# Var riskerar spelaren att tappa lusten?

Skala 3D · genomgång inför 1.0 · 18 december 2026

**Störst potential finns i mitten av spelet.** När spelaren väl har en fungerande fabrik behöver det vara lockande att låta den arbeta vidare och börja på nästa bygge. Den som monterar ner linjen efter varje order får tillverka samma varor på nytt många gånger. När leveransen dessutom ser ut att vara på väg trots att ingen kommer fram blir väntan svår att tolka.

**Uppföljning 19 december.** [Basproduktion](screenshots/basproduktion.png) och [klickbara delmål](screenshots/delmal.png) finns nu i spelet. [Två omgångar från garaget till månen](GENOMSPELNING.md) visar 50 min 38 s kortare simulerad tid när tre linjer behålls och förbereds i förväg. Priset var 22 extra byggdelar och 692 fler rutor till fots.

## När fabriken sköter sig själv · 19 december

Att gå från ett pågående bygge blir lättare om man vet vad man kan göra och när man behöver komma tillbaka. [Under tiden](screenshots/under-tiden.png) visar ett frivilligt nästa steg i rådgivarens vanliga ruta. [Bevaka](screenshots/bevaka-lager.png) gör att man kan lämna lagret och få ett besked när det är dags att hämta material. När landaren är full får spelaren följa [lärlingens bygge på månen](screenshots/manbygge.png).

I [två kompletta kampanjprov](GENOMSPELNING.md) föll antalet enskilda väntesteg på minst fem spelminuter från tio till två med en annan byggordning. Både orderkraven och maskinernas takt är desamma. Det kostade elva extra byggdelar och 1 207 rutor till fots.

**Nästa mänskliga spelprov** bör följa de första stora serierna stål och wafer. Ser spelaren vad som går att göra under tiden och hittar hen tillbaka till rätt lager? Kontrollera också om handskörden blir enformig innan spelaren upptäcker skördaren. Skriptet gjorde 14 skörderundor. Det valet är möjligt att automatisera i spelet.

## Jämnare färder i ×4 · 23 december

Kameran följer sträckan spelaren har hunnit gå eller köra under varje bild. Vid jämn fart på rak väg minskade den största avvikelsen i följeavstånd från 0,13528 till 0,00002 ruta när bildtiden växlade mellan 8,3 och 25 ms. Markören, varorna och landskapet använder samma kameravy.

Skog, berg och strand förbereds i bakgrunden under färd. När en bit ska visas tar spelet hänsyn till vilka träd som har fällts och vad som byggts sedan beräkningen började. Gräs, hjulspår och skuggor har kvar samma detaljnivå. I det separata provet med `--coverage` var hela marken klar i samtliga 406 bilder.

### Körprov med 160 motorlinjer i drift

Tre turer per färdsätt i `939f0b3` och tre efter ändringarna. Vi använde [samma provsträcka](README.md#mät-bildtider) med `--demo=skapbil --travel --active`, 5 216 byggdelar, 120 uppvärmningsbilder och `--prof` på första turen i varje serie. Godot 4.7.2, Vulkan Forward+, RTX 2070 SUPER, 1 600 × 900 och fri bildfrekvens. Tabellen visar medianen för de tre turerna. Antalen bilder summeras över alla tre.

| ×4 | Bilder/s före → efter | p95 i ms före → efter | Bilder över 20 ms före → efter | Simuleringssteg/s före → efter |
|---|---:|---:|---:|---:|
| Till fots, 48 rutor | 92,2 → 113,2 | 15,81 → 12,83 | 7/555 → 3/684 | 79,1 → 80,1 |
| Flakbil, 76 rutor | 74,1 → 79,2 | 20,04 → 17,29 | 14/281 → 6/309 | 77,9 → 79,1 |
| Skåplastbil, 76 rutor | 67,8 → 75,3 | 20,57 → 18,34 | 28/296 → 8/333 | 77,7 → 80,0 |

Andelen bilder över 20 ms sjönk från 49 av 1 132 (4,3 %) till 17 av 1 326 (1,3 %). I skåplastbilen sjönk huvudtrådens genomsnittliga tid för landskapet från 0,97 till 0,12 ms per bild och för fabriksanimationer från 2,10 till 1,67 ms. Båda bilarna ligger fortfarande över 16,7 ms i p95. Testfabriken har ingen autosparning.

### Körprov med autosparning i en sen fabrik

En separat spelvärld med 4 433 byggdelar, 23 lärlingar och 15 distributionsfordon fick en egen sparfil. I varje version körde vi fem varv med 42 rutor per färdsätt i ×4. Före varje sträcka fick kameran 100 bilder att komma på plats. En autosparning utlöstes på varje sträcka för att få med även den korta pausen. Det gör att långsamma bilder är överrepresenterade jämfört med vanlig körning.

| ×4 | Bilder/s i median före → efter | Bilder över 20 ms före → efter | Simuleringssteg/s i median före → efter |
|---|---:|---:|---:|
| Till fots | 71,3 → 73,4 | 8/471 → 6/486 | 75,8 → 77,1 |
| Flakbil | 59,3 → 60,8 | 19/179 → 11/185 | 65,7 → 68,0 |
| Skåplastbil | 60,8 → 61,3 | 24/262 → 12/270 | 66,2 → 67,9 |

Efter ändringen tog förberedelsen för autosparning i median 14,96 ms. Själva filskrivningen sker i bakgrunden. Alla 15 bildrutor där en sparning startade tog mer än 20 ms. Försök med andra sätt att kopiera spelvärlden gav ojämna resultat och ingår inte i ändringen. Båda versionerna läste tillbaka sina sparfiler med alla 4 433 byggdelar.

### Autosparning och simulering i ×4

I uppföljningen jämförde vi `0620ae8` med den nya versionen i samma fabrik med 4 433 delar. Lärlingarna söker nu bland de lager som har rätt vara inom räckhåll. Vid lika avstånd avgör samma turordning som tidigare. Varje sökning utgår från det aktuella lagersaldot och andra lärlingars bokningar. Transportbandens simulering kan också hoppa över delar som redan hanteras av andra system.

Vi körde fem turer per färdsätt och version vid 1 600 × 900 på samma dator som ovan. Varje tur började efter 100 uppvärmningsbilder och omfattade 42 rutor med en autosparning under färd. Tabellen visar medianen per färdsätt och det sammanlagda antalet långsamma bilder. Vid ×4 ska fabriken hinna med 80 simuleringssteg per sekund.

| Färdsätt | Bilder/s före → efter | p95 i ms före → efter | Bilder över 20 ms före → efter | Steg/s före → efter |
|---|---:|---:|---:|---:|
| Till fots | 74,6 → 94,2 | 16,92 → 13,24 | 8/490 → 0/634 | 77,1 → 79,9 |
| Flakbil | 60,5 → 71,9 | 20,82 → 19,18 | 17/181 → 11/221 | 67,2 → 78,2 |
| Skåplastbil | 62,3 → 71,4 | 21,44 → 18,28 | 19/267 → 4/319 | 68,3 → 79,3 |

Andelen bilder över 20 ms sjönk från 44 av 938 (4,7 %) till 15 av 1 174 (1,3 %). Antalet bilder där simuleringen nådde sin tidsgräns sjönk från 415 till 3. Båda fordonen har fortfarande enstaka ryck.

**Autosparningen** tog tidigare 15,12 ms i median på huvudtråden när den startade. Nu tar den 6,26 ms. Hela bilden där sparningen började gick från 31,07 till 18,73 ms i median. Sex av de femton bilderna tog fortfarande över 20 ms.

I fabriker med minst 700 delar förbereder spelet kopior av vilande band under de sista två sekunderna före sparning. Om ett band ändras kopieras det på nytt. En tung bild kan skjuta upp starten med upp till 100 ms. Spelet sparar fortfarande var tionde sekund och tråden som skriver filen frigör också kopian.

**Kontroll av spelvärlden.** Utan grafik sjönk snittiden per simuleringssteg från 5,26 till 3,21 ms under 1 600 steg efter 80 uppvärmningssteg. Alla 40 kontrollsummor stämde mot den tidigare versionen. I 13 jämförelser gav den förberedda kopian exakt samma spartext som en direkt sparning. Den sista filen från körprovet gick att läsa tillbaka med alla 4 433 delar. I ett separat prov med 160 motorlinjer och 5 216 delar var marken på plats i alla 436 bilder.

### Flakbilen och terminalerna

På två ställen längs flakbilens väg kom lager med tryckkärl och savbark in i bild. Första gången spelet visade respektive terminal tog arbetet med lagret 6,30 respektive 6,22 ms. Genom att bygga takskylten av en gemensam kub i olika storlekar sjönk tiderna till 0,39 respektive 0,44 ms. Det här mättes separat för de två lagren. Skyltarnas mått, färger och lampor är kvar.

Varor som står i kö på ett band återanvänder sitt beräknade slutläge. Framför kajen styr ordern fortfarande var lasten stannar. Ett lager kan vänta tills en utgång får ett ledigt band. När rören byggs om räknar spelet ut vilka nät maskinerna når och fördelar om vätskan. Så länge nät, vätskesort och mängd är oförändrade kan fördelningen ligga kvar.

Vi jämförde med `026f524` i fabriken med 4 433 delar. Samma upplägg som ovan med fem turer per färdsätt i ×4, 42 rutor, 100 uppvärmningsbilder och en autosparning per tur vid 1 600 × 900. Tabellen visar medianen av de fem turernas bildfrekvens och p95 samt det sammanlagda antalet långsamma bilder.

| Färdsätt | Bilder/s före → efter | p95 i ms före → efter | Bilder över 20 ms före → efter |
|---|---:|---:|---:|
| Till fots | 105,0 → 107,6 | 12,47 → 11,74 | 0/692 → 0/724 |
| Flakbil | 73,0 → 80,9 | 18,48 → 16,09 | 2/225 → 0/249 |
| Skåplastbil | 74,9 → 79,4 | 17,23 → 15,96 | 9/321 → 0/351 |

Totalt tog 11 av 1 238 bilder över 20 ms före ändringarna och 0 av 1 324 i slutprovet. Båda körningarna gav 1 120 simuleringssteg på cirka 14,1 sekunder. En tidigare provkörning med de nya skyltarna gav två bilder över 20 ms. I det separata demoprovet med 160 motorlinjer tog tre av 494 bilder över 20 ms. Marken syntes i alla bilder. Enstaka ryck kan alltså fortfarande förekomma.

Utan grafik sjönk snittiden per simuleringssteg från 3,19 till 2,89 ms och p95 från 4,59 till 3,66 ms. Efter 80 uppvärmningssteg stämde alla 40 kontrollsummor under de följande 1 600 stegen. Vid 13 prov gav förberedda och direkta sparningar identisk text. Den separata autosparningen gick att läsa tillbaka med alla 4 433 delar.

### Långprov med 160 motorlinjer

Här är målet att se om samma fabrik tappar fart med tiden och var de riktigt långa bildrutorna uppstår. [Körkommandot](README.md#längre-spelpass-i-en-aktiv-fabrik) använder en egen demovärld med 5 216 delar. Alla 160 motorlinjer får påfyllning och deras färdiga motorer hämtas vid varje byte av färdsätt. Spelaren rör sig i båda riktningarna över samma 74 rutor med en svängande kamera. Testet vänder fordonet vid ändpunkterna. Bara första starten har uppvärmning. Spelet autosparar som vanligt var tionde sekund.

Vi jämförde sex varv på `d2fe818` med de första sex i det längre provet efter ändringarna. Båda tog cirka 187 sekunder och gav 23 840 hämtade motorer. Testet kördes i ×4 med Godot 4.7.2, Vulkan och RTX 2070 SUPER i 1 600 × 900. Bildfrekvensen avser alla uppmätta bilder delat med tiden för färdsättet. p95 är medianen av varvens p95.

| Färdsätt | Bilder/s före → efter | p95 i ms före → efter | Bilder över 20 ms före → efter |
|---|---:|---:|---:|
| Till fots | 108,5 → 114,2 | 13,28 → 12,64 | 71/8 060 → 30/8 470 |
| Flakbil | 69,4 → 72,3 | 19,63 → 18,45 | 190/4 173 → 143/4 355 |
| Skåplastbil | 58,3 → 60,5 | 22,99 → 22,33 | 405/3 049 → 311/3 174 |

Totalt sjönk andelen bilder över 20 ms från 4,36 % till 3,03 %. Antalet bilder över 33,33 ms sjönk från 23 till 10. Simuleringen hann med i snitt 79,41 respektive 79,64 av 80 steg/s. Skåplastbilen har fortfarande flest långsamma bilder.

**Varuflöden.** Var hundrade simuleringssteg kunde 320 band mata in råvaror samtidigt som alla 160 kopiorna lämnade ifrån sig motorer. Nu hittar bandet rätt mottagare direkt. Containern använder både ruta och riktning för att skilja inportar åt. Den kontrollerar utportarna först när en hel vara är klar eller det kan finnas last kvar efter ett stopp.

**Autosparning.** Spelet förbereder nu även band i rörelse. I sparögonblicket uppdaterar det last, läge och turordning vid sammanfogningar på de band som kan ha ändrats. En kö som stått still får behålla sin förberedda kopia. För de 18 sparningarna per version sjönk mediantiden på huvudtråden från 12,27 till 8,92 ms. Hela bilden där sparningen startade gick från 24,84 till 21,73 ms.

**Kontroll av förloppet.** I ett separat prov utan grafik sjönk p99 för 1 600 simuleringssteg från 10,81 till 8,62 ms. Alla 40 kontrollsummor mot den tidigare versionen stämde. De 16 förberedda sparningarna gav exakt samma text som direkta sparningar vid samma steg.

I en annan fabrik med 4 433 delar står fler band stilla. Där jämfördes tre sätt att förbereda sparningen vid 15 tidpunkter i samma förlopp. Vi växlade vilken variant som kördes först. Att göra en sista uppdatering av alla band tog 7,99 ms i median. Den tidigare metoden tog 6,44 ms och den valda lösningen tog 5,71 ms. Tiderna gäller kopian i minnet. Alla varianter gav samma spartext som en direkt sparning och samma kontrollsummor.

#### Håller farten i sig?

Efter ändringarna fortsatte samma fabrik i totalt tio varv. På 5 min 12 s i verklig tid gick 20 min 40 s i spelet. Vi hämtade 39 680 motorer och alla 160 linjer arbetade vid samtliga 30 kontroller. Spelet autosparade 31 gånger. Den sista filen öppnades på rätt simuleringssteg med alla 5 216 delar och kördes vidare en spelsekund. Marken var på plats i alla 26 572 uppmätta bilder.

Första varvet värmer upp modellen och terrängen. Jämförelsen nedan gäller samma delar av provet efter uppvärmning och i slutet. Minnet mättes på samma plats efter gångsträckan på varv 2 och 10.

| Mått | Varv 2–4 | Varv 8–10 |
|---|---:|---:|
| Bilder/s till fots | 112,4 | 111,9 |
| Bilder/s med flakbil | 71,9 | 72,4 |
| Bilder/s med skåplastbil | 60,4 | 60,8 |
| Simuleringssteg/s | 79,65 | 79,63 |
| Andel bilder över 20 ms | 3,09 % | 2,84 % |

Godots minnesmätare visade 887,1 respektive 887,4 MiB och grafikminnet 576,3 respektive 576,4 MiB. Inget tydligt farttapp eller växande minnesbehov syntes under passet. Enstaka ryck finns kvar. Av 15 bilder över 33,33 ms under de tio varven kom alla i skåplastbilen. Längsta bilden tog 42,4 ms.

### Skåplastbilen och lagerskyltarna

Förra långprovet gav 15 bilder över 33,33 ms, alla i skåplastbilen. Tolv av dem kom på samma steg i den återkommande produktionscykeln. När många lager ändrade saldo i samma bild hade spelet både mycket att göra i simuleringen och många siffror att rita om.

Kameran kunde stanna precis under gränsen för översiktsvy när den zoomade ut till 1,9. Det gjorde att den ibland visade små siffror, fläktar och namn som skulle ha ersatts av översiktens markeringar. Nu når den valt zoomläge från båda håll.

I närvyn får vanliga lagerskyltar i en tät fabrik uppdateras i fem grupper. En skylt som kommer in i kamerans uppdateringsområde får sitt aktuella värde omedelbart. Saldot på en skylt som redan syns kan släpa upp till fyra bilder. Själva lagret ändras i samma simuleringssteg som förut. Dessutom återanvänder fordonen platserna i lastpanelen och vanliga lager håller reda på bandet vid utgången. Terrängen förbereds även i färdriktningen utifrån hur långt bilen hinner på 0,2 sekunder.

#### Jämförelse över tio varv

Vi körde samma [långprov](README.md#längre-spelpass-i-en-aktiv-fabrik) på samma dator som ovan, med 160 motorlinjer i ×4. Utgångsversionen var `8783a41`. Mätvärdena gäller bara delarna av varje varv där skåplastbilen körs. För p95 och p99 används medianen av de tio varvens värden.

| Mått i skåplastbilen | Före | Efter |
|---|---:|---:|
| Bilder per sekund | 60,6 | 74,8 |
| Bildtid p95 | 22,33 ms | 18,16 ms |
| Bildtid p99 | 27,88 ms | 22,07 ms |
| Längsta bildtid | 42,40 ms | 34,06 ms |
| Bilder över 20 ms | 494 av 5 297 (9,33 %) | 169 av 6 526 (2,59 %) |
| Bilder över 33,33 ms | 15 | 1 |
| Simuleringssteg per sekund | 79,16 | 79,82 |

Den enda bilden över 33,33 ms kom på varv fyra, när många linjer levererade samtidigt. Ingen autosparning pågick i den bilden. Alla 160 linjer var aktiva vid samtliga 30 kontroller. Spelet autosparade 31 gånger och kunde fortsätta från den sista sparningen. Marken var på plats i alla 26 508 bilder.

Hela passet med gång och båda bilarna låg på 85,2 bilder/s jämfört med 85,3 tidigare. Flakbilens snitt var lägre i det här provet (68,6 mot 72,1 bilder/s). Andelen bilder över 20 ms för hela passet sjönk från 2,98 % till 1,97 %.

Vi upprepade provet i tre varv efter en rättning för lager utan utgång. Då låg flakbilen på 72,4 bilder/s och skåplastbilen på 78,4. I skåplastbilen tog 20 av 2 056 bilder över 20 ms. Den längsta tog 26,07 ms. Ett så kort prov kan inte avgöra om flakbilen tappar fart vid längre spel.

#### Närvy och sparad fabrik

Med `--truck-only --truck-zoom=1.86 --rounds=5` syns lagersiffrorna också under körning. De fem varven gav 61,5 bilder/s. Av 2 683 bilder tog 283 mer än 20 ms och ingen mer än 33,33 ms. Längsta bilden tog 31,18 ms. I ett tidigare prov med extra mätpunkter vid samma zoom tog fem bilder på tre varv över 33,33 ms. Den längsta tog 41,96 ms. I närvyn finns alltså fortfarande korta ojämnheter.

Som en separat kontroll kördes fem korta sträckor på 42 rutor i en kopia av en sparad fabrik med 4 433 delar. Kameran började varje körning i översiktsvy vid zoom 1,9. Varje sträcka innehöll en autosparning till en tillfällig fil. Av 307 bilder tog 9 över 20 ms. Den längsta tog 26,02 ms och sammanföll med en autosparning. Provfilen gick att öppna med samtliga delar.

I ett separat test utan grafik gav 1 600 simuleringssteg i motorfabriken samma 40 kontrollsummor som tidigare. Vid 16 sparningar blev texten från en förberedd kopia identisk med texten från en direkt sparning.

## Körprov i en sparad fabrik · 19 december

En kopia av en pågående fabrik med 1 068 byggdelar, 20 lärlingar, fyra distributionsfordon och en packbil kördes vid ×4. Före ändringen användes `3373026`. Godot 4.7.2, Vulkan Forward+, RTX 2070 SUPER, fri bildfrekvens och avstängt ljud. Windows gav spelytan 2 560 × 1 421 vid begärda 2 560 × 1 440. Vi mätte även vid 1 600 × 900.

Varje prov börjar efter 100 uppvärmningsbilder. Kameran svänger vid fabriken och i utzoomat läge i 540 bilder vardera. Gång och fordon följer samma sträcka på 42 rutor förbi två lager. Flakbil och skåplastbil lades till tillfälligt i testvärlden. Varje delprov utlöser en autosparning till en separat fil. Efteråt läses den sista sparningen in igen.

| ×4 | Bilder/s i stora vyn | p99 i ms | Längsta bildruta i ms | p99 i ms vid 1 600 × 900 |
|---|---:|---:|---:|---:|
| Vid fabriken | 121,6 → 121,7 | 12,90 → 11,85 | 14,50 → 13,48 | 13,32 → 10,79 |
| Till fots | 118,9 → 122,7 | 12,15 → 10,87 | 15,04 → 12,76 | 11,83 → 10,87 |
| Bil | 107,9 → 108,2 | 14,66 → 13,09 | 18,80 → 15,57 | 13,69 → 14,17 |
| Flakbil | 105,4 → 110,0 | 21,21 → 13,91 | 21,97 → 14,27 | 22,42 → 12,81 |
| Skåplastbil | 102,7 → 107,0 | 19,06 → 13,47 | 27,25 → 14,21 | 14,25 → 14,86 |
| Utzoomad vy | 112,4 → 113,8 | 12,32 → 13,86 | 15,47 → 17,99 | 11,98 → 10,95 |

99 procent av bildrutorna ryms inom tiden i p99-kolumnen. De två körningarna tillsammans gick från 10 av 5 309 bilder över 20 ms till 0 av 5 467. Simuleringen höll cirka 80 steg/s genom hela provet. Enstaka mätvärden varierar mellan körningar, särskilt i utzoomat läge.

- **Lastpanelen** behåller nu knapparna på vägen mellan vanliga lager. Förr byggdes panelen om fyra gånger på provsträckan, med toppar på drygt 9 ms. Knappar och hjälptexter följer det aktuella lagret eller ryggsäcken.
- **Lärlingar** hittar hämtställe och kontrollerar byggmaterial i samma sökning. Fordon som söker en omväg använder gångnätets hinder när nätet är tillgängligt. Bara vyn som kameran visar animeras. Både ritbordet och världen fortsätter simulera.
- **Autosparningen** delar färdiga ritningsversioner och avslutade elmätningar med den läsande tråden. Medianen för arbetet på spelets huvudtråd gick från 5,76 till 4,39 ms i de tolv delproven. Själva filskrivningen sker i bakgrunden.
- **Kontroll av spelregler** med samma sparning och 80 uppvärmningssteg gav samma kontrollsumma efter ytterligare 400, 800, 1 200 och 1 600 steg. I de tre sista intervallen sjönk medeltiden per steg från 1,54 till 1,29 ms.

## Flyt i stora fabriker · 19 december

Det största hindret vid ×4 var kön in i en arbetande container. När den drog en hundradels vara väcktes banden på nytt, trots att nästa hela vara fortfarande inte fick plats. Nu väcks kön när någon inport faktiskt får plats. Lagret väntar också när bandet ut är upptaget. Ett plock från bandet väcker lagret direkt. Testet jämför 150 steg med en kontrollfabrik som prövar alla köer i varje steg, även vid strömavbrott, halv effekt och plock.

Kameran räknar bara på varor inom bildens markyta med marginal för broar. En skuggkarta täcker den yta som syns. Vid körning mellan vanliga lager behåller lastpanelen sina tjugo platser. Ett klickprov följer bilen mellan två lager med exakt samma saldo och kontrollerar vart varorna flyttas.

### Körprov med 160 motorlinjer

Godot 4.7.2, Vulkan Forward+, RTX 2070 SUPER, 1 600 × 900, bildfrekvensen fri. Samma färd före ändringen (`feb2e7c`) och efter i det uppackade Windows-paketet. `--demo=skapbil --travel --active` har 5 216 byggdelar. Linjerna får el och råvaror, matar färdiga motorer till lager och arbetar samtidigt som kameran svänger. Minikartan följer spelaren. Varje mätning börjar efter 120 uppvärmningsbilder. Spelarens sparfil och autosparande ingår inte.

| ×4 | Bilder/s före → efter | p95 i ms före → efter | Bilder över 20 ms före → efter | Simuleringssteg/s före → efter |
|---|---:|---:|---:|---:|
| Till fots, 48 rutor | 51,8 → 103,0 | 23,09 → 14,76 | 124/415 → 9/823 | 51,8 → 80,0 |
| Flakbil, 76 rutor | 44,0 → 74,3 | 34,97 → 19,75 | 158/225 → 17/380 | 44,0 → 79,2 |
| Skåplastbil, 76 rutor | 44,3 → 69,5 | 34,17 → 20,91 | 198/263 → 27/414 | 44,3 → 78,6 |

95 procent av bilderna ryms inom tiden i p95-kolumnen. Totalt tog 53 av 1 617 bilder mer än 20 ms, mot 480 av 903 tidigare. Simuleringen siktar på 80 steg/s vid ×4. Fordonen ligger ännu över målet på 16,7 ms i p95. En tidigare körning före den sista justeringen av elkartan gav 15,32 / 19,15 / 20,81 ms på samma sträckor.

### Jämförelse med många driftstopp

Här kör 192 slutna bandslingor med 2 304 varor. De extra containrarna och borrarna saknar el. Det belastar bland annat hanteringen av 576 driftstopp. Körproven följer samma bana som ovan. Menyproven mäter 600 bilder per vy efter uppvärmning. Kameran svänger medan fabriken arbetar i bakgrunden.

| Prov | p95 i ms ×1 före → efter | p95 i ms ×4 före → efter | Bilder över 20 ms i ×4 före → efter |
|---|---:|---:|---:|
| Till fots | 12,94 → 9,00 | 15,60 → 11,74 | 5/677 → 0/981 |
| Flakbil | 16,53 → 13,13 | 19,13 → 13,86 | 11/348 → 2/491 |
| Skåplastbil | 15,86 → 12,18 | 20,08 → 14,30 | 21/413 → 0/553 |
| Sex bärare i transportvyn | 14,42 → 11,14 | 22,89 → 12,00 | 93/600 → 0/600 |
| Fordonslistan på kartan | 14,02 → 12,09 | 16,07 → 13,04 | 0/600 → 0/600 |
| Elkarta | 19,70 → 12,44 | 23,30 → 13,74 | 79/600 → 0/600 |
| Elöversikt | 13,77 → 11,52 | 17,57 → 13,15 | 6/600 → 0/600 |

Elkartan använder samma cirkel för många markörer och ritar kryssen tillsammans. Alla fyra vyerna höll cirka 80 steg/s i ×4 efter ändringen. Provet mäter de öppna vyerna. Tiden för första öppningen och autosparande behöver följas upp separat i en sen fabrik.

## Jämförelse av servorecept · 18 december

I den tidigare jämförelsen av servorecept gick båda automatiserade omgångarna från ett nytt garage till tio plåtar på månen. Testspelaren går, kör, hämtar material, bygger, forskar, sparar och laddar. Den tillverkar ofta en serie i taget och återanvänder utrustningen. I båda fallen blev alla kunder klara efter 29 forskningsprojekt och 213 byggdelar.

| Mått | Servopar | Enkelt servorecept |
|---|---:|---:|
| Till tio plåtar på månen | 4 h 55 min 44 s | 5 h 08 min 41 s |
| Uttrycklig väntan i testet | 4 h 18 min 26 s | 4 h 31 min 15 s |
| Sträcka till fots | 11 374 rutor | 11 428 rutor |
| Sträcka med bil | 2 026 rutor | 2 026 rutor |

Tiderna är **simulerad speltid**. Väntan betyder att testet inväntade ett villkor, till exempel en full buffert. En människa kan bygga parallellt, snabba på tiden eller behöva tid att tänka. En längre etapp kan vara rolig. De här mätningarna pekar ut situationer att undersöka i speltest. De mäter varken mänsklig väntetid eller hur många som skulle sluta spela.

## Genomgång från första klicket till fritt spel

| Etapp | Observation och risk | Ändrat eller värt att prova |
|---|---|---|
| 1. Garaget | De tre första beställningarna tog 7 min 7 s. Ett felvänt band kan likna utebliven produktion. | Behåll **Visa stopp** och den fria första kopian. Se om en ny spelare hittar borren och får fram första motorn utan hjälp. |
| 2. Motorer och el | Den längsta väntan var 8 min 46 s för 138 motorer. En kraftkälla i fel nät kan ge överskott samtidigt som en borr står still. | [Elöversikten](screenshots/eloversikt.png) särredovisar förbrukning, behov, tillgång och brist. Ett klick leder till det berörda nätet. När kajen håller takten kan rådgivaren tipsa om nästa projekt. |
| 3. Kretskort och stål | Första stålserien kan räcka till den aktuella uppgiften men lämna lite över för nästa bygge. Det är lätt att förbise en alternativ montering. | Receptvalet visar varans ikon och insatsvarorna. Vid nästa omgång kan rådgivaren visa hur linjen kan stå kvar och fylla på efter uttag. |
| 4. Fler lager, transporter och lärlingar | I spelprovet låg 72 min 30 s mellan Lager och Godsfordon. De hör till olika grenar. En spelare kan därför missa en gemensam belöning. | [Byggraden visar vad som återstår](screenshots/centrallager-krav.png). [Båda projekten visar när centrallagret är klart](screenshots/centrallager-klart.png). Rådgivaren kan även visa vägen till packbilen. |
| 5. Sondmoduler | Den som ser att en servolinje fungerar kan ändå missa att takten är för låg. Servopar sparade 12 min 57 s över hela provet. | Visa vad ett receptbyte ger i en befintlig montering. Bekräfta i speltest att spelaren förstår att en fungerande linje går att förbättra utan att rivas. |
| 6. Optik och navigatorer | Etappen tog 70 min 33 s. Mellan order 6 och 7 gick 79 min 38 s, med andra uppdrag under tiden. Att bara visa en saknad laser förklarar inte varför den saknas. | [Rådgivaren visar båda delarna och leder till nästa ingrediens](screenshots/radgivare-delar.png). Delmålet visar delarna till ett exemplar. Kontrollera att spelaren hittar vägen till det som saknas. |
| 7. Hallar och månlandare | Själva etappen tog knappt sex minuter efter förberedelserna. Att en ändring påverkar flera kopior kan vara svårt att förutse. | Testa om spelaren kan ange vilka kopior som uppdateras, stoppa en uppdatering och hitta en saknad import med befintliga verktyg. |
| 8. Odling och bränsle | Testspelaren skördade 14 omgångar med åtta bäddar och återplanterade 13 gånger. Det går att automatisera. | Efter två handskördar påminner rådgivaren om skördaren där den kan göra nytta. Genvägen leder till forskning eller verktyget. Prova om spelaren väljer att automatisera. |
| 9. Bauxit och utposter | Här går en större andel av tiden åt till förflyttning och bygge. Att glömma en byggdel kan ge en lång returresa. | [Råd om packbil och forskning](screenshots/radgivare-flera.png) öppnar rätt vy med ett klick. Testa om en spelare långt hemifrån själv kan beställa plåt, hitta ett reserverat saldo och lösa en blockerad rutt. |
| 10. Is, batterier och Jordens sista order | Längsta enskilda väntan var 12 min 20 s på is. Det gick 1 h 52 min 40 s mellan order 7 och 8. En extra vara kan blockera en blandad infart när kvoten är fylld. | Behåll [stoppet vid kajen](screenshots/kajstopp.png). Prova att i **Kaj · Behov** markera första blockerande varan med **Ta från bandet** eller **Sortera före kajen**. [Nästa lastminut](screenshots/lastminut.png) visar hur många varor som återstår. |
| 11. Månen och därefter | Målet nåddes 65 s efter att order 8 blev klar. I fritt spel tog kajen inte längre emot sondmoduler. Det gamla rekordmåttet kunde därför stå still. | Rekordet följer nu färdiga sondmoduler från faktiska fabriksutgångar. Lagring fungerar. Provkörning, ren vidaretransport och omlastning ger inga rekord. |

## Risker som går genom hela spelet

**Falska löften om framsteg.** I en separat kopia av en pågående fabrik var en hämtning av alla 20 stål till Tryckkärl bokad hos en lärling utan väg. Under en minut kom inget fram. Efter ändringen släpptes bokningen och en annan lärling tog över. Forskningen blev klar på 13,8 spelsekunder med oförändrad ryggsäck. En lärling som redan bär varor behåller lasten när vägen spärras.

**För många samtidiga råd.** I provet för sondmoduler syntes sex driftstopp samtidigt som order, rådgivare och monteringsplan konkurrerade om utrymmet. Ett huvudråd, en bläddringsbar forskningsrad och ett kort packbilsråd får nu plats i samma kort. Kontrollera om spelaren kan skilja ett stopp från ett valfritt förbättringsförslag. Inga köp, forskningsstarter eller inlämningar görs av råden.

**Upprepning.** Rådgivarens huvudtext avlästes var tionde spelsekund vid 1 774 tillfällen. Den längsta följden av samma text var 21 minuter, om servo medan testet gjorde annat. Ett tidigare råd om laser hade legat kvar i 52 min 30 s. Det är fortfarande möjligt att få samma råd länge. Låt spelaren välja ett eget mål innan fler automatiska påminnelser läggs till.

**Återkomst och misstag.** Öppna en sen sparning på [Välkommen tillbaka](screenshots/valkommen-tillbaka.png). Ge spelaren 30 sekunder att beskriva nästa mål och vad som hindrar det. Följ om spelaren hittar sitt aktiva projekt, kan se vad som väntar på leverans och kan återställa ett rivet band. Prova en äldre sparning, en blockerad lagerförbindelse och en gemensam fabrik där en annan spelare just flyttat lagret. Detta är fortsatta testfall för människor.

**Flyt.** Vid 1 600 × 900 på RTX 2070 SUPER mättes 600 bilder efter 120 uppvärmningsbilder per vy. I det mindre fordonsprovet låg 95:e percentilen på 14,23 ms vid körning. I fordonsvyn med 5 280 delar blev den 27,22 ms. I transportprovet med 5 323 delar och sex bärare blev den 18,21 / 17,27 / 19,50 ms vid ×1 / ×2 / ×4. Ett omprov efter ändringarna gav 13,19 / 14,01 / 22,18 ms för samma transportprov. Vid fyrdubbel fart hamnade båda körningarna över målet på 16,7 ms. Eftersom körningarna varierar behövs fler mätningar med lika bakgrundslast för att skilja simulering, kartlager, fordonsritning och menyer åt.

## Prioritering före 1.0

1. **Följ det första valet.** Vid andra serien kan spelaren nu öppna Basproduktion direkt från ett råd. Prova om en ny spelare hittar sin ritning, kopplar ett eget band till lagret och börjar på nästa bygge. Kontrollera särskilt om en väntande vara vid uppnått mål uppfattas som ett fel.
2. **Följ upp körning i en sen fabrik.** Upprepa provsträckan vid ×4 med en stor sparfil, många leveranser och autosparande. Följ särskilt vad som händer under de långsammaste bilderna.
3. **Prova en sen sparning med en ny spelare.** Be spelaren få igång en stålleverans, hitta det strömlösa nätet och förklara vad som återstår till månlasten. Anteckna första punkt där spelaren behöver en muntlig ledtråd. Ge delmål där spelaren förlorar riktningen.
4. **Spela från början utan hjälp.** Prova först med standardinställningarna, sedan med rådgivaren avstängd. Observera det första egna initiativet under en väntan, om centrallagret upptäcks och om spelaren väljer att fortsätta efter månplåtarna.

Håll kundfinansiering till 1.1 och de större elidéerna till 1.5 enligt planen. Den närmaste frågan är om spelarna hittar och får glädje av de möjligheter som redan finns.

## Underlag

Se [genomspelningsprotokollet](GENOMSPELNING.md) och [spelguiden](README.md). Kör `tests/campaign.gd` med `--timings` och `--capture=<befintlig katalog>`. Upprepa med `--single-servos` för jämförelsen. För bildtider används `tests/frame_times.gd` med `--demo=transport --large`, `--demo=skapbil --large` och `--demo=skapbil --travel` med och utan `--active`. Spelarens sparfil ingår inte i testmaterialet.
