# Från garaget till månen

**Skala 3D · 13 december 2026 · Godot 4.7.2 på Windows**

Två körningar från ett helt nytt garage nådde alla åtta huvudorder, sex order från Bergslaget och fyra från Frostviken. Lärling 1 byggde en kopia av den egna plåtlinjen på månen. Tio plåtar nådde lager B. Efteråt gick det att ladda om, bygga vidare på jorden och riva det nya bandet igen.

![Den genomspelade fabrikens egen plåtlinje efter landningen](screenshots/kampanj-mane.png)

## Så gick omgången

[Testrutinen](tests/campaign.gd) kör spelreglerna steg för steg utan att invänta realtid. Den går mellan byggplatser, bryter malm, ritar på bänken, betalar för forskning och byggnader och kör flakbil med gas och ratt. Den använder två fordonsrutter och återanvänder samma produktionsyta för olika serier. Ingen demofabrik, förfylld ryggsäck eller gratis forskning används. Spelets ordinarie första gratiskopia ingår.

Tiderna nedan är simuleringstid vid normal fart. De omfattar transporter, tillverkning, väntan och forskning. Testet känner till recepten, fyndigheterna och vägen i förväg. Tiden för att tänka, välja i menyer och rita med musen ingår inte.

| Tid | Händelse |
| --- | --- |
| 00:01:38 | 10 plåtar från garaget |
| 00:03:13 | 30 tråd från kopparluckan och dragverket |
| 00:07:10 | 20 motorer och den första motorritningen |
| 00:30:15 | 45 motorer per minut i två minuter vid kajen |
| 00:44:14 | Kretskortsordern klar |
| 02:40:58 | Sondmoduler i rätt takt efter utbyggnad och kristallbrytning |
| 03:43:04 | Månlandarordern klar med egen hall och slutmontering |
| 05:07:23 | Bergslagets sjätte order klar efter förädling i nordväst |
| 05:39:14 | Frostvikens fjärde order klar efter is och drivceller |
| 05:40:50 | Sparning och omladdning under lastning |
| 05:44:20 | 50 is, 30 drivceller och 20 kraftmoduler ombord |
| 05:44:32 | Jordprovet godkänt med plåtritning version 1 |
| 05:45:09 | Paus och omladdning efter tre plåtar i lager B på månen |
| 05:45:25 | Tionde plåten från kopian och sparad första landning |
| 05:45:30 | Tillbaka på jorden, omladdat och fortsatt bygge kontrollerat |

Båda omgångarna avslutades efter **414 606 spelsteg** med 28 genomförda forskningsprojekt och 211 byggdelar. Testspelaren färdades ungefär 9 895 rutor till fots och 886 med bil. På aluminiumrutten föll 42 träd och på isrutten 5.

## Det som ändrades under provet

- Vid 60 motorer per minut tog ett lager på 132 slut för tidigt. Nu kan både lager och centrallager mata ut exakt 45 per minut. Omgången klarade ordern med en buffert på 138. En månlandare per minut finns också som eget val.
- 160 kisel gav bara 79 av 80 wafers. Den sista blev kvar i containern som ett värde strax under ett. Nu får en avrundningsrest passera och ofärdiga varor ligger kvar. I expeditionsdemot kommer därför ytterligare en kraftmodul fram innan det trasiga bandet stoppar lastningen vid 2:00.
- Uppdragen visar den senaste minutens leveranser och tiden som återstår. Råden följer bland annat upptäckterna av kol, kristall och skott samt den vara som landaren väntar på.
- Träd fälls av bilen, flaket och skåplastbilen. Samma stubbe finns kvar efter omladdning. Last och ryggsäck påverkas inte.
- [Lagrets behov](screenshots/behov-liten.png) visar hur mycket andra lager kan avvara. [Cirkeln på kartan](screenshots/behov-karta.png) har samma radie som lärlingens uppdrag. Testerna omfattar 60 och 61 rutor, befintliga reservationer och lärlingens avstånd till hämtningen.

## Flyt och nätspel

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
godot --headless --path . -s res://tests/run_tests.gd
godot --path . --disable-vsync --resolution 1600x900 -s res://tests/frame_times.gd -- --demo=transport --large --lang=sv --mute --tid=0.3 --prof --samples=600
```

Nästa spelprov bör låta en ny spelare hitta vägen själv. Följ särskilt sträckan mellan kretskort och sondmoduler som tog nästan två speltimmar i den här lösningen. Ett parallellt bygge kan ge en annan tid. En hel gemensam kampanj på två datorer och en ren Windows-installation återstår att prova.
