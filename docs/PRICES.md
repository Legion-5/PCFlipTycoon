# Part prices: where they come from

`baseValue` in `src/shared/PartCatalog.luau` is the price at Good condition. It was rebased on real used prices on 2026-12-20. This file is for us only: real product names never go into the game.

**Basis**
- **T**: average used (sold) price on GetPCParts, refreshed 19 December 2026.
- **A**: asking prices seen on eBay or a buying guide. Rougher, often undated.
- **E**: our estimate, fitted between known prices. No reliable data was found.

30 of 67 parts have a real price behind them; the other 37 are estimates (all cases, DDR2, most tier 1 parts and small PSUs).

**What real prices look like now**
- Old CPUs are nearly worthless (an i5-2400 is $8) while motherboards hold their value ($48–70). The board is the most expensive part of most cheap PCs.
- Graphics cards from 2012–2015 dropped to $24–84.
- RAM is expensive for its age because of the 2026 memory shortage, above all DDR4 16 GB ($82). Expect this to change; recheck before release.
- A few tiers were stretched slightly so that a higher tier always costs more.

| Part | Tier | Before | Now | Real class | Basis |
|---|---|---|---|---|---|
| Duet D7350 | 1 | $14 | $6 | 2008 dual-core desktop CPU | E (tracker: Core 2 E6600 $12) |
| T3-2150 | 1 | $18 | $8 | i3-2100 class | E |
| Bulk 2-Core 2190 | 1 | $15 | $6 | 2009 budget dual-core | E |
| Bulk 2-Core 2290 | 1 | $19 | $8 | faster 2009 dual-core | E |
| T5-2460 | 2 | $38 | $11 | i5-2400 / i5-4570 class | T $8 / $10 |
| T5-2580 | 2 | $48 | $15 | i5-2500 class | T $15 |
| Bulk 3-Core 3290 | 2 | $40 | $12 | below FX-6300 class | E |
| Bulk 4-Core 4290 | 2 | $50 | $16 | FX-6300 class | T $15 |
| T7-2750 | 3 | $85 | $24 | i7-2600 class | T $24 |
| T7-3780 | 3 | $120 | $31 | i7-3770 class | T $31 |
| Bulk 6-Core 6290 | 3 | $95 | $28 | between FX-6300 and FX-8350 | E |
| Bulk 8-Core 8290 | 3 | $135 | $44 | FX-8350 class | T $44 |
| T7-4890K | 4 | $210 | $59 | i7-4790K class | T $59 |
| Bulk 8-Core 9390 | 4 | $230 | $62 | top 2015 eight-core | E |
| G42 Basic mATX | 1 | $22 | $30 | office-PC LGA775 board, mATX | E (ATX average $60 is pulled up by collectors) |
| P46 Plus ATX | 1 | $28 | $45 | LGA775 ATX board | E, below the $60 average |
| A72 Basic mATX | 1 | $24 | $32 | budget AM3 board, mATX | E |
| H69 Plus ATX | 2 | $40 | $48 | LGA1155 ATX | T $48 |
| A96 Gaming ATX | 2 | $42 | $51 | AM3+ ATX | T $51 |
| A86 Mini ITX | 2 | $45 | $55 | small ITX board | E |
| Z95 Pro ATX | 3 | $70 | $69 | Z97 class | T $69 |
| B155 Gaming ATX | 3 | $75 | $65 | B150 class | T $65 |
| B155 Mini ITX | 3 | $72 | $75 | better ITX board | E |
| X98 Deluxe ATX | 4 | $130 | $110 | 2015 enthusiast ATX board | E |
| X96 Gaming mATX | 4 | $120 | $95 | 2015 enthusiast mATX board | E |
| Cutlass 1GB DDR2-667 | 1 | $5 | $3 | DDR2 1 GB | E |
| Cutlass 2GB DDR2-800 | 1 | $9 | $6 | DDR2 2 GB | E |
| Buffer 2GB DDR3-1333 | 1 | $10 | $5 | DDR3 2 GB | E |
| Cutlass 4GB DDR3-1600 | 2 | $17 | $11 | DDR3 4 GB | T $11 |
| Buffer 4GB DDR3-1866 | 2 | $18 | $12 | DDR3 4 GB | T $11 |
| Buffer 8GB DDR3-1600 | 3 | $32 | $21 | DDR3 8 GB | T $21 |
| Cutlass 8GB DDR4-2133 | 3 | $38 | $25 | DDR4 8 GB | T $25 |
| Buffer 16GB DDR4-2400 | 3 | $65 | $82 | DDR4 16 GB | T $82 |
| Cutlass Pro 16GB DDR4-3000 | 4 | $80 | $90 | faster DDR4 16 GB | E |
| RN 225 1GB | 1 | $26 | $18 | entry card, 2009 | E |
| D5 215 512MB | 1 | $22 | $14 | entry card, 2010 | E |
| RN 665 2GB | 2 | $55 | $24 | GTX 660 Ti / GTX 760 class | T $24 / $27 |
| D7 268 2GB | 2 | $60 | $27 | R9 270X / HD 7770 class | T $27 / $29 |
| RN 975 4GB | 3 | $140 | $49 | GTX 970 class | T $49 |
| D9 388 8GB | 3 | $150 | $51 | R9 390 class | T $51 |
| RN 985 X 6GB | 4 | $260 | $84 | GTX 980 Ti class | T $84 |
| D9 398 X 8GB | 4 | $240 | $80 | top 2015 rival card | E |
| Spinner 80GB 7200RPM | 1 | $6 | $5 | 80 GB hard drive | E |
| Spinner 250GB 7200RPM | 1 | $10 | $8 | 250 GB hard drive | E |
| Spinner 500GB 7200RPM | 2 | $14 | $12 | 500 GB hard drive | A about $12 |
| Swift 120GB SSD | 2 | $22 | $16 | 120 GB SSD | E (NVMe tracker $24) |
| Spinner 2TB 5400RPM | 3 | $35 | $35 | 2 TB hard drive | E (1 TB refurbished $15–19) |
| Swift 250GB SSD | 3 | $35 | $28 | 250 GB SSD | T $28 (NVMe) |
| Swift 1TB SSD | 4 | $90 | $75 | 1 TB SSD | A $70–83 refurbished |
| BT-300 300W | 1 | $12 | $10 | 300 W | E |
| BT-350 350W | 1 | $15 | $12 | 350 W | E |
| BT-450 450W Bronze | 2 | $24 | $18 | 450 W | E |
| BT-550 550W Bronze | 2 | $32 | $23 | 500–600 W Bronze | A about $24 |
| BT-650 650W Bronze | 3 | $50 | $32 | 600–650 W Bronze | A $24–41 |
| BT-750 750W Gold | 3 | $62 | $40 | 750 W | A $24–60 |
| BT-850 850W Gold | 4 | $85 | $50 | 850 W Gold | A $28–59 |
| GO-110 Office | 1 | $8 | $10 | old office case | E |
| GO-410 Window | 1 | $12 | $15 | plain mid tower | E |
| GO-210 Cube | 2 | $18 | $22 | small ITX case | E |
| Vent 240 Airflow | 2 | $20 | $25 | airflow mATX case | E |
| Vent 530 Glass | 3 | $45 | $45 | windowed mid tower | E |
| Vent 910 Full Tower | 4 | $80 | $70 | full tower | E |
| Boxed Fan AX | 1 | $4 | $4 | boxed stock cooler | E |
| Huff 90 Compact | 1 | $8 | $8 | small aftermarket cooler | E |
| Huff 120 Tower | 2 | $20 | $14 | Hyper 212 EVO class | A $10–14 |
| Huff 140 Twin Tower | 3 | $35 | $30 | big twin-tower air cooler | E |
| Huff 240 Liquid | 4 | $70 | $45 | 240 mm liquid cooler | A $25–65 |

## Sources
- GetPCParts: [CPUs](https://www.getpcparts.com/market-prices/cpu-processors), [motherboards](https://www.getpcparts.com/market-prices/motherboards), [graphics cards](https://www.getpcparts.com/market-prices/gpu-graphics-cards), [RAM](https://www.getpcparts.com/market-prices/ram-memory), [NVMe SSDs](https://www.getpcparts.com/market-prices/nvme-ssd)
- Cross-checks for graphics cards: [Cresvament](https://cresvament.com/used-gpu-prices), [BestValueGPU GTX 970](https://bestvaluegpu.com/history/new-and-used-gtx-970-price-history-and-specs/)
- Asking prices: [500 GB drives](https://www.ebay.com/b/500GB-2-5-Inch-SATA-Computer-Internal-Hard-Disk-Drives/56083/bn_71156543), [600 W PSUs](https://www.ebay.com/shop/evga-600?_nkw=evga+600), [750 W PSUs](https://www.ebay.com/shop/evga-750w-power-supply?_nkw=evga+750w+power+supply), [Hyper 212 EVO](https://www.ebay.com/shop/hyper-212-evo?_nkw=hyper+212+evo), [H100i](https://www.ebay.com/b/Corsair-H100i/131503/bn_7023362919), [1 TB drives and SSDs](https://electronics.alibaba.com/buyingguides/1tb-second-hand-hdd-vs-ssd-what%E2%80%99s-worth-buying-in-2026)

## Economy check

`Tests/EconomySim`, 60 simulated players, 2026-12-21 (M13). Medians for a typical player. Print it in Play with `require(game.ServerScriptService.Server.Tests.EconomySim).compare()`.

| Metric | Before M13 | Now | Target |
|---|---|---|---|
| First purchase | 0:31 | 0:31 | under 1:00 |
| First PC sold | 1:57 | 1:57 | within about 5:00 |
| Level 6 (tier 3) | 39:01 | 24:43 | |
| Seventh sale | not measured (sixth: 24:40) | 26:06 | garage at 25–35 min, with level 6 |
| Level 9 (tier 4) | 91:12 | 51:00 | |
| Takings, minutes 15–30 | $391 | $432 | |
| Takings, minutes 60–75 | $531 | $903 | grows with the tiers |
| Takings, after 90 minutes | flat, $475–615 per 15 min | about $1,000 per 15 min | |
| $3,000 takings in total | about 100 min | about 77 min | supplier at 60–90 min |

| Player | First sale | Level 6 | Level 9 | Cash after 3 h | Side jobs |
|---|---|---|---|---|---|
| Careful (haggles, ties cables) | 2:51 | 28:10 | 58:38 | $3,591 | 0 |
| Typical | 1:57 | 24:43 | 51:00 | $3,232 | 0 |
| Careless (buys anything, falls for scams) | 2:37 | 37:39 | 83:43 | $203 | 0.9, at most 6 |
| Typical with every M14 pass | 1:57 | 21:04 | 45:32 | $16,261 | 0 |

Income levels off at about $1,000 per 15 minutes once tier 4 is open. That's where the garage (U2) comes in.
