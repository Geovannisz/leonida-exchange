<p align="center">
  <img src="scripts/leonida_exchange/icon.png" width="112" alt="Leonida Exchange sunset chart icon">
</p>
<h1 align="center">Leonida Exchange</h1>
<p align="center"><strong>Trade 106 fictional assets from your in-game phone in Story Mode.</strong></p>
<p align="center"><a href="https://github.com/Geovannisz/leonida-exchange/releases/latest/download/Leonida-Setup.cmd"><strong>Download for Windows x64</strong></a> · <a href="CHANGELOG.md">What's new in 1.1.1</a> · <a href="#installation">Install</a> · <a href="#controls">Controls</a> · <a href="#asset-directory">Asset directory</a></p>
<p align="center"><a href="https://buymeacoffee.com/geovanni"><img src="https://cdn.buymeacoffee.com/buttons/v2/default-yellow.png" alt="Buy me a coffee" width="166"></a></p>

A report comes in from Oldby Island. RON has fallen and rival LTD has gained. Open the headline to check the chart, step back a few candles to see when the move started, then decide whether to trade. Prices keep moving with the phone closed.

**1.1.1** connects every trade to BuckMe. Browse **16 sectors**, star companies, compare crypto with sector indexes and follow events from the news feed into the market. The app uses the game's language, calendar and story save.

![Leonida Exchange selected on the in-game phone](docs/screens/home.png)

## Installation

1. Close the game and [download Leonida-Setup.cmd](https://github.com/Geovannisz/leonida-exchange/releases/latest/download/Leonida-Setup.cmd). Double-click it to fetch the latest stable Windows x64 release.
2. Choose the detected runner and click **Install / Update**. If yours is missing, click **Browse**. If no runners are found, the file picker opens automatically. Select the actual game runner, such as **vodka.exe** or **larp.exe**, usually inside **bin**.
3. Launch Story Mode and select the sunset chart icon on your phone. Unlock BuckMe through story progression before moving money.

**Offline installation** — Download the named Windows ZIP under [Releases](https://github.com/Geovannisz/leonida-exchange/releases/latest), choose **Extract All** and double-click **Install.cmd** inside. GitHub's source archives do not contain the runtime.

The installer runs offline using Windows PowerShell 5.1. It checks the runner architecture, required Windows graphics libraries and packaged runtime hashes. It installs the VISE loader, game profiles, official core, Luau plugin and standalone Leonida Exchange plugin. No separate Python, compiler or VISE download is required. Existing settings stay in place. Changed files are backed up under `Leonida-backups` in the runner directory.

### Compatibility

Requires a working **Windows x64** runner that loads the VISE 0.6.0 XInput proxy and supports the **1.0.2.1** game profile, native phone UI and story saves. The mod uses the same package for AMD and NVIDIA. GPU support and game rendering depend on your runner and driver.

| Runner family | Select | Evidence |
| --- | --- | --- |
| [VODKA](https://github.com/skuza-oss/vodka) | vodka.exe | Gameplay and BuckMe confirmed on the development setup |
| [Whiskey](https://github.com/nerofrizzy/Whiskey) | whiskey.exe | Installer layout tested |
| [LarpCity Neo](https://github.com/larpcity/larpcity-neo) | larp-neo.exe or larp.exe | Installer layout tested |
| [VODKA RDNA](https://github.com/VGLALALA/vodka-rdna) | vodka-rdna.exe or vodka.exe | Installer layout tested |
| Jaxe | jaxe.exe | Installer layout tested |
| [Larp AMD](https://github.com/iceboerg00/larp-amd) | larp-amd.exe or larp.exe | Installer layout tested |
| [LarpCity](https://github.com/larpcity/larp) | larp.exe | Installer layout tested |
| [Larp More Better](https://github.com/larp-more-better/larp-more-better) | bin/larp.exe or bin/larp-znver5.exe | Both names tested separately in simulated layouts |
| VIctory-Bogdy | Select the actual runner, never the launcher | Conditional. Tested victory.exe and victory-bogdy.exe as example names only |
| GIMZZY (Gimmzy) | Select the actual runner in bin | Conditional. Tested larp.exe, gimzzy.exe and gimmzy.exe as example names only |

**These three ports still need in-game verification.** If a folder contains multiple runners, use Browse and select the exact executable your launcher starts. The installer checks the filename and x64 architecture. The runner must also load the local `xinput1_4.dll` and support the matching VISE profile, phone rendering, BuckMe and save callbacks. Keep conflicting loaders in separate runner folders.

Layout tests use stand-in x64 executables to check installation, repeat installation and file protection. They do not establish gameplay compatibility. Other recognized VISE runners may work. Linux, arbitrary game builds and every GPU/runner combination have not been validated.

## Upgrading from 1.0.3 or 1.1.0

1. Close the game. Back up your story saves. If you already have `LeonidaExchange.history` beside the runner, include it in the backup.
2. Run **Leonida-Setup.cmd** again and choose the **same runner**. It checks the latest stable release and verifies the ZIP's SHA-256. Leave your saves and settings in place. You do not need to sell positions or empty Wallet first.
3. Load your existing story. Once BuckMe and the save are available, the mod returns uninvested Wallet cash automatically. Check the balance and open **Order** to review holdings. Save the game to keep the conversion.

> **Keep the backup for rollback.** Version 1.1.1 reads LX1 through LX4 and writes LX4. Version 1.1.0 cannot load saves containing grouped quick holdings. Restoring an older version requires the matching pre-update save.

## Your first trade

### Market · find a symbol

Start with all assets or choose a sector. Rows are sorted by **ticker**, the bold code next to the logo. The line and percentage cover the selected hour, day or week. Change that window to compare the same companies over a different period. Star a symbol to keep it in this save's Favorites list.

![Market list with company symbols, price changes and sparklines](docs/screens/market.png)

*The Market capture predates the final A–Z sort.*

### Chart · read the move

Select a row to open its chart. The candle body spans the opening and closing prices. Its wick reaches the high and low. Compare the gold **SMA 8** (eight closes, equally weighted) with the purple **EMA 13** (more weight on recent closes). Taller volume bars indicate greater simulated activity.

![Megamundo weekly chart with volume, moving averages and the quick trade bar](docs/screens/chart.png)

**Read the chart.** Left/right switches symbols outside the bar. Up/down changes the window. Use Alt + Left/Right or the right stick horizontally (three candles per step) to browse up to one calendar month. Confirm to return to live trading. Keep LeonidaExchange.history beside the runner when moving a save. Older releases only stored recent bars. The gold line is the eight-period simple moving average. Purple is the 13-period exponential moving average. Volume bars show simulated activity. *Indicative history* simulates prices before the first observed quote. All intervals aggregate the same two-minute candles.

| Window | Candles | Game time per candle |
| --- | ---: | ---: |
| 1H | 30 | 2 minutes |
| 1D | 24 | 1 hour |
| 1W | 28 | 6 hours |

Move through history three candles at a time, up to one calendar month back. One step covers six minutes on 1H, three hours on 1D or eighteen hours on 1W. **Indicative history** flags generated data where the game has no recorded quotes. Confirm once to return to **Live**.

### Buy and sell with BuckMe

At Live, confirm to focus the action bar. Choose **Buy**, set the amount with Up/Down ($5 to $50,000) and confirm. Each confirmation adds to one quick holding per ticker. Its average price is total invested divided by total units bought. Each purchase still has its own transaction record. Switch to **Sell all** to close this symbol's unleveraged longs that have no stop or target. Use **Order** to close a grouped holding or an individual order. Earlier lots remain separate.

Buying takes money directly from BuckMe. Closing pays back the remaining position value. For example, closing a $100 lot worth $112.75 returns $112 immediately and carries 75 cents into the next payout. Automatic exits can wait for the bank to reconnect. The displayed total may include secondary funds that BuckMe cannot debit.

## Advanced orders

**Order** opens a ticket for the selected symbol. Choose **Long** to profit from a rise or **Short** to profit from a fall. Set margin and leverage, then confirm **Place order**. At 2×, a 5% price move changes the position by roughly 10% of margin. The available levels are 1×, 2×, 5× and 10×.

![Order ticket with margin, leverage, stop loss, take profit and alert settings](docs/screens/order.png)

- **Stop loss and take profit** use a percentage of margin. Zero disables either rule. A sudden move can cross the threshold in one quote.
- **Liquidation** closes leveraged positions at a loss of 95% of margin or more. Death or arrest also liquidates 5× and 10× positions. Liquidation consumes the margin.
- **Price alerts** trigger when a quote crosses the target. Cancel an alert in Order. You can hold one quick position per symbol alongside 12 separate orders and 12 active alerts.
- **Order** shows unrealized and realized gains separately. Scroll past the ticket to manage positions and alerts.

For example, a $500 margin at 2× gives $1,000 exposure. A 15% stop corresponds to a $75 loss on that margin, roughly a 7.5% move against the position. The actual exit uses the quote that triggers the rule.

## News · follow a story

The clock beneath the story counter shows current game time. Each card keeps its own event timestamp.

**News** shows the latest 24 headlines, including local incidents, rival moves, story reports, alerts and closed positions. Scroll to keep a story selected as new reports arrive. Events sharing a game minute are spaced one minute apart in causal order. Archived reports show when the app first detected them.

| Selected report | Where Select takes you |
| --- | --- |
| Company or rival | That symbol's chart |
| Sector | Market filtered to all members of that sector |
| Entire economy | Market with all filters cleared |
| No linked destination | Stay in the feed |

![News showing a crypto sector report and its Market destination](docs/screens/news.png)

Back retraces a selection. Open a sector story, choose a company and press Back twice to return to the original report. Changing tabs manually starts a new route.

## What moves prices?

Trading activity changes throughout the day. Sharp declines raise short-term volatility more than equivalent gains. Every two seconds of simulation, market, sector and company shocks combine with local trends, changing volatility and occasional jumps. Recent highs and lows can prompt a reversal or a breakout. The two crypto assets become more volatile at night and as crime and wanted levels rise.

A rare shock can affect one company, a sector or the entire market. The feed pairs a cause with the observed return. A group percentage describes the average move, so an individual company can still go the other way. An incident can also help a rival while the wider sector is falling.

### World events and coverage

- The map covers 439 fuel points, 904 business locations and 838 registers. Small businesses and unbranded stations use sector indexes. These counts refer to coordinates, so a station may have several pumps.
- The vehicle table covers 208 models, including the super, sports and sports classics categories. Coverage follows model IDs. Tracker grades are unavailable in the index.
- Destroying a tracked fuel trailer can hit the nearest station within 20 m. Elsewhere, an unidentified shipment affects FGX and causes a smaller supply shock across fuel stocks. The trailer model does not reveal its paint scheme. Detection requires the trailer to appear in the nearby vehicle list and the game to attribute damage to the player.
- Robbery counters cover convenience stores, jewelry and Fleeca vaults. A cash gain near a till or at a shop with a wanted level is an additional clue. Unrelated gains can trigger a false report. Nearby explosions can affect a business regardless of who caused them.
- Impact varies by company size and severity. A rival typically gains about two thirds of the percentage lost. Repeated shocks to the same issuer have a 30-second cooldown.

## Controls

| Action | Keyboard | Xbox |
| --- | --- | --- |
| Change tab | Page Up / Page Down | LB / RB |
| Select or confirm | Enter or Shift | A |
| Leave an action, return to source or close | Backspace or R | B |
| Market · browse rows / change period | ↑ ↓ / ← → | D-pad ↑ ↓ / ← → |
| Market · previous / next filter | Q / E | Right stick ← → |
| Market · star / unstar | F | Y |
| Market · Favorites / all | G | X |
| Chart · change symbol / period | ← → / ↑ ↓ | D-pad ← → / ↑ ↓ |
| Chart · browse history | Alt + ← / → | Right stick ← → |
| Chart · choose Buy / Sell all or adjust amount | ← → / ↑ ↓ | D-pad ← → / ↑ ↓ |
| Order · move / edit | ↑ ↓ / ← → | D-pad ↑ ↓ / ← → |
| News · scroll | ↑ ↓ | D-pad ↑ ↓ |

The on-screen guide follows the last active device. Move the right stick past its dead zone and release to center for a single step. Camera suppression applies only while the app is visible. The triggers stay available for driving.

The app follows the game's text language. English, French, German, Italian, Spanish (Spain and Mexico), Portuguese (Brazil and Portugal), Polish, Russian, Korean, Japanese, Simplified Chinese and Traditional Chinese are included.

## Saves and price history

Save the game to retain positions, entry times where available, results, pending credits, alerts, stars, the latest 24 reports, recent candles and up to 256 transactions. When space runs low, the mod shortens embedded chart history first. Reloading an earlier save can lead to a different future.

For a move to another PC, copy **both the story saves and `LeonidaExchange.history`** with the game closed. The file beside the runner holds extended price records. Without it, the portfolio stays in the save but older gaps use indicative prices. The file can grow as you play.

## Asset directory

| Sector | Symbols |
| --- | --- |
| Automotive | **ALB** Albany · **ANN** Annis · **ASC** Ascot · **BCK** Buckingham · **BEN** Benefactor |
| Automotive | **BFF** BF · **BLD** Blade · **BRT** Brute · **BRV** Bravado · **CLQ** Classique |
| Automotive | **CNS** Canis · **COI** Coil · **DEC** Declasse · **DNK** Dinka · **DUN** Dundreary |
| Automotive | **DZY** DZY · **EMP** Emperor · **FTH** Fathom · **GAL** Gallivanter · **GRN** Granforma |
| Automotive | **GRO** Grotti · **HVY** HVY · **IMP** Imponte · **INV** Invetero · **KAR** Karin |
| Automotive | **LCC** LCC · **MAI** Maibatsu · **MAM** Mammoth · **MER** Mer-Can · **NAG** Nagasaki |
| Automotive | **OBY** Obey · **OCE** Ocelot · **OSP** Osprey · **PEG** Pegassi · **PFS** Pfister |
| Automotive | **PIC** Piccia · **PRN** Principe · **PRO** Progen · **REY** Reynolds · **SCH** Schyster |
| Automotive | **SHT** Shitzu · **SIR** Sirius · **TAC** Taci · **TRU** Truffade · **UBM** Übermacht |
| Automotive | **VAP** Vapid · **WES** Western · **WIL** Willard |
| Banking | **FLC** Fleeca · **LMB** Lombank · **MZB** Maze Bank · **SHF** ShoreFront · **SIN** Sinfrontera |
| Beverages | **ECL** eCola · **LOG** Logger Beer · **PAT** Patriot Beer · **PIN** Pindayho · **PIS** Pisswasser |
| Beverages | **SPK** Sprunk |
| Consumer | **DRP** Driip · **FTU** Ferruccio Tucci · **GHD** Game Horde · **ICE** Icegem · **NOL** Nola |
| Consumer | **RED** Redwood |
| Crypto | **LEO** Leonida Token · **VIC** ViceCoin |
| Food | **BNM** Bean Machine · **BSH** Burger Shot · **CLK** Cluckin' Bell · **HTB** Hotbox · **POL** Pollo Diablo |
| Food | **PWE** Peewees · **SIP** Sipster · **TKB** Taco Bomb |
| Fuel | **ARR** Arrow Gasoline · **GLO** Globe Oil · **LTD** LTD · **RON** RON · **TFS** 24/7 |
| Fuel | **XRO** Xero |
| Hospitality | **SHR** Sahara Mirage · **STR** Starlet Motel |
| Insurance | **ESP** Esperanza |
| Logistics | **CEL** Cellerica · **GP** GoPostal |
| Media | **MGM** Megamundo · **WZL** Weazel News |
| Retail | **ALC** Allied Crystal · **LCH** Le Chien |
| Sector Index | **AVX** Independent Motors · **CLX** Fashion · **CVX** Convenience Retail · **FDX** Dining · **FGX** Independent Fuel |
| Sector Index | **JWX** Jewelry Retail · **MRX** Marine Fuel · **PNX** Pawn Shops · **RTX** Local Retail · **TCX** Electronics |
| Security | **CRW** Crowex · **GRP** Gruppe Sechs |
| Technology | **LFI** LifeInvader · **RNT** Ranter |
| Transport | **RME** RydeMe · **SCO** Scooter Bros |

## Troubleshooting

- **Balance looks sufficient but a trade fails?** Check that BuckMe is unlocked, the main account can cover the order and the story save is available. If transfers lock after a failed bank operation, check the balance before reloading.
- **Loader conflict** means the runner already has a different `xinput1_4.dll`. The installer leaves it alone. Use a separate compatible runner folder. The same applies to other VISE versions.
- **Phone stops responding?** Hold **F10** (also opens VODKA settings) to exit even from the trading controls. If the display fails to attach or refresh, the app closes after two seconds of script time. These safeguards require script ticks to be running.
- **Missing after a VISE update?** Confirm that you have the official Windows 0.6.0 core. Check `vise.log` for LeonidaExchange plugin load errors. Newer builds require separate verification.
- **No phone icon?** Check the selected directory for `vise.log` and look for `[LX] 1.1.1 loaded` and `native tile registered`. If the log is missing, the runner may not load the proxy. If it reports a different game profile, this package cannot establish compatibility.
- **Trading disabled?** Wait for Story Mode to finish loading. Missing or inconsistent save blocks block trading to protect the portfolio. VISE shares 16 blocks of 4 KiB across scripts. Keep a backup of your save.
- **Remove the app** with the game closed by moving `plugins/LeonidaExchange.asi`, `LeonidaExchange/` and `scripts/leonida_exchange/` outside the runner. Leave shared VISE files in place.

## Support the project

Leonida Exchange is free to play. If you enjoy the mod, you can help me spend more time testing updates, fixing bugs and building new features. Thank you for supporting the project!

<a href="https://buymeacoffee.com/geovanni"><img src="https://cdn.buymeacoffee.com/buttons/v2/default-yellow.png" alt="Buy me a coffee" width="166"></a>

## Credits

Built on [VISE 0.6.0](https://github.com/letilav0/VISE/releases/tag/v0.6.0) with phone, rendering and banking support inside a separate plugin. Location data comes from [LeonidaPedia](https://www.leonidapedia.wiki/map/). New icons are original interpretations. Earlier brand references are catalogued in [badges.csv](i18n/badges.csv). Third-party notices are included in the ZIP. This is an independent story mode mod.

## License

The original Leonida Exchange code and installer are available under the [MIT License](LICENSE). Third-party libraries, fonts, brand artwork, game assets, trademarks and screenshots remain subject to their respective owners' terms. See the bundled notices in the Windows ZIP.
