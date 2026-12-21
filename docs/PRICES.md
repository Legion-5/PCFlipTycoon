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
| Duet D2-210 | 1 | $14 | $6 | 2008 dual-core desktop CPU | E (tracker: Core 2 E6600 $12) |
| Duet D2-240 | 1 | $18 | $8 | faster 2008 dual-core | E |
| Bi B-120 | 1 | $15 | $6 | 2009 budget dual-core | E |
| Bi B-150 | 1 | $19 | $8 | faster 2009 dual-core | E |
| Quadline Q6 | 2 | $38 | $11 | i5-2400 / i5-4570 class | T $8 / $10 |
| Quadline Q9 | 2 | $48 | $15 | i5-2500 class | T $15 |
| Tri T-300 | 2 | $40 | $12 | below FX-6300 class | E |
| Quad X-450 | 2 | $50 | $16 | FX-6300 class | T $15 |
| Corestack C5 | 3 | $85 | $24 | i7-2600 class | T $24 |
| Corestack C7 | 3 | $120 | $31 | i7-3770 class | T $31 |
| Hexa H-600 | 3 | $95 | $28 | between FX-6300 and FX-8350 | E |
| Octa O-800 | 3 | $135 | $44 | FX-8350 class | T $44 |
| Corestack C9 | 4 | $210 | $59 | i7-4790K class | T $59 |
| Octa O-900X | 4 | $230 | $62 | top 2015 eight-core | E |
| Harbor 2 | 1 | $22 | $30 | office-PC LGA775 board, mATX | E (ATX average $60 is pulled up by collectors) |
| Harbor 4 | 1 | $28 | $45 | LGA775 ATX board | E, below the $60 average |
| Base M1 | 1 | $24 | $32 | budget AM3 board, mATX | E |
| Ridge 4 | 2 | $40 | $48 | LGA1155 ATX | T $48 |
| Base M2 | 2 | $42 | $51 | AM3+ ATX | T $51 |
| Nano N1 | 2 | $45 | $55 | small ITX board | E |
| Ridge Pro | 3 | $70 | $69 | Z97 class | T $69 |
| Forge F4 | 3 | $75 | $65 | B150 class | T $65 |
| Nano N3 | 3 | $72 | $75 | better ITX board | E |
| Summit | 4 | $130 | $110 | 2015 enthusiast ATX board | E |
| Forge F6 | 4 | $120 | $95 | 2015 enthusiast mATX board | E |
| 1 GB DDR2 | 1 | $5 | $3 | DDR2 1 GB | E |
| 2 GB DDR2 | 1 | $9 | $6 | DDR2 2 GB | E |
| 2 GB DDR3 | 1 | $10 | $5 | DDR3 2 GB | E |
| 4 GB DDR3 | 2 | $17 | $11 | DDR3 4 GB | T $11 |
| 4 GB DDR3 | 2 | $18 | $12 | DDR3 4 GB | T $11 |
| 8 GB DDR3 | 3 | $32 | $21 | DDR3 8 GB | T $21 |
| 8 GB DDR4 | 3 | $38 | $25 | DDR4 8 GB | T $25 |
| 16 GB DDR4 | 3 | $65 | $82 | DDR4 16 GB | T $82 |
| 16 GB DDR4 | 4 | $80 | $90 | faster DDR4 16 GB | E |
| Breeze 220 | 1 | $26 | $18 | entry card, 2009 | E |
| Glow 12 | 1 | $22 | $14 | entry card, 2010 | E |
| Gale 540 | 2 | $55 | $24 | GTX 660 Ti / GTX 760 class | T $24 / $27 |
| Flare 34 | 2 | $60 | $27 | R9 270X / HD 7770 class | T $27 / $29 |
| Tempest 760 | 3 | $140 | $49 | GTX 970 class | T $49 |
| Blaze 56 | 3 | $150 | $51 | R9 390 class | T $51 |
| Cyclone X | 4 | $260 | $84 | GTX 980 Ti class | T $84 |
| Nova 78 | 4 | $240 | $80 | top 2015 rival card | E |
| Spinner 80 GB HDD | 1 | $6 | $5 | 80 GB hard drive | E |
| Spinner 250 GB HDD | 1 | $10 | $8 | 250 GB hard drive | E |
| Spinner 500 GB HDD | 2 | $14 | $12 | 500 GB hard drive | A about $12 |
| Swift 120 GB SSD | 2 | $22 | $16 | 120 GB SSD | E (NVMe tracker $24) |
| Spinner 2 TB HDD | 3 | $35 | $35 | 2 TB hard drive | E (1 TB refurbished $15–19) |
| Swift 250 GB SSD | 3 | $35 | $28 | 250 GB SSD | T $28 (NVMe) |
| Swift 1 TB SSD | 4 | $90 | $75 | 1 TB SSD | A $70–83 refurbished |
| Basic 300 W | 1 | $12 | $10 | 300 W | E |
| Basic 350 W | 1 | $15 | $12 | 350 W | E |
| Steady 450 W | 2 | $24 | $18 | 450 W | E |
| Steady 550 W | 2 | $32 | $23 | 500–600 W Bronze | A about $24 |
| Prime 650 W | 3 | $50 | $32 | 600–650 W Bronze | A $24–41 |
| Prime 750 W | 3 | $62 | $40 | 750 W | A $24–60 |
| Apex 850 W | 4 | $85 | $50 | 850 W Gold | A $28–59 |
| Beige Box | 1 | $8 | $10 | old office case | E |
| Midi Tower | 1 | $12 | $15 | plain mid tower | E |
| Cube Mini | 2 | $18 | $22 | small ITX case | E |
| Flow M | 2 | $20 | $25 | airflow mATX case | E |
| Glasshouse | 3 | $45 | $45 | windowed mid tower | E |
| Titan | 4 | $80 | $70 | full tower | E |
| Stock Fan AX | 1 | $4 | $4 | boxed stock cooler | E |
| Breeze 90 | 1 | $8 | $8 | small aftermarket cooler | E |
| Tower 120 | 2 | $20 | $14 | Hyper 212 EVO class | A $10–14 |
| Tower 140 | 3 | $35 | $30 | big twin-tower air cooler | E |
| Glacier 240 | 4 | $70 | $45 | 240 mm liquid cooler | A $25–65 |

## Sources
- GetPCParts: [CPUs](https://www.getpcparts.com/market-prices/cpu-processors), [motherboards](https://www.getpcparts.com/market-prices/motherboards), [graphics cards](https://www.getpcparts.com/market-prices/gpu-graphics-cards), [RAM](https://www.getpcparts.com/market-prices/ram-memory), [NVMe SSDs](https://www.getpcparts.com/market-prices/nvme-ssd)
- Cross-checks for graphics cards: [Cresvament](https://cresvament.com/used-gpu-prices), [BestValueGPU GTX 970](https://bestvaluegpu.com/history/new-and-used-gtx-970-price-history-and-specs/)
- Asking prices: [500 GB drives](https://www.ebay.com/b/500GB-2-5-Inch-SATA-Computer-Internal-Hard-Disk-Drives/56083/bn_71156543), [600 W PSUs](https://www.ebay.com/shop/evga-600?_nkw=evga+600), [750 W PSUs](https://www.ebay.com/shop/evga-750w-power-supply?_nkw=evga+750w+power+supply), [Hyper 212 EVO](https://www.ebay.com/shop/hyper-212-evo?_nkw=hyper+212+evo), [H100i](https://www.ebay.com/b/Corsair-H100i/131503/bn_7023362919), [1 TB drives and SSDs](https://electronics.alibaba.com/buyingguides/1tb-second-hand-hdd-vs-ssd-what%E2%80%99s-worth-buying-in-2026)

## Economy check
`Tests/EconomySim` plays 100 typical new players for an hour. Selling and XP follow the GDD, because M7 and M8 aren't built yet.

| | Before | Now | Target |
|---|---|---|---|
| Starting cash | $150 | $150 | |
| First purchase | 0:31 | 0:31 | under 1:00 |
| First PC sold | 3:27 | 3:27 | about 5:00 |
| Median profit per PC | $8 | $29 | |
| Level 5 | 40:38 | 28:22 | garage at 25–35 min |
| Sixth sale | 31:02 | 27:31 | garage at 25–35 min |
| Cash after an hour | $114 | $393 | |

$100 to start puts the garage at 32:32 and some players need the side job; $200 changes almost nothing. So $150 stays.
