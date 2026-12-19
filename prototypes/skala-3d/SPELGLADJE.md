# Var riskerar spelaren att tappa lusten?

Skala 3D · genomgång inför 1.0 · 18 december 2026

**Störst potential finns i mitten av spelet.** När spelaren väl har en fungerande fabrik behöver det vara lockande att låta den arbeta vidare och börja på nästa bygge. Den som monterar ner linjen efter varje order får tillverka samma varor på nytt många gånger. När leveransen dessutom ser ut att vara på väg trots att ingen kommer fram blir väntan svår att tolka.

**Uppföljning 19 december.** [Basproduktion](screenshots/basproduktion.png) och [klickbara delmål](screenshots/delmal.png) finns nu i spelet. [Två omgångar från garaget till månen](GENOMSPELNING.md) visar 50 min 38 s kortare simulerad tid när tre linjer behålls och förbereds i förväg. Priset var 22 extra byggdelar och 692 fler rutor till fots.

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
| 8. Odling och bränsle | Testspelaren skördade 14 omgångar med åtta bäddar och återplanterade 13 gånger. Det går att automatisera. | Föreslå skördaren vid upprepad handskörd om alternativet är tillgängligt. Visa nästa forskningssteg när det behövs. Behåll valet att sköta en liten odling för hand. |
| 9. Bauxit och utposter | Här går en större andel av tiden åt till förflyttning och bygge. Att glömma en byggdel kan ge en lång returresa. | [Råd om packbil och forskning](screenshots/radgivare-flera.png) öppnar rätt vy med ett klick. Testa om en spelare långt hemifrån själv kan beställa plåt, hitta ett reserverat saldo och lösa en blockerad rutt. |
| 10. Is, batterier och Jordens sista order | Längsta enskilda väntan var 12 min 20 s på is. Det gick 1 h 52 min 40 s mellan order 7 och 8. En extra vara kan blockera en blandad infart när kvoten är fylld. | Behåll [stoppet vid kajen](screenshots/kajstopp.png). Prova att i **Kaj · Behov** markera första blockerande varan med **Ta från bandet** eller **Sortera före kajen**. [Nästa lastminut](screenshots/lastminut.png) visar hur många varor som återstår. |
| 11. Månen och därefter | Målet nåddes 65 s efter att order 8 blev klar. I fritt spel tog kajen inte längre emot sondmoduler. Det gamla rekordmåttet kunde därför stå still. | Rekordet följer nu färdiga sondmoduler från faktiska fabriksutgångar. Lagring fungerar. Provkörning, ren vidaretransport och omlastning ger inga rekord. |

## Risker som går genom hela spelet

**Falska löften om framsteg.** I en separat kopia av en pågående fabrik var en hämtning av alla 20 stål till Tryckkärl bokad hos en lärling utan väg. Under en minut kom inget fram. Efter ändringen släpptes bokningen och en annan lärling tog över. Forskningen blev klar på 13,8 spelsekunder med oförändrad ryggsäck. En lärling som redan bär varor behåller lasten när vägen spärras.

**För många samtidiga råd.** I provet för sondmoduler syntes sex driftstopp samtidigt som order, rådgivare och monteringsplan konkurrerade om utrymmet. Ett huvudråd, en bläddringsbar forskningsrad och ett kort packbilsråd får nu plats i samma kort. Kontrollera om spelaren kan skilja ett stopp från ett valfritt förbättringsförslag. Inga köp, forskningsstarter eller inlämningar görs av råden.

**Upprepning.** Rådgivarens huvudtext avlästes var tionde spelsekund vid 1 774 tillfällen. Den längsta följden av samma text var 21 minuter, om servo medan testet gjorde annat. Ett tidigare råd om laser hade legat kvar i 52 min 30 s. Det är fortfarande möjligt att få samma råd länge. Låt spelaren välja ett eget mål innan fler automatiska påminnelser läggs till.

**Återkomst och misstag.** Kontrollera efter en paus att spelaren hittar sitt aktiva projekt, kan se vad som väntar på leverans och kan återställa ett rivet band. Prova en äldre sparning, en blockerad lagerförbindelse och en gemensam fabrik där en annan spelare just flyttat lagret. Detta är fortsatta testfall för människor.

**Flyt.** Vid 1 600 × 900 på RTX 2070 SUPER mättes 600 bilder efter 120 uppvärmningsbilder per vy. I det mindre fordonsprovet låg 95:e percentilen på 14,23 ms vid körning. I fordonsvyn med 5 280 delar blev den 27,22 ms. I transportprovet med 5 323 delar och sex bärare blev den 18,21 / 17,27 / 19,50 ms vid ×1 / ×2 / ×4. Ett omprov efter ändringarna gav 13,19 / 14,01 / 22,18 ms för samma transportprov. Vid fyrdubbel fart hamnade båda körningarna över målet på 16,7 ms. Eftersom körningarna varierar behövs fler mätningar med lika bakgrundslast för att skilja simulering, kartlager, fordonsritning och menyer åt.

## Prioritering före 1.0

1. **Följ det första valet.** Vid andra serien kan spelaren nu öppna Basproduktion direkt från ett råd. Prova om en ny spelare hittar sin ritning, kopplar ett eget band till lagret och börjar på nästa bygge. Kontrollera särskilt om en väntande vara vid uppnått mål uppfattas som ett fel.
2. **Mät de stora fabrikerna under rörelse.** Upprepa exakt samma resa, öppna fordonslistan och byt mellan karta och elöversikt. Följ bildtider och synliga ryck vid ×1 och ×4. Börja med den långsammaste vyn.
3. **Prova en sen sparning med en ny spelare.** Be spelaren få igång en stålleverans, hitta det strömlösa nätet och förklara vad som återstår till månlasten. Anteckna första punkt där spelaren behöver en muntlig ledtråd. Ge delmål där spelaren förlorar riktningen.
4. **Spela från början utan hjälp.** Prova först med standardinställningarna, sedan med rådgivaren avstängd. Observera det första egna initiativet under en väntan, om centrallagret upptäcks och om spelaren väljer att fortsätta efter månplåtarna.

Håll kundfinansiering till 1.1 och de större elidéerna till 1.5 enligt planen. Den närmaste frågan är om spelarna hittar och får glädje av de möjligheter som redan finns.

## Underlag

Se [genomspelningsprotokollet](GENOMSPELNING.md) och [spelguiden](README.md). Kör `tests/campaign.gd` med `--timings` och `--capture=<befintlig katalog>`. Upprepa med `--single-servos` för jämförelsen. För bildtider används `tests/frame_times.gd` med `--demo=transport --large` respektive `--demo=skapbil --large`. Spelarens sparfil ingår inte i testmaterialet.
