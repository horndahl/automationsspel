# Skala – prototyp v0.2

Det här är en spelbar prototyp av konceptet **Skala**. Du styr en gubbe i en 2D-värld, bryter malm, ställer ut borrar och band och bygger maskiner inne i en arbetsbänk. Spelets regel: en färdig fabrik blir en maskin. Det du har byggt på bänken förseglas till en container som du ställer ut i världen, och ändrar du originalet ändras alla kopior.

- Design: `coordination/projects/automationsspel/design/skala-design-v0.1.md` och `skala-design-v0.2-gubben.md`
- Projekt: P-0031, uppgifterna T-0003 (v0.1) och T-0005 (v0.2)

![Världen](screenshots/skala-golv.png)

## Starta

```bash
npm install
npm run dev
```

Öppna http://localhost:3219. Från arbetsytan kan du också starta via `.claude/launch.json` (namnet `skala`).

```bash
npm test          # 33 tester: simulering, värld, gubbe, försegling, våg, beställningar, demovärld
npm run typecheck
npm run build
```

## Spela

1. **Bryt malm.** Gå med WASD (eller piltangenterna) till metallfältet, de grå stenarna. Håll vänster musknapp på malmen tills du har några bitar i ryggsäcken.
2. **Arbetsbänken.** Gå tillbaka till garaget, ställ dig vid bänken och tryck **E**. Kameran går in i bänken. Klicka på metalluckan för att lägga i metall. Pressen och banden finns redan, och plåten hamnar i ryggsäcken.
3. **Borrar.** Efter 10 plåt låses borren upp. Ställ den på malm och dra band till bänkens luckor i världen (pilarna på bänkens vänstra sida). Då slipper du bära.
4. **Bygg inne i bänken.** Där bygger du dragverk, montering och band. Det som når *Förråd* hamnar i ryggsäcken.

**Förädla för hand:** *Pressa plåt* och *Dra tråd* i menyraden gör plåt och tråd av malm i ryggsäcken, långsamt (2 s styck). Det räknas inte till beställningarna, men du kan aldrig fastna utan byggmaterial efter förseglingen.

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

5. **Försegla.** När 20 motorer är klara trycker du *Försegla bänken*. Allt på bänken blir en container som du ställer ut i världen. Mata den med borrar och leverera motorerna till **lastkajen** i öster.
6. **Ritbordet** (Tab var som helst). Bygg nya moduler eller *Öppna* en befintlig och försegla den igen. Förhandsvisningen visar ny takt, kostnad per kopia och nya portar. *Uppdatera alla* sprider förbättringen som en våg över alla kopior.
7. **Insyn.** Zooma in på en container med scrollhjulet, eller markera den och tryck **I**. Då ser du maskinerna arbeta inuti.

**Bandbro** (låses upp vid beställning 3). Två band kan korsa varandra utan att blandas. Dra ett band tvärs över ett band som ligger mitt i en linje, så läggs en bro automatiskt (4 plåt). Du kan också lägga en bro med verktyget *Bandbro* direkt på ett band och sedan dra det andra bandet igenom. Varje vara fortsätter rakt fram i den riktning den kom in.

**Beställning 4 (45 motorer/min).** En montering ger 12 motorer/min. Bygg fler monteringar och dragverk inne i originalet och försegla igen, så uppgraderas alla kopior. Använd bandbroar där banden måste korsa varandra.

Gubben når 10 rutor. Det du bygger, river eller bryter måste ligga inom räckhåll.

### Tangenter

| Tangent | Gör |
| --- | --- |
| W A S D / pilar | gå |
| Vänster musknapp | bygg, välj, eller bryt malm (håll nere) |
| Högerklick | riv (full återbetalning) |
| 1–9, 0 | välj byggdel |
| R / Shift+R | vrid |
| E | gå in i eller ut ur arbetsbänken |
| Tab | ritbordet (efter första förseglingen) |
| I | insyn i containern under muspekaren |
| Esc | avbryt verktyg, lämna bänken |
| Mellanslag | paus |
| Scrollhjul | zooma |

Spelet sparas automatiskt i webbläsaren var tionde sekund (nyckeln `skala-save-v2`). Sparningar från v0.1 kan inte läsas, så då startar ett nytt spel. *Nytt spel* raderar det sparade spelet och loggen.

## Mätlogg för speltestet

Knappen **Exportera logg** laddar ner en JSON-fil (`skala-logg-<tid>.json`). Den innehåller:

- `summary`:
  - speltid och tid till första försegling
  - antal förseglingar och återförseglingar, uppdelade på uppdatera, förgrena och avbryt
  - antal uppgraderingar
  - utställda och rivna kopior
  - insyn
  - tid till slutmålet
  - aktivitet och aktiva minuter efter slutmålet
  - rekordförbättringar och inaktiva perioder
- `events`: alla händelser med tick och speltid i millisekunder. Pauser räknas inte.

Exportera loggen efter varje session innan du trycker *Nytt spel*.

## Demolägen

För skärmbilder och snabb genomgång. Demolägen sparar aldrig, så ett riktigt sparat spel påverkas inte.

| Adress | Visar |
| --- | --- |
| `?demo=start` | ett nytt spel, gubben i garaget |
| `?demo=bryt` | gubben bryter metall |
| `?demo=bank` | inne i arbetsbänken med en färdig motorlinje |
| `?demo=golv` | världen med borrar, band, en arbetande och en svältande container och lastkajen |
| `?demo=insyn` | inzoomat så att containerns inre syns |
| `?demo=forsegla` | förhandsvisningen när en förbättrad motorlinje förseglas igen |

## Kod

```
src/sim/balance.ts   alla speltal: recept, kostnader, beställningar, värld, malmfält, gubbe
src/sim/types.ts     datamodell
src/sim/geometry.ts  containerns storlek och portar, rotation
src/sim/grid.ts      rutnätssimulering: band, delare, sorterare, maskiner, borrar, luckor, flödesmodell för containrar
src/sim/module.ts    provkörning och mätning vid försegling, kostnader
src/sim/game.ts      spelets tillstånd: värld, gubbe, brytning, bänk, beställningar, försegling, våg, logg, sparning
src/render/render.ts canvas-rendering: mark, malm, band, borrar, containrar, bänk, lastkaj, gubbe, partiklar
src/main.ts          gränssnitt, WASD, verktygsrad, ryggsäck, spelloop
src/demo.ts          demolägen
test/                Vitest
```

Simuleringen körs i 20 ticks per sekund, är deterministisk och använder ingen DOM. Gubben rör sig i realtid. All grafik ritas i koden, så inga bildfiler behövs.

I webbläsaren finns `window.skala` för felsökning: `skala.state`, `skala.step(n)` och `skala.walk(dx, dy, sek)`.
