<p align="center">
  <img src="scripts/leonida_exchange/icon.png" width="112" alt="Leonida Exchange sunset chart icon">
</p>
<h1 align="center">Leonida Exchange</h1>
<p align="center"><strong>A working stock and crypto market on your GTA VI story mode phone.</strong></p>
<p align="center"><a href="https://github.com/Geovannisz/leonida-exchange/releases/latest/download/Leonida-Setup.cmd"><strong>Download the Windows installer</strong></a> · <a href="#installation">Install</a> · <a href="#your-first-trade">First trade</a> · <a href="#asset-directory">All 106 assets</a></p>

> **1.0.3 works with stock VISE 0.6.0 for Windows x64.** LeonidaExchange.asi runs alongside the official core and Luau plugin. The installer includes both for fresh installs and replaces the old customized pair on upgrade. The plugin checks the exact official core hash and disables itself on other builds. Back up your story save before upgrading.

Watch a fuel supplier fall after a local incident, check whether its competitor gained, and decide when to sell. Prices keep moving while the phone is in your pocket. Your holdings, entry prices and recent charts travel with your story save.

![Leonida Exchange selected on the in-game phone](docs/screens/home.png)

## Installation

1. Close the game and [download Leonida-Setup.cmd](https://github.com/Geovannisz/leonida-exchange/releases/latest/download/Leonida-Setup.cmd). Double-click it to fetch the latest stable Windows x64 release.
2. Choose the detected runner and click **Install / Update**. If yours is missing, click **Browse**. If no runners are found, the file picker opens automatically. Select the actual game runner, such as **vodka.exe** or **larp.exe**, usually inside **bin**.
3. Launch Story Mode and select the sunset chart icon on your phone. Unlock BuckMe through story progression before moving money.

**Updating** — Keep the same CMD and run it again with the game closed. It checks GitHub for the latest stable build, verifies the package SHA-256 and replaces only changed files. It does not run in the background.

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
| [Jaxe](https://git.gtahub.st/MrEikka/jaxe) | jaxe.exe | Installer layout tested |
| [Larp AMD](https://github.com/iceboerg00/larp-amd) | larp-amd.exe or larp.exe | Installer layout tested |
| [LarpCity](https://github.com/larpcity/larp) | larp.exe | Installer layout tested |

Layout tests use stand-in x64 executables to check installation, repeat installation and file protection. They do not establish gameplay compatibility. Other recognized VISE runners may work. Linux, arbitrary game builds and every GPU/runner combination have not been validated.

## Your first trade

**1. Fund the account.** Open **Wallet**, highlight **Deposit from BuckMe**, choose an amount with left/right and confirm. Cash at the top is available to trade. BuckMe is your separate game bank balance. Transfers use whole dollars from the main bank balance. The bank total can include a secondary balance. A transfer is checked against the bank and the save before the app confirms it.

![Wallet showing cash, open and realized profit, BuckMe and a live position](docs/screens/wallet.png)

**2. Find an asset.** In **Market**, move up/down through the list and left/right between time windows. Each row shows a ticker, company, price, sparkline and change since the window opened. Confirm to open its chart. The screenshots show a pre-release build. Version 1.0 adds new emblems, including Lombank and Gruppe Sechs.

![Market list with company symbols, price changes and sparklines](docs/screens/market.png)

**3. Buy from the chart.** Press Select to focus the action bar. Choose **Buy**, adjust the amount with up/down and confirm. Each confirmation buys another lot. The bar stays active. **Sell all** closes only unleveraged long positions in this asset with no stop or target. To close a single lot, select it in **Wallet**. Withdraw available cash to BuckMe whenever you want.

![Megamundo weekly chart with volume, moving averages and the quick trade bar](docs/screens/chart.png)

**Read the chart.** Left/right switches symbols outside the bar. Up/down changes the window. Select **Cursor** to inspect a candle's time, open, high, low and close. The gold line is the eight-period simple moving average. Purple is the 13-period exponential moving average. Volume bars show simulated activity. *Indicative history* fills time before the first observed quote.

| Window | Candles | Game time per candle |
| --- | ---: | ---: |
| 1H | 30 | 2 minutes |
| 1D | 24 | 1 hour |
| 1W | 28 | 6 hours |

## Advanced orders

**Order** opens a ticket for the selected symbol. Choose **Long** to profit from a rise or **Short** to profit from a fall. Set margin and leverage, then confirm **Place order**. At 2×, a 5% price move changes the position by roughly 10% of margin. The available levels are 1×, 2×, 5× and 10×.

![Order ticket with margin, leverage, stop loss, take profit and alert settings](docs/screens/order.png)

- **Stop loss and take profit** use a percentage of margin. Zero disables either rule. A sudden move can cross the threshold in one quote.
- **Liquidation** closes leveraged positions at a loss of 95% of margin or more. Death or arrest also liquidates 5× and 10× positions. Liquidation consumes the margin.
- **Price alerts** trigger when a quote crosses the target. Cancel an alert in Wallet. The limit is 12 positions and 12 active alerts.
- **Wallet** separates unrealized gains on open positions from realized results. Transfer confirmations stay inside the app. There is no extra BuckMe popup over the game.

## What moves prices?

Every two seconds of simulation, market, sector and company shocks combine with local trends, changing volatility and occasional jumps. Recent highs and lows can prompt a reversal or a breakout. The two crypto assets become more volatile at night and as crime and wanted levels rise.

**News** shows the latest 24 headlines, including local incidents, rival moves, story reports, alerts and closed positions. Scroll to keep a story selected as new reports arrive. Archived reports describe past events.

- The map covers 439 fuel points, 904 business locations and 838 registers. Small businesses and unbranded stations use sector indexes. These counts refer to coordinates, so a station may have several pumps.
- The vehicle table covers 208 models, including the super, sports and sports classics categories. Coverage follows model IDs. Tracker grades are unavailable in the index.
- Destroying a tracked fuel trailer can hit the nearest station within 20 m. Elsewhere, an unidentified shipment affects FGX and causes a smaller supply shock across fuel stocks. The trailer model does not reveal its paint scheme. Detection requires the trailer to appear in the nearby vehicle list and the game to attribute damage to the player.
- Robbery counters cover convenience stores, jewelry and Fleeca vaults. A wallet gain near a till or at a shop with a wanted level is an additional clue. Unrelated gains can trigger a false report. Nearby explosions can affect a business regardless of who caused them.
- Impact varies by company size and severity. A rival typically gains about two thirds of the percentage lost. Repeated shocks to the same issuer have a 30-second cooldown.
- Each story save retains positions, entry times when available, cash, realized results, alerts, recent candles and up to 256 transactions. Save the game to persist changes. Future quotes can differ after a reload. Older LX1 saves retain their available portfolio data. LX3 reads LX1 and LX2 saves. Older mod versions cannot read LX3. If the shared save space runs low, the mod can shorten stored chart history to prioritize transactions.

## Controls

| Action | Keyboard | Controller |
| --- | --- | --- |
| Change tab | Page Up / Page Down | LB / RB |
| Navigate or change a value | Arrows | D-pad |
| Select or confirm | Enter or Shift | A |
| Leave quick trading or cursor, then close | Backspace or R | B |

The app follows the game's text language. English, French, German, Italian, Spanish (Spain and Mexico), Portuguese (Brazil and Portugal), Polish, Russian, Korean, Japanese, Simplified Chinese and Traditional Chinese are included.

## Asset directory

| Sector | Symbols |
| --- | --- |
| Automotive | **VAP** Vapid · **BRV** Bravado · **DNK** Dinka · **MAI** Maibatsu · **PEG** Pegassi · **PFS** Pfister |
| Automotive | **NAG** Nagasaki · **SHT** Shitzu · **ALB** Albany · **ANN** Annis · **ASC** Ascot · **BFF** BF |
| Automotive | **BEN** Benefactor · **BLD** Blade · **BRT** Brute · **BCK** Buckingham · **CNS** Canis · **CLQ** Classique |
| Automotive | **COI** Coil · **DZY** DZY · **DEC** Declasse · **DUN** Dundreary · **EMP** Emperor · **FTH** Fathom |
| Automotive | **GAL** Gallivanter · **GRN** Granforma · **GRO** Grotti · **HVY** HVY · **IMP** Imponte · **INV** Invetero |
| Automotive | **KAR** Karin · **LCC** LCC · **MAM** Mammoth · **MER** Mer-Can · **OBY** Obey · **OCE** Ocelot |
| Automotive | **OSP** Osprey · **PIC** Piccia · **PRN** Principe · **PRO** Progen · **REY** Reynolds · **SCH** Schyster |
| Automotive | **SIR** Sirius · **TAC** Taci · **TRU** Truffade · **UBM** Übermacht · **WES** Western · **WIL** Willard |
| Banking | **FLC** Fleeca · **SIN** Sinfrontera · **SHF** ShoreFront · **LMB** Lombank · **MZB** Maze Bank |
| Beverages | **ECL** eCola · **SPK** Sprunk · **PIS** Pisswasser · **LOG** Logger Beer · **PIN** Pindayho · **PAT** Patriot Beer |
| Consumer | **RED** Redwood · **DRP** Driip · **GHD** Game Horde · **FTU** Ferruccio Tucci · **ICE** Icegem · **NOL** Nola |
| Crypto | **VIC** ViceCoin · **LEO** Leonida Token |
| Food | **BSH** Burger Shot · **CLK** Cluckin' Bell · **HTB** Hotbox · **TKB** Taco Bomb · **PWE** Peewees · **BNM** Bean Machine |
| Food | **SIP** Sipster · **POL** Pollo Diablo |
| Fuel | **GLO** Globe Oil · **XRO** Xero · **ARR** Arrow Gasoline · **RON** RON · **LTD** LTD · **TFS** 24/7 |
| Hospitality | **SHR** Sahara Mirage · **STR** Starlet Motel |
| Insurance | **ESP** Esperanza |
| Logistics | **CEL** Cellerica · **GP** GoPostal |
| Media | **WZL** Weazel News · **MGM** Megamundo |
| Retail | **ALC** Allied Crystal · **LCH** Le Chien |
| Sector Index | **CVX** Convenience Retail · **JWX** Jewelry Retail · **FGX** Independent Fuel · **MRX** Marine Fuel · **RTX** Local Retail · **FDX** Dining |
| Sector Index | **CLX** Fashion · **TCX** Electronics · **PNX** Pawn Shops · **AVX** Independent Motors |
| Security | **GRP** Gruppe Sechs · **CRW** Crowex |
| Technology | **LFI** LifeInvader · **RNT** Ranter |
| Transport | **RME** RydeMe · **SCO** Scooter Bros |

## Updating and troubleshooting

- **Upgrade** by closing the game and running the installer again. The installer backs up and disables the legacy script to prevent duplicate trading sessions.
- **Loader conflict** means the runner already has a different `xinput1_4.dll`. The installer leaves it alone. Use a separate compatible runner folder. The same applies to other VISE versions.
- **Phone stops responding?** Hold **F10** (also opens VODKA settings) to exit even from the trading controls. If the display fails to attach or refresh, the app closes after two seconds of script time. These safeguards require script ticks to be running.
- **Missing after a VISE update?** Confirm that you have the official Windows 0.6.0 core. Check `vise.log` for LeonidaExchange plugin load errors. Newer builds require separate verification.
- **No phone icon?** Check the selected directory for `vise.log` and look for `[LX] 1.0.3 loaded` and `native tile registered`. If the log is missing, the runner may not load the proxy. If it reports a different game profile, this package cannot establish compatibility.
- **Trading disabled?** Wait for Story Mode to finish loading. Missing or inconsistent save blocks block trading to protect the portfolio. VISE shares 16 blocks of 4 KiB across scripts. Keep a backup of your save.
- **Remove the app** with the game closed by moving `plugins/LeonidaExchange.asi`, `LeonidaExchange/` and `scripts/leonida_exchange/` outside the runner. Leave shared VISE files in place.

## Credits

Built on [VISE 0.6.0](https://github.com/letilav0/VISE/releases/tag/v0.6.0) with phone, rendering and banking support inside a separate plugin. Location data comes from [LeonidaPedia](https://www.leonidapedia.wiki/map/). New icons are original interpretations. Earlier brand references are catalogued in [badges.csv](i18n/badges.csv). Third-party notices are included in the ZIP. This is an independent story mode mod.

## License

The original Leonida Exchange code and installer are available under the [MIT License](LICENSE). Third-party libraries, fonts, brand artwork, game assets, trademarks and screenshots remain subject to their respective owners' terms. See the bundled notices in the Windows ZIP.
