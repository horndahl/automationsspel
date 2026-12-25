# Skala 3D

Skala är ett automatiseringsspel i Godot 4.7. Världen kombinerar modeller från Blender med maskiner, fyndigheter och varor som byggs direkt i Godot.

Spelets regel: **en färdig fabrik blir en maskin.** Det du bygger i arbetsbänken förseglas till en container som du ställer ut i världen. Förbättrar du originalet på ritbordet följer alla kopior med i en våg.

- Projekt: P-0031, uppgifterna T-0006 (motorprov) och T-0007 (hela spelet)
- Den tidigare webbversionen finns i `../skala/`. Spelreglerna för 3D-versionen ligger i `scripts/sim/`.

![Fabriken vid sjön med en rörbro över bandet och två markerade röranslutningar](screenshots/rorbro-bygg.png)

## Första halvtimmen

När du fått ihop **20 motorer** kan du välja **Försegla bänken** vid arbetsbänken i garaget. Hela linjen blir en container. Ställ ut den första kopian gratis, anslut borrarna med band och ordna el. När en motor lämnar containern får du en kort bekräftelse ovanför byggraden. Du kan läsa den igen under **Meddelanden (J)**.

Medan motorerna samlas kan du forska fram **Lärling**. Rådgivarens genväg tar dig till forskningen, byggverktyget eller en ledig lärling beroende på hur långt du har kommit. Du kan stänga av råden i inställningarna.

1. Ställ lärlingen nära ett malmfält. Välj **Visa en syssla**.
2. Håll vänster musknapp på malmen. Klicka på ett lager om du vill att lärlingen ska lämna där varje vända.
3. Kontrollera de numrerade stegen och välj **Klar**. Nu upprepar lärlingen arbetet.

[Se hur lärlingen tar över](screenshots/forsta-sysslan.png). Prova att dra ett band från lagret till en egen plåtlinje. Om du redan har en plåtlinje kan du använda samma ritning igen. Välj en av kopiorna, öppna ritbordet och lägg till en press med egna band och en delare. Försegla igen för att granska kostnaden och välja om kopiorna ska uppdateras.

[Se skillnaden när båda kopiorna fått en ny press](screenshots/forsta-andringen.png). Kapaciteten kommer från provkörningen. Den verkliga takten beror på tillgången på metall, el och plats på bandet. Du kan följa den i **Produktion (T)**.

## Detaljer i verkstaden och fabriken

I [Verkstadslaget](Prova/Prova-verkstadslag.cmd) står fyra lediga lärlingar vid garaget. Välj en så hälsar den. Öppna **L** för att hitta samma hjälm i listan. Välj **Visa** på lärling 5 eller 6 och följ metallen från fältet till lagret. Du kan också ge de andra samma syssla.

![Lärlingarna hälsar vid Uppfinnarverkstaden](screenshots/larlingslag.png)

[Titta närmare på garaget och fordonen](screenshots/verkstadslag.png). Nycklarna på verktygstavlan återkommer som märken på bilar och lastkaj. På maskinerna syns samma mätstickor och beslag som på ritbordet.

I [Skogsbrynet](Prova/Prova-skogsbrynet.cmd) hugger tre lärlingar ved vid sjön. Följ flakmopeden från deras lager till vedpannan som driver fältreläet. Efter några vändor syns både hjulspåren och stigen genom gräset. När trafiken upphör växer spåren igen. De börjar om varje gång du laddar spelet.

![Vedtransporten mellan skogsbrynet och fältreläet](screenshots/skogsbrynet.png)

Med dygnsväxling på tänds lärlingarnas arbetsljus och fordonens strålkastare [när skymningen faller](screenshots/skogsbrynet-kvall.png).

På bänken i garaget ligger en blå ritning bredvid skruvstädet. Tryck **E** vid bänken så hittar du samma skiss intill byggytan. Här kan du följa en bit malm från luckan med pilen, genom maskinerna och hela vägen till förrådet.

När du förseglar ritningen viks verkstaden ihop till en låda. Du känner igen ritbordets orange hörnbeslag och ljusa mätskala även när du placerar ut den. På taket sitter miniatyrer av upp till tre olika varor som just den kopian tillverkar. Fläktarna snurrar och det kommer små pustar ur ventilationen när den arbetar.

Öppna [Fabriken i en låda](Prova/Prova-verkstadsmodell.cmd) för att se två motorlinjer bredvid varandra. Välj en låda och tryck **I** för att lyfta av eller sätta tillbaka skalet. Följ metallen och kopparn från portarna till monteringen. Prova samma sak med en hall för att se containrarna inuti.

![En öppen motorlinje och en förseglad kopia](screenshots/verkstadsmodell.png)

[Se arbetsbänken med en motorlinje](screenshots/verkstadsbord.png) · [Se lastluckorna för metall och koppar](screenshots/lastluckor.png) · [Se fläktarna på fabrikstaket](screenshots/fabrikstak.png)

## Hitta rätt i fabriken

**Elöversikt (F3).** När din första container är förseglad kan du öppna [elöversikten](screenshots/eloversikt.png) under ryggsäcken, i sidomenyn eller på elkartan. Välj en förbrukare eller elkälla för att följa en enskild ritning, maskintyp eller kraftkälla. Välj **Hela fabriken** för att återgå. Klicka på ett nät för att hitta det på kartan.

- **Förbrukning** är effekten som näten fördelar. Maskiner som väntar på varor drar fortfarande el. En tömd borr slutar dra el.
- **Behov** inkluderar maskiner utanför näten. **Tillgång** visar tillgänglig effekt just nu, inklusive aktiva reserver. **Elbrist** räknar ihop det som fattas i varje nät och till maskiner utan anslutning. Två nät kan samtidigt ha överskott och brist.
- **1 min**, **5 min**, **10 min** och **Totalt** följer speltiden. För pekaren över grafen för att läsa av effekt i kW. Förbrukad energi i kWh uppskattas från en mätning per spelsekund. Äldre värden i totalvyn grupperas i tidsintervall. Mätningen sparas med fabriken och börjar vid första mätpunkten i äldre spel.

**Karta (M).** Klicka på en känd fyndighet för att få en pil med varusymbol och avstånd. Pilen följer kameran och försvinner när du kommer fram. Esc avbryter. Inom ett fältreläs cirkel har fjärrbygge företräde. För is, bauxit och litium kan du välja **Visa riktning** när varan är tillgänglig men fältet ännu okänt. Du får ett ungefärligt väderstreck tills du har utforskat platsen.

**Arbetsbänken.** Om du är långt bort under de första beställningarna visar E vägen hem. På bänken kan du välja **Visa stopp** hos rådgivaren. En pil visar vilket band du behöver sätta dit eller vrida. Du gör ändringen med ett klick och kan ångra med Ctrl+Z.

**[Prova motorstoppet](Prova/Prova-motorstopp.cmd).** Pressen skickar plåten förbi monteringen. Välj **Visa stopp**, klicka på [det markerade bandet](screenshots/motorstopp.png) och tryck **1** för att fylla metall- och kopparluckorna med ett klick på vardera. När 20 motorer nått Förråd kan du försegla arbetsbänken. Provet har autosparning avstängd.

**Månbygget.** När landaren är full lyfter den automatiskt. Följ lärlingen som bygger en kopia av plåtlinjen på månen. När kopian har levererat tio plåtar ser du din statistik från hela spelet.

### Under tiden

När linjen går visar rådgivaren ibland ett [frivilligt förslag](screenshots/under-tiden.png). Du kan till exempel börja med kisel och wafer medan motorerna samlas. Tryck på **Basproduktion** för att se vad du behöver. Problem med el eller transporter får förtur.

1. Öppna lagret där motorerna samlas och välj [**Bevaka**](screenshots/bevaka-lager.png).
2. Välj vara och antal. För motorordern kan du använda förslaget **138** om utgående band ännu är frånkopplat. Tryck på **Följ**.
3. Gå vidare med annat arbete. Du får ett besked när målet nås. Klicka på saldot för att hitta tillbaka. Koppla själv in bandet när du vill börja leverera.

En bevakning åt gången gäller under spelpasset. Kryssknappen tar bort den. Varorna är fortfarande fria att använda och lagrets regler fortsätter att gälla.

## Egna byggrader

Ett nytt spel börjar på **Rad 1**. Håll pekaren över en radknapp för att se vilka verktyg du kan välja med siffertangenterna. När du fortsätter spela används senast valda rad. Dina egna verktygsplatser finns kvar även när du startar om från garaget.

[I garaget](screenshots/byggrad-start.png) visar första raden verktygen du kan använda och **Nästa**, med det som låses upp när beställningen är klar. Efter 10 plåt kan du [välja borren från beställningen](screenshots/forsta-borren.png). Ute i världen är standardvalet **Rad 1, tangent 4**. På arbetsbänken väljer samma tangent pressen. Klicka på **Gå ut och välj borr** för att lämna bänken med rätt verktyg i handen.

Genvägen följer borren om du flyttar den och fungerar även om du tagit bort alla dess verktygsplatser. Knappen visar vad som saknas till borren. Du väljer själv var du placerar den på malmen. Efter 30 tråd får du delaren och monteringen. När 20 motorer har nått Förråd kan du försegla arbetsbänken.

- **Visa alla** öppnar hela raden. **Visa färre** återgår till startverktygen. När du förseglar för första gången visas alla platser automatiskt. Egna rader och rad 2 och 3 visas alltid i sin helhet.
- Klicka på **Band**, **Sortera** eller **El** över verktyget för att se gruppens innehåll. Klicka på verktygets bild för att använda det. Gruppen kommer ihåg ditt senaste val under spelet.
- Högerklicka på en plats eller välj [**Anpassa**](screenshots/byggrad.png). Välj en grupp, ett verktyg eller en ritning. **Töm plats** ger en ledig genväg. **Återställ plats** ger ursprungsvalet. Plats 1 är alltid **Välj**.
- Växla mellan tre rader med **Skift + mushjul** eller radknapparna till vänster. Siffertangenterna väljer fortfarande en plats på den aktiva raden. Världen, arbetsbänken och hallen har var sin uppsättning. Inställningarna sparas lokalt i vanliga spel.

## Starta

| Fil | Gör |
| --- | --- |
| `spela.cmd` | startar spelet, eller fortsätter det sparade |
| `spela.cmd -- --new` | startar ett nytt spel. Det skriver över det sparade efter tio sekunder, precis som *Nytt spel*. |
| `spela.cmd -- --demo` | startar med en färdig fabrik: två Motorlinjer som ger 24 motorer/min (sparar inte) |
| `spela.cmd -- --demo=bank` | öppnar arbetsbänken med motorlinjen byggd (sparar inte) |
| `redigera.cmd` | öppnar projektet i Godot-editorn (F5 kör spelet) |
| `testa.cmd` | kör speltesterna utan fönster |
| `modeller.cmd` | genererar om modellerna i `models/` från `blender/make_models.py` |

Vanliga spel sparas automatiskt var tionde sekund och när fönstret stängs. Filen heter `skala3d.sav` och ligger i Godots användarmapp. **Huvudmenyn** (Esc eller *Meny* i menyraden) visas när spelet startar. Den pausar enspelarläget. *Spara spel* skapar en namngiven kopia i mappen `sparade` bredvid `skala3d.sav`. När autosparning är på och speltiden har nått en minut lägger *Nytt spel* och *Ladda spel* först undan omgången under `Auto <datum>`.

### Prova spelet

Öppna mappen [Prova](Prova/) och dubbelklicka på en startfil. Alla demoscenarier körs med autosparning avstängd.

| Startfil | Scenario |
| --- | --- |
| [`Prova-stopp.cmd`](Prova/Prova-stopp.cmd) | öppnar två motorlinjer med tre driftstopp |
| [`Prova-flode.cmd`](Prova/Prova-flode.cmd) | öppnar samma fabrik med flödesvyn på motorlinjen |
| [`Prova-el.cmd`](Prova/Prova-el.cmd) | två motorlinjer inför skymningen. Täck nattens sista 20 kW med den kvarvarande startsnurran. |
| [`Prova-verkstad.cmd`](Prova/Prova-verkstad.cmd) | öppnar [Uppfinnarverkstaden](#forskning) med Bilen på vridbordet och Ugn i kö |
| [`Prova-prototyper.cmd`](Prova/Prova-prototyper.cmd) | [Prova Bandbro och Borr II](#prova-bandbro-och-borr-ii) med Lager i kö |
| [`Prova-ideer.cmd`](Prova/Prova-ideer.cmd) | [Lärlingarnas idéer](#lärlingarnas-idéer) med två färdiga förslag och ett bygge som pågår |
| [`Prova-faltforskning.cmd`](Prova/Prova-faltforskning.cmd) | [Fältforskning](#fältforskning) med provstationen vid bauxitfältet i nordväst |
| [`Prova-ingenjorsprov.cmd`](Prova/Prova-ingenjorsprov.cmd) | [Ingenjörsprov](#ingenjörsprov) med en motorlinje att förbättra på 10 × 6 rutor |
| [`Prova-bandbro.cmd`](Prova/Prova-bandbro.cmd) | visar två korsande band i närbild |
| [`Prova-sortering.cmd`](Prova/Prova-sortering.cmd) | visar koppar och motorer på väg genom en sorterare och en delare |
| [`Prova-insyn.cmd`](Prova/Prova-insyn.cmd) | öppnar två motorlinjer där den nedre saknar koppar |
| [`Prova-verkstadsmodell.cmd`](Prova/Prova-verkstadsmodell.cmd) | visar samma motorlinje med och utan lock. Tryck **I** för att växla. |
| [`Prova-larlingar.cmd`](Prova/Prova-larlingar.cmd) | visar tre lärlingar som delar upp ett malmfält och går runt en solpanel |
| [`Prova-verkstadslag.cmd`](Prova/Prova-verkstadslag.cmd) | visar fyra lediga lärlingar, två gruvarbetare och båda bilmodellerna vid garaget |
| [`Prova-skogsbrynet.cmd`](Prova/Prova-skogsbrynet.cmd) | följ tre vedhuggare och en flakmoped vid sjön från sen eftermiddag till natt |
| [`Prova-skaplastbil.cmd`](Prova/Prova-skaplastbil.cmd) | startar vid Verkstaden med en skåplastbil och en flakbil |
| [`Prova-lastrutt.cmd`](Prova/Prova-lastrutt.cmd) | börjar spela in en [rutt för skåplastbilen](#automatisk-rutt-med-skåplastbilen) vid Verkstaden |
| [`Prova-sondlinjen.cmd`](Prova/Prova-sondlinjen.cmd) | öppnar [sondlinjen](#från-kretskort-till-sondmoduler) med en servolinje att förbättra |
| [`Prova-navigator.cmd`](Prova/Prova-navigator.cmd) | öppnar [navigatorlinjen](#från-sondmoduler-till-slutmontering) med ett glapp på linsbandet |
| [`Prova-packbil.cmd`](Prova/Prova-packbil.cmd) | följ packbilen från två lager hem till dig. Prova uttag med **Q → Packbil** |
| [`Prova-distribution.cmd`](Prova/Prova-distribution.cmd) | följ Solviks flakmoped, distributionsbil, skåplastbil och lastdrönare mellan sex lager |
| [`Prova-lagerbehov.cmd`](Prova/Prova-lagerbehov.cmd) | visar lärlingarnas räckvidd med två lager på var sin sida om gränsen |
| [`Prova-centrallager.cmd`](Prova/Prova-centrallager.cmd) | visar en blå ingång för tråd, två utgångar för motorer och plåt samt en bärare som levererar stål |
| [`Prova-bilar.cmd`](Prova/Prova-bilar.cmd) | visar fyra bilar på kartan och 24 lärlingar |
| [`Prova-industriepoken.cmd`](Prova/Prova-industriepoken.cmd) | välj bland tre nya projekt i [orderboken](#industriepoken) efter månlandningen |
| [`Prova-tio-platar.cmd`](Prova/Prova-tio-platar.cmd) | öppnar [Tio plåtar till](#tio-plåtar-till) med en fullastad landare och två lärlingar |
| [`Prova-expedition.cmd`](Prova/Prova-expedition.cmd) | öppnar Jordens sista order med ett avbrott i batterileveransen |
| [`Prova-manbygge.cmd`](Prova/Prova-manbygge.cmd) | visar de sista två minuterna av lastningen före [månresan](#tio-plåtar-till) |
| [`Prova-transport.cmd`](Prova/Prova-transport.cmd) | visar två bärare på aluminiumlinjen och en tredje som kör batterier i båda riktningarna |
| [`Prova-utpost.cmd`](Prova/Prova-utpost.cmd) | öppnar bauxitgruvan med raffinaderi, batterislinga och en bärare på väg till kajen |
| [`Prova-produktion.cmd`](Prova/Prova-produktion.cmd) | öppnar produktionsöversikten med två motorlinjer, vätskor och en bruten kopparförbindelse |
| [`Prova-ror.cmd`](Prova/Prova-ror.cmd) | öppnar fabriken vid sjön på svenska med vätskorna upplåsta |
| [`Prova-rorkorsning.cmd`](Prova/Prova-rorkorsning.cmd) | visar ett näringsrör under en vattenledning och två bevattnare |

## Hitta rätt i fönstren

Öppna ryggsäcken med **Q** och byt vy i sidomenyn. Fönstret följer spelytan. På breda skärmar får receptboken upp till fyra kolumner och handtillverkningen två. I biblioteket växer den valda ritningen med fönstret. På smala skärmar visar sidomenyn ikoner med hjälptext. Orange markerar den valda vyn. **Esc**, *Stäng* eller ett klick utanför tar dig tillbaka till samma verktyg. Fabriken fortsätter arbeta tills du pausar den med **mellanslag** eller pausknappen.

- I [ryggsäcken](screenshots/fonster-ryggsack.png) rullar innehåll och tillverkning var för sig. Högerklicka på valfri vara för att slå upp den.
- **Ctrl+F** öppnar [receptboken](screenshots/fonster-recept.png) och ställer markören i sökrutan. Sök på varans namn. **Enter** lämnar sökrutan och låter dig använda kortkommandona igen.
- **F** öppnar [forskningsträdet och Uppfinnarverkstaden](screenshots/verkstad-forskning.png). Vid 2560 × 1440 ryms hela trädet. I smalare fönster kan du använda pilarna eller hålla **Shift** och rulla i sidled. Välj ett projekt för att se vad som krävs. Framtida recept visas som *Ny upptäckt* tills du når dem.
- **L** visar [lärlingarna](screenshots/larlingar-filter.png) i nummerordning. I breda fönster läser du två kort per rad, från vänster till höger. Vid 1920 × 1080 ryms alla 24 i demot.
- **M** visar [kartan](screenshots/bilar-karta.png). När det finns plats bredvid kartbilden får lagersaldona två kolumner och fordonslistan blir bredare.
- I **Distribution (U)** anpassar *Visa alla* [kartan](screenshots/distribution.png) till alla lager. Zoomar eller panorerar du själv behåller du vyn när du byter fönsterstorlek. Under *Linjer* ligger valt stopp kvar.
- **J** visar tid och meddelande bredvid varandra. Välj *Varningar* för att filtrera. **H** eller **F1** visar kortkommandon efter aktivitet.
- Under **Esc → Ladda spel** och **Spara spel** växer listan så länge det finns plats. Håll pekaren över ett förkortat namn för att läsa hela namnet.

### Byggkatalog

Öppna **Bibliotek (B) → [Byggkatalog](screenshots/byggkatalog.png)**. Sök på namn med **Ctrl+F**, välj kategori eller visa **Bara upplåsta**. Välj ett kort för att se var delen kan placeras och vilka material som fattas. Låsta delar visar vägen via en beställning eller forskningen. Dina sparade containrar, hallar och mallar ligger kvar under **Ritningar**.

### Ritbordet

En container kan nu ha egna odlingsbäddar, skördare, bevattnare och vätskemaskiner. **Varor går på band genom ramen. Vätskorna stannar i containerns egna rör.** Sjöpumpen behöver strand och står kvar i världen. I en hall kan du använda flera färdiga containrar.

När du låst upp delarna finns fem redigerbara exempel i byggkatalogen. Försegla först ett utkast som du vill behålla. Du får bekräfta innan exemplet ersätter det du har på ritbordet.

- På kortet **Odlingsbädd** eller **Skördare** kan du prova [skott → savbark](screenshots/odling-container.png). Skördaren planterar och skördar två bäddar. Dra ett band för skott till den förseglade kopian och anslut 10 kW.
- På kortet **Plantskola** kan du prova [savbark → skott](screenshots/odlingsflode.png). En kopia gör upp till 60 skott/min av 30 savbark/min och drar 10 kW.
- Från **Extraktor**, **Destillator** och **Tappverk** kan du prova [savbark + tryckkärl → drivceller](screenshots/drivcellslinje.png). Kopian drar 30 kW och behöver två separata inmatningsband.
- På kortet **Aluminiumraffinaderi** kan du prova [is + bauxit → aluminium](screenshots/is-container.png). Issmältaren förser raffinaderiet med vatten. Den utställda kopian kräver 50 kW och en separat bandinmatning för varje råvara.
- På kortet **Laddare** kan du [prova linjen för kraftmoduler](screenshots/kraftmoduler-ritbord.png) när du forskat fram Batterilogistik och klarat månlandarordern. En delare fördelar batterierna mellan två laddare. Banden går ihop före den sista monteringen.

Provkörningen använder egna varor och egna rörnät. Recept, rörmärkningar och ventilinställningar följer ritningen. Förseglade kopior börjar med tomma förråd. Om en delare eller sorterare får varor från fel håll och inget når utporten visar felmeddelandet var det tar stopp. Räkna kolumn och rad från 1 på ritbordet i dess ursprungliga riktning.

[Receptlistan för **Montering**](screenshots/recept-ikoner.png) visar produktens ikon och vilka ingredienser som går åt. Motorpar har samma motorikon som Motor. Läs namnet och mängderna för att jämföra recepten.

Välj en inport för att se [varor med namn och ikon](screenshots/inportstabell.png). Den valda varan är markerad. **Ctrl+F** söker bland varorna och du kan byta vara direkt i träfflistan.

[Receptskylten](screenshots/receptbyte.png) över monteringen visar vad som går åt och vad maskinen gör. Den uppdateras när du byter recept. Även pressar, ugnar och dragverk byter skylt när de ställer om efter råvaran.

## Vad fattas?

- Vid [fordonsköp](screenshots/fordonsmaterial.png) visar **Saknas** hur mycket mer du behöver av varje vara. Med 21 stål till en skåplastbil som kostar 30 behöver du skaffa 9 till. Låt rutan stå öppen så uppdateras den vid leverans.
- När du placerar ett bygge eller drar band och rör räknar spelet av ryggsäcken och lager inom räckhåll. Vid köp av en bärare under körning räknas också lasten. Välj **Spara linje** om du vill skaffa fordonet senare.
- Vid [handtillverkning](screenshots/handtillverkning-material.png) visar **Q** vad som fattas i ryggsäcken för en omgång till efter de redan köade. För ett lärlingsbygge behöver materialet finnas i lager.
- Om en kort skylt visar **+2** saknas ytterligare två sorters material. Håll pekaren över forskningsknappen eller öppna uppgraderingen för att läsa hela listan.

## Från garaget till månen

[Genomspelningen](GENOMSPELNING.md) följer alla 18 beställningar från en ny värld till tio plåtar på månen och fortsatt byggande på jorden. Där finns även provresultat och instruktioner för att köra om kampanjen.

**Takt** visar leveranserna under de senaste 60 avslutade sekunderna. **Kvar** visar hur länge du behöver hålla takten. Stapeln fylls medan tiden räknas ner. [Raden under mätarna](screenshots/ordertakt.png) visar hur många varor som måste nå kajen innan äldre leveranser slutar räknas. Om takten sjunker under målet ser du hur långt du kom och vilken takt som bröt sviten. Vid Jordens sista order behåller du det som redan är lastat. Välj **Visa uppdragstexten** för fler råd.

### Från första motorn till 45 i minuten

Välj **Prova motorlinjen** i beställningen på 20 motorer. På [provbordet](screenshots/motorsandlada.png) ligger redan en färdig linje. Tryck på **Provkör** och följ de två banden. Pressen gör plåt av metall, dragverket gör tråd av koppar och monteringen sätter ihop motorn. Välj **×1** om du vill se varje steg i normal fart. **×6** snabbar på provet och mellanslag pausar det.

Sandlådan räknar vad som kommer ut under en minut från första motorn. Lägg till en linje och provkör igen. [Fyra likadana linjer](screenshots/motorlinjer.png) med fri tillförsel ger tillsammans 48 motorer i minuten. Du kan alltid återvända via **Recept (K) → Motor → Prova i sandlådan** när motorreceptet är upplåst.

Provet har egna råvaror och lämnar din ritning orörd. I enspelarläge pausas fabriken. I nätspel fortsätter den gemensamma fabriken som vanligt. Bara motorer i det riktiga spelet räknas till beställningen.

I fjärde beställningen behöver kajen minst 45 motorer per minut i två minuter. [Tips för motorleveransen](screenshots/motortips.png) ger ett råd utifrån din fabrik. [Visa exempel](screenshots/motorplan.png) jämför tillverkning med leveranser och visar två sätt att nå målet.

- Med el och råvaror ger fyra kopior av provlinjen 48 motorer per minut. Med [Motorpar](#ingenjörsprov) på 24/min räcker två. Exemplet utgår från din snabbaste sparade motorritning. Kapaciteten i fabriken utgår från de versioner som står ute.
- Med forskning i Bandbro och Lager kan du samla motorer först. Låt utgången vara utan band tills lagret har 138 motorer över lägsta saldo. Välj **Band ut → 45/min** och dra ett obrutet band till kajen. Första minuten fyller mätaren, sedan behöver du hålla takten i två minuter. Tre extra motorer ger lite marginal. Undvik andra uttag under tiden.

## Från kretskort till sondmoduler

När du klarar kretskortsordern får du **20 kretskort**. De räcker till Sensor. Har du redan forskat fram den kan du använda korten till Servo. Under nästa order visar knappen i [uppdraget](screenshots/sondforskning.png) hur mycket material som finns i fabriken, inklusive det som redan ligger i Uppfinnarverkstaden.

När du kan göra både servon och sensorer öppnar knappen [de båda linjerna](screenshots/sonddelar.png) så länge det öppna projektet saknar delar. Klicka på en vara för att se dess matning i **Basproduktion**. Med **Forskning** kan du öppna projektet direkt. Så snart du har tio av varje går knappen i uppdraget direkt till projektet. Du väljer själv när du vill lämna in delarna.

| Steg | Gör så här |
| --- | --- |
| Sensor | Ta ett kretskort och en wafer till monteringen. |
| Servo | Forska med 20 motorer och 20 kretskort. En motor och ett kretskort ger ett servo. |
| Sondmodul | Forska med 10 sensorer och 10 servon. Nu får du också receptet **Servopar**. |
| Till kajen | Montera 1 ram, 2 servon och 1 sensor. Skicka 6 moduler i minuten under tre minuter. |

**Prova mindre omgångar.** Låt två monteringar göra sensorer och servon samtidigt. Gör ramar av plåt på en tredje plats. När ramarna är klara kan du använda den platsen för sondmoduler. Under **Recept → Sondmodul** ser du hur långt delarna räcker till [den första minuten](screenshots/sondminut.png). Sex moduler kräver 6 ramar, 12 servon och 6 sensorer. Räknaren tar med ryggsäcken och lagren över skyddat saldo. Delar i verkstaden eller redan inne i en maskin räknas inte en gång till.

När monteringen går växlar vyn till tillverkning per minut. Håller linjen jämna 6/min och har du sex moduler i ett lager kan du koppla det till kajen med utgången på **6/min**. Fortsätt fylla på delar under leveransen. Vid ett avbrott kan nedräkningen börja om. Medan kajen håller takten kan rådgivaren föreslå nästa steg mot Hallen om det finns material till forskningen.

[**Prova-sondlinjen.cmd**](Prova/Prova-sondlinjen.cmd) öppnar [en fabrik som når fem moduler i minuten](screenshots/sondlinje.png). Autosparning är avstängd.

1. Klicka på **Sondlinje** i beställningen. [Receptboken](screenshots/sondplan.png) visar hur många delar fabriken gör per minut och vad som krävs för sex moduler. En vanlig servolinje klarar 10 av 12 servon.
2. Välj **Öppna servolinjen på ritbordet** och **Byt till Servopar**. Med två motorer och ett kretskort får du två servon på sex sekunder.
3. Klicka på **Försegla igen**. Granska ändringen från 10 till 20 servon i minuten och välj **Uppdatera alla**. Återgå till fabriken med **Tab**. Kajen räknar de senaste 60 avslutade sekunderna.

Gamla sparningar med Sondmodul får också Servopar. Befintliga ritningar behåller sitt recept. Genvägen till originalet visas när en enda ritning passar och ritbordet är tomt. Har du flera ritningar kan du öppna rätt original i biblioteket och själv välja recept i varje montering.

**Tillverkning och leverans mäts separat.** Produktionsvärdena gäller hela fabriken och mäts vid containrarnas eller hallarnas yttre portar. Delar som används helt inuti samma låda syns därför inte separat. Lager kan täcka ett underskott. Vid serietillverkning kan du lägga 25 färdiga moduler i ett lager som matar kajen med 6/min. Spara 20 sondmoduler till Slutmontering. När kundens beställning är fylld stannar nästa modul på bandet.

### Från sondmoduler till slutmontering

**Forska på Navigator.** Under beställningen av månlandare kan du klicka på **Navigator** i beställningsrutan när laser och sensor är upplåsta och forskningen är tillgänglig. Om delar saknas öppnas [planen för optik](screenshots/optik.png). Klicka på en vara för att följa dess linje i Basproduktion. När delarna räcker leder samma knapp i beställningen direkt till forskningen.

- För de första 10 lasrarna och 10 sensorerna behöver du totalt 20 kretskort, 10 linser, 10 stål och 10 extra wafers. Kör två monteringar samtidigt. Dela korten mellan dem och låt slipverket göra linser av två kristaller per styck.
- Planen räknar om behovet när delar blir klara. Den jämför lösa varor med vad recepten kräver. Om monteringen går kan det som fattas redan finnas inne i maskinen eller på bandet.
- Lämna första omgången i Uppfinnarverkstaden. Behåll båda linjerna och förbered tryckkärl. Börja sedan montera navigatorer medan du fyller på med fler delar.

När du har låst upp recepten visar **Till slutmontering** hur mycket av de 20 sondmodulerna och 10 navigatorerna som finns tillgängligt för forskningen. Siffrorna räknar ryggsäcken, lager över skyddat saldo, verkstadens hyllor och det som redan bearbetats i projektet. Räknaren flyttar eller reserverar inga varor. Klicka på en siffra för att öppna planen i receptboken.

[**Prova navigatorlinjen**](Prova/Prova-navigator.cmd) utan autosparning.

1. Jämför [delarnas takt](screenshots/navigatorplan.png) med Bergslagets mål. Navigatorn behöver en laser, en sensor och ett tryckkärl. I exemplet står laserlinjen stilla.
2. Klicka på **Visa stopp**. Lägg ett rullband åt höger på [den markerade rutan](screenshots/linsband.png) mellan lagret och laserlinjen.
3. Klicka på navigatorn under **Till slutmontering**. [Jämför fabrik och kaj](screenshots/navigatortakt.png). Linjen gör sex navigatorer/min och lagret skickar fyra/min till Bergslaget. Då blir två/min över. Det som lämnas vid kajen går åt. När beställningen är klar stannar nästa vara på bandet.
4. Välj **Slutmontering · F** i planen för att se forskningskraven. I din egen fabrik kan du välja **Välj lager** om du vill placera ett lager och ställa in **Band ut** själv.

**Ställ in 4/min** ändrar takten direkt från planen när ett enda vanligt lager med enbart navigatorer har en obruten bandväg till kajen och går i annan takt. Motsvarande val för sondmoduler är **6/min**. För blandlager och flera möjliga utlager väljer du själv rätt lager. En ändrad takt styr hela utgången.

### Odling och biodrivmedel

Öppna **Expedition** med **O**. Knappen på raden för drivceller leder först till **Odling**, sedan till skotten och efter forskningen om vätskor till **Bränslelinje**. Du kan också söka efter **Savbark** och **Drivcell** i receptboken med **K**.

1. **Börja under månlandarordern.** Hugg småträd för att få skott. En bädd rymmer fyra träd. I [spelprovet](GENOMSPELNING.md#odling-och-biodrivmedel) började vi med två rader om fyra bäddar och lämnade fyra rutor mellan raderna för maskiner och band.
2. **Spara bark till nästa omgång.** En hel skörd från åtta bäddar ger 96 savbark. Avsätt 40 till 20 harts för Vätskor, 30 till forskningen om skördaren och 16 till 32 nya skott. Då återstår 10 savbark. Du kan förbereda harts i ryggsäcken medan du bygger.
3. **Låt skördaren ta över.** Se [skissen i receptboken](screenshots/odlingsflode.png) eller [kopplingen i fabriken](screenshots/skordare-retur.png). Ställ skördaren inom fyra rutor från bäddarna. Dela bandet med savbark. Led ena grenen till plantskolan och den andra till ett lager. Dra ett band med skott från plantskolan tillbaka till skördaren. Klicka på en maskin i skissen för att se den i byggkatalogen.
4. **Fyll på medan du utforskar.** Öppna [bränslelinjen](screenshots/drivcellslinje.png) och välj **Prova bark + kärl → drivceller**. I den förseglade kopians ursprungliga riktning kommer savbark in från vänster och tryckkärl nedifrån. Ett kärl och 12 savbark ger en drivcell. Destillatorn ger 30 liter/min, så linjen klarar fem drivceller/min. Kontrollera att antalet i lager ökar innan du åker för att ta bauxitprover eller ordna is.

Landaren kan ta emot sina 30 drivceller före isen. Frostviken beställer också 30 efter sina isleveranser. För den sista taktordern kan du samla 26 till i ett lager och ställa **Band ut** på **6/min**. Det räcker till en minuts uppstart, tre minuter i rätt takt och två extra celler i marginal. En andra linje är ett alternativ om du vill producera i takt med leveransen.

### Batteriladdning, kraftmoduler och Frostviken

Öppna **Expedition (O) → Laddning** eller **Recept (K) → Kraftmodul**. Före Batterilogistik finns en genväg till forskningen. Leta efter litium söder om garaget. En enhet går till forskningen och varje nytt batteri behöver ytterligare en.

1. **Prova linjen för kraftmoduler** på ritbordet. [Skissen i receptboken](screenshots/kraftmoduler-flode.png) visar hur snabbt varje steg går. En laddare behöver 100 kW och laddar tre batterier i minuten. Med två laddare och två monteringar behöver du 220 kW. Linjen ger fem kraftmoduler i minuten vid full fart. Landaren lastar fyra.
2. **Anslut de fem inportarna.** Med ritningen i ursprungsläget kommer litium från vänster, grafit och aluminium uppifrån samt koppar och kretskort nedifrån. Till 20 moduler går det åt 20 litium, 20 grafit, 20 koppar, 40 aluminium och 20 kretskort. Själva containern kostar dessutom 33 plåt, 36 tråd, 12 aluminium och 4 kretskort.
3. **Använd det du redan har.** Receptboken räknar av levererade moduler och visar vad som finns i ryggsäcken och i lager över skyddat saldo. På bilden har 5 av 20 moduler nått kajen. Med 5 laddade och 2 tomma batterier behöver du tillverka 8 nya. Ladda de tomma och använd en separat montering för batterierna från lagret. Provritningen bygger sina egna batterier. När linjen går kan du jämföra produktionen med vad som når kajen.
4. **Dra ett eget band till kajen.** Lastningen kan börja med den första modulen så snart det också finns is och drivceller. [Expeditionen](screenshots/frostviken-kaj.png) visar vad som är ombord, vad som står i kö och hur Frostvikens leveranser går under tiden.

I **Recept → Is** och **Drivcell** ser du hur mycket landaren ska ha först. Samma band kan sedan försörja Frostviken. Den första leveransen till kunden och minutmålet räknas var för sig. [Exemplet med is](screenshots/frostviken-is.png) visar 50 till landaren, 200 till Frostviken och en föreslagen buffert på 122 för att nå och hålla 30/min. Har du ett stadigt flöde kan du låta bandet gå hela tiden. Obeställda varor stannar på bandet.

## Flakbil och skåplastbil

[Minikartan](screenshots/minikarta-zoom.png) följer dig till fots och i bilen, även vid världens kant. Rulla över minikartan eller tryck på **−** och **+**. Siffran mellan knapparna visar bredden i rutor. Du kan välja 96, 120, 168 eller 216. Standard är 120 och i vanligt spel sparas valet på din dator. Klicka på kartan för att öppna världskartan.

Väljer du ett lager anpassas kartan så att räckvidden syns. När du går vidare släpper kartan lagret, även om lagerpanelen är öppen. I bilen syns riktningspilen även i kompakt vy (**F2**). När du skickar iväg skåplastbilen på en linje stannar kartan hos dig.

Kör du på en stam med bilen, släpet eller skåplastbilen faller trädet i färdriktningen. Det gäller även när du backar. Trädet växer upp igen efter ett speldygn om rutan är fri. För att få ved och skott behöver du hugga trädet eller låta en lärling göra det.

[**Prova-skaplastbil.cmd**](Prova/Prova-skaplastbil.cmd) öppnar [Verkstaden med båda fordonen](screenshots/godsfordon.png) utan autosparning. Du sitter i skåplastbil 2 med 14 av 24 platser fyllda. Flakbil 1 står intill med egen last.

1. Klicka på **Lasta på allt** för att fylla de sista tio platserna.
2. Kör rakt fram med **W** eller **pil upp** en kort stund. Stanna när **Södra depån** visas till höger och klicka på **Lossa allt**. Depån tar emot 480 varor.
3. Backa med **S** till Verkstaden. Kliv ur med **G**, gå fram till flakbilen och tryck på **G** igen. Motorerna, tråden och kretskorten ligger kvar på flaket.

[Se båda fordonen i närbild med sänkt kamera](screenshots/skaplastbil.png) eller [se byggkostnaden på kartan](screenshots/fordonskop.png).

### Automatisk rutt med skåplastbilen

[Prova-lastrutt.cmd](Prova/Prova-lastrutt.cmd) öppnar två centrallager med en tom skåplastbil. Inspelningen är redan igång. I en egen fabrik forskar du fram **Bäraren** efter **Godsfordon**, kliver in i skåplastbilen och väljer **Spela in rutt**.

1. Välj **Lasta på allt** vid Verkstaden. Lastbilen tar 24 buntar stål.
2. Kör rakt fram med **W**. När Södra depån visas väljer du **Lossa allt**.
3. Välj **Starta lastbil**. Du kliver ur och [samma bil kör tillbaka för nästa lass](screenshots/lastrutt.png), upp till 480 varor per tur. **Bygg bärare** ger i stället rutten till en ny liten bärare.
4. Klicka på bilen eller öppna **M → Transport** för att följa lasten. **Parkera lastbil** stannar bilen där den är, med godset kvar. Använd **G** intill den för att köra själv.

Linjen finns kvar under **B → Linjer**. Välj en linje och tryck [**Bygg skåplastbil**](screenshots/linjekop.png) för att köpa en ny bil direkt på rutten. Den kostar 80 plåt, 30 stål och 12 motorer och börjar vid det första laststoppet. Bärare och skåplastbilar på inspelade linjer delar på sex platser. Med **Parkera lastbil** kan du ta över den nya bilen själv.

På en öppen rutt gör skåplastbilen en [trepunktsvändning](screenshots/lastbil-vander.png) vid ändstoppen. Lämna gärna plats framför och på ena sidan om lastbilen. Om det är trångt backar den längs den inspelade vägen tills det finns plats att vända. Du kan också köra in hela vägen tillbaka till första stoppet för att skapa en slinga.

Har du redan en skåplastbil kan du starta den på linjen när du står på den inspelade vägen. Parkera skåplastbilarna före en ny inspelning av samma linje. Bilen behöver fri väg för hela skåpet.

**När du bygger nära en väg** visas en [gul ram och en varning](screenshots/byggvarning.png) om en byggnad riskerar att spärra vägen. Du kan fortfarande placera den. Skåplastbilar på linje och markfordon i Distribution söker en [lokal omväg](screenshots/omvag.png) runt nya hinder. På kartan visas omvägen i gult. Den gäller bara det berörda fordonet och ändrar inga lagerstopp.

Om det saknas utrymme för en omväg väntar föraren med lasten och försöker igen. Frigör plats vid stoppet om det är blockerat. För en skåplastbil på linje kan du även välja **Parkera lastbil** och köra den själv.

## Välj vad lärlingar får lämna

Peka på **?** bredvid **Lärlingar lämnar** eller **Terminal** för att [se vad filtret styr](screenshots/lagerhjalp.png). Klicka på frågetecknet för att hålla hjälpen öppen medan saldot ändras. Stäng med ett nytt klick, ett klick utanför eller **Esc**. Hallens containerväljare har samma hjälp.

Klicka på ett lager eller centrallager och ställ in [**Lärlingar lämnar**](screenshots/lagerfilter.png). Välj en vara, **Inga varor** eller **Alla varor**. Alla varor är förvalt även i äldre sparfiler. Välj till exempel **Kretskort** för att hindra lärlingar från att lämna kristaller. Klicka på befintliga kristallbuntar för att ta dem till ryggsäcken.

Filtret gäller när lärlingar letar efter ledigt utrymme, utför en visad syssla eller hämtar material till ett behov. Vid en visad avlämning kan de lämna resten i ett annat lager inom 15 rutor. Finns inget lämpligt lager behåller de lasten. Under **Behov** ser du om filtret hindrar lärlingarna från att fylla på en vara.

Lärlingarna kan fortfarande hämta varor. Band, fordon och det du lägger in själv fungerar som tidigare. **Terminal** styr bärare och självkörande lastbilar på rutter.

## Packbil med stående behov

Efter **Godsfordon** hittar du [**Bärare + packbil**](screenshots/packbil-forskning.png) i forskningsträdet (**F**). Projektet kräver 40 motorer och 30 stål. Genvägen **Q → Packbil · Forskning** öppnar rätt projekt. Har du redan forskat fram Bäraren är packbilen upplåst.

För 48 plåt, 12 stål, 6 motorer och 2 kretskort kan du bygga en egen [packbil](screenshots/packbil-vid-spelaren.png) från **Q → Packbil** eller kartan. Kliv ur bilen och lämna en ledig yta på 3 × 3 rutor bredvid dig. Varje spelare kan ha en packbil med tolv platser för buntar om högst 20.

1. Välj **Lägg till behov** och ange hur mycket som ska ligga i bilen. Skriv ett antal eller justera en bunt i taget med plus och minus. Med 35 plåt i bilen och målet 100 hämtar föraren 65. Det du har i ryggsäcken påverkar inte målet.
2. Föraren besöker lager och centrallager, lämnar deras reserver och kör till dig även om en vara saknas. Klicka på bilen eller välj **Q → Packbil** för att se [lasten, bristen och målen](screenshots/packbil.png). Med **Följ** följer kameran bilen. **Kom hit** avbryter hämtningen och kallar in bilen direkt.
3. Ta en bunt eller välj **Ta allt** när bilen är framme. Det som inte ryms ligger kvar. Bilen fyller på igen så länge behovet finns. Välj **Pausa** för att låta den stå kvar eller **×** för att ta bort ett mål och behålla lasten.

I [Prova-packbil.cmd](Prova/Prova-packbil.cmd) har Verkstaden och Södra depån tillsammans 16 av de 20 motorer du vill ha. Fyll på fyra motorer i ett lager för att se föraren hämta resten.

Leveransbilen vid lastkajen kör in med hytten först. Den svänger runt på den [asfalterade vändplatsen](screenshots/kajens-vandplats.png) och backar den sista biten mot porten.

## Distribution mellan lager

I [lagerfönstret](screenshots/lager-distribution.png) betyder **Aktiva fordon 3/4** att tre av fyra kopplade fordon lastar eller kör en tur till eller från just det här lagret. Driftstopp visas bredvid antalet. Ett fordon med flera stopp räknas en gång och är bara aktivt här när turen gäller det här lagret.

Under **Leveransregler** ser du fordon, riktning, last och status. Håll pekaren över en rad för att se hela lasten och eventuella bokningar för returresan. Klicka på raden för att se fordonets rutt på kartan.

Välj [**Skapa förbindelse**](screenshots/skapa-forbindelse.png) och ett nytt fordon. [Tillgängligt / kostnad](screenshots/distribution-material.png) visar hur mycket du har i ryggsäcken, i lager inom räckhåll och på flaket om du kör. **Saknas just nu** visar vilka varor du behöver och hur många som fattas. Knappen **Bygg och starta** blir aktiv när både material och körväg är klara.

När du har forskat fram **Bärare + packbil** hittar du **Distribution** bredvid **Produktion** i toppraden och under **Översikt** i sidomenyn. På smala skärmar visas en ikon med tre hopkopplade paket. Tryck **U** för att öppna eller stänga sidan. Du kan växla till en annan sida och komma tillbaka till samma lager, kartläge och påbörjade förbindelse. Klickar du på ett distributionsfordon i världen öppnas dess hemmalager.

Kör [Prova-distribution.cmd](Prova/Prova-distribution.cmd) för att följa en [distributionsbil](screenshots/distributionsbil.png) med plåt på väg från Solvik. På hemvägen hämtar den ramar. Tryck **U**, välj **Solvik** och följ [trafiken på kartan](screenshots/distribution.png). Bilen betjänar två lager. Skåplastbilen kör tråd till Stålhamn och tar med sig stål tillbaka.

1. Öppna lagret där du vill ha varorna och välj **Distribution → Lägg till behov**. Ange målsaldot. Stjärnan ger varan förtur. Välj vilka transportsätt som får fylla på lagret.
2. Välj hemmalagret och klicka på **Skapa förbindelse**. Välj [fordon](screenshots/distribution-vag.png) och klicka på det andra lagret på kartan eller öppna [**Välj lager i listan**](screenshots/valj-lager.png) med **Ctrl+F**. Sök på en vara, ett lagernamn eller koordinater.
   - **Behov** visar aktuellt saldo och mål. Exempelvis betyder *Plåt 20/100* att det finns 20 plåt och att lagret vill ha 100.
   - **I lager** visar ledigt och totalt antal. *Stål 60/100* betyder att lagret kan avvara 60 av sina 100 stål. Egna behov, reserver och bokade hämtningar är avräknade.
   - Gröna pilar visar vad det valda fordonet kan lämna (→) eller hämta (←) just nu. **Matchande varor** visar bara lager där det finns last i minst en riktning. Klicka på raden för att beräkna vägen eller tryck **Esc** för att gå tillbaka till kartan.
3. Klicka på ledig mark för att lägga till vägpunkter. Om du redan har en inspelad linje mellan lagren kan du återanvända dess mellanliggande vägpunkter. Vägen behöver rymma hela fordonet. Zooma med mushjulet och dra med höger musknapp för att flytta kartan.
4. Välj **Bygg och starta**. Transporten köper ett eget fordon. **+ Stopp** ansluter fler lager till samma fordon utan en ny byggkostnad. Föraren väljer ett stopp med ledig last, återvänder hem och väljer sedan nästa. Ett fordon har plats för tolv stopp.
5. Under **På väg** räknas både bokade leveranser och redan lastade varor. Håll pekaren över mängden för att se vilket fordon som bokat dem. Klicka på **Följ** för att se fordonet i världen och tryck på **Esc** för att återvända. När du skrotar fordonet går material och last tillbaka till ryggsäcken.

| Fordon | Buntar | Högst antal varor per tur |
| --- | ---: | ---: |
| [Flakmoped](screenshots/flakmoped.png) | 4 | 80 |
| Distributionsbil | 8 | 160 |
| Skåplastbil | 24 | 480 |
| [Lastdrönare](screenshots/lastdronare.png) | 2 | 40 |

**Lastdrönare** är ett eget forskningsprojekt efter **Batterilogistik**. Laddningsdockan följer med på hemmalagrets tak. Lägg laddade batterier där. Ett batteri räcker 600 rutor och återlämnas tomt. Använd en laddare för att fylla på det igen. Drönaren kontrollerar att energin räcker för hela turen innan den flyger.

**Fordonsplatser.** Du kan ha **24 distributionsfordon** i världen. Flakmopeder, distributionsbilar, skåplastbilar och lastdrönare delar på platserna. När du skapar en förbindelse visar **Nytt fordon** hur många som används. Vid 24/24 kan du fortfarande välja **+ Stopp** på ett befintligt fordon. Inspelade linjer har sex egna platser.

**[Buffertlager](screenshots/buffertlager.png)** låter dig beställa mer än du vill behålla. Välj **Behov** i ett lager eller öppna **Distribution** med **U**. För att få stål från stålverket via mellanlagret till en avlägsen fabrik gör du så här.

1. Låt stålverket mata sitt lager och skapa en förbindelse till mellanlagret.
2. Välj stål i mellanlagret. Sätt **Fyll till** på 150 och **Behåll** på 100. När det finns 150 kan nästa fordon hämta 50. Efter hämtningen begär mellanlagret påfyllning till 150 igen.
3. Skapa en förbindelse från mellanlagret till fabriken. Begär 100 stål där och låt **Behåll** följa målet. Två leveranser om 50 fyller ett tomt fabrikslager.

**Behåll** följer målet tills du väljer ett lägre antal. Välj 0 om hela leveransen får gå vidare. Välj samma antal i båda fälten för att återställa skyddet. Två buffertar för samma vara kan hjälpa varandra upp till det skyddade antalet. Därefter skickar de bara vidare varor utöver det egna påfyllningsmålet till varandra. Det hindrar att samma last åker fram och tillbaka.

**Lagerregler.** Lärlingar, distributionsfordon och inspelade linjer räknar av varandras bokningar. **Terminal** styr varufiltret för inspelade linjer. En högre transportreserv eller ett högre **Lägsta saldo** gäller även när ett lager skickar varor vidare. Använd **Lägsta saldo** om också band och byggen ska lämna kvar en reserv.

**Om fordonet står still.** Kontrollera mottagarens behov, lediga platser, vilka transportsätt som är aktiverade och om det finns överskott. Ett hinder som byggs över vägen stoppar fordonet tills vägen blir fri. Får lasten inte plats vid ankomst åker den med tillbaka. Vill du byta väg kan du skrota fordonet och välja en ny förbindelse.

## Lagerbehov och räckvidd

[**Prova-lagerbehov.cmd**](Prova/Prova-lagerbehov.cmd) öppnar [lagerfönstret](screenshots/lagerfonster.png) i en separat provfabrik. En lärling hämtar ramar. Litium ligger 61 rutor bort. Prova att lägga till ett behov av kristall som ligger precis innanför gränsen.

- Håll muspekaren över ett lager i fabriken eller på distributionskartan. [Snabbvyn](screenshots/lager-snabbvy.png) visar upp till nio varuslag och tre behov. Saldot står före målet. Orange visar vad som behöver fyllas på och grönt visar uppfyllda behov. Saknade varor visas först bland behoven.
- Klicka på ett lager eller centrallager. Till vänster ser du lagret och ryggsäcken. Klicka på en vara för att flytta en bunt. I mitten ställer du in **Behov**. Till höger väljer du band, filter och reserver.
- **60 rutor** öppnar [kartan över området](screenshots/behov-karta.png). Fyllda gröna punkter är lager inom räckvidd och tomma ringar ligger utanför. Gränsen syns även på marken och minikartan när du väljer eller placerar lager.
- Avståndet räknas fågelvägen från mitt till mitt. Exakt 60 rutor fungerar. Lärlingen måste dessutom vara högst 60 rutor från lagret där den ska hämta varan.
- Siffrorna under **Lägg till behov** visar vad andra lager inom cirkeln kan avvara. Du kan begära en känd vara även om ingen har den just nu.
- Välj [**Lägsta saldo → Skydda vara**](screenshots/lagsta-saldo.png). Gränsen börjar på en bunt om 20. Vid 21 plåtar kan band, lärlingar, fordon, inköp och forskning tillsammans ta en plåt. Vid 20 blir det stopp. Panelen visar senaste uttaget. Du kan själv ta en bunt eller lasta för hand.
- Lägsta saldo beställer inga varor. Lägg till ett behov för påfyllning. Den högsta gränsen som gäller vid uttaget styr. Ett behov på 10 och lägsta saldo på 20 skyddar alltså 20. Välj **×** för att ta bort skyddet.

## Centrallager

[**Prova-centrallager.cmd**](Prova/Prova-centrallager.cmd) öppnar [en fabrik med tre centrallager](screenshots/centrallager.png) utan autosparning. En bärare hämtar stål i Stålhamn och fyller på centrallager 1 upp till 600 stål. Bandet från vänster levererar tråd.

1. Följ de två banden på framsidan. Port A matar ut 60 motorer per minut och port B matar ut 30 plåt per minut.
2. Välj **Stängd** på A. Motorerna som redan är ute på bandet rullar vidare och B fortsätter att leverera plåt. Välj **Motor** igen för att starta om.
3. Klicka på **Namn** och skriv till exempel *Verkstaden*. Tryck **Enter**. Numret på kartan följer med även när du döper om lagret.
4. Öppna [kartan med M](screenshots/centrallager-karta.png) och välj **Västberget** för att se utpostens bauxit, litium och aluminium. **Visa alla lager** tar dig tillbaka till totalsumman.

### Dynamiska lagerportar

På både små lager och centrallager öppnas en [blå port med vit pil](screenshots/lagerportar.png) där ett band pekar in mot väggen. Mörka pilar på färgade utgångar pekar utåt. **Band in** i lagerpanelen räknar anslutna ingångar även när lagret är fullt.

1. Tryck på **2** i centrallagerdemot och peka på den lediga rutan intill trådbandet vid vänstra väggen. [Den andra porten syns redan innan du klickar](screenshots/lager-bygge.png). Även **Ctrl + dra** visar var porten hamnar.
2. Klicka för att bygga. Riv den sista bandrutan så försvinner porten igen. **Ctrl + Z** återställer bandet och porten i enspelarläge.
3. Prova framsidan. Rikta pilen med **R** och klicka på bandrutan vid A. När bandet går in i lagret visar A en blå ingång medan B fortsätter mata ut plåt. Vänd tillbaka bandet så återfår A sin vara och takt.

Du kan även [placera lagret vid befintliga band](screenshots/lager-placering.png). Blå **IN** visar var varor kan komma in och de orange pilarna visar lediga utgångar. Delare, sorterare och båda nivåerna av en bandbro kan ansluta direkt till väggen.

### Bygg ett eget centrallager

Centrallagret låses upp så fort du har forskat fram **både Lager och Godsfordon**. Du kan göra det i valfri ordning. [Lagergruppen på byggraden](screenshots/centrallager-krav.png) visar en länk till projektet som saknas när du har ett av dem. Tryck **F** för att följa grenarna.

- Efter Bandbro kan du forska fram **Lager**.
- Efter Bilen och Starkare motor kan du forska fram **Godsfordon**.

När båda är klara kan du klicka på [Välj centrallager](screenshots/centrallager-klart.png) i något av projekten eller välja **Lager ▴ → Centrallager** på byggraden. Du får 100 platser och två bandutgångar.

Ett centrallager kostar 30 plåt, 12 stål och 2 motorer. Det tar upp 2 × 2 rutor. Vrid med **R** och dra ett band rakt ut från varje port du vill använda. Vara och takt väljs separat för A och B.

Varje centrallager har 100 platser, fem gånger så många som ett vanligt lager. En plats rymmer 20 av samma vara. En halvfull bunt tar också en plats. Panelen visar summan per vara och ett klick flyttar upp till en bunt.

Lagren har egna saldon. Ställ till exempel ett lager vid gruvan och ett vid fabriken och låt en bärare köra mellan dem. Under **Terminal** styr du bärarnas målsaldo och reserv. Under **Ha i det här lagret** väljer du vad som ska finnas kvar. Lediga lärlingar hämtar inom 60 rutor och du kan koppla in fordon med **Distribution**. Använd snabbvalet för stora mängder och justera med en bunt i taget med **−** och **+**.

## När ett fordon fastnar

Klicka på fordonet med **Välj** och välj **Beräkna ny väg**. Fordonet behåller sin last och sina stopp. På en inspelad linje får bara den valda lastbilen en omväg till nästa stopp. Andra förare fortsätter på inspelningen. Vid distribution gäller den nya vägen även för kommande resor. En packbil med bokad last kan lägga om vägen till sitt lager. Om det saknas en fri väg behöver du ge fordonet eller stoppet mer plats.

## Utforska kartan

Närbilden visar fabriken i skärmens upplösning. Följ band, rör, reläringar och fordonsleder ända fram till kartans kant.

Tryck **M**. Vid garaget öppnas kartan i närbild. Välj **Hela världen** för att se [hur mycket du har utforskat](screenshots/karta-utforskad.png). Rutan **Utforskat** visar andelen av världen som du har kartlagt.

- Gå eller kör ut i de mörka områdena. Mark som du har besökt förblir synlig även efter att du har åkt hem. Att flytta kameran eller zooma öppnar inga nya områden.
- Byggnader, band, lärlingar och fordon visar marken runt sig. Ett fältrelä med el visar hela sitt byggområde. Vid strömavbrott behåller du kartan men behöver återställa elen för att bygga på distans.
- Klicka på en råvara för att se dess kända fält. Saknas fält kan du utforska mer av världen. Is finns i norr, bauxit i nordväst och litium i söder och sydväst.
- Minikartan, **Linjer** och **Distribution** använder samma karta. I flerspelarläget bidrar alla spelare till utforskningen.

Utforskningen sparas med fabriken. Äldre sparningar saknar en fullständig färdhistorik. Spelet utgår då från nuvarande positioner, byggnader, gruvor, avverkade träd och inspelade rutter. Där du bara har passerat kan du behöva göra en ny resa.

## Bilparken, kartan och 24 lärlingar

[**Prova-bilar.cmd**](Prova/Prova-bilar.cmd) öppnar [kartan](screenshots/bilar-karta.png) med fyra bilar och fyra fältreläer. Demot sparar ingenting. Prova gärna följande.

1. Klicka på **Koppar** under kartan för att hitta kända fält. Klicka igen för att visa alla upptäckta fyndigheter. Till vänster kan du välja en lagervara och se var den finns.
2. Välj **Bil 3** till höger för att se var den står. Välj sedan **Bil 2** och kliv i. Du kan köra direkt. [Flakbil 1](screenshots/bilpark.png) står kvar med plåt och motorer.
3. Tryck **G** för att kliva ur. När du står till fots kliver **G** i närmaste bil. Om flera står intill dig kan du välja en bestämd bil på kartan med **M**.
4. Öppna [lärlingslistan](screenshots/larlingar-filter.png) med **L**. I demot arbetar 21 lärlingar i sju lag. Välj **Utan syssla** för att hitta de tre andra. Välj **Alla** och skriv **8** i sökrutan för att följa just lärling 8 med **Visa**.

Lärlingarna står i nummerordning. **Ctrl+F** söker på nummer, syssla, status eller last. Du kan kombinera sökningen med **Utan syssla**, **Med syssla**, **Problem** eller **Bär last**. När en lärling byter uppgift uppdateras läget och räknarna direkt. Raderna i ett filtrerat urval ligger kvar tills du väljer **Uppdatera urval** eller ändrar filtret eller sökningen.

## Jordens sista order

Starta [**Prova-expedition.cmd**](Prova/Prova-expedition.cmd). Efter två minuters lastning har klockan stannat med **3:00 kvar**. Is från norr och drivceller från sjön fortsätter komma in, men ingen kraftmodul når kajen.

![Expeditionen visar tre lastfack, leveranserna den senaste minuten och var batteribandet är avbrutet](screenshots/expedition.png)

1. Klicka på **Visa stopp**. Kameran visar [luckan framför monteringen](screenshots/expedition-stopp.png). Prova också **T → Kraftmodul** för att hitta samma stopp i produktionsöversikten.
2. Tryck **2** och klicka på den orange rutan **(38, 30)**. Bandet ska peka åt höger. **R** vrider det.
3. Öppna **O**. När nästa modul når kajen går klockan igen. Välj **Följ last** för att följa en bärare eller **Visa landare** för att [se lasten vid kajen](screenshots/expedition-kaj.png). **Esc** tar dig tillbaka. Vill du snabba på kan du välja **×4** i menyraden.

### I din egen fabrik

När Norrsken har fått en månlandare per minut i tre minuter öppnas expeditionen. Har du redan klarat den beställningen i en äldre sparning börjar du med tomma lastfack och receptet upplåst. Klicka på lastkajen eller tryck **O** för att se hur länge varorna räcker.

**Mottaget** räknar varje vara direkt när den når kajen. Håll pekaren över kajen för att se vad som saknas. Om det står **50/50** vid is och **4 ombord** ligger de övriga 46 i kö. Då har du levererat all is som behövs. Om Frostviken också beställer is går nästa leverans dit. Annars väntar isen på bandet.

**Kaj · Behov** visar vad kunderna tar emot och vilka varor som står på bandet framför kajen. Det fungerar även med rådgivaren avstängd. Kajen tar bara emot det som är beställt, också i äldre fabriker. En order på 6/min ger plats för nästa vara när den behövs i den rullande minuten. En avslutad mängdorder räknas inte en gång till när kunden sedan vill ha samma vara i en viss takt.

På ett blandat band kan en väntande vara blockera nästa. Välj **Välj / bryt** och plocka upp den med vänsterklick nära kajen, eller använd en sorterare och separata band. Bandet går vidare av sig självt när varan efterfrågas igen.

Om lastningen pausas och ett lager har varan över kan du välja **Visa lager** i **O**. Kameran visar närmaste lager som kan täcka bristen. Om inget enskilt lager har tillräckligt visas det som kan avvara mest. Du kan sedan hämta varan själv eller ordna en transport till ett band som går till kajen.

| Vara | Lastning per minut | Totalt | Tillverkning |
| --- | ---: | ---: | --- |
| Is | 10 | 50 | Bryt på isfältet i norr. |
| Drivcell | 6 | 30 | Fyll ett tryckkärl med 6 L biodrivmedel i tappverket. |
| Kraftmodul | 4 | 20 | Kör 2 aluminium, 1 kretskort och 1 laddat batteri till monteringen. |

En montering gör fem kraftmoduler per minut. Två laddare räcker för att hålla den i gång. Batteriet sitter kvar i modulen, så om du använder batteribanker behöver de en egen returväg. I demot finns kretskort, laddade batterier, tryckkärl och biodrivmedel i lager för en hel expedition.

Låt banden gå direkt till kajen eller bygg ett mellanlager och ställ in **Band ut**. Kajen reserverar det som behövs till landaren och låter obeställda varor ligga kvar på bandet. Varje vara räknas en gång. Lastningen tar fem spelminuter med tillgång till alla tre varorna. Tar en vara slut står klockan still tills en ny leverans kommer. Köerna och lasten finns kvar även när du sparar och laddar om. När allt är ombord lyfter landaren automatiskt.

I **Expedition (O)** ser du vilken vara som tar slut först om leveranserna upphör och hur många till som behövs. När det står **All last vid kajen** räcker varorna ända till avfärd. Då kan du använda banden till annat medan landaren lastas färdigt.

När lastningen har börjat kan du [se kommande order](screenshots/orderforhand.png) med **F4**. Klicka på en vara för att öppna receptet. Har du exempelvis stål över kan du samla det vid ett ledigt kajband. Kajen tar emot stålet först när du själv väljer Bergslagets projekt efter månfärden. **O** tar dig tillbaka till lastningen.

## Tio plåtar till

[Starta månresan](Prova/Prova-tio-platar.cmd) utan autosparning eller [följ lastningen](Prova/Prova-manbygge.cmd) från tre av fem minuter. I din egen fabrik visar **Expedition (O)** hur mycket som återstår av Jordens sista order.

Du gjorde de första tio plåtarna i garaget. Nu gör en linje på månen byggmaterial av lokal metall. En lärling bygger en kopia av linjen, och de tio plåtarna från kopian avslutar kampanjen.

![Lärlingen bygger den andra plåtlinjen på månen.](screenshots/manbygge.png)

Spelet väljer den första lärlingen i listan och en lämplig plåtlinje ur ditt bibliotek. Lärlingen kan fortsätta sitt arbete på jorden. Saknar du en lärling eller en passande ritning har landaren egen utrustning för det som saknas.

När landaren lyfter startar filmen automatiskt i normal hastighet. Under bilden ser du vilken lärling och ritning som följer med. Den orange mätaren visar byggmaterialet till kopian. När kopian är klar tänds en plåt i taget för de sista tio.

Pausa med **mellanslag** eller knappen uppe till vänster. **Esc** tar dig tillbaka till fabriken medan bygget fortsätter. Med **O** kan du följa resten av landningen eller öppna slutbilden igen. Välj **Fortsätt bygga** för att spela vidare fritt eller **Industriepoken** för att välja ett nytt projekt i samma fabrik.

![Målgång med speltid, produktion, leveranser och forskning.](screenshots/manfinal.png)

Siffrorna vid målgången sparas även om du bygger vidare. Speltiden följer din aktiva tid oavsett spelhastighet. Varor räknas i styck och vätskor i liter. Äldre sparningar som redan är i mål visar aktuell statistik om de saknar siffror från målgången.

## Industriepoken

När du har klarat månen kan du välja **Industriepoken** på slutbilden, klicka på lastkajen eller trycka **F4**. Din fabrik och dina ritningar följer med. **O** visar fortfarande målgången. Även äldre sparningar där du redan har klarat spelet kan öppna orderboken.

![Orderboken med kundernas projekt, etapper och lagersaldon](screenshots/industriepoken.png)

[Prova Industriepoken](Prova/Prova-industriepoken.cmd) utan autosparning. Välj **Den arktiska forskningsbasen** för att följa en färdig linje. När kajen har tagit emot 200 is stannar isbandet. Nu släpper kajen in 30 drivceller på det andra bandet. Klicka på **Visa kajen** för att se bytet.

- **Tre erbjudanden.** Välj ett projekt från Norrsken Rymdteknik, Bergslaget eller Frostviken Drivmedel. En grön bock betyder att varorna i dina lager och din ryggsäck tillsammans räcker till den leveransen. Du behöver fortfarande få dem till kajen.
- **Förbered nästa leverans.** På nivå 1 och 2 kan du hitta varorna till andra etappen medan första partiet är på väg. Klicka på kartnålen för att se vilka lager som har varan eller på boken för att öppna receptet. När etappen byts börjar orderboken mäta leveranstakten på nytt.
- **Visa linjen.** [En kvarlämnad drivcell kan stoppa stålet](screenshots/kajband.png) även när ett annat band levererar. Rådgivaren kan följa vanliga rullband från ett lager upp till 32 rutor bort. Ta först ut eventuella drivceller ur lagret och plocka sedan upp den sista på bandet.
- **Fritt bygge** pausar valt projekt. Leveranser och intjänad tid sparas. Du kan testa en annan kund och återuppta det första projektet så länge du är kvar på samma nivå. När du slutför ett projekt får du tre nya erbjudanden och de gamla försvinner.
- **Förhandsvisa nästa nivå** i orderboken medan leveransen går. Du kan fylla lager och börja bygga i förväg. Klicka på **Pågående projekt** för att följa leveransen igen.
- **Löpande leverans** börjar på nivå 3. Kajen tar emot upp till en minuts förbrukning per vara. Vid 12 sensorer/min i fem minuter går det åt exakt 60 sensorer. Kajen tar emot de första 12 och fyller på från bandet efter hand. Om en vara tar slut stannar klockan. Både tiden och övriga leveranser finns kvar.
- **Samdrift** avslutar varje projekt från nivå 6. Två samtidiga flöden på nivå 5 blir tre under tio minuter på nivå 6. [I spelprovet](GENOMSPELNING.md) matade en enda montering kajen med sex sondmoduler per minut genom två etapper. Samtidigt levererade andra band is och motorer.
- **Tips för kajen.** Alla tre kunder delar lastkajen vid Norrsken Rymdteknik. Använd separata band så att överskott från förra etappen kan stå kvar utan att hindra nästa. Har du redan varorna till ett stort parti kan två lager med varsitt band [korta väntan](GENOMSPELNING.md#från-sista-lastningen-till-industriepoken).
- **Ingen sista nivå.** Nio projekt återkommer med varierande partier och kombinationer. Kraven har tak så att de går att klara även sent i spelet. När en råvara är helt slut på hela kartan och ett projekt är aktivt öppnas en ny brytnivå på de gamla fyndigheterna.

## Följ frakten från gruvan till kajen

Starta [**Prova-transport.cmd**](Prova/Prova-transport.cmd). På linje 2 kör två bärare mellan gruvan i nordväst och kajen. Klicka på **Följ** vid bäraren som har aluminium på flaket. **Esc** lämnar kameravyn. Du hittar linjerna under **B → Linjer** eller **M → Transport**. I produktionsöversikten (**T**) kan du välja en vara och trycka på **Följ last**.

![Aluminiumlinjen med två bärare, nästa ankomst och lager vid båda stoppen](screenshots/transport.png)

Välj [linje 1 och stopp 3](screenshots/batterilinje.png). Här hämtar en bärare [tomma batterier för att köra tillbaka dem till laddaren](screenshots/returfrakt.png). Ändra **Transportreserv** från 0 till 4 så stannar de kvar vid gruvan. Kör på ×4 och följ aluminium i **T**. När de laddade batterierna tar slut orkar vindkraften hålla i gång 6 av de vanliga 15 tackorna per minut. Sänk reserven till 0 igen. Bäraren hämtar batterierna och produktionen återhämtar sig av sig själv.

### Styr hur mycket fordonen ska hämta och lämna

Klicka på ett stopp eller öppna lagret i världen. Öppna [varulistan under **Terminal**](screenshots/terminal-varor.png) och välj en vara. Nästa gång du öppnar listan rullar den fram till ditt val. Symbolen på taket visar vilken vara bärare och automatiska skåplastbilar får hämta och lämna. Inställningen gäller alla linjer vid lagret. Håll pekaren över **Terminal**, frågetecknet eller varuvalet för [en förklaring](screenshots/terminal-hjalp.png). **Målsaldo** och **Transportreserv** har egna räkneexempel.

- **Målsaldo** anger hur mycket som ska finnas hos mottagaren. Om målet är 100 och en bärare redan är på väg dit med 80 hämtar nästa högst 20 till. Välj **∞** för att använda allt ledigt utrymme.
- **Transportreserv** anger hur mycket som ska vara kvar när fordon eller lärlingar hämtar en leverans. Vill du också skydda mot utgående band och byggen väljer du **Lägsta saldo**.
- **Alla varor** tar bort terminalens begränsningar. Behov och lägsta saldo ligger kvar.

Kartan visar tiden till nästa stopp i spelsekunder, orsaken till eventuell väntan och hur många varor som faktiskt lossats under den senaste spelminuten. Omlastning räknas varken som produktion eller leverans till kajen.

## Ge en gruva el och skicka hem aluminium

Starta [**Prova-utpost.cmd**](Prova/Prova-utpost.cmd). Två borrar matar det röda raffinaderiet. Pumpen hämtar vatten vid stranden. Till höger om gruvan går fulla batterier åt vänster och tomma tillbaka till laddaren. Tryck **V** över batteribanken för att se riktning och laddning. Tryck **T** för att följa takten.

![Utposten med två elnät, lastning och returbana](screenshots/utpost.png)

Jämför [alla 35 varor, de åtta fyndighetstyperna och utpostens tre nya maskiner](screenshots/varor.png). Fyndigheten och det som rullar på bandet står ovanför varandra.

1. Öppna **M** i din egen fabrik. Bauxit finns i nordväst. Gör [fältprovet för Aluminium](#fältforskning) efter **Vätskor** och **Godsfordon**. Välj [**Raffinaderi** i verktygsraden på fabriksgolvet](screenshots/raffinaderi-verktyg.png) eller i rörmenyn. Du kan också trycka **K**, [söka på **raffinaderi** och välja **Placera raffinaderi**](screenshots/aluminium-plan.png). Före upplåsningen leder knappen till forskningen. Raffinaderiet behöver 3 × 3 rutor på marken och drar 40 kW. 4 bauxit och 2 L vatten blir en tacka på 4 s. Två vanliga borrar räcker för 15 tackor/min.
2. Leta efter små mängder mintgrönt litium i söder och ett stort fält i sydväst. Forska på **Batterilogistik**. 1 litium, 1 grafit och 1 koppar blir ett tomt batteri för hand eller i monteringen. **K** visar också [vilka maskiner som laddar och tömmer batteriet](screenshots/batterier.png).
3. Anslut laddaren till ett elnät med 100 kW över. Efter 20 s kan batteriet ge högst 120 kW i 15 s. Ett underskott på 60 kW ger 30 s drift. Ta hand om tomma batterier med returband eller klicka på banken. Vid åtta tomma väntar den tills det finns plats.
4. Skicka tackorna till ett lager vid kajen. Under **Band ut** kan du välja full fart, 1, 4, 6, 10, 12, 15, 20, 24, 30, 45 eller 60 varor/min. Varuikoner visar vilka takter som passar aktiva beställningar. Takten gäller sammanlagt för alla varor på utgående band. Ett fullt band gör att utmatningen väntar. Ett nytt lass ger ingen tillfällig rusning.

### Aluminiumraffinaderiet och Bergslagets leveranser

Klicka på **Bergslagets aluminiumbeställning** i högerspalten. Före upplåsningen leder den till forskningen. När fältprovet är klart öppnas [planen för gruvan](screenshots/aluminium-plan.png). Samma plan finns under **Recept (K) → Aluminium** och **Bauxit**.

**Bygg vid sjön.** Provlådan räcker till de första tio tackorna. Anslut borrar med band och en vattenpump med rör så fortsätter prototypen arbeta efter provet. Med två vanliga borrar går det åt 100 kW totalt. För 15 tackor per minut behöver du 60 bauxit och 30 L vatten per minut. Med Borr III räcker en borr, vilket sparar 20 kW. Klicka på en maskin för att se den i biblioteket. Vill du använda is som vattenkälla kan du prova en separat ritning med issmältare på ritbordet.

**Planera första lasset.** Kör till ett lager med eget band till kajen. De första 20 aluminium avslutar en beställning. Därefter gäller 12 per minut i tre minuter. Första minuten som fyller mätaren och de tre minuterna i rätt takt förbrukar tillsammans 48 till. Kajen begränsar själv intaget även när **Band ut** står på **Full fart**.

- Med **68 aluminium** klarar du båda beställningarna i en tur.
- Med **46 aluminium** kan du åka tidigare om minst **22 till** når kajen under de två första minuterna av nästa beställning. Spela in rutten före lastning. En andra bärare som startar när den första närmar sig kajen ger tätare leveranser till nästa bygge.

**Följ nästa lass.** [I exemplet](screenshots/bergslaget-kaj.png) är kajlagret tomt. Ett linjefordon kommer med 25 tackor om cirka 12 sekunder och kajen behöver två inom 35 sekunder. Klicka på **Övriga lager** för att markera lagren på kartan, **På linjer** för att öppna transporten eller **Kajlager** för att hitta mottagaren. Kajlager räknar vanliga lager med ett direkt band på högst 32 rutor. Övriga lager omfattar även centrallager. Ankomsttiden gäller nästa lossningsstopp. Tiden för utmatning och bandet till kajen tillkommer.

När Bergslaget är klart får du 20 aluminium. Låt transporten fortsätta medan du [bygger laddare och kraftmoduler](#batteriladdning-kraftmoduler-och-frostviken). Överskott stannar framför kajen.

**Bygg på distans.** Välj ett uppkopplat fältrelä på kartan (**M**). I fjärrvyn blir alla upplåsta byggdelar för fabriksgolvet byggplatser. Det gäller även containrar och hallar från biblioteket (**B**). En ledig lärling hämtar materialet i lagren. Du kan lämna ryggsäcken tom.

- Håll **Ctrl** och dra ett band eller rör mellan två byggnader. Du kan börja och sluta på blå ritningar. Sträckan går runt hinder och måste rymmas inom täckningen.
- Kopiera en färdig byggnad med **C**. Om du stämplar en hel mall på distans prövas täckningen för varje del.
- Borrar behöver malm och vattenpumpar en strand. Maskiner som hör till arbetsbänken eller en hall bygger du där som vanligt.

**Prova vid en utpost.** Lägg 12 stål, 10 plåtar och 3 motorer i lagret. Välj **Raffinaderi**. När [den blå ramen och **Lärling bygger**](screenshots/fjarr-raffinaderi.png) syns kan du klicka för att lägga en byggplats. Dra vattenröret från ritningen redan innan bygget är klart. Varje rör kräver en extra plåt. Peka på byggplatsen för att se om något saknas.

I demot kör en bärare hela sträckan till lagret vid **52, 23**. Den åker så fort första lasset är hämtat. Efter några turer klarar fabriken båda aluminiumbeställningarna automatiskt. Prova att bryta returbandet och följ vad som händer med elen när de laddade batterierna tar slut. Lägg tillbaka bandet för att starta om slingan.

## Låt basproduktionen arbeta medan du bygger

Klicka på en container och välj **[Bygg vidare](screenshots/produktionskedja.png)**. Då öppnas **Produktion (T) → Basproduktion** för just den kopian. Har du flera kan du växla mellan dem med namn och koordinater. Du kan också öppna vyn direkt med T och planera utifrån ett upptäckt recept eller en förseglad ritning.

Prova med en waferlinje. Välj **Bygg vidare → Kretskort**. En vanlig montering kan göra 15 kretskort i minuten med 15 wafer och 30 tråd. Led wafer direkt från ugnen och dra ett annat band till trådens inport. Har du en egen ritning ser du i stället dess inportar och kapacitet.

Pilarna visar varifrån varje band kommer. Ett streckat avbrott betyder att spelet inte hittar en ansluten källa för varan. Kartnålen visar källan eller en möjlig leverantör. **Följ banden** öppnar flödet i fabriken. Ett lager med noll tillgängliga varor kan vara rätt anslutet. Siffran vid inporten räknar bort lagrets lägsta saldo. Listan till vänster visar hela saldot i alla lager.

### Bygg upp en reserv

1. Välj vara. **Bibliotek** öppnar din ritning. **Ställ ut** lägger den senaste versionen i handen. Du väljer plats och betalar vid bygget. Finns ingen ritning kan du öppna receptet och bygga en egen på ritbordet.
2. Anslut kraft och råvaror. Dra ett eget band från utporten till ett lager. **Visa linjen** hittar den utställda kopian. Kartnålen vid lagret visar vart bandet går.
3. Välj exempelvis **Fyll till 40** vid lagret. När den fyrtionde varan kommit in väntar nästa på bandet. Tar du ut en bunt fylls lagret på igen. Om lagret bara har fått en sorts vara via band kan du även välja målet direkt där efter första inleveransen.
4. Välj **Utan gräns** för att ta bort målet. Så fungerar alla lager från början, även i äldre sparningar.

Gränsen gäller bara band in för den valda varan i det lagret. Den skyddar inget saldo och beställer inga transporter. Lärlingar, fordon och egna insättningar kan fortfarande lämna mer. Dela upp blandade band före lagret så att en väntande vara inte blockerar resten.

Rådgivaren ger ett valfritt tips när tillverkningen av stål, wafer eller kretskort har nått en bunt och börjar igen efter minst 30 spelsekunder utan produktion. Tipset visas högst en gång per vara och uteblir om du redan har ett påfyllningsmål för varan eller en linje som matar nästa container.

## Följ nästa delmål

Klicka på [delmålet vid ordern](screenshots/delmal.png). För det första kretskortet, den första sondmodulen, navigatorn och månlandaren visas delarna till ett exemplar. En saknad del öppnar sitt recept. När alla delar finns öppnas receptet för monteringen. Räknaren tar med ryggsäcken, fritt lagersaldo och inmatade delar i en enskild linje. Den flyttar ingenting. Redan inlämnat forskningsmaterial hör till verkstaden.

Under **Jordens sista order** visar [nästa lastminut](screenshots/lastminut.png) vad som behöver komma till kajen härnäst. Alla tre varor får komma i valfri ordning. Har du redan levererat all is ser du bara de drivceller och kraftmoduler som återstår till delmålet. Klicka för att öppna expeditionen.

## Hitta brister i produktionen

Tryck **T** eller välj stapeldiagrammet för att öppna [produktionsöversikten](screenshots/produktion.png). Läs av stycken eller liter per spelminut. Växla mellan **1 min**, **5 min** och **10 min**, klicka på en rubrik för att sortera och använd **Ctrl+F** för att söka. Välj en rad och håll musen över diagrammet för att jämföra produktionen med förbrukning och leveranser. Mellanslag pausar fabriken.

[**Totalt**](screenshots/produktion-totalt.png) visar summorna sedan fabriken startade. De två kurvorna visar hur mycket fabriken har producerat och hur mycket den har förbrukat och levererat sammanlagt. Totalsummorna och kurvorna sparas med fabriken. För äldre sparfiler börjar mätningen vid första laddningen efter uppdateringen.

**Netto = producerat − förbrukat − levererat.** Ett rött minustal betyder att det går åt mer än fabriken producerar. Ett utropstecken visar att en maskin väntar på råvaran. Det kan hända även när fabriken som helhet har ett överskott. **Brist** samlar båda fallen.

Prova med [`Prova-produktion.cmd`](Prova/Prova-produktion.cmd). Välj **Koppar** och **Visa stopp**. Kameran visar [den saknade bandrutan](screenshots/produktion-stopp.png) vid **37, 22** och spelaren står kvar. Tryck **2** och klicka på pilen för att laga bandet. När kopparn når motorlinjen försvinner utropstecknet. Nettot kan ligga kvar på minus en stund eftersom det gäller hela den valda perioden.

Mätningen omfattar utvinning, skörd, tillverkning, råvaror, bränsle och leveranser till lastkajen. Förseglade kopior och hallar räknas vid ytterportarna utifrån hur länge de faktiskt arbetar. Transporter, byggkostnader, forskning och provkörningar ingår inte. **I lager** avser lagerbyggnader. För vätskor visas mängden i rör och tankar. Minutvyerna börjar om när du laddar spelet och visar snittet för de hela spelsekunder som hunnit mätas.

## Följ en motorlinje och laga bandet

1. Öppna [`Prova-flode.cmd`](Prova/Prova-flode.cmd). I [flödesvyn](screenshots/flode.png) leder gröna pilar in till produktionen och blå pilar ut. Orange visar var en vara saknas eller en förbindelse slutar. Den övre motorlinjen väntar på koppar.
2. Tryck **V** eller **Esc**. Välj rullband med **2** och klicka på luckan vid 35, 18. Bandet vänder sig mot nästa del när riktningen är entydig. Tryck **R** för att välja själv.
3. Välj containern igen och tryck **V**. Följ hur kopparbufferten fylls. Den uppskattade takten bygger på arbetstid och elförsörjning. Kapaciteten gäller vid full drift. I [rörvyn](screenshots/rornat.png) visas i stället volym och anslutningar. Vyn följer upp till 600 förbindelser och säger till om den behöver avbryta.
4. Prova **F2** för en kompakt verktygsrad. Peka på en byggdel och tryck **C** för att ta upp verktyget med samma riktning. **F2** återställer panelerna.

**Planera en sträcka.** Välj ett band eller rör och håll **Ctrl** medan du drar med vänster musknapp. [Förhandsvisningen](screenshots/planera.png) visar vägen runt hinder och kostnaden för hela sträckan. Börja gärna på en utgång eller en tank. Släpp för att bygga. **Esc** eller högerklick avbryter. Röda markeringar betyder att draget behöver ändras. Kontrollera räckvidd, material och vilka vätskor som skulle mötas.

## Hitta flaskhalsen

Öppna [`Prova-stopp.cmd`](Prova/Prova-stopp.cmd) och välj **Visa stopp** under uppdragen. Kameran följer kopparbandet till [den saknade rutan](screenshots/stopp.png). Den orange pilen visar åt vilket håll bandet ska gå. Välj **Rullband** med **2**, vrid med **R** och fyll luckan. Markeringen försvinner direkt. När kopparn når fram kan du se [motorlinjen i drift](screenshots/i-drift.png).

- **Nästa stopp** flyttar kameran vidare. **Esc** eller en rörelse tar dig tillbaka till spelaren. Kameran påverkar inte byggavståndet.
- Peka med **Välj** på en borr eller container för att se läget och hur stor del av tiden den arbetat. På vätskemaskiner med recept syns hur långt omgången har kommit.
- En vara på skylten visar vad som saknas. Blixten betyder elavbrott. Överstruken malm visar att borren har tömt fältet under sig. Zooma ut för att se grupper av likadana varningar. Växla mellan symboler, text och av i uppdragspanelen.

## Plocka från band

Gå fram till ett band, tryck **1** och **vänsterklicka** på varan. Den flyger till ryggsäcken. [Kvittensen vid bandet](screenshots/plocka-band.png) visar hur många du har. Om ryggsäcken är full för den varan ligger den kvar.

- Håll inne knappen för att ta fler varor när de kommer. Du kan börja på ett tomt band eller svepa längs flera bandrutor.
- På en bro med last på båda spåren tar du den övre varan först. Håll kvar på samma ruta för att fortsätta på det spåret.
- På arbetsbänken i garaget räknas plocket som när du hämtar en färdig vara ur maskinen. I världen räknas bara leveranser till lastkajen. Ritbordets provvaror stannar på ritbordet.

## Följ en vara över bandbron

Öppna [`Prova-bandbro.cmd`](Prova/Prova-bandbro.cmd). Motorer och metall rullar uppför rampen från väster och vidare ned till det östra lagret. Koppar går samtidigt under bron till ett eget lager i norr. **Z** och **X** vrider kameran. **Mellanslag** pausar och **F2** visar de vanliga panelerna. Lagren innehåller 400 varor per linje och tar slut efter drygt tre minuter vid normal fart.

![En motor på brodäcket och koppar på det undre bandet](screenshots/bandbro.png)

På marken följer den gula skyddslisten och pilmönstret även [vänster- och högerböjar](screenshots/bandkurva.png). Alla bandrutor tar lika lång tid att passera.

De anslutande bandrutorna blir ramper automatiskt. Även en böj kan bilda en ramp. Bandet mellan två broar i öst–västlig riktning ligger kvar på den övre nivån. När du river bron lägger sig de anslutande banden plant igen. Detta gäller också tidigare byggda fabriker.

## Titta in i en kopia

Starta [`Prova-insyn.cmd`](Prova/Prova-insyn.cmd). Klicka på den nedre motorlinjen. Den väntar på koppar. Tryck **2**, klicka på den orange pilen vid **37, 22** och tryck **Esc** för att lägga undan bandet. Välj linjen igen och följ hur kopparn kommer fram. Den första motorn räknas när den lämnar utloppet.

![Två öppna motorlinjer där den nedre väntar på koppar](screenshots/insyn.png)

Tryck **I** över en container eller hall för att lyfta av taket. Du kan också markera en kopia och trycka **I**. Öppna flera samtidigt och klicka på den du vill läsa av. **V** växlar till flödesvyn. **Esc** återgår till insynen. Ett tryck till stänger taket på den valda kopian.

- **Buffert** visar hur mycket av varje vara som finns i kopian och hur mycket som ryms. En del av en vara kan vara förbrukad eller på väg att bli klar.
- **I kö** betyder att rätt vara står på bandet vid inporten och väntar på att en hel enhet ska rymmas. Har hallen 3,69 kol i en buffert som rymmer 3,75 tar den in nästa kol när 2,75 återstår. Takten under varunamnet gäller vid full effekt.
- **Antal** räknar verkliga varor genom varje port sedan taket öppnades. En vara som väntar på ett fullt band räknas först när den kan lämnas över. Mätningen upphör när du stänger taket.
- Inuti syns en modell av arbetsbänkens maskiner. Den startar med hela råvaror i bufferten och tar sedan emot den kopians leveranser. Den går framåt bara vid verkliga arbetssteg. En förseglad fabrik simuleras som ett produktionskort, så en varas exakta position inuti finns inte sparad. Räknarna och driftläget kommer direkt från världen. Om en vara saknas visas varningen vid den inport som stoppar driften. På ritbordet ser du fortfarande varje enskild containers provkörning.

## Följ en vara genom sorteringen

Starta [`Prova-sortering.cmd`](Prova/Prova-sortering.cmd). Det västra lagret matar ut koppar och motorer varannan gång. Den gula **sorteraren** skickar koppar åt vänster i färdriktningen. Motorerna fortsätter rakt fram till den blå **delaren**. Den fördelar dem på tre lager och hoppar över utlopp som är upptagna.

![En motor passerar den gula sorteraren medan en annan lämnar den blå delaren](screenshots/sortering.png)

1. Klicka på sorteraren och välj **Motor** i filtret. Följ nästa motor till det övre lagret. Kopparn går nu vidare till delaren.
2. Klicka på delaren för att se vilka utlopp som är lediga, har kö eller saknar anslutning. När en vara måste vänta stannar den på vridbordet och en röd list tänds vid inloppet.
3. Ändra filtret medan en vara väntar. Om den nya vägen är ledig fortsätter varan vid nästa spelsteg. Ett öst–västligt brospann direkt intill ett inlopp eller utlopp får en kort ramp automatiskt.

## Prova rör i fabriken vid sjön

Starta [`Prova-ror.cmd`](Prova/Prova-ror.cmd) eller kör `spela.cmd -- --demo=rorbro --lang=sv`. I fabriken passerar tryckkärl under en vattenledning. Tappverket fyller dem med biodrivmedel och skickar drivcellerna till det nedre lagret.

1. Klicka på glastanken vid sjön och välj **Dra rör**. Peka på en ledig ruta intill tanken. De gröna punkterna visar var röret ansluter.
2. Dra från en maskin, tank eller befintlig ledning. Håll in vänster musknapp och sväng för att bygga en böj. Högerklicka för att riva. **Ctrl+Z** ångrar rivningen.
3. Välj **Rörbro** och lämna en ruta mellan broändarna. Byt till **Rör** och dra ett vanligt rör tvärs över mittrutan under bron. De två vätskorna hålls isär. Vrid en ventil med **R** så att pilen pekar mot utloppet.
4. Tryck **Esc**, välj en maskin och följ nivåerna i varje anslutet rörnät. Om maskinen väntar på en råvara eller har fullt vid utloppet visar panelen vad som behövs. **Töm rören** gäller hela det anslutna nätet.

![En vald fraktionator med två inflöden och tre utflöden](screenshots/vatskor-floden.png)

### Dra näring under ett vattenrör

I [**Prova rörkorsning**](Prova/Prova-rorkorsning.cmd) går det gröna näringsröret från tanken under det blå vattenröret. Klicka på ett rör och tryck **V** för att följa just den vätskan. Prova att riva röret i mitten och dra ett nytt mellan pelarna med **Rör**. Förhandsvisningen visar **Under bron · Skilda rörnät**.

![En blå vattenledning över ett grönt näringsrör](screenshots/rorkorsning.png)

Markera det gröna röret och tryck **K**. Du kan också välja [**Recept → Vätskor → Näring**](screenshots/vatskeikoner.png). Varje droppe har samma symbol i recepten och i produktionsöversikten. Näring har en grodd, vatten har vågor, råsav har en gran, biodrivmedel har en låga och tjärharts har en kristall.

Sök på en vätska eller en byggnad, till exempel **Bevattnare**. Välj en ingrediens för att följa tillverkningen bakåt. Med **Välj byggnad** får du placeringsverktyget.

Efter forskningen **Vätskor** hittar du vatten, råsav och biodrivmedel. **Fraktionering** ger även tjärharts och näring. För enbart näring väljer du receptet med 2 L biodrivmedel och 1 L vatten i spjälkaren. Det ger 2 L näring på fyra sekunder. Led näringen till en **bevattnare** högst fem rutor från odlingsbädden. Både vatten och näring återställer jordens bördighet. Näring fördubblar även trädens tillväxt.

![Näring i receptboken med bevattnare, recept och rörverktyg](screenshots/recept-naring.png)

## Spela

1. **Bryt malm.** Gå med **WASD** till de grå stenarna (metall) och håll **vänster musknapp** på dem.
2. **Arbetsbänken.** Gå tillbaka till garaget och tryck **E** vid bänken. Klicka på metalluckan, så blir metallen plåt i pressen och hamnar i ryggsäcken. [Se en färdig motorlinje på bänken](screenshots/arbetsbank.png). Bänken och världen har varsin zoomnivå. Zooma in på en hall för att läsa portarnas namn.
3. **Borrar** låses upp efter 10 plåt. Ställ en borr på malm och dra band till bänkens luckor. De färgade pilarna på bänkens vänstra sida i garaget visar var banden ska in.
4. **Bygg inne i bänken:** dragverk, montering (välj recept i panelen), band, delare, sorterare och bandbroar. Det som når *Förråd* hamnar i ryggsäcken.
5. **Försegla** när 20 motorer är levererade. Allt på bänken blir en container, och den första är gratis. Ställ ut den i världen, mata den med borrar och dra motorerna till **lastkajen** i öster.
6. **Ritbordet** öppnas med **Tab** var som helst. Där kan du:
   - öppna en modul från biblioteket och bygga om den,
   - ändra ramen (B± och H±),
   - flytta portar med Inport och Utport på den mörka kanten,
   - byta vara på en inport: klicka på porten och välj varan i panelen till höger (där går den också att göra om till utport),
   - försegla igen. Förhandsvisningen visar ny takt, kostnad per kopia och portar som flyttas. *Uppdatera alla* skickar en våg över kopiorna, och *Förgrena* gör en ny modul.
7. Peka på en container och tryck **I** för att se kopians drift, el och portbuffertar.

**Ryggsäcken** öppnas med **Q** (eller *Öppna* under ryggsäcken). Där syns allt du bär med en bild av varje vara, och hovrar du över en vara står det vad den används till.

**Tillverka för hand** i ryggsäcken. Varje rad visar vilka råvaror som krävs och hur många omgångar som går att göra. *+5* beställer upp till fem omgångar och *Allt* så många råvarorna räcker till. Knappen *×* tömmer kön för varan. Materialet dras först när en omgång är klar. Från början kan du göra plåt och tråd. Fler recept tillkommer när du låser upp maskiner och recept. Det du gör för hand räknas inte till beställningarna.

**Lager och ryggsäck är skilda saker.** Ryggsäcken rymmer **200 av varje vara**. När den är full av en vara går det inte att bryta, hugga, ta ur lager eller ta emot mer av den från bänkens Förråd (bandet dit stannar). Det som redan låg över taket i en äldre sparning ligger kvar. Du förädlar för hand ur ryggsäcken. Byggen och köp betalas ur ryggsäcken först, sedan ur lager inom räckhåll och ur lasten om du sitter i ett godsfordon. Forskningen använder bara delar som levererats till Uppfinnarverkstaden i garaget. **Lastkajen** tar bara emot leveranser till expeditionen och aktuella kundbeställningar. Vill du ha motorer att forska för leder du en del av dem till ett lager med en delare och hämtar dem där. Verktyget **Lager** (6 plåt) ställer ut en låda i världen med **20 platser**. På varje plats ligger en bunt om högst 20 av samma vara, så ett lager rymmer 400 av en sort men bara 20 sorter:

- Band och lärlingar lämnar varor i lagret. De stannar där, de hamnar inte i ryggsäcken. Ett fullt lager stoppar bandet.
- Klicka på lagret (verktyget *Välj*) för att öppna det. Panelen visar de tjugo platserna med en bunt på varje, och ryggsäcken under. Ett klick på en bunt tar den, ett klick på en vara i ryggsäcken lägger i en bunt om 20. *Ta allt* och *Lägg i allt* flyttar allt som får plats. Du måste stå inom räckhåll för att flytta något.
- En ny sort behöver en tom plats. Är alla platser upptagna tar lagret bara emot varor som fyller på en påbörjad bunt.
- Dra ett band mot valfri sida så öppnas en [blå ingång](#dynamiska-lagerportar). **R** vrider lagrets framsida när du ställer ut det. Leder ett band rakt bort från framsidan lämnar lagret ut sina varor på det, sorterna i tur och ordning. Så blir ett lager en buffert mitt i en linje, eller platsen där lärlingarnas kristall kommer in på bandet.
- River du lagret hamnar innehållet i ryggsäcken.

**Ångra och gör om.** **Ctrl+Z** ångrar den senaste lokala placeringen, vridningen eller rivningen i enspelarläge. Ett sammanhängande drag räknas som ett steg. **Ctrl+Y** eller **Ctrl+Shift+Z** gör om det. Stå inom räckhåll och se till att du har plats och material. Produktionen fortsätter under tiden. Vid lokal rivning går varorna till ryggsäcken även om den redan är full. När du ångrar en bandbro behåller det ursprungliga bandet sin last. Lasten från det korsande bandet hamnar i ryggsäcken. Vid fjärrivning måste både byggdelar och last rymmas i utpostens lager.

**Från arbetsbänk till fabrik.** Rådgivaren räknar malm i ryggsäcken, i luckan och på väg genom maskinerna. Handplockade motorer räknas till ordern. Om utbandet har en lucka visar **Visa stopp** var du kan börja laga det. Försegling provkör linjen. Vid första förseglingen får du tillbaka kvarvarande varor i ryggsäcken. Varor från ritbordets provkörning går bara att använda där.

Vid versionsbyte följer innehållet med till portar för samma vara även om porten har flyttats. Saknas en kompatibel port går hela varor tillbaka till ryggsäcken.

Öppna **Biblioteket (B)** och välj [Containrar](screenshots/bibliotek-containrar.png) eller [Hallar](screenshots/bibliotek-hallar.png). Tryck **Ctrl+F** och skriv namnet eller varan som tillverkas. Välj en ruta för att se ritningen, vad den ger och behöver samt byggkostnaden. Gröna portar tar emot varor och orange portar skickar ut dem. När du byter flik ligger sökningen och valet kvar i varje flik.

Beställningarna 1–6 leder fram till sondmodulen. Den sjunde kräver månlandare och den åttonde fyller expeditionens lastfack. I fritt spel räknas rekord för takt, yta och kostnad. Led sondmoduler från fabriken till ett lager. Vid minst sex färdiga sondmoduler den senaste minuten räknas också yta och kostnad. Bara utportar i världen på ritningar som inte själva tar in sondmoduler räknas.

### Recept och skyltar

- **K** öppnar receptboken. I garaget ser du plåt, tråd, metall och koppar. Nya fynd och upplåsta recept fyller på listan. Ett recept visar alla insatsvaror som behövs, även de du ännu inte har hittat. Ett lås i kedjan betyder att du fortfarande behöver låsa upp själva tillverkningen.
- **M** visar kända fyndigheter. Bryt själv eller låt en borr eller lärling hitta en ny råvara. Du kan också få upp en råvara på kartan när du behöver den för ett recept, en aktuell beställning eller nästa forskningsprojekt. Fynden finns kvar efter att du har tömt ryggsäcken och laddat om spelet.
- **Sökning och varuval** följer samma upptäckter. Befintliga filter i sparade fabriker finns kvar. Du kan fortfarande leta efter nya fyndigheter ute i världen.
- **Skylten ovanför en montering** visar receptet med bilder: vad som går in och vad som kommer ut. Smältverket har samma skylt, och pressar, dragverk och ugnar får en när de gör något annat än det vanliga.
- **När en montering är vald** visar panelen till höger receptet med bilder, takten per minut och en knapp till receptboken. Receptlistan visar insatsvarorna i klartext.
- **Verktygsraden** längst ner har en bild på varje verktyg.

### Större karta, malm som tar slut

- Världen är 640 × 528 rutor, sexton gånger den förra ytan, så att det lönar sig att köra. I de nya markerna finns skog, blomsterängar och 54 nya fält som blir större och rikare ju längre bort de ligger. Den sträcker sig västerut, norrut och söderut från garaget. Lastkajen ligger kvar vid östra kanten, och det som redan var byggt står kvar.
- **Malmen tar slut.** Varje ruta har en mängd. Fälten nära garaget har ungefär 150 per ruta, mellanfälten 400 och de stora fälten långt i väster 700–900.
- En borr tömmer de fyra rutorna under sig och stannar när de är slut. Granskaren visar hur mycket som finns kvar och ungefär hur länge det räcker. Stenarna försvinner när rutan är tom.
- **Dygnet** är 12 minuter. Vid skymningen avtar solelen. På natten tänds lyktstolparna, bilens strålkastare och pannlampan. Inställningen **Dygnsljus** styr ljuset på skärmen. Solpanelerna följer alltid fabrikens klocka.
- **Malmen** syns i stenen: blanka järnklumpar, kopparklumpar med grön ärg, blå kiselskärvor, blanka kolstycken och violetta kristallklungor. Stenen krymper när rutan töms.
- **Skogen** har granar av två slag, tallar, björkar, breda lövträd och torrfuror, och på marken bärbuskar, stubbar med flugsvamp och timmertravar. Stammarna har fårad bark, kronorna består av många små lövklungor och granarna av taggiga grenkransar. Sten och berg har kornig yta.
- **Hugga träd:** håll vänster musknapp på ett träd. Ett litet träd tar 4 hugg och ger 3 ved, ett stort 8 hugg och 8 ved. Trädet lämnar en stubbe och växer upp igen efter ett dygn (12 minuter), om du inte har byggt på rutan.
- **Berg och sjöar** finns i de nya markerna. Där går det inte att bygga, gå eller köra, så du får bygga och köra runt dem. Placera [vattenpumpen på stranden](screenshots/sjostrand.png) med sugledningen i sjön. Den gamla världen och marken runt varje malmfält är alltid fri, och alla fält går att nå med bil.
- **Kartan** öppnas med **M**. Den visar utforskade områden, det du har byggt och var du står. Med **Zooma in** och **Hela världen** växlar du mellan din närmiljö och översikten.

### Välkommen tillbaka

När du öppnar en befintlig fabrik i enspelarläge får du en [pausad översikt](screenshots/valkommen-tillbaka.png). Här ser du den senaste aktiviteten som spelet känner igen, målet och vad som återstår. För en taktorder ser du också hur mycket som fattas per minut vid kajen. Under **Forskning** ser du vad verkstaden väntar på, om lärlingarna är på väg eller om ryggsäcken räcker.

**Visa stopp** flyttar kameran till problemet och lämnar spelaren på plats. Ett stopp på den aktuella orderns produktionslinje går före ett närmare stopp i en annan del av fabriken. När exakt en bandruta saknas kan du välja **Visa luckan**. Du bestämmer själv hur du vill laga den.

Tryck **Esc** eller välj **Fortsätt** för att spela. Öppna **Esc → Min fabrik** när du vill se läget igen. Även med rådgivaren avstängd ser du mål, driftstopp och pågående forskning.

### Rådgivaren

[Rådgivaren](screenshots/radgivare-kundorder.png) är på från start och delar den övre högra rutan med **Bevakning**. Klicka på respektive rubrik för att [fälla ihop eller visa detaljerna](screenshots/radgivare-hopfalld.png). På låga skärmar kan sektionerna börja hopfällda för att ge plats åt beställningarna.

**Bevakning** visas när du följer ett lagersaldo eller har driftstopp i fabriken. Klicka på saldot för att hitta lagret eller på **Driftstopp** för att öppna kartan. Båda genvägarna fungerar även när sektionen är hopfälld. Fäll ut den för att hoppa till nästa stopp med **Visa stopp** eller ändra **Skyltar i världen**. Bevakningen fungerar även med råden avstängda.

Norrsken, Bergslaget och Frostviken har egna beställningar i rutan nedanför. Där finns även delmålen, uppdragstexterna och genvägen till kajens behov. När du rullar bland beställningarna ligger rådgivaren och bevakningen kvar.

Flera råd kan visas samtidigt. Du kan bläddra mellan projekt där ryggsäcken täcker de delar som återstår efter det som redan finns i verkstaden. Klicka på ett råd för att öppna projektet eller packbilen. Du bestämmer när du vill lämna in material eller köpa bilen. Öppna kartan från rådet för att markera rätt malm. När motorordern är klar visar rådgivaren hur du gör den första containern. Senare kan du gå direkt till rätt forskningsprojekt och se vad som saknas. Före projektstart räknas materialet i hela fabriken. Sedan tipsar rådgivaren om det som ännu saknas i verkstaden. Du väljer själv när forskningen ska starta.

Ett kort tips kan också dyka upp utan att spelet pausas. **Visa borr** pekar ut en borr som tömt sitt fält. **Visa kajen** hjälper dig hitta en vara som väntar på en beställning. När du har forskat fram Smältverk kan du få tips om att spara en bunt stål till byggen. Har du redan en stållinje kan du gå direkt till den. Krysset i ett sådant tips stänger bara det tipset.

**Om ingen lämnar in material.** Öppna **F** och kontrollera att lärlingarna är påslagna. De hämtar överskott från lager. När en lärling inte kan nå lagret släpps bokningen så att en annan kan ta över. Om vägen stängs efter lastning behåller lärlingen varan. Du kan också gå fram till verkstaden och lämna in delar från ryggsäcken.

Om en bärare eller ett distributionsfordon har suttit fast i fem spelsekunder kan **Visa rutt** ta dig till rätt linje eller förbindelse. Saknas ett lager kan du få rådet direkt. Efter två handskördar kan du få en genväg till skördaren eller dess forskning. Lärlingarnas skördar räknas för sig och en bädd som redan har en skördare behöver inget tips.

Pausknappen på rådgivarens kort lägger undan det aktuella rådet tillfälligt. **Visa råd** tar tillbaka det. Andra problem och nya mål kan fortfarande visas. Krysset på rådgivarens fasta kort stänger av råden. Du kan alltid slå på eller av dem under **Esc → Inställningar → Rådgivaren**. Valet sparas lokalt i vanliga spel. I kompaktläge döljs hela orderpanelen tills du trycker **F2** igen.

### Forskning

Tryck **F** när du har förseglat din första container. I forskningsträdet låser du upp byggnader, fordon, recept och uppgraderingar. Följ grenarna uppifrån och ned. Med **Lägg i kö** kan du välja både ett projekt och det som bygger vidare på det. Verkstaden bearbetar ett projekt åt gången och tar det första i kön som kan starta. Andra grenar kan fortsätta medan du provar en prototyp. **Forska nu i stället** lägger det pågående projektet först i kön. Menyraden visar hur forskningen går och om verkstaden väntar på varor.

Efter första förseglingen blir arbetsbänken i garaget **Uppfinnarverkstaden**. Den står kvar på samma plats även i äldre sparningar. Tryck **E** eller **Tab** för ritbordet. Klicka på verkstaden för att visa projektet på vridbordet. Från andra sidan kartan kan du trycka **F** och välja **Visa verkstad**. Kameran flyttas till garaget och **Esc** tar dig tillbaka.

![Bilen på vridbordet i verkstaden, plåt på band och två lediga lärlingar](screenshots/uppfinnarverkstad.png)

Välj **Starta projekt**. Överst i forskningsfönstret ser du vilka delar som saknas och hur många lärlingarna är på väg med. **Levererat** visar vad som kommit fram. Stapeln visar hur mycket verkstaden har bearbetat.

| Sätt att leverera | Så gör du |
|---|---|
| Ryggsäck | Gå fram till verkstaden och tryck **F**. Välj **Lämna**. Siffran på knappen är antalet delar du kan lämna just nu. Håll pekaren över knappen för att se varorna. |
| Band | Rikta ett band mot valfri sida eller dra med **Ctrl** till verkstaden. En blå ingång visar anslutningen. Projektet tar bara det som saknas. Varor som blir över stannar på bandet. Använd separata band för olika varor så att de inte blockerar varandra. |
| Lärlingar | Slå på **Lärlingar** i forskningsfönstret. Lediga lärlingar hämtar överskott från lager inom 60 rutor och följer projektkön. De lämnar lagrens egna behov och reserver ifred. Håll gärna en av [portarna mot kolfältet](screenshots/verkstadsportar.png) fri för en kortare gångväg. Hämtningen är avstängd från början. |
| Fordon | Kör till ett lager vid garaget och anslut lagret med band till verkstaden. |

Om du **avbryter eller byter projekt** stannar materialet i verkstaden. Nästa projekt kan återanvända det. Övriga delar får du tillbaka med **Hämta överskott** vid garaget. Det som inte ryms i ryggsäcken ligger kvar. En äldre sparning behåller det aktiva projektet, inbetalda delar och kön.

**Prova på en minut.** Starta [Prova-verkstad.cmd](Prova/Prova-verkstad.cmd). Plåten kommer redan på band. Tryck **F** och lämna 20 tråd från ryggsäcken. Slå på lärlingarna så hämtar de motorerna till Ugn när Bilen är klar. Du kan också låta dem hämta tråden från början.

### Ingenjörsprov

**[Prova Motorpar](Prova/Prova-ingenjorsprov.cmd)** utan autosparning. I din egen fabrik hittar du **Ingenjörsprov · Motorpar** efter första förseglingen. Öppna **Forskning (F)**, välj **Motor** i receptboken (**K**) eller gå till ritbordet (**Tab**).

1. Välj **Provkör**. Målet är minst **24 motorer i minuten** på **10 × 6 rutor**. Bara metall och koppar får komma in. Monteringen gör två motorer av två plåtar och sex trådar på fem sekunder.
2. Läs vad som begränsar flödet. Ändra ritningen och välj **Prova igen**. [Byggtips](screenshots/ingenjorsprov.png) visar ett möjligt sätt att dra banden om du kör fast. Efter två simulerade minuters uppvärmning mäts det som faktiskt kommer ut under åtta minuter.
3. **Pausa prov** tar dig tillbaka till ditt eget bygge. **Fortsätt provet** hämtar din senaste lösning. **Återställ** börjar om från startritningen efter att du har bekräftat.
4. Klarar du provet får du [din lösning som container](screenshots/motorpar.png) i **Bibliotek (B)**. Den är vald direkt för placering. Du kan också välja **Motorpar** i andra monteringar. Det går att klara hela spelet utan provet.

### Fältforskning

**[Prova fältforskning](Prova/Prova-faltforskning.cmd)** utan autosparning. Du sitter i flakbilen vid bauxiten. Välj **Ta 20 borrprov**. Följ den orange markeringen hem. Vid garaget finns en vattentank, en vindsnurra och ett lager. Placera prototypen i luckan mellan tanken och lagret med utgången mot lagret.

![Flakbilen tar borrprov med den mobila provstationen](screenshots/faltforskning.png)

I din egen fabrik börjar resan i **Uppfinnarverkstaden**.

1. Forska fram **Vätskor** och **Godsfordon**. Välj **Aluminium** i **F**. Lämna 30 stål, 15 motorer och 10 kretskort. Verkstaden kan ta nästa projekt medan du är ute.
2. Kör en flakbil eller skåplastbil till garaget och välj **Montera provstation**. Den har en egen provlåda så du kan använda hela lastutrymmet.
3. Följ pilen på minikartan eller den orange ringen på **M** till bauxiten i nordväst. Parkera vid fältet och välj **Ta 20 borrprov**. Stödbenen håller bilen stilla i fem sekunder. En grön bock markerar den undersökta platsen.
4. Kör hem med samma fordon. Välj **Lämna prover**, kliv ur med **G** och välj **Aluminium → Placera prototyp gratis** i **F**. Om bilen sitter fast kan du välja **Ersätt station** i en annan lastbil vid garaget. Då behöver du ta nya prover.
5. Ge raffinaderiet 40 kW och vatten. Du väljer själv plats. En full provlåda ger 40 bauxit, precis till de första tio tackorna. Om gruvan redan är utbruten kan du ändå ta borrprov. Fyll då på med bauxit från band eller ryggsäcken. Ta ut tackorna eller anslut ett lager så att utgången hålls fri.

Efter tio tackor behåller du raffinaderiet och kan bygga fler. Du kan flytta prototypen under provet utan att förlora framsteg. En äldre sparning där Aluminium redan pågår eller står i kö behåller sina tidigare villkor.

### Lärlingarnas idéer

Tryck **L** och välj **Idéer**. Varje kort visar den lärling som har kommit längst. Klicka på en lärling ute i fabriken för att se hur långt just den har kommit. En gul glödlampa betyder att du har ett förslag att ta ställning till.

| När en och samma lärling har … | … kan du använda idén för | Du sparar |
|---|---|---|
| brutit 20 enheter malm | Snabbare lärlingar | 6 motorer och 2 kretskort |
| lämnat tre fulla lass | Bärsele | 2 linser och 4 motorer |
| byggt klart fem byggplatser | Ritningsstämpeln | 8 motorer och 4 kretskort |

Klicka på kortet för att öppna projektet i **Forskning (F)**. Där ser du hur idén uppstod. Välj **Använd idén** för att sänka materialkostnaden med **20 %**. Du kan välja rabatten redan innan du har forskat fram Snabbare lärlingar, som krävs för att starta Bärsele. Du kan också starta och slutföra alla tre projekten till ordinarie pris.

Du kan tacka ja medan projektet pågår. Blir det delar över ligger de kvar i verkstaden. Hämta dem där eller låt nästa projekt använda dem. Fabriken behåller färdiga idéer även om du byter syssla eller skrotar lärlingen. I en äldre sparfil börjar lärlingarnas räknare på noll.

**[Prova idéerna](Prova/Prova-ideer.cmd)** utan autosparning. Välj **Snabbare lärlingar** och använd idén från Lärling 2. Kostnaden sjunker från 30 motorer och 10 kretskort till 24 motorer och 8 kretskort. Låt spelet gå medan Lärling 1 bygger bandet till verkstaden. Efter fem banddelar får du också en idé för Ritningsstämpeln.

![Lärling 2 har hittat ett snabbare sätt att svinga hackan. Knappen visar vad idén sparar.](screenshots/larlingsideer.png)

### Prova Bandbro och Borr II

När verkstaden har bearbetat delarna får du en orangevit prototyp. Tryck **F**, välj projektet och klicka på **Placera prototyp gratis**. På maskinen ser du hur långt du har kommit. Klicka på den för att se vad som återstår. **Visa prototyp** i forskningen hjälper dig hitta tillbaka.

- **Bandbro** kräver en vara genom varje bana, en i nord–sydlig riktning och en i öst–västlig. Riktningen längs banan är valfri. Lägg bron på ett band eller på en tom ruta. Saknar du en korsning kan du dra två korta band ut från bron, exempelvis ett åt höger och ett nedåt. Välj bron och klicka på **Skicka provplåtar**. Två plåtar ingår. En vara som fastnat räknas först när den har lämnat bron.
- **Borr II** ska bryta 50 enheter. Klicka på en borr som redan har el och ett utgående band, eller placera en ny på malm. Om borren stannar kan du kontrollera strömmen och följa bandet till nästa maskin. En full utgång stoppar brytningen.

Du kan flytta prototypen utan att börja om. Välj **Lossa och behåll framstegen** på en befintlig borr. En ny provmaskin kan du riva och placera igen via **F**. När provet är klart står maskinen kvar och uppgraderingen gäller i hela fabriken. Tidigare upplåst forskning är kvar när du öppnar en äldre sparning.

**[Starta båda proven](Prova/Prova-prototyper.cmd)** och klicka på **Skicka provplåtar**. Lager står redan i kö och kan börja ta emot delar när båda plåtarna passerat. Under tiden bryter provborren metall. En delare leder överskottet till lastkajen.

![Bandbron är vald och räknaren på Borr II visar hur mycket metall den har brutit](screenshots/prototyper.png)

Beställningarna 1–3 låser fortfarande upp borren, monteringen, delaren och förseglingen. Därefter öppnar forskningen nya maskiner och recept. Beställning 7 låser upp kraftmodulen.

| Gren | Projekt (uppifrån och ner) | Ger |
| --- | --- | --- |
| Band | Snabbband I → Snabbband II | banden går 150/min, sedan 240/min |
| Logistik | Bandbro → Lager → Sorterare | tre byggnader |
| El | Vindkraft | bygg fler vindsnurror efter de två första |
| Utvinning | Borr II → Borr III → Sparsam borrning | 45/min, 60/min, var tredje malm kostar inget av fältet |
| Utvinning | Borr II → Handverktyg → Stövlar och kikare | dubbelt så fort för hand, sedan fortare gång och längre räckhåll |
| Elektronik | Ugn → Sensor → Servo → Sondmodul | ugnen med kretskort och ramar, sensorer och servon, sedan sondmoduler och Servopar |
| Stål | Smältverk → Kolkraftverk | smältverket (kräver att du har hittat kol), sedan kraftverket |
| Stål | Smältverk → Tryckkärl → Motor av stål → Tråd av folie | ett recept eller en ritning per steg |
| Farkoster | Bilen → Starkare motor | bilen går att bygga, sedan 22 rutor i sekunden i stället för 16 |
| Robotar | Lärling → Snabbare lärlingar → Bärsele | lärlingen går att bygga, sedan dubbla farten, sedan bär den 20 i taget |
| Optik | Slipverk → Solpanel → Laser → Navigator | slipverket (kräver att du har hittat kristall), solpanelen, sedan ett recept per steg |
| Skala | Större ram I → Större ram II | ramen kan bli 12 × 9, sedan 14 × 10 |
| Skala | Större ram I → Två fria kopior | två containrar utan kostnad |
| Bilen | Starkare motor → Godsfordon → Bäraren | flakbil för 8 buntar eller skåplastbil för 24, sedan automatiska rutter med bärare eller skåplastbil |
| Skala | Större ram II → Hallen | en fabrik av containrar, ram upp till 30 × 24 |
| Robotar | Lärling → Ritningsstämpeln | mallar av världen som lärlingarna bygger |

En sparning från före trädet behåller det som redan var upplåst, och bil, lager och kolkraftverk om de redan var byggda.

Snabbare band ändrar inte de containrar som redan står ute. Deras takt mättes när de förseglades, så försegla om originalet för att de ska dra nytta av de nya banden.

### Följ en uppdatering

Välj **Försegla igen** på ritbordet. [Förhandsvisningen](screenshots/uppdatera-pris.png) jämför den gamla och nya ritningen, produktionen per minut, råvarubehovet och portarna. Klicka på antalet kopior för att se var varje byggnad står och vad just den behöver. Två fristående kopior och en hall med två likadana containrar kostar tillsammans fyra plåtar om du lägger till ett band i ritningen. Hallar som inte fungerar i provet och kopior som saknar plats räknas bort.

**Uppdatera alla** sparar den nya versionen. **Förgrena** ger dig en separat ritning. Du kan avbryta provet eller stänga jämförelsen med **Esc**.

Välj en byggnad i världen eller titta in med **I**. Öppna [Bibliotek → Uppdateringar](screenshots/uppdatera-kopior.png) med **B** för att följa flera kopior. Från en ritnings eget kort begränsas listan till den ritningen och hallar som innehåller den. **Visa bara återstående** döljer färdiga kopior. **Visa** flyttar kameran till vald byggnad.

| Status | Vad du kan göra |
| --- | --- |
| I kö | Låt tiden gå. En kopia uppdateras per halvsekund vid normal fart. |
| Väntar på material | **Visa lager** markerar lagren med varan på kartan. Gå nära lagret, lägg materialet i ryggsäcken eller ha det på flaket när du kör. **Recept** visar hur du tillverkar varan. Kopian fortsätter på sin gamla version och försöker automatiskt igen. |
| Saknar plats | Frigör den angivna rutan. Vid berg eller vatten behöver du flytta byggnaden eller ändra ritningen. Välj **Försök uppgradera** när det finns plats. |
| Kontrollera hallen | Välj **Öppna hallen** och använd den nya containerversionen i utkastet. Gör plats och koppla om banden vid behov. Försegla hallen igen. |
| Uppdaterad | Kopian använder den senaste versionen. Kontrollera el, inmatning och utmatning med **I** om produktionen har stannat. |

I flerspelarläget tar automatiska uppdateringar material ur den gemensamma ryggsäcken. Då betalar alla samma kostnad oavsett var de står.

### Hallen: en fabrik av containrar

I en container bygger du med maskiner. I en [**hall**](screenshots/hallfonster.png) bygger du med containrar. Den låses upp med forskningsprojektet Hallen (60 motorer, 30 kretskort, efter Större ram II).

1. Gå in på ritbordet (Tab) och tryck **Ny hall**. Ramen är 20 × 16 från början och kan bli 30 × 24.
2. Välj en container i [rutnätet till höger](screenshots/hallval.png) eller via verktygsraden och ställ den i ramen. Varje ruta visar produktens ikon, takt per minut och storleken i hallen. Håll pekaren över en ruta för att se alla in- och utvaror. Har du fler än fyra containrar kan du söka på namn eller produkt med **Ctrl+F**. Du betalar först när du bygger hallen.
3. Dra band mellan containrarnas portar och hallens portar i den mörka kanten. Containrarna går medan du bygger, så du ser om de får det de behöver.
4. Försegla. Hallen hamnar i biblioteket med ett eget kort: vad den ger, vad den behöver och vad den kostar (summan av containrarna och banden).
5. Ställ ut den i världen som en container. Lådan är som alltid halva ramen, så en hall på 20 × 16 blir en byggnad på 10 × 8 rutor. Den drar el för alla maskiner i alla sina containrar.

**Saknas inportar i en äldre hall?** Öppna hallen på ritbordet. Om det går att följa ett band från en ledig plats på ramen till en känd inport på en container, föreslår ritbordet rätt vara. Klicka på den orange knappen **Lägg till …** under *Inport*, granska banden och välj **Försegla igen**. Med **Uppdatera alla** får befintliga kopior den nya ritningen. Kontrollera också att det går band till de nya inportarna i världen.

När flera band går ihop får de som har en vara redo turas om. Ett gemensamt utband begränsar fortfarande hur mycket hallen kan leverera. En port utan flöde under provet blir kvar på ritningen men räknas inte med i den förseglade lådans recept.

- **Vågen går genom nivåerna.** Ändrar du en container och förseglar om den får varje hall som innehåller den en ny version, mäts om, och hallarna i världen uppgraderas mot mellanskillnaden. Fungerar hallen inte med den nya containern (den får inte plats, eller portarna har flyttat så att inget kommer ut) står hallen kvar på sin gamla version, och du får ett besked.
- **Insyn (I)** i en hall visar containrarna och banden mellan dem.
- **Slutmonteringen** är hallens egen maskin (forskning under Hallen: 20 sondmoduler, 10 navigatorer). Den står bara i en hall, tar 4 × 4 rutor och sätter ihop en **månlandare** av 2 sondmoduler, 1 navigator och 4 ramar på 30 s. Sjunde beställningen, Månlandare 1/min i 3 min, går därför bara att klara med en hall. `spela.cmd -- --demo=landare --insyn` visar en.
- En hall kan inte stå i en hall. **Nytt utkast** ger ett vanligt ritbord för en container igen.

`spela.cmd -- --demo=hall` visar en hall med två motorcontainrar som matas från lager. Lägg till `--ritbord` för hallen på ritbordet eller `--insyn` för insynen.

### Bygg ett godsfordon

Forska fram **Godsfordon** efter **Starkare motor** för 30 motorer och 20 stål. Har du redan forskat fram **Lastbilen** i ett sparat spel är båda alternativen upplåsta. Alla befintliga flak behåller sin last.

| Fordon | Så bygger du | Kostnad | Last |
| --- | --- | --- | --- |
| Flakbil | Gå fram till bilen. Öppna **Bil** högst upp, välj bilen och tryck **Bygg flak** | 40 plåt, 10 stål, 4 motorer utöver bilen | 8 buntar, högst 160 varor |
| Skåplastbil | Välj **Bil → Bygg skåplastbil** till fots på öppen mark eller **B → Linjer → Bygg skåplastbil** på en sparad linje | 80 plåt, 30 stål, 12 motorer för hela fordonet | 24 buntar, högst 480 varor |

Flakbilen håller bilens fart. Släpet svänger kring dragkroken och lasten syns på flaket. Skåplastbilen har ett fast skåp och tre axlar. Den kör i högst 14 rutor per sekund och behöver mer svängrum. Varje fordon har egen last, även i nätspel.

1. Kliv i med **G** och kör inom fyra rutor från ett lager eller centrallager. Panelen till höger visar lasten och närmaste lager.
2. Klicka på en vara i lagret för att lasta en bunt. Klicka i lasten för att lossa. I skåplastbilen flyttar **Skift + klick** så mycket som får plats av samma vara. **Lasta på allt** och **Lossa allt** gäller alla varor.
3. När du står längre från lagret kan du flytta varor mellan fordonet och ryggsäcken.

`spela.cmd -- --demo=lastbil` öppnar det tidigare demot med flakbilen vid ett lager.

### Bäraren: en lastrobot som kör din rutt

**Bäraren** hämtar och lämnar varor åt dig. Du kör rutten en gång själv, och sedan kör bäraren den om och om igen. Den låses upp med forskningsprojektet **Bärare + packbil** (40 motorer, 30 stål, efter Godsfordon).

1. Kliv i en flakbil eller skåplastbil med **G**. Välj **Spela in en rutt åt en bärare** i flakbilen eller **Spela in rutt** i skåplastbilen.
2. Kör till ett lager och lasta på, kör till ett annat och lossa. Varje gång du lastar eller lossar blir det ett stopp, och vägen du kör däremellan blir bärarens väg. Trycker du Klar långt från det första lagret (mer än 6 rutor) kör bäraren samma väg tillbaka, utan att stanna vid stoppen på hemvägen. Kör du själv tillbaka till det första lagret innan du trycker Klar går rutten runt, och bäraren följer din hemväg.
3. Välj **Bygg bärare** (30 plåt, 10 stål, 6 motorer) för att börja köra direkt, eller **Spara linje** om du vill välja fordon senare.

Om alla sex platser är upptagna kan du [spara linjen utan att köpa ett fordon](screenshots/linje-full.png). Under **B → Linjer** kan du välja **Flytta en bärare hit**. Bäraren behåller lasten och byter linje vid nästa stopp. För att frigöra en plats under inspelning, välj **Hantera fordon** och skrota en bärare eller parkera din skåplastbil. Stäng fönstret för att fortsätta med samma inspelning.

- Bäraren bär 4 buntar om 20 och kör 7 rutor i sekunden. Du går 6 och bilen kör 16.
- Den lastar de sorter du lastade vid stoppet. Använde du **Lasta på allt** tar den allt som finns. Detsamma gäller när den lossar.
- Finns det inget att hämta väntar den vid lagret i stället för att köra tom. Är lagret fullt där den ska lossa väntar den där med lasten.
- Rivs ett lager på rutten står den kvar vid stoppet och säger det. Ställ ett lager på samma ruta eller spela in rutten på nytt.
- Klicka på en bärare med Välj för att se vad den gör och rutten utritad på marken. Välj en annan linje i listan, byt väg med **Kör om linjen** eller **skrota** bäraren. Skrotning ger tillbaka materialet, och lasten hamnar i ryggsäcken.
- Du kan ha högst 6 fordon på inspelade linjer samtidigt. Små bärare kör rakt mellan vägpunkterna och krockar inte med något.

Den inspelade vägen sparas i **B → Linjer**. Med **Bygg bärare** får du ytterligare ett fordon på samma linje till samma kostnad. Vill du ändra vägen för alla, kliv i en flakbil eller skåplastbil med **G** och välj **Kör om linjen**. När du har spelat in den nya vägen byter varje bärare vid sitt nästa stopp och behåller sin last. Om linjerna saknar gemensamma stopp kör den därifrån till närmaste nya stopp.

I äldre sparningar får varje bärare en egen linje. En linje finns kvar även när det sista fordonet skrotas. Du kan använda den igen eller ta bort den från biblioteket.

`spela.cmd -- --demo=barare` visar en bärare som kör motorer mellan två lager.

### Ritningsstämpeln: mallar av världen

Förseglingen gör en container av det som står på ritbordet. **Ritningsstämpeln** gör samma sak med världen utanför: borrar, band, delare, sorterare, bandbroar, stolpar, kraftverk, lager och containrar. Den låses upp med forskningsprojektet Ritningsstämpeln (40 motorer, 20 kretskort, efter Två fria kopior).

1. Tryck **Markera område** under Mallar i panelen till höger, håll vänster musknapp och dra över det du vill spara. Släpp. Det som står helt inom området blir en mall, och stämpeln hamnar i handen.
2. Vrid mallen ett kvarts varv med **R** medurs eller **Skift+R** moturs. Du kan också klicka på pilarna under verktygen. Måtten och flödespilarna följer med. Originalet ligger kvar i biblioteket i samma riktning som du ritade det.
3. Klicka där mallen ska stå. Grönt betyder att allt får plats. Om bara en del passar visas byggbara delar i blått och hinder i rött. Varje del som får plats blir en **byggplats**. Borrar behöver malm under sig. Stämplingen kostar ingenting.
4. **Lediga lärlingar** (de utan syssla) bygger byggplatserna. Lärlingen hämtar det delen kostar i lagren, går till platsen och bygger. Materialet får ligga i olika lager: plåten i ett och tråden i ett annat går bra, och då går lärlingen till båda. Ryggsäcken rörs inte.
5. Om material saknas visar lärlingen [varan och antalet för närmaste lediga byggplats](screenshots/larling-material.png). Panelen visar också byggets namn och koordinater. Det som lärlingen redan bär är avräknat. Fyll på i ett lager för att få igång bygget. Är alla byggen upptagna väntar lärlingen utan att ge materialvarning.

- Ett klick på en byggplats med verktyget *Välj* bygger den själv ur ryggsäcken. Högerklick tar bort den. *Ta bort alla* i panelen tömmer listan.
- En mall kan vara högst 24 rutor på en sida, och du kan ha 12 mallar.
- När du stämplar flera gånger i rad behåller du den valda riktningen. Välj mallen på nytt för att börja om från originalet.

`spela.cmd -- --demo=mall` visar två lärlingar som bygger en stämplad borr med band ur två lager.

### Lärlingar

Lampan, svetsglasögonen, bygghjälmen och den lila mössan följer lärlingens nummer. Stilarna återkommer från nummer fem. Alla lärlingar kan lära sig samma sysslor. De tar fram en hacka vid gruvan, en yxa vid träden, en kratta vid odlingen och en klubba när de bygger. På kartongen ser du vilken vara lärlingen bär mest av.

**Prova själv.** Starta [`Prova-larlingar.cmd`](Prova/Prova-larlingar.cmd) och välj en av de tre lärlingarna vid metallfältet. Den gröna linjen visar den planerade gångvägen. Punkten visar var lärlingen ska stå och ringen visar var den ska arbeta. Följ metallen från lagret genom bandets båda gula böjar.

![En lärling på väg runt solpanelen medan två andra bryter metall på varsin ruta](screenshots/lagarbete.png)

Tryck **L** för en översikt. Välj **Problem** för att visa lärlingar som behöver hjälp. Välj **Visa** där eller klicka på en lärling i världen för att se aktuell uppgift, last och råd vid stopp. **Följ** flyttar kameran med lärlingen. **Esc** tar dig tillbaka.

Lärlingarna går runt byggnader, berg och vatten. De delar en karta för längre resor mellan utposter. Ett nytt hinder får dem att söka en annan väg. En röd markering visar vart en lärling försöker komma om vägen är spärrad. Öppna en passage så fortsätter den själv med lasten kvar. Vid flytt mellan lager kontrollerar lärlingen både överskott och behov en gång till när den kommer fram.

En lärling är en robot som upprepar en syssla du har visat den. Den forskas fram under Bilen i trädet (40 plåt, 10 motorer) och kostar sedan 10 plåt, 2 motorer och 10 tråd styck. Du kan ha upp till 24 lärlingar i fabriken.

1. Välj verktyget **Lärling** (plats 7 på första byggraden i världen från början) och klicka där den ska stå.
2. Välj den med ett klick (verktyget *Välj*) och tryck **Visa en syssla** i panelen till höger.
3. Gör arbetet själv: bryt malm, eller klicka på ett kolkraftverk för att fylla på det. Panelen visar stegen medan du gör dem.
4. Tryck **Klar**. Lärlingen går dit du stod och gör samma sak i samma ordning, om och om igen.

- Lärlingen bär det den bryter, 10 i taget. När den har fullt går den till närmaste lager som har plats och lastar av. Finns inget lager står den kvar med fullt i famnen, och skylten säger det.
- Ett kolkraftverk fyller lärlingen på med kol den själv har brutit och bär, inte ur ryggsäcken. Visa först kolbrytningen, sedan klicket på kraftverket.
- Det är lärlingarna som hämtar **kristall**, som inte går att borra. Se Optikgrenen nedan.
- Klickar du på ett lager medan du visar sysslan lastar lärlingen av just där i stället för i närmaste. Den går 4 rutor i sekunden och bryter 40 malm i minuten när den står vid malmen.
- Tar rutan slut letar den upp samma malm inom sex rutor. Finns ingen går den vidare till nästa steg.
- Lärlingar som jobbar i samma område väljer olika träd och malmrutor när det går. Finns det bara en malmruta kvar kan flera bryta där.
- **Flera lärlingar kan dela en syssla** (*Gör som Syssla 1*). Innan du visar om sysslan ser du numren på alla som påverkas, även de som pausar.
- **Bygg tills vidare** lämnar lasten i ryggsäcken och låter lärlingen bygga eller flytta varor. [**Återgå till sysslan**](screenshots/aterga-syssla.png) börjar om från första steget. Du kan spara och ladda under pausen. Välj *Visa en syssla* under pausen för att visa en ny, egen runda.
- Sysslor utan utförare sparas också. Ge en annan lärling sysslan eller ta bort den med **×**. En pausad syssla är skyddad mot borttagning.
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
| Solpanel | upp till 100 kW dagtid, 0 kW nattetid. Kostar bland annat 8 linser |
| Laser | recept i monteringen: 1 lins + 1 kretskort + 1 stål |
| Navigator | recept i monteringen: 1 laser + 1 sensor + 1 tryckkärl |
| Bärsele (under Snabbare lärlingar) | lärlingarna bär 20 i taget |

Bergslaget har två nya beställningar efter tryckkärlen: 20 linser, och sedan navigator 4/min i 2 minuter.

`spela.cmd -- --demo=kristall` visar två lärlingar som bär kristall till ett lager, som lämnar ut den på ett band. Lägg till `--select=lager` för lagrets panel eller `--ritbord` för slipverket.

### Kolgrenen

Norr om garaget och långt i sydost finns **kol**, de svarta stenarna. Första gången du bryter kol öppnas grenen:

- **Smältverket** (2×2) gör stål av 2 metall och 1 kol, 15 stål/min.
- **Maskinerna är verb.** En tom press, ugn eller dragverk ställer om sig efter råvaran som kommer in. Dragverket drar kolfiber av kol, och ugnen bränner grafit av kol. En skylt på maskinen visar vad den gör när det inte är det vanliga.
- **Biblioteket (B)** visar containrar, hallar och mallar i ett sökbart rutnät med en separat vy för den valda ritningen. Under **Linjer** hanterar du fordon och sparade rutter.
- **Verktygsraden** visar priset som varuikoner med antal. Det du inte har råd med är rött, räknat på ryggsäcken och lager inom räckhåll. Håll pekaren över ett verktyg så står det vad det gör, vad det kostar och vad som fattas.
- **Strand.** Runt sjöarna ligger en remsa sand, blöt närmast vattnet, och skummet slår in i en smal rand. Strandlinjen är ojämn och följer inte rutorna (`strand.png`).
- **Menyraden** har en ikon framför varje knapp. **Borrarna** får på håll en list runt överkanten i lägets färg, som containrarna: grön arbetar, röd fullt ut, röd med överstruken malm för tomt fält, blinkande gul ingen el (`menyrad_ikoner.png`). Varje maskin i verktygsraden har en egen hjälptext som räknas fram ur dess recept.
- **Språk.** Spelet finns på engelska (förvalt) och svenska. Språket väljs under Meny → Inställningar och byts direkt. Koden står på engelska och varje text går genom `B.t("…")`; svenskan ligger i `scripts/sim/lang_sv.gd` (engelsk text → svensk). Ett språk till är en fil till och en rad i `B.LANGS`. Spelläget och sparfilerna innehåller ingen översatt text, så två spelare kan ha olika språk. `--lang=sv` eller `--lang=en` väljer språk för en körning utan att spara valet.
- **Ett fönster åt gången.** Det fönster du öppnar stänger de andra, så inget hamnar ovanpå något annat.
- **Läsliga skyltar.** Skyltarna i världen är lika stora på skärmen hur långt du än zoomar ut. På håll (från zoom 1,9) visas bara containrarnas namn; portskyltar, lagersiffror och lärlingarnas skyltar kommer tillbaka när du zoomar in. Den lärling eller bärare du har valt behåller sin skylt.
- **Ett utseende.** Alla knappar, fält och hjälprutor delar ett tema: svag ram på vanliga knappar, orange på det som är valt, röd på det som tar bort något. Varorna visas med sina ikoner i ryggsäcken, beställningarna och rutan för det du pekar på.
- **Status på håll.** När du zoomar ut (från zoom 1,9) får varje container en list runt taket i statusfärgen: grön arbetar, orange väntar på en vara, röd fullt ut, gul som blinkar ingen el. I närbild är det lampan på taket som visar samma sak.
- **Sliten mark.** Där du bygger blir marken packad jord, med ojämn kant ut i gräset: stråk längs banden och en plätt runt varje byggnad. Rutnätet syns tydligt bara när du håller ett byggverktyg.
- **Städad skärm.** Beställningsrutan visar vara, takt och mätare; *Visa uppdragstexten* fäller ut resten. Meddelanden tonar bort av sig själva och finns kvar i loggen (J). Raden under verktygen visar bara det som gäller verktyget du håller; alla tangenter står i hjälpen (H).
- **Odling.** Varje fällt träd ger ett skott. Det första öppnar forskningen *Odling*, som ger odlingsbädden (3×3) och plantskolan. Ett skott växer till ett savträd på 48 sekunder och ger 3 savbark. Klicka på bädden för att skörda och plantera. Du kan plantera direkt efter skörden och behåller skotten som blir över. **Mylla ner skott** använder upp till fyra skott för att förbättra jorden. Lärlingar och skördare sköter fortfarande detta automatiskt. Skörden tär på jorden: under 50 % bördighet växer träden hälften så fort, och jorden bleknar. Pressen gör harts av bark, plantskolan gör 2 skott av 1 bark, så en del av skörden måste tillbaka. Visa en lärling bädden och ett lager, så hämtar den skott i lagren själv. Forskningen *Hartskort* ger kretskort av wafer och harts, utan koppar. Prova med `--demo=odling`.
- **Vätskor.** Forska fram Vätskor (efter Odling). Rör, tankar och pumpar som rör vid varandra delar på en vätska, och två olika vätskor går inte att koppla ihop. Vattenpumpen står vid en sjö. Extraktorn pressar råsav ur savbark, destillatorn gör biodrivmedel av saven och biokraftverket eldar det (360 kW). Bevattnaren ger odlingsbäddar vatten så att jorden återhämtar sig fortare. Alla delar ligger under verktyget Rör, där delen väljs i rutan. Prova med `--demo=vatskor`.
- **Fraktionering.** Forska fram Fraktionering (efter Vätskor). Fraktionatorn får ut tjärharts, biodrivmedel och näring ur råsav och vatten på en gång, men står när någon av de tre inte får plats. Överflödesventilen släpper fram det en tank inte rymmer, och spjälkaren gör om det: tjärharts till biodrivmedel eller fast harts, biodrivmedel till näring. Näring i bevattnaren får träden att växa dubbelt så fort. Tomma rör märks för en vätska i rutan. Issmältaren gör vatten av is. Prova med `--demo=fraktion`.
- **Drivceller åt Frostviken.** Efter isen beställer Frostviken drivceller: först 30 stycken, sedan 6 i minuten i tre minuter. Tappverket fyller ett tryckkärl med 6 liter biodrivmedel. Prova med `--demo=drivcell`.
- **Lärlingar hugger träd.** Fäll ett träd medan lärlingen tittar, så blir det ett steg i sysslan. Den fäller det visade trädet och sedan närmaste som står kvar inom 12 rutor, och bär ved och skott till lagret. Träden växer upp igen efter ett dygn, så en dunge räcker inte hur länge som helst. Prova med `--demo=vedhuggare`.
- **Ihopkopplade lager.** Öppna ett lager och välj under **Behov** hur mycket det ska ha av en vara. Du kan välja målet i listan, ändra en bunt i taget med − och + eller ta bort behovet med ×. Lediga lärlingar bär dit det som fattas från andra lager inom 60 rutor. Ett lager utan önskemål för varan lämnar ifrån sig allt, ett lager med önskemål bara det som ligger över. Byggplatser går före. Längre sträckor är bärarens jobb. Kartan (M) visar överst summan av varje vara i alla lager; klicka på en vara så märks lagren som har den ut med vit ram och antalen skrivs ut. Prova med `--demo=lagernat`.
- **Lärlingsfönstret (L)** listar alla lärlingar: syssla, vad de gör just nu, vad de bär och hur långt bort de är. De som har problem står överst. *Visa* flyttar kameran till lärlingen och följer den, och lärlingen blir vald. Gå själv eller tryck Esc så kommer kameran tillbaka.
- **Lärlingar bygger ur biblioteket.** Tre vägar: knappen *Lärling bygger* på kortet, *Låt bygga ur biblioteket* när du har klickat på en lärling, eller Shift+klick med en container, borr, kraftkälla, lager, delare eller sorterare i handen. Det blir en byggplats, och en lärling utan syssla hämtar materialet i närmaste lager som har det. Peka på en byggplats för att se vad den kostar och vad som saknas i lagren.
- **Driftstopp** under beställningarna visar antalet fel och riktningen till närmaste stopp. Peka där för en sammanfattning eller klicka för att se felen på kartan.
- **Visa stopp** går till orsaken. Spelet letar högst 48 rutor bakåt efter en entydig lucka i ett band. Vid förgreningar eller osäker riktning visas den väntande maskinen.
- **Frostviken Drivmedel** är en tredje kund, som öppnar när bilen finns. Den vill ha **is**, och is finns bara på ett fält cirka 180 rutor norr om garaget, i snön bakom berg och sjö. Först 200 is, sedan 30/min i 3 minuter, räknat vid lastkajen. Den andra går bara med en linje som går av sig själv: borrar med egen el där uppe, och band eller bärare hem. `spela.cmd -- --demo=is` ställer dig vid fältet.
- **Bergslaget** är en andra kund. Dess beställningar står under Norrskens och löper bredvid dem:
  1. *Leverera 20 stål.* Smältverket forskas fram först.
  2. *Tryckkärl 6/min i 2 min.* Receptet tryckkärl (2 stål + 1 kolfiber) forskas fram först.
  3. *Leverera 20 linser.*
  4. *Navigator 4/min i 2 min.*
  5. *Leverera 20 aluminium.*
  6. *Aluminium 12/min i 3 min.*
  - Ritningarna **Motor (stål)** (1 stål + 2 tråd) och **Tråd av folie** (pressen gör folie av koppar, dragverket drar 3 tråd av varje folie) ligger under Tryckkärl i forskningsträdet.
- Ritningarna är alternativ, inte uppgraderingar. Stålmotorn sparar koppar men kräver kol, och den behöver andra portar på modulen. Då får du välja mellan *Uppdatera alla* och *Förgrena*.

Designen bakom står i `coordination/projects/automationsspel/design/foradlingsstruktur.md`.

### Kontroller

| Tangent | Gör |
| --- | --- |
| W A S D / pilar | gå (i kamerans riktning) |
| vänster musknapp | bygga, välja, bryta malm (håll), fylla en lucka eller dra för att lägga band |
| 1 och vänsterklick på band | ta en vara till ryggsäcken, håll inne för fler eller svep längs bandet |
| högerklick | riva (håll och dra för att riva flera), full återbetalning |
| Ctrl+vänsterdrag | planera band eller rör och se kostnaden |
| C | ta upp verktyg och riktning från en befintlig byggdel |
| Ctrl+Z / Ctrl+Y | ångra / göra om en lokal byggåtgärd i enspelarläge |
| V | följa en vald containers produktion eller ett rörnät |
| T | öppna eller stänga produktionsöversikten |
| U | öppna eller stänga Distribution efter forskningen Bärare + packbil |
| F2 | växla mellan kompakt och fullständig spelvy |
| 1–9, 0 | välj verktyget på platsen. Tryck igen för att öppna dess grupp |
| Skift + mushjul | byt byggrad |
| Högerklick på en plats | ändra platsens genväg |
| R / Shift+R | vrid vald byggnad eller markerad mall 90° medurs eller moturs före placering |
| **Z / X**, mittenknappen | vrida kameran; **N** ställer norr uppåt |
| Q | öppna eller stänga ryggsäcken |
| K / Ctrl+F | öppna receptboken / söka efter en vara |
| F | Uppfinnarverkstaden, forskning och projektkö |
| M | karta, lager och fordon |
| G | kliva i närmaste bil eller gå ur bilen |
| L | lärlingslista med filter och sökning |
| E | gå in i eller ut ur arbetsbänken |
| Tab | ritbordet (efter första förseglingen) |
| I | öppna eller stäng taket på en utpekad eller vald container eller hall |
| Delete | riva det markerade |
| hjulet | zooma |
| mellanslag | pausa |
| H / F1 | hjälp |

**Riktningar:**
- När ett byggverktyg är valt visar gula pilar åt vilket håll varje band går.
- Gröna pilar visar var maskiner och borrar lämnar ut sina varor.
- Borren har dessutom en grön pil på taket och en grön lucka i väggen där malmen kommer ut. De syns alltid, också när du inte bygger.
- Spöket har en stor pil åt det håll du har vridit det.
- Inne i bänken syns pilarna alltid.

**Böjar:** ett band som bara matas från sidan ritas som en böj, och varorna följer kurvan. Drar du ett band tvärs över en linje läggs en bandbro automatiskt.

## Grafik och ljud

### Byggnader och fordon i bild

[Fordonsparken och robotarna](screenshots/modeller-fordon.png) · [Fabrik och maskiner](screenshots/modeller-fabrik.png) · [Lager och transporter](screenshots/modeller-logistik.png) · [Rör och vätskor](screenshots/modeller-vatskor.png) · [Energi, odling och rymdteknik](screenshots/modeller-energi.png)

Vid [lastkajen](screenshots/modeller-lastkaj.png) hämtar Norrskens blå leveransbil varorna. Din skåplastbil har röd hytt. På [hallar och containrar](screenshots/modeller-hall.png) visar varje använd port en varuikon och **in** eller **ut**. Zooma in för att läsa skyltarna. Vid insyn döljs de så att du ser banden. Siffran över ett litet lager visar antalet varor. På centrallagret visas antalet upptagna platser.

### Detaljer i spelvärlden

- **Gubben:**
  - Han har ansikte, hjälm med kam, pannlampa, hörselkåpor och uppfällda glasögon, overall med fickor, blixtlås och reflexband, bälte med väskor och hammare, knäskydd, kängor och handskar.
  - Ryggsäcken har lock, sidofickor, liggunderlag, termos, spade och en antenn som svajar. Malmen han bär syns överst i ryggsäcken och får färg efter det han har mest av.
  - **Nära malmen** slår han med en hacka: bredbent ställning, kroppen vrids bakåt i uppsvinget och följer med i slaget. Stenen trycks ihop och skakar, det flyger flisor, gnistor och damm, och malmbiten flyger i en båge upp i ryggsäcken, som rycker till.
  - **På avstånd** (mer än två rutor) använder han en malmskärare. Strålen går från mynningen till malmen med glöd och gnistor vid träffen.
  - Stenarna krymper i takt med att rutan töms.
- **Spelhastighet** gäller även när du springer och kör själv. Utan uppgraderingar springer du 6, 12 eller 24 rutor per verklig sekund vid ×1, ×2 respektive ×4. I nätspel styr värden hastigheten för alla. Klockan för total speltid mäter fortfarande verklig tid.
- **Bilen:**
  - Öppna **Bil** högst upp för att hitta och bygga fordon på kartan. **Bygg bil** ställer en ny terrängbil bredvid dig för 30 plåt, 6 motorer och 20 tråd. Varje bil kan få ett eget flak.
  - **G** kliver i närmaste bil eller ur den du kör. Avsluta eller avbryt en eventuell ruttinspelning innan du kliver ur.
  - I bilen är **W** gas, **A** och **D** ratt och **S** broms och back. Bilen svänger bara när den rullar. Vid ×1 är toppfarten 16 rutor per sekund framåt och 7 bakåt. Kameran backar lite så att du ser längre.
  - Du kan inte bryta eller bygga från bilen. Kliv ur först.
  - Bilen kör över band men stannar mot borrar, containrar, arbetsbänken och lastkajen.
  - På kartan har bilarna nummer. Håll pekaren över ett fordon i listan för att se position och last. En bil från en äldre sparning blir bil 1.
- **El från motorordern och framåt**
  - När du levererat 20 motorer behöver borrar och containrar i världen el. Maskinerna på arbetsbänken drar ingen el. Du får **två vindsnurror och fem elstolpar**. Riv dem för att flytta dem. En lärling som bygger på distans kan också använda startutrustningen.
  - **Garaget ger 240 kW** efter första förseglingen. Sätt första elstolpen högst 8 rutor från verkstaden och dra en kedja till fabriken. Bara anslutna nät får del av effekten. En borr som tömt sin malm slutar dra el direkt.
  - **Första motorlinjen** behöver 70 kW för två borrar och en container med tre maskiner. Med garaget och två snurror på öppen mark i samma nät har du 320 kW. Det räcker för att klara motorbeställningen utan att elda ved.
  - **Elkartan** öppnas från elraden under ryggsäcken eller **M → Elnät**. Varje nät har ett nummer och en färg. Röda kryss markerar maskiner som saknar anslutning. Ett minustal vid ett nät visar hur många kW som fattas. En rad under listan visar balansen om alla nät kopplas ihop med nuvarande effekt. Frånkopplade maskiner ingår då inte. Har du bara ett nät visas i stället balansen om du ansluter alla maskiner.
  - Välj ett nät eller klicka på en maskin. Dra kartan för att flytta den och zooma med hjulet. **Visa platsen** flyttar kameran, och **Esc** tar dig tillbaka. När du placerar en stolpe eller ett kraftverk visar gröna ringar de anslutningar du når. En grön ledning går till närmaste fäste i varje nåbart nät. Ledningen når över åtta tomma rutor, även diagonalt. Om det fattas en eller två rutor visar en streckad orange linje närmaste fäste. Den gula ytan visar vilka maskiner som kan få el direkt från byggnaden.
  - **Vindkraft** i uppfinnarverkstaden (F) kostar 20 plåt, 20 tråd och 12 motorer. Efter forskningen kostar varje ny snurra 12 plåt, 6 motorer och 12 tråd. Extra stolpar kostar 4 tråd styck och kan byggas direkt.
  - [**Vindkartan**](screenshots/vindkarta.png) visas när du väljer snurran i gruppen El. Skogsmark ger 10 kW, tätt byggda industriområden högst 15 kW, öppen mark 40 kW, sjöstränder 45 kW och bergskanter 50 kW. Håll minst 8 rutor mellan tornens mittpunkter. Vindskugga sänker effekten hos båda. Rutan vid pekaren visar också hur mycket det nya verket tillför totalt.
  - **Solpaneler** ger upp till 100 kW per panel. Effekten stiger under gryningen, faller under skymningen och är noll på natten. I ryggsäckspanelen ser du den sammanlagda solelen och tiden till nästa soluppgång eller solnedgång. I äldre sparningar behåller redan byggda paneler och snurror sin effekt tills du river dem.
  - **Reservkraft** slår till i det nät där elen saknas. Först används garageel, vind och sol. Därefter tänds så många bränsledrivna verk som behövs. Batteribanker täcker återstående underskott med laddade batterier. Bränslet räcker längre när solen återvänder.
    - **Vedpanna** kostar 12 plåt och 6 tråd. Den ger 80 kW när den eldar och kräver ingen forskning. Klicka för att lägga i ved ur ryggsäcken eller dra ett band dit. Den rymmer 30 ved. En ved räcker 10 sekunder vid full last.
    - **Kolkraftverk** kostar 20 plåt, 10 stål, 4 motorer och 20 tråd. Det ger 240 kW när det eldar. Mata med kol för hand eller via band. Det rymmer 20 kol. Ett kol räcker 5 sekunder vid full last. Du kan också mata det med ved. Veden används först.
    - **Biokraftverk** ger 360 kW med biodrivmedel. En **batteribank** ger upp till 120 kW. Dra ett returband för de tomma batterierna.
  - Stolpar och kraftverk hänger ihop om det är högst 8 rutor mellan dem. Då dras en svart ledning.
  - En borr eller container får el om den står inom 3 rutor från en stolpe eller ett kraftverk. Då dras en kopparfärgad ledning till den. När du håller ett elverktyg visar en gul yta hur långt det når.
  - En borr vill ha 20 kW. En container vill ha 10 kW per maskin i den.
  - Vid elbrist går alla förbrukare i det drabbade nätet långsammare. Med 40 kW till 60 kW behov går de i två tredjedelar av farten.
  - Ryggsäckspanelen visar hur mycket el som används och hur många borrar och containrar som står utan el. Peka på en borr, container, stolpe eller ett kraftverk för att se nätet.
- **Spela tillsammans (P eller knappen Tillsammans):**
  - Upp till fyra spelar i samma värld. Ryggsäcken, forskningen, handförädlingen och ritbordet är gemensamma. Var och en har sin egen gubbe och sina egna bilar.
  - **Värd:** tryck Starta som värd. De andra går med i världen du spelar nu. Världen sparas hos värden, som vanligt. En kopia av sparningen från precis innan läggs i `skala3d.fore-natspel.sav` bredvid sparfilen.
  - **Gäst:** skriv adressen som värden ser i sin ruta och tryck Anslut. Ditt eget spel sparas först och väntar på dig tills du lämnar.
  - Det fungerar i samma nätverk. Över internet behöver ni ett gemensamt VPN-nätverk, eller port 3220 (UDP) öppnad i värdens router. Första gången frågar Windows om spelet får ta emot anslutningar.
  - Ni måste ha samma version av spelet. Annars nekas gästen med ett meddelande.
  - Bara värden kan pausa och ändra farten. Nytt spel går inte medan nätspelet är igång.
  - En gäst som kommer tillbaka med samma namn står där hen stod sist, med sina bilar och deras last kvar.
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
  - Öster om lastkajen ligger [Norrsken Rymdtekniks uppskjutningsplats](screenshots/leveransvag.png) på en egen platta norr om leveransvägen. De första beställningarna firas med en raket. Efter månlandarordern står expeditionens landare vid kajen och fylls med last.
  - Där finns också en radarantenn. Alla vindkraftverk på spelplanen tillhör fabriken.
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
scripts/upgrade_panel.gd uppdateringar per kopia, versioner och material
scripts/sim/seal_plan.gd provkörning av ritningar och berörda hallar
scripts/sim/grid.gd      rutnätssimulering, geometri, mätning vid försegling, bandböjar
scripts/sim/robot_path.gd lärlingarnas gångvägar, hinder och ståplatser
scripts/sim/production.gd tio minuters lokal historik och sparade totaler för varor och vätskor
scripts/production_report.gd takter, lager och maskiner som väntar på råvaror
scripts/apprentice_panel.gd lärlingarnas fasta rader, sökning och filter
scripts/world_map_panel.gd kartans ikonförklaring, lager och bilpark
scripts/sim/exploration.gd utforskade områden, kartans mörker och sparat kartminne
scripts/expedition_panel.gd expeditionens last, leveranstakt och genvägar till stopp
scripts/lander.gd        landaren och de tre lastfacken i världen och i expeditionens fönster
scripts/production_panel.gd produktionsöversikt med sökning och väg till stoppet
scripts/production_chart.gd diagram över tillverkning och åtgång
scripts/sim/game.gd      spelets tillstånd: bänk, värld, gubbe, beställningar, försegling, våg, sparning
scripts/grid_view.gd     ritar ett rutnät i 3D (världen, bänkens insida och insyn i skala 0,5)
scripts/instance_view.gd återskapar insidan från kopians portmätare och arbetssteg
scripts/daylight.gd      dygnet: solens gång, himlens färger och natten
scripts/sim/energy.gd    vindlägen, vindskugga och solens effekt
scripts/wind_overlay.gd  vindkarta under placering
scripts/scenery.gd       gräs, buskar, träd, stenar, berg och vatten, byggda i bitar runt det kameran ser
scripts/main.gd          kamera, gubbe, inmatning, bänkens bord, insyn, ljud, sparning, självtest
scripts/sim/freight.gd   linjebyten, ankomsttid, reservering och lossning
scripts/freight_panel.gd linjekarta, bärare och terminalernas inställningar
scripts/probe_plan.gd    nästa forskningssteg, servoritning och uppmätt takt för sondordern
scripts/advisor.gd       råd utifrån aktuell order, forskning och tillgång till material
scripts/hud.gd           verktygsrad, ryggsäck, beställning, bänk/ritbord, bibliotek, granskare, förhandsvisning
scripts/models.gd        modellregister
scripts/icons.gd         ikoner av modellerna (varor, verktyg) och receptskyltar
scripts/audio.gd         ljudbussar, effekter i världen, loopar för brum, band, miljö och musik, volym
scripts/demo.gd          demolägen och testfixturer
shaders/                 mark och rullband (raka och böjda, chevroner som rör sig)
blender/make_models.py   skapar spelets .glb-modeller. SKALA_SKIP=detaljer bygger om tolv modeller.
blender/landmarks.py     leveransbil, raket, uppskjutningstorn, parabol och turbin
blender/models_bil.py    bilen (SKALA_SKIP=bil bygger bara den)
blender/models_el.py     elstolpe, vindsnurra och kolkraftverk (SKALA_SKIP=el bygger bara dem)
blender/models_v4.py     de detaljerade maskinerna och föremålen till världen (SKALA_SKIP=v4 bygger bara dem)
tools/make_sounds.py     syntetiserar ljuden (.wav) med Pythons standardbibliotek
scripts/flow_overlay.gd  status, grupperade skyltar och väg till brutna band
scripts/belt_bridge.gd   brons två banor, rampens form och varornas rörelse
scripts/junction_path.gd varans väg mellan inlopp och valt utlopp i delare och sorterare
scripts/path_planner.gd  placering, riktning, hinder och kostnad för ett drag
scripts/supply_graph.gd  anslutningar till den valda containern eller ledningen
scripts/routing_overlay.gd  förhandsvisning, markeringar och flödespilar
scripts/sim/moon.gd      automatisk avfärd, månbygge och slutresultat
scripts/moon_view.gd     kamera och byggyta för månlandningen
scripts/finale_panel.gd  berättartexter och statistik vid målgången
tests/run_tests.gd       automatiska kontroller av simulering och gränssnitt
tests/campaign.gd        från ett nytt spel till tio plåtar på månen och fritt spel
tests/varor.gd           jämförelsebild av fyndigheter, varor och utpostens maskiner
tests/frame_times.gd     bildtidsmätning i en separat demovärld
tests/tio_platar.gd      isolerat designprov där en lärling bygger en andra plåtlinje
```

### Mät bildtider

Kör från projektkatalogen med Godots konsolprogram. Testet kräver ett grafikfönster. Använd samma upplösning, grafikinställningar och hårdvara för jämförelser.

```sh
godot --disable-vsync --max-fps 0 --audio-driver Dummy --resolution 1600x900 -s res://tests/frame_times.gd -- --demo=fel --lang=sv --mute --tid=0.3 --prof --samples=600
```

Varje mätning börjar med 120 uppvärmningsbilder. Därefter mäts 600 bildintervall i millisekunder under kamerarörelse, fönsterbyten och kamerarörelse över en syntetisk fabrik med 1 728 extra byggdelar. `p95` är tiden som 95 procent av bilderna håller sig inom. `over20` räknar bilder över 20 ms och `cuts` visar hur ofta simuleringen nådde sin tidsgräns.

För en stor fabrik kan du byta ut `--demo=fel` i kommandot ovan.

- `--demo=skapbil --speed` kontrollerar en sekund i 60 bildsteg vid ×1, ×2 och ×4 till fots och i båda fordonen. Provet mäter sträcka, steg, kamerans avstånd, paus och speltid. Vid ×4 växlar bildtiden mellan 8,3 och 25 ms under andra halvan. Vid jämn fart får avståndet till kameran då variera med högst 0,001 ruta.
- `--demo=skapbil --travel` går 48 rutor och kör 76 rutor med vardera bilen i ×1 och ×4. Kameran svänger med körsträckan. Minikarta och lastpanel är kvar. Här styr sträckan antalet bilder.
- `--demo=skapbil --travel --active` kör samma sträckor i ×4 mellan 160 motorlinjer med el, råvarulager och utgående band till lager. Varje mätning kontrollerar att linjerna arbetar.
- Lägg till `--coverage` i ett färdprov för att kontrollera att landskapet är färdigt i hela kameravyn. Provet räknar bilder där någon markbit saknas och ger en felkod om det finns luckor.
- `--demo=skapbil --large` fortsätter från fordonslistan till elkartan och elöversikten med 5 280 delar i ×1 och ×4.
- `--demo=transport --large` mäter samma fabrik med sex bärare och öppet transportfönster vid ×1, ×2 och ×4.

Läs även `ticks` för att se om simuleringen hinner med 20, 40 eller 80 steg per sekund. Se [resultaten för gång och körning](SPELGLADJE.md#jämnare-färder-i-4--23-december). De korta demoproven körs med autosparningen avstängd. I [körprovet med autosparning](SPELGLADJE.md#autosparning-och-simulering-i-4) fick en kopia av en stor fabrik spara till en separat fil under varje färd.

I [uppföljningen med flakbilen](SPELGLADJE.md#flakbilen-och-terminalerna) mätte vi även arbetet när ett lager med en ny terminalvara kommer in i bild. Kör gärna sträckan direkt efter inläsning och sedan en gång till. På andra varvet kan spelet återanvända skyltarna.

### Längre spelpass i en aktiv fabrik

Kör följande från projektkatalogen med spelets vanliga grafikinställningar.

```sh
godot --windowed --disable-vsync --max-fps 0 --audio-driver Dummy --resolution 1600x900 -s res://tests/long_session.gd -- --demo=skapbil --lang=sv --mute --tid=0.3 --prof --rounds=10
```

Testet går och kör i samma fabrik på ×4 under hela passet. Varje varv innehåller fyra sträckor till fots, åtta med flakbil och sex med skåplastbil. En sträcka är 74 rutor. Vid byte av färdsätt fyller testet på insatsvaror och bränsle och hämtar motorerna från de 160 linjerna. En tillfällig fil används för spelets vanliga autosparningar. Sista sparningen läses in och körs en spelsekund innan filen tas bort.

För ett kortare [prov med skåplastbilen](SPELGLADJE.md#skåplastbilen-och-lagerskyltarna) kan du ersätta `--rounds=10` med `--rounds=3 --truck-only --truck-zoom=1.86`. Då syns lagersiffrorna under hela färden. Testet kör minst två varv med enbart lastbil för att hinna spara. Kör även standardprovet för att få med växlingen från flakbil till skåplastbil och övergången till översiktsvy vid zoom 1,9. Testet kontrollerar att kameran når både önskad zoom och rätt detaljnivå.

Jämför raderna `LEG` för samma färdsätt mellan varven. `over` räknar bilder över 20 ms och `heavy` bilder över 33,33 ms. `save_ms` mäter den längsta tiden på huvudtråden när en sparning startar. `save_frame` är tiden för hela bilden. `mem` och `gpu` är Godots mått på statiskt allokerat minne respektive grafikminne i MiB. Raden `END` visar bland annat hur många motorer som hämtats och om återläsningen lyckades. Se [resultaten från långprovet](SPELGLADJE.md#långprov-med-160-motorlinjer).

Byt till `--demo=sortering` för att först mäta sorteringen med filterpanelen öppen och sedan 64 slutna bandslingor med var sin delare och sorterare.

Med `--demo=insyn` mäts två öppna motorlinjer före och efter att det trasiga kopparbandet lagats.

Mätning 12 december 2026 på GeForce RTX 2070 SUPER i Godot 4.7.2 med Vulkan Forward+, 1600 × 900 och frikopplad bildfrekvens. Jämförelsen gäller samma scen före och efter T-0073. Uppstarten ingår inte. Bland annat skapas forskningsikonerna nu under uppstarten.

| Scen | Bilder/s före → efter | p95 i ms före → efter | Längsta bild i ms före → efter |
| --- | ---: | ---: | ---: |
| Två motorlinjer | 239,4 → 238,5 | 4,95 → 4,95 | 28,63 → 5,82 |
| Växling mellan fönster | 202,0 → 238,0 | 5,93 → 4,96 | 178,18 → 17,81 |
| 1 822 byggdelar och 195 varningar | 40,4 → 95,5 | 31,89 → 12,78 | 38,28 → 15,76 |

Lägg till `--tools` sist i kommandot för att mäta flödesvyn och byggplaneringen. Med `--large` mäts i stället två stora fabriker med 5 278 respektive 10 462 byggdelar. Varje slinga börjar med en vara på vartannat band. Använd `--samples=300` för att upprepa de nya mätningarna.

Resultat för T-0074 med samma dator och grafikinställningar den 12 december 2026. De tre första scenerna mättes över 600 bilder vardera, de övriga över 300. Alla körningar höll simuleringens tidsbudget.

| Scen | Bilder/s | p95 i ms | Längsta bild i ms | Bilder över 20 ms |
| --- | ---: | ---: | ---: | ---: |
| Två motorlinjer | 235,9 | 5,06 | 6,63 | 0 |
| Växling mellan fönster | 238,0 | 4,94 | 17,39 | 0 |
| 1 822 byggdelar | 95,2 | 12,80 | 18,91 | 0 |
| Följ flödet | 221,0 | 6,28 | 8,21 | 0 |
| Planering under drag | 224,1 | 5,55 | 6,58 | 0 |
| 5 278 byggdelar | 85,5 | 15,25 | 18,16 | 0 |
| 10 462 byggdelar | 72,8 | 20,61 | 27,39 | 18 |

Före ändringarna i kamerans urval och simuleringen gav det största stresstestet 56,4 bilder/s och 99 av 300 bilder över 20 ms. Samtidiga leveranser på tusentals band kan fortfarande ge korta toppar. Bildtiderna varierar mellan körningar.

Med produktionsöversikten öppen mättes 600 bilder per scen på RTX 2070 SUPER i 1600 × 900. Provet `tests/frame_times.gd -- --demo=produktion` kontrollerar att fönstret förblir synligt i båda scenerna. Simuleringen höll sin tidsbudget.

| Scen | Bilder/s | p95 i ms | Längsta bild i ms | Bilder över 20 ms |
| --- | ---: | ---: | ---: | ---: |
| Demofabrik med 115 byggdelar, 1 min | 225,4 | 5,17 | 9,20 | 0 |
| 5 299 byggdelar och 577 driftstopp, 5 min | 85,4 | 15,62 | 23,27 | 3 |

### Utposten och produktionsöversikten med de nya modellerna

Mätning 12 december 2026 i Godot 4.7.2 med GeForce RTX 2070 SUPER, 1600 × 900 och frikopplad bildfrekvens. Använd `--demo=utpost` och `--demo=produktion` i bildtidsprovet. Varje mätning omfattar 600 bilder efter uppvärmning. Simuleringen höll sin tidsbudget.

| Scen | Bilder/s | p95 i ms | Längsta bild i ms | Bilder över 20 ms |
| --- | ---: | ---: | ---: | ---: |
| Utposten | 195,2 | 5,87 | 10,21 | 0 |
| Utposten med batteriernas flödesvy | 192,6 | 6,39 | 9,88 | 0 |
| Produktionsöversikten med 115 byggdelar | 204,6 | 5,58 | 14,01 | 0 |
| Produktionsöversikten med 5 299 byggdelar | 92,4 | 14,45 | 26,92 | 3 |

Jämför färg, belysning och silhuett hos alla varor med spelets egna modeller. Provet kontrollerar att varje vara är med precis en gång. Utan `--output` ligger bilden kvar i ett separat fönster.

```powershell
godot --path . --resolution 1680x1050 -s res://tests/varor.gd -- --output=screenshots/varor.png
```

### Transportnätet

Mätning 13 december 2026 i Godot 4.7.2 med GeForce RTX 2070 SUPER i 1600 × 900. Bildtidsprovet med `--demo=transport` mätte 600 bilder per scen efter uppvärmning med fri bildfrekvens. Simuleringen höll sin tidsbudget i alla tre scenerna.

| Scen | Bilder/s | p95 i ms | Längsta bild i ms | Bilder över 20 ms |
| --- | ---: | ---: | ---: | ---: |
| Gruvan och batteritransporterna | 213,4 | 5,63 | 7,52 | 0 |
| Batterilinjen med fyra stopp och terminalreglage | 201,8 | 5,91 | 9,05 | 0 |
| Aluminiumlinjens karta med 5 320 byggdelar och 576 driftstopp | 105,3 | 13,02 | 15,77 | 0 |

### Expeditionen

Mätning 13 december 2026 i Godot 4.7.2 med GeForce RTX 2070 SUPER i 1600 × 900. Bildtidsprovet med `--demo=expedition` mätte 600 bilder per scen efter uppvärmning med fri bildfrekvens. Simuleringen höll sin tidsbudget i alla tre scenerna.

| Scen | Bilder/s | p95 i ms | Längsta bild i ms | Bilder över 20 ms |
| --- | ---: | ---: | ---: | ---: |
| Lastfönstret med ett stopp | 234,4 | 5,12 | 14,40 | 0 |
| Landaren vid kajen | 265,5 | 4,59 | 8,21 | 0 |
| Pågående lastning med 5 382 byggdelar och 576 driftstopp | 105,9 | 13,10 | 17,11 | 0 |

### Förflyttning i en stor fabrik

Den 14 december 2026 mättes 420 bilder per sträcka på en RTX 2070 SUPER i 1600 × 900. Provvärlden hade 5 557 delar, 24 lärlingar och sex linjefordon. Fjorton lärlingar väntade på långa gångvägar. Samtliga hittade framkomliga vägar med den nya sökningen. Varje körning utgick från samma sparläge. För jämförbarhet fick simuleringen 1/60 s per bild med VSync och autosparning avstängda. Tabellen visar verklig tid mellan bilderna.

| Färdsätt | p95 före | p95 efter | Över 33,3 ms före | Över 33,3 ms efter |
| --- | ---: | ---: | ---: | ---: |
| Till fots | 57,20 ms | 15,75 ms | 63 | 0 |
| Bil med flak | 43,00 ms | 15,72 ms | 67 | 0 |
| Skåplastbil | 42,30 ms | 16,24 ms | 64 | 0 |

I en separat körning av Windows-paketet i vanlig speltakt med tak på 120 bilder per sekund tog 95 procent av bilderna högst 14,82 ms i respektive prov. Efter varje sträcka jämfördes minikartans byggnader och markslitaget med fullständigt omräknade bilder. Provet omfattade 600 bilder per färdsätt.

Markens 337 920 rutor finns i `scripts/sim/terrain.bin`. Kör `godot --headless --path . -s res://tools/bake_terrain.gd` efter ändringar i terrängreglerna eller malmfälten. Testsviten kontrollerar varje ruta mot terrängfunktionen.

### Bildtider med 24 lärlingar

Den 13 december 2026 kördes `tests/frame_times.gd` med `--demo=arbetslag` på samma dator i 1600 × 900. Åtta lag om tre hade varsin syssla. Provet mätte 600 bilder per vy efter uppvärmning. De två sista vyerna innehöll 5 305 byggdelar och 576 driftstopp. Simuleringen höll sin tidsbudget i samtliga vyer.

| Vy | Bilder/s | p95 i ms | Längsta bild i ms | Bilder över 20 ms |
| --- | ---: | ---: | ---: | ---: |
| Två bilar vid garaget | 229,3 | 5,46 | 10,19 | 0 |
| Karta med fyra bilar | 208,2 | 6,11 | 10,27 | 0 |
| Lärlingslistan | 216,9 | 5,81 | 7,38 | 0 |
| Stor fabrik med lärlingslistan öppen | 95,2 | 14,70 | 18,34 | 0 |
| Stor fabrik med kartan öppen | 100,5 | 14,10 | 19,40 | 0 |

### Bildtider med tre centrallager

Den 13 december 2026 kördes `tests/frame_times.gd` med `--demo=central` och dynamiska lagerportar på en RTX 2070 SUPER i 1600 × 900. Provet mätte 600 bilder per vy efter uppvärmning. Simuleringen höll cirka 20 steg per sekund i alla tre vyerna.

| Vy | Bilder/s | p95 i ms | Längsta bild i ms | Bilder över 20 ms |
| --- | ---: | ---: | ---: | ---: |
| Öppen lagerpanel med en ingång och två utgångar | 253,5 | 4,55 | 6,18 | 0 |
| Karta med tre centrallager | 237,8 | 4,89 | 8,35 | 0 |
| Karta med 5 303 byggdelar och 578 driftstopp | 96,9 | 14,02 | 17,00 | 0 |

### Bildtider för godsfordon

Den 13 december 2026 kördes `tests/frame_times.gd` med `--demo=skapbil` på en RTX 2070 SUPER i 1600 × 900. Provet mätte 600 bilder per vy efter uppvärmning. I lastprovet flyttades 20 motorer var trettionde bild. Körprovet växlade mellan att köra framåt och backa. Simuleringen höll cirka 20 steg per sekund i alla tre vyerna.

| Vy | Bilder/s | p95 i ms | Längsta bild i ms | Bilder över 20 ms |
| --- | ---: | ---: | ---: | ---: |
| Lastning och lossning vid Verkstaden | 257,5 | 4,52 | 5,13 | 0 |
| Skåplastbil i rörelse | 248,9 | 4,88 | 11,77 | 0 |
| Karta med 5 281 byggdelar och 578 driftstopp | 86,0 | 15,53 | 18,42 | 0 |

### Tidigare bildtider för Tio plåtar till

Den 13 december 2026 kördes `tests/frame_times.gd` med `--demo=tio` på en RTX 2070 SUPER i 1600 × 900. Provet mätte 600 bilder per vy efter 120 uppvärmningsbilder. I de två sista vyerna arbetade jordfabriken med 5 382 byggdelar och 576 driftstopp medan månbygget pågick. Simuleringen höll cirka 20 steg per sekund utan avbrott i någon vy.

| Vy | Bilder/s | p95 i ms | Längsta bild i ms | Bilder över 20 ms |
| --- | ---: | ---: | ---: | ---: |
| Provyta på jorden, byggytan i ×4 | 191,5 | 6,65 | 14,99 | 0 |
| Månbygge, översikt | 202,8 | 5,87 | 7,33 | 0 |
| Följ lärlingen med stor jordfabrik | 98,6 | 14,00 | 17,65 | 0 |
| Expeditionen stängd med stor jordfabrik | 99,0 | 13,71 | 19,69 | 0 |

### Startargument

Spelets argument skrivs efter `--`:

- `--demo=fel --stopp` öppnar fabriken med kameran vid den första flaskhalsen.
- `--demo=bandbro --lang=sv --zoom=0.48 --yaw=14 --compact` visar korsningen mellan två lagerpar.
- `--demo=sortering --lang=sv --zoom=0.55 --compact` visar sorteraren och delaren. Lägg till `--select=sorter` eller `--select=splitter` för att visa utloppen.
- `--demo=insyn --lang=sv --zoom=1.18 --compact` öppnar båda motorlinjerna och visar den övres mätare.
- `--demo=produktion --lang=sv --zoom=1.1 --compact` öppnar produktionsöversikten med drygt två minuters mätvärden.
- `--demo=skapbil --lang=sv --zoom=0.93 --yaw=-38 --compact` öppnar Verkstaden med båda godsfordonen och två centrallager.
- `--demo=central --select=central --lang=sv --zoom=0.98 --yaw=-26 --compact` öppnar centrallager 1. Byt `--select=central` mot `--map` för att se alla tre på kartan.
- `--demo=bilar --lang=sv --map --compact --zoom=0.94` öppnar kartan med fyra bilar. Byt `--map` mot `--larlingar` för att öppna lärlingslistan direkt. `--demo=arbetslag` sätter alla 24 i arbete i åtta lag.
- `--demo=tio --lang=sv --zoom=0.94 --compact --last=tio` startar den automatiska månlandningen i Tio plåtar till.
- `--demo=sond --lang=sv --orders --zoom=1.75` visar servolinjen. Lägg till `--book=sondmodul` för att se produktionsmålen.
- `--demo=expedition --lang=sv --compact --zoom=0.94 --last` visar Jordens sista order. Välj `--last=stopp` för det trasiga bandet eller `--last=kaj` för att se landaren i världen.
- `--demo=transport --lang=sv --linjer=2 --terminal=1` öppnar aluminiumlinjen vid gruvan. Välj `--linjer=1 --terminal=3` för att ändra batterireserven.
- `--default-lang=sv` används av Windows-paketet. Det väljer svenska om spelaren ännu inte valt språk i inställningarna.
- `--demo=fel --select=instance --flow` öppnar motorlinjens flödesvy. Prova `--demo=rorbro --select=tank --flow` för vattenledningen.

- `--demo[=golv|bank|bryt|ga|kol|stal|skar|bil|el|energi]` startar ett demoläge (`bryt`: gubben bryter malm, `ga`: gubben går österut, `kol`: gubben bryter kol, `stal`: bänken med en stållinje, `skar`: gubben bryter på avstånd med malmskäraren, `bil`: gubben kör bilen, `el`: en fabrik med vindsnurra, kolkraftverk och stolpar).
- `--bag`, `--research`, `--map` och `--book[=vara]` öppnar ryggsäcken, forskningen, kartan eller receptboken direkt. `--select=montering` markerar första maskinen av den typen.
- `--new` startar ett nytt spel.
- `--selftest` spelar bland annat igenom brytning, bänken, bandbro, försegling, insyn, ritbordet, vågen och rörbyggen utan mus och skriver ut resultatet. Manuset kör med fast tidssteg.
- `--tid=0..1` låser belysningen för bilder (0 soluppgång, 0.35 mitt på dagen, 0.7 solnedgång, 0.85 natt). Elen följer simuleringen.
- `--glid=vx,vy` låter gubben glida så många rutor i sekunden (för att mäta hack under färd, t.ex. `--glid=-16,0`).
- `--shot=fil.png --frames=N` sparar en skärmbild och avslutar. Skriver också ut `PRESTANDA` (bilder/s, ritanrop, trianglar) och `BILDTID` (längsta bilden och hur många som tog över 20 ms).
- `--zoom=Z` och `--yaw=grader` sätter kamerans startläge. `--at=x,y` ställer gubben på en plats. `--car` ger honom en bil, `--car=in` sätter honom i den.
- `--ghost=copy|drill|pole|vind|kolkraft|ror|rorbro|ventil|maskintyp`, `--hover=x,y` och `--rot=0..3` håller ett verktyg över en ruta. Använd till exempel `--demo=rorbro --ghost=ror --hover=-72,112` för att se en rörböj före placering.
- `--load=fil` visar en kopia av en sparning utan att spara något.

## Kända begränsningar

- Mätloggen för speltestet (*Exportera logg* i webbversionen) finns inte än. Händelserna sparas i `log` i sparfilen.
- Förseglingen provkör varje berörd ritning i tio simulerade minuter. I enspelarläge sker provet i bakgrunden. I flerspelarläge kan spelet stanna till vid första förseglingen och när alla datorer kontrollerar ett godkänt byte.
