<p align="center">
  <img src="scripts/leonida_exchange/icon.png" width="112" alt="Leonida Exchange sunset chart icon">
</p>
<h1 align="center">Leonida Exchange</h1>

[📖 Full Trading Desk release notes](CHANGELOG.md) · [🎮 Controls and orders](docs/Trading-Desk.md)

<p align="center">Trade stocks and crypto, follow local news and collect dividends from your phone in Story Mode.</p>

<p align="center">
  <strong><a href="https://github.com/Geovannisz/leonida-exchange/releases/download/v1.4.4/Leonida-Setup.cmd">Download for Windows (.cmd)</a></strong> &nbsp; · &nbsp;
  <a href="https://github.com/Geovannisz/leonida-exchange/releases/download/v1.4.4/Leonida-Exchange-1.4.4-win64.zip">Full ZIP</a> &nbsp; · &nbsp;
  <a href="#installation">Installation</a> &nbsp; · &nbsp;
  <a href="#controls">Controls</a> &nbsp; · &nbsp;
  <a href="#troubleshooting">Troubleshooting</a> &nbsp; · &nbsp;
  <a href="CHANGELOG.md">Changelog</a>
</p>

<div align="center">

https://github.com/user-attachments/assets/8bc220bf-bc33-4b07-bcbe-f1a1cbeb9ea9

</div>

## 📈 New in 1.4.4
VISE 1.2.5, manual phone page controls, better controller detection and an animated portfolio recap in all 14 languages. Darner tested in game.

### 🏦 Banking
Optional [Leonida Account](https://github.com/wnonymoux-rgb/leonida-account) integration uses Bank first for purchases, then BuckMe. Manual sales credit Bank when connected. Without it, BuckMe works as before. Thanks to [MrHuangJser](https://github.com/Geovannisz/leonida-exchange/pull/16) for major contributions to banking, Simplified Chinese, HD glyphs and trading reliability.

Missing chart history is simulated. Death or arrest forfeits the margin on 5× and 10× positions even with a stop. Back up before updating. See [the release notes](CHANGELOG.md) for pending transfers and limitations. WingVIn is unsupported. Tequila Standard users can drag tequila.exe onto Install.cmd.

## A market that moves while you play

A fuel truck goes up in flames. Minutes later, a shortage hits the news and a rival supplier starts gaining ground. Open your phone to [follow the story](#follow-a-supply-chain), or [turn on alerts](#alerts-while-playing) and keep driving.

- **Trade** [143 assets across 16 sectors](#asset-directory). Compare price charts and settle trades through BuckMe.
- **Earn dividends** while you explore. Check the [dividend calendar](#living-dividends) for upcoming payouts and your statement for payments received.
- **Manage risk** with [stop-loss and take-profit orders](#advanced-orders). Your positions stay with your story save.

![Leonida Exchange selected on the in-game phone](docs/screens/home.png)

## Installation

**🍺 Beer 0.15.6** · Open Install.cmd, select Beer and check the path to bin/beer.exe. If your portable copy is missing, use the folder picker. Suspect Native and CoinTosser detection is experimental.

**Darner update** · Run Install.cmd directly. It checks the latest Darner logs for the native runner and preselects a validated match. The native runner uses the official VISE 1.2.5 core.

**Dynamic Island** · Press F9 inside the app to move the header down 40 logical pixels and fit the remaining page below it. Press again to restore the standard layout. This session setting starts off. Inspired by [issue #11](https://github.com/Geovannisz/leonida-exchange/issues/11).


**Phone pages** · On the phone home screen use RB / LB or Page Down / Page Up to switch pages with the official 1.2.5 core. Hold both bumpers for half a second or press F8 to open Market directly from home.

**Portfolio recap** · When you return with open positions, the first visit in a session shows your result, dividends and top contributor. It returns after more than six in-game hours outside the app. Select once to skip the animation and again to continue. The chart shows the recent market value of open investments, which can also change with deposits or sales. The result excludes new principal and includes net dividend income. Comparisons use a local cache matched to the exact save. A missing entry switches to lifetime tracking. Keep the cache with your backup.

**Before updating** · Back up the runner, story profile, history and cache together. Earlier releases may reject orders or positions with Take Profit above 95%. Restore your matching backup before downgrading.

**Darner on Windows** is experimental. Close the launcher and drag the root darner.exe onto Install.cmd. Verify the native destination before confirming. This route uses [VISE 1.2.5](https://github.com/letilav0/VISE/releases/tag/v1.2.5). See [Darner setup and rollback](docs/Trading-Desk.md#darner--windows-preview). Use export only for recovery on this port.

**Americas Launcher and Jaxe** include Leonida Exchange in their mod catalogs. Install or update it there if available. Use one installation method per runner.

> 🐧 **Linux is experimental and needs more in-game testing.** Wine/Proton uses a Windows runner. [Linux setup and test instructions](docs/Linux.md)

Choose [Leonida-Setup.cmd](https://github.com/Geovannisz/leonida-exchange/releases/download/v1.4.4/Leonida-Setup.cmd) to download the latest stable Windows ZIP, or extract the entire offline Windows ZIP to a separate folder and run **Install.cmd**. Drag a runner executable or folder onto Install.cmd to narrow the search. Compare the selected path with your launcher before continuing.

| Package | When to use it |
| --- | --- |
| Windows win64.zip | First install, upgrade, repair, diagnosis or removal |
| [Wine/Proton archive](https://github.com/Geovannisz/leonida-exchange/releases/download/v1.4.4/Leonida-Exchange-1.4.4-linux-wine.tar.gz) | 🐧 Experimental. [Guide](docs/Linux.md) |
| [Manual installation](docs/Manual.md) | Advanced Windows users with compatible VISE. Use the [manual ZIP](https://github.com/Geovannisz/leonida-exchange/releases/download/v1.4.4/Leonida-Exchange-1.4.4-manual.zip). |

🏦 [Start earning dividends](#living-dividends) · Inspired by [@dividendlover93 in issue #3](https://github.com/Geovannisz/leonida-exchange/issues/3).

Check the version beside Dividends in Market or look for the latest [LX] load entry in vise.log. Sales and payouts can remain pending while BuckMe has limited capacity. Check the dividend statement before repeating an order. If the portfolio is still loading, wait for the save to finish loading before trading.

Use **Scan folder** for nested libraries or **Browse** to select the executable you launch. The installer checks standalone and independent VISE components by destination and SHA-256. Recognized optional components are upgraded only when present. Other mods, vise.ini and campaign files stay in place.

1. Back up the runner, saves, LeonidaExchange.history and its cache together. Older builds cannot read a migrated TD1 portfolio.
2. Close the game and launcher. Extract the entire ZIP and run Install.cmd. Choose your runner from the detected paths. **Bogdy (selected)** follows the version chosen in the Bogdy launcher. **Installed** means Leonida Exchange was found there. If several versions appear, check the folder before confirming. Use **Browse** if a custom build is missing. Discovery checks local installation folders, launcher settings and Windows installation records. It reads x64 executable headers and runtime markers without launching any candidates.
3. Check vise.log for [LX] 1.4.4 loaded, open the phone and check the chart, input prompts and BuckMe. Keep the old runner as a backup.

The installer runs offline using Windows PowerShell 5.1. It checks the runner architecture, required Windows graphics libraries and packaged runtime hashes. It installs the VISE loader, game profiles, official core, Luau plugin and standalone Leonida Exchange plugin. No separate Python, compiler or VISE download is required. Existing settings stay in place. Changed files are backed up under `Leonida-backups` in the runner directory.

**VODKA 0.8.0** — On the tested build (7fc1ea06e380), Windows can load system XInput before the VISE proxy. The Windows installer recognizes this executable by SHA-256 and installs `mods/LeonidaViseVodka.dll`. Leave Native mods enabled. If the launcher reports a VISE manifest conflict, repair the managed installation with its matching official bundle before playing. Remove the adapter separately when uninstalling through a launcher that does not track it.

If Market disappears after installing ViceHook, run **Install.cmd** again. The recognized loader is preserved as xinput1_4_orig.dll. Never copy the Vodka adapter manually. Check the timestamp of vise.log before diagnosing a missing app.

### Repair and rollback

Close the game and run Install.cmd again to repair missing files. A failed replacement triggers rollback. After an interruption, rerun the full installer in the same directory. Keep Leonida-backups intact. If a file changed during recovery, compare it with its backup before retrying. To revert a completed update, restore the matching backup including the runner, scripts, history and campaign.

Use `./Install.ps1 -Runner "C:\Games\Vodka\vodka.exe" -CheckOnly` in PowerShell to inspect a target. Modified Leonida files and unfamiliar manifests require approval. Only add `-ConfirmReplacement` after reviewing the paths. Keep unknown xinput1_4.dll files intact. Repair the original loader or choose a separate compatible runner. Verify that only one loader starts VISE and check third-party plugin requirements.

### Uninstalling Leonida Exchange

Close the game and launcher. Extract the full Windows package and run **Uninstall.cmd**. Choose the installation you play. By default the external market history is kept for a later reinstall. Check the history option before clicking Uninstall to permanently remove the runner's shared Leonida chart history and recognized chart cache files for all campaigns using that runner.

The tool removes recognized Leonida scripts, sounds, icon, recovery worker, plugin and the Leonida-specific Vodka adapter. It preserves VISE, shared loaders, unrelated files, existing backups and story saves, including any portfolio data inside them. Modified or unrecognized components may need manual review. If removal is interrupted, run the tool again to restore the unfinished transaction before retrying.

### Installer recovery

Close the game and launcher and run **Install.cmd**, even if Leonida is already installed. Leave the recovery box checked. The installer checks the selected Vodka runner's portable data folder or, if absent, a single recognized AppData profile. Each eligible slot is handled separately. Healthy saves are left alone. The installer never picks between multiple profiles or replaces an existing version.

The installer compacts complete oversized portfolios. It can also salvage an untraded LX5 account with a short final page. The original checksum cannot be verified in that case. This narrow repair requires zero cash, realized gains, positions and trades, a complete asset list, and a byte-for-byte match of the decoded and re-encoded account section. It discards the damaged embedded chart history. Keep the backup until you have checked your progress in game.

The original ZIP, repaired ZIP and installation log are in **Leonida-Recovery** under your Windows user folder. Vodka can prune older versions when loading. Keep those external backups. If the launcher was open, close it and rerun Install.cmd. If a slot is still skipped, check the latest install log before trying manual recovery. The disable-auto-recovery.txt flag also disables this installer pass.

### Automatic recovery

After two matching story page capacity errors, the plugin starts a local helper for that portfolio. Close the game and launcher to let it finish. Check Leonida-Recovery/automatic.log in your Windows user folder before reopening the game. No startup task or service is installed.

Only one matching, unchanged Vodka slot can be updated. The helper verifies the first page fingerprint, validates the complete save, exports a separate recovered ZIP and backs up the original before installing the next version. It leaves a conflicting chart cache intact and stops. If detection fails, use Recover.cmd. To disable automatic recovery create an empty file named disable-auto-recovery.txt in the LeonidaExchange directory beside the installed helper.

### Story save recovery

Wait for the campaign to load. Check vise.log for the page and status. Missing data or a checksum mismatch requires a complete backup. VISE 1.2.5 shares 16 names of 4 KiB each. The social service uses one and other mods can register more. Allocation errors can leave complete older portfolios inaccessible.

1. Close the game and launcher. Back up your profile and histories. Run Recover.cmd. Choose the affected save by date and number. D shows details and A accepts a backup folder or a ZIP containing a single v-number folder. Never select the mod ZIP.
2. Enter the save number once to run the action shown beside its date. Enter alone cancels. Every successful recovery creates a verified ZIP in Leonida-Recovery under your Windows user folder.
3. For a recognized active slot, the tool also backs up the original outside the game and installs the next version automatically. Vodka may prune older versions on load. Detached backups and other export-only entries create a ZIP only.
4. Load the same slot and check holdings, BuckMe and the ledger before trading. For full chart detail, copy the optional LeonidaExchange.history.cache entry from the recovery ZIP beside the runner after backing up any collision. If needed, close the game and restore the matching full profile backup. Never merge numbered files.

The converter validates complete checksummed LX2–LX6 records in recognized SARC0000–SARC0015 slots with a version 6 native header. It verifies financial equivalence and native bytes. It cannot reconstruct missing pages, repair native corruption or guarantee a smaller result. If a matching LX6 chart cache exists, place a copy beside the input version folder before conversion. For an explicit page budget use `tools\Leonida-Recover.exe "D:\Copies\v3073" "D:\Copies\result.zip" --pages 10`. Technical diagnostics and direct CLI output are in English.

### Compatibility

Launcher integration and in-game compatibility are separate. ReVictory detection remains experimental. Other detected families include Vesper and XMem. Only Windows PE runners with the required APIs are candidates for installation. Native Linux hosts lack the required GameUI export in the tested VISE releases.

The table includes earlier releases. Version 1.3.4 was tested in game on Windows. Version 1.4.2 was tested on Beer 0.15.6 and 1.4.4 on Darner. Other runners have varying levels of test coverage. Automatic recovery was tested in an isolated profile. The reference runtime is VISE 1.2.5. Launcher integration depends on the installed version. Launcher removal may leave optional components behind.

Requires a working **Windows x64** runner that loads VISE (1.2.5 recommended) and supports the **1.0.2.1** game profile, native phone UI and story saves. The mod uses the same package for AMD and NVIDIA. GPU support and game rendering depend on your runner and driver.

| Runner family | Select | Evidence |
| --- | --- | --- |
| [VODKA](https://github.com/skuza-oss/vodka) | vodka.exe | 0.8.0 tested with the bundled native adapter |
| [Whiskey](https://github.com/nerofrizzy/Whiskey) | whiskey.exe | Installer layout tested |
| [LarpCity Neo](https://github.com/larpcity/larpcity-neo) | larp-neo.exe or larp.exe | Installer layout tested |
| [VODKA RDNA](https://github.com/VGLALALA/vodka-rdna) | vodka-rdna.exe or vodka.exe | Tested in Story Mode |
| [Jaxe](https://github.com/JaxeMaster/Jaxe) | jaxe.exe | Installer layout tested |
| [Larp AMD](https://github.com/iceboerg00/larp-amd) | larp-amd.exe or larp.exe | Installer layout tested |
| [LarpCity](https://github.com/larpcity/larp) | larp.exe | Installer layout tested |
| [Larp More Better](https://github.com/larp-more-better/larp-more-better) | bin/larp.exe or bin/larp-znver5.exe | Both names tested separately in simulated layouts |
| [VIctory Bogdy](https://victorybogdy.com/en/releases) | `victory-amd.exe` (select the runner, not the launcher) | Tested in Story Mode on v2.6.0 and v2.7.0 (AMD) |
| [GIMZZY Larp](https://git.gtahub.st/gimzzy/GimzzyLarp) | Select the actual runner in bin | Conditional. Tested larp.exe, gimzzy.exe and gimmzy.exe as example names only |

**Installer layout tests alone do not confirm in-game compatibility.** If a folder contains multiple runners, use Browse and select the exact executable your launcher starts. The installer checks the filename and x64 architecture. The runner must also load the local `xinput1_4.dll` and support the matching VISE profile, phone rendering, BuckMe and save callbacks. Keep conflicting loaders in separate runner folders.

Layout tests use stand-in x64 executables to check installation, repeat installation and file protection. They do not establish gameplay compatibility. Other recognized VISE runners may work. Linux, arbitrary game builds and every GPU/runner combination have not been validated.

## Compatibility with existing saves

LX6 preserves the existing history file and upgrades LX1–LX5 accounts on the next successful checkpoint. Earlier releases cannot read LX6. Restore matching story and history backups before rolling back.

The ASI checks the exact 1.2.5 Windows core before accessing its phone prompt structures. RGBA uploads, combined BuckMe reads and bank transactions use the official interfaces. The app tracks phone screen occupancy and releases its token on exit. Compatible newer Windows bundles for profile 1.0.2.1 can use the public GameUI v1 path with host ABI major 1, minor 11 or newer. They use stock prompts and grid refresh. Changed proxies may need separate VISE startup support.

## Living Dividends

To view the dividend calendar, open **Market** and press **I / RS click / R3**. The calendar lists companies alphabetically by ticker. No minimum holding time applies. Use the up and down arrows to select a company, left or right to switch to the income statement, and confirm to inspect a company. On a live Chart, use **F / Y / Triangle** for the company report and up or down to switch pages. **Desk** also opens the statement with F / Y / Triangle. Back retraces the selection.

- Each paying company has one decision daily. Cut times are 09:00, 10:30, 12:00, 14:00, 16:00 and 18:00, depending on the company. An estimate can change until declared one hour before the cut. Yield is per cycle. Suspension and recovery depend on simulated operating conditions. Some companies reinvest everything. Tokens do not pay. Eleven indices distribute independently at baseline daily rates of 0.65% to 1.55%, adjusted for performance.
- Own a 1× long before the cut to qualify, including protected orders and fractional shares. The price drops by the distribution at the cut. Selling before the cut removes the units sold from eligibility. Selling after the cut preserves the entitlement. A rejected order plays a short cue and displays its cause in red. Existing alerts and risk thresholds take the adjustment into account. Shorts and leveraged contracts receive no cash and their result excludes the mechanical price drop. LDX tracks constituent market moves excluding this adjustment.
- Thirty minutes after the cut the payment becomes due. A fictional 10% withholding applies to distributions only. The statement reports net income and tax separately. BuckMe settles whole dollars automatically and keeps the remainder pending in the save. Income history shows the last twelve amounts earned. Pending includes bank delays. Total P&L includes open and closed trading results, earned income and fixed claims once. Pink and turquoise identify corporate news. A failed HUD refresh does not repeat the booking.
- On the calendar or statement press **F / Y / Triangle** to switch all future payments between BuckMe (default) and reinvestment. Reinvestment buys whole shares at the payment quote in a regular, unprotected cash position. Any change, including a payment below one share, goes to BuckMe. If you exited entirely or the purchase cannot fit, the net proceeds go to BuckMe.
- Profitable issuers may announce a special dividend alongside the regular payment or retire 1% of remaining shares in a buyback, up to ten times. A buyback leaves your units untouched. At 170% of its reference price or higher, a qualifying company may split 2 for 1 once. The exchange adjusts charts, alerts and positions together and waits if contract prices cannot be halved exactly.
- During rest and time skips, the exchange processes every elapsed minute, including trading, news, corporate actions, stops and alerts. Trading resumes once quotes have caught up. BuckMe settles accumulated proceeds after the simulation finishes. Rewinding the clock inside the same save does not replay distributions. Loading an earlier save restores its own timeline. The long-term valuation reference grows slowly during observed play. Prices can still fall.
- To try it quickly, buy several shares just before an upcoming cut, keep the phone closed through the payment and check Income. Compare the remaining holding, the right and the bank separately. The native money animation needs in-game verification.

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

At Live, confirm to focus the action bar. Choose **Buy** and set the whole-unit quantity with Up/Down. Hold to accelerate and tap for single units. The maximum uses the spendable bank stack. Purchases round the bank debit up to a whole dollar and carry the change in the save. Advanced orders still use margin. Each confirmation adds to one quick holding per ticker. Its average price is total invested divided by total units bought. Each purchase still has its own transaction record. **Sell** tracks the full holding until you choose a smaller quantity. The selection is remembered per ticker until you sell out or reload. Reduce the quantity with Down or hold to accelerate, then confirm. Eligible unprotected 1× longs sell in lot order. The chart only sells whole units. Older fractional quick holdings are converted to whole units with their remainder credited at the saved quote. Use **Desk** to close a grouped holding or an individual order. Earlier lots remain separate.

Buying takes money directly from BuckMe. Closing pays back the remaining position value. For example, closing a $100 lot worth $112.75 requests $112 and carries 75 cents into the next payout. Automatic exits can wait for the bank to reconnect. The displayed total may include secondary funds that BuckMe cannot debit.

## Advanced orders

**My Portfolio** is between Desk and News. See every holding without changing Favorites. Pick a row for cost, performance, income and links to the chart. Thanks to [@dividendlover93](https://github.com/dividendlover93) for the request.

**Trading Desk** is one tab right of Chart. Switch sections with Q/E or the right stick. Preview risk, place conditional orders, fund recurring buys, manage positions and review receipts. [Read the trading rules, controls and save guide](docs/Trading-Desk.md).

| Wallet | Trade | Manage |
| --- | --- | --- |
| ![Portfolio](docs/screens/wallet.png) | ![Ticket](docs/screens/order.png) | ![Position](docs/screens/manage.png) |
| **Pending** | **History** | **Performance** |
| ![Orders](docs/screens/pending.png) | ![Receipt](docs/screens/receipt.png) | ![Statistics](docs/screens/stats.png) |

These six images use the internal HD renderer with sample portfolios. Earlier screenshots elsewhere on this page show previous releases.

## News · follow a story

The clock beneath the story counter shows current game time. Each card keeps its own event timestamp.

**News** shows the latest 24 headlines, including local incidents, rival moves, story reports, alerts and closed positions. Scroll to keep a story selected as new reports arrive. Simultaneous events keep their actual game minute and appear newest first. Older archived reports remain readable. Existing story flags are recorded silently when the save opens.

| Selected report | Where Select takes you |
| --- | --- |
| Company or rival | That symbol's chart |
| Sector | Market filtered to all members of that sector |
| Entire economy | Market with all filters cleared |
| No linked destination | Stay in the feed |

![News showing a crypto sector report and its Market destination](docs/screens/news.png)

Back retraces a selection. Open a sector story, choose a company and press Back twice to return to the original report. Changing tabs manually starts a new route.

### Follow a story through the chart

- Select a company headline in **News** to open its chart. If the story is outside the current window, the app brings the relevant interval into view. Return to live prices or go back to the story you selected.
- Green and red arrows indicate positive and negative events. Blue marks neutral reports, amber flags conflicting signals, and a white outline identifies the selected story. A short underline means several reports share the candle.
- Markers follow the hourly, daily and weekly views. They use the latest 24 retained headlines, so older price history can extend beyond the news coverage. Archived stories do not create new signals.
- Simultaneous reports now keep the same game minute. A late-night incident and its immediate price reaction no longer drift across midnight just to keep the feed in order.

## What moves prices?

Trading activity changes throughout the day. Sharp declines raise short-term volatility more than equivalent gains. Every two seconds of simulation, market, sector and company shocks combine with local trends, changing volatility and occasional jumps. Recent highs and lows can prompt a reversal or a breakout. The two crypto assets become more volatile at night and as crime and wanted levels rise.

A rare shock can affect one company, a sector or the entire market. The feed pairs a cause with the observed return. A group percentage describes the average move, so an individual company can still go the other way. An incident can also help a rival while the wider sector is falling.

### Trade the digital economy

Find **LDX** under Sector Index. Its price starts at $100 and tracks the weighted geometric return of LifeInvader (25%), Ranter (20%), RydeMe (20%), Weazel News (15%), Scooter Bros (10%) and Megamundo (10%). A move in a constituent feeds the index at the same update. The index has no independent price shock. Choose an interval and open its report with F, Y or Triangle to compare weights, returns and recent headlines. History before tracking began is indicative.

Large executions add to the next volume bar. For individual symbols, they also increase the sensitivity to the next random price movement. The effect depends on instrument liquidity, saturates across orders and clears after that update. Trades in LDX add volume while the index continues to follow its constituents. Pending volume is transient and clears on reload.

## Follow a supply chain

1. Star **RON**, **LTD** and **GP** in Market. Open a live chart. Press F, Y or Triangle on the live chart to inspect supplier, rival and customer links in the company report. Inventory and capacity appear only in the report. The app suppresses vehicle entry and exit while its controls are active. These are simulation relationships. A real station can keep selling fuel throughout.
2. Watch for a report from a mapped RON site. A blast has to reach the installation itself. A tanker nearby does not establish who owns the load. Unidentified fuel trailers affect **FGX**.
3. Local damage reports and repricing arrive together after 2–5 minutes. Most of the response comes in the first half of the move. The rival named in News gains demand over 4–10 new candles on the one-hour chart (usually around seven). Uneven installments compound with normal market moves. Its total event contribution follows a bell curve centered on two thirds of the percentage loss. A 9% drop gives the leading rival 6% on average. Before cent rounding, the chance of gaining more than the victim lost is 0.1%. When an outlet has no direct rival, local brands in its sector share a smaller lift, capped at 1.2% per company. A fuel truck loss still affects supply. Ambient incidents keep their 3–5 minute delay. Later trades and market moves can still reverse the gain.
4. Delays can reach freight and passenger services, then food and retail margins. Look for the **Forecast** label in News. An arrow identifies the source and beneficiary when both are known. Open a report for its chart, sector or the whole market. Capacity and inventories recover on different schedules over several minutes. The price can settle elsewhere.

The supplier links include GLO → GP, XRO → CEL, GP → TFS, CEL → LTD, LTD → RME, RON → SCO, ECL → BSH and SPK → CLK. More general sector links cover credit, security, insurance, manufacturing, distribution and demand. All weights are design choices. The model also varies consumer confidence across irregular expansions, slowdowns and neutral periods. Position size, leverage and settlement rules are unchanged.

### World events and coverage

- The map contains 439 fuel points, 904 business locations and 838 registers. Several coordinates can represent one establishment. Geographic exposure uses the distribution of mapped shop and pump points. Locations near the player provide a local estimate, with no administrative boundary claims.
- The tracker covers **244 distinct model IDs**, including 45 service and freight classifications. Tracked vans, buses, armored trucks, cargo trailers, aircraft and vessels can signal sector disruption. Model names never establish an operator or a livery. A vehicle must be observed before it becomes a wreck. A burning service vehicle may also count without player damage attribution.
- Robbery counters cover stores, jewelry and Fleeca vaults. A cash gain at a register or near a wanted player's shop is a clue and can misfire. Only the first correlated report is used. An explosion at a mapped site can count regardless of who caused it.
- Sustained high wanted levels can disrupt travel. A prolonged, intense thunderstorm near a mapped location puts local transport, hospitality and insurers under pressure. Ordinary rain does not qualify. The model does not identify hurricanes, floods or airport closures.
- Four existing story news conditions can affect banking, security and hospitality. They are detected on new transitions, once per save timeline. The app never launches or advances missions. Replaying a mission is not a new trade signal.
- Direct losses vary by size, impairment and severity. Repeated shocks to the same issuer have a 30-second cooldown. Overlapping losses have diminishing weight. At most 32 incidents are active, with two propagation steps and no recursive shocks.

### Alerts while playing

In **News**, press **F** on the keyboard, **Y** on Xbox or **Triangle** on PlayStation to cycle through four settings. The displayed label is the current setting for this story save.

- **Essential** (default) covers liquidations, stops, targets, price alerts, tracked assets and significant reports. Player-caused losses can now appear even below the previous 10.5% threshold.
- **Expanded** adds general market bulletins, shifts in the economy and supply chain updates. Extra tips are spaced at least 30 seconds apart.
- **All** queues each new headline separately, including ordinary incidents and manual sales. Up to 24 tips wait for up to three minutes, spaced at least 5.5 seconds apart.
- **Off** clears pending tips. The market, orders and News keep working.

In Essential and Expanded, the queue groups similar reports and holds up to twelve. Tips are spaced at least eight seconds apart. Financial alerts take priority. Passive notices can appear while driving or riding as a passenger, even when the handset cannot be opened. Overlapping market alerts share a slot. Opening the phone clears queued market alerts. Check News for individual stories. Mission and cutscene restrictions still apply.

The first line identifies the company, sector or market even if the HUD hides the sender. A linked report can show the source and beneficiary together. Opening any phone screen clears pending alerts. Events that happen during phone use still update News and the account, but only fresh events after closing the phone can trigger HUD alerts. Price triggers and protective orders remain independent.

Confirmed BuckMe transfers show a signed amount beside the badge at the right edge for three seconds, independent of news preferences. The [LX] HUD entries in vise.log distinguish blocked, refused and accepted requests. Acceptance does not confirm visibility. They do not create phone messages or open a chart when clicked. The News tab keeps the underlying reports even with HUD alerts off. Reloading a save drops transient tips.

## Controls

### Controller recovery

**Bluetooth DualSense on VODKA** — If L1 + R1 only changes tabs, close the game completely. Check that SDL3 is installed for the runner. In the launcher's VODKA environment settings, add these two entries for this runner only, saving any previous values first.

```ini
LARP_DUALSENSE=auto
LARP_DS_SDL=1
```

Restart with the controller connected. Try the D-pad, Cross, Triangle on Chart and Circle before using the recovery shortcut. Close and reopen the app to check again. Restore the previous launch settings if input doubles. [Issue #4](https://github.com/Geovannisz/leonida-exchange/issues/4) reports success with environment settings on one Bluetooth setup. No bindings.ini edits required.


If the game responds to your controller but Leonida Exchange only responds to the keyboard, open the app, release all buttons, then hold **L1 + R1** (Xbox **LB + RB**) together for at least one second without pressing other buttons. Release both buttons and let the other buttons go before navigating. Try the D-pad first, then open a chart and return. No trade is needed to test this.

- The fallback reads the game's menu actions when VISE misses the shoulder buttons. It needs both tab actions to be available in the game. If your usual controls work, keep using them.
- On PlayStation, use Cross to confirm, Circle to go back, Square for phone reminders and Triangle for the company report on Chart. The right stick works only if VISE receives its axis directly. Generic button labels can appear if the controller model is unknown.
- A phone navigation key on the keyboard or closing the app returns you to normal input. Hold the shoulders again to reactivate recovery.
- If the shortcut does nothing, check `vise.log` for `[LX] opened from native phone tile` and `[LX] game menu controls enabled by shoulder chord`. Include the runner version, USB or Bluetooth connection and those lines in a report. Remove personal paths first.

### Default controls

Eligible alerts use the native phone notification feed and sound. If the feed is unavailable, existing cards and toasts remain available. No messages are added to the inbox.

In News, **F / Y / Triangle** cycles through HUD alert levels. The label beside the key shows the current setting.

| Action | Keyboard | Xbox |
| --- | --- | --- |
| Change tab | Page Up / Page Down | LB / RB |
| Select or confirm | Enter or Shift | A |
| Leave an action, return to source or close | Backspace or R | B |
| Market · browse rows / change period | ↑ ↓ / ← → | D-pad ↑ ↓ / ← → |
| Market · previous / next filter | Q / E | Right stick ← → |
| Market · star / unstar | F | Y |
| Chart · change symbol / period | ← → / ↑ ↓ | D-pad ← → / ↑ ↓ |
| Chart · browse history | Alt + ← / → | Right stick ← → |
| Chart · choose Buy / Sell or adjust amount | ← → / ↑ ↓ | D-pad ← → / ↑ ↓ |
| Desk · move / edit | ↑ ↓ / ← → | D-pad ↑ ↓ / ← → |
| Desk sections | Q / E | Right stick left / right |
| Desk · change step | I | RS click |
| Wallet · performance | G | RS click |
| News · open report or selected link | Enter | A |
| News · scroll report | Wheel or ↑ ↓ | D-pad ↑ ↓ |
| News · choose company or sector | ← → | D-pad ← → |

The on-screen guide follows the last active device. Move the right stick past its dead zone and release to center for a single step. Camera suppression applies only while the app is visible. The triggers stay available for driving.

The app follows the game's text language. English, French, German, Italian, Spanish (Spain and Mexico), Portuguese (Brazil and Portugal), Polish, Russian, Korean, Japanese, Simplified Chinese and Traditional Chinese are included.

## Saves and price history

Save the game to retain active disruptions, recovery progress, regional exposure, story flags, the HUD preference, positions, entry times where available, results, pending credits, alerts, stars, the latest 24 reports, recent candles and up to 256 transactions. When space runs low, the mod shortens embedded chart history first. Reloading an earlier save can lead to a different future.

For a move to another PC, copy **both the story saves and `LeonidaExchange.history`** with the game closed. The file beside the runner holds extended price records. Without it, the portfolio stays in the save but older gaps use indicative prices. The file can grow as you play.

## Asset directory

[![All 130 stocks in Leonida Exchange 1.4.4, with company logos and ticker symbols in alphabetical order](docs/stock-directory-141.png)](docs/stock-directory-141.png)

| Sector | Symbols |
| --- | --- |
| Automotive | **ALB** Albany · **ANN** Annis · **ASC** Ascot · **BCK** Buckingham · **BEN** Benefactor |
| Automotive | **BFF** BF · **BLD** Blade · **BRT** Brute · **BRV** Bravado · **CLQ** Classique |
| Automotive | **CNS** Canis · **COI** Coil · **DEC** Declasse · **DNK** Dinka · **DUN** Dundreary |
| Automotive | **DZY** DZY · **EMP** Emperor · **EUR** Euroforma · **FTH** Fathom · **GAL** Gallivanter |
| Automotive | **GRN** Granforma · **GRO** Grotti · **HVY** HVY · **IMP** Imponte · **INV** Invetero |
| Automotive | **KAR** Karin · **LCC** LCC · **MAI** Maibatsu · **MAM** Mammoth · **MER** Mer-Can |
| Automotive | **NAG** Nagasaki · **OBY** Obey · **OCE** Ocelot · **OSP** Osprey · **PEG** Pegassi |
| Automotive | **PFS** Pfister · **PIC** Piccia · **PRN** Principe · **PRO** Progen · **REY** Reynolds |
| Automotive | **SCH** Schyster · **SHT** Shitzu · **SIR** Sirius · **TAC** Taci · **TRU** Truffade |
| Automotive | **UBM** Übermacht · **VAP** Vapid · **WES** Western · **WIL** Willard |
| Banking | **BKM** Buckme · **FLC** Fleeca · **LMB** Lombank · **MZB** Maze Bank · **SHF** ShoreFront |
| Banking | **SIN** Sinfrontera |
| Beverages | **AZG** Azteca Gold · **ECL** eCola · **FIZ** Fizzazz · **JLS** Juice Loose · **JNK** Junk |
| Beverages | **LOG** Logger Beer · **PAT** Patriot Beer · **PIN** Pindayho · **PIS** Pisswasser · **SPK** Sprunk |
| Beverages | **ZST** Zesta |
| Consumer | **CEL** Cellerica · **CRW** Crowex · **DRP** Driip · **ERI** Eris · **ICE** Icegem |
| Consumer | **KRO** Kronos · **NOL** Nola · **PHT** Phat Chips · **RED** Redwood · **SCP** Santo Capra |
| Consumer | **SSN** Sessanta Nove |
| Crypto | **LEO** Leonida Token · **VIC** ViceCoin |
| Food | **ALC** Allied Crystal · **BKR** The Baker's Rack · **BNM** Bean Machine · **BSH** Burger Shot · **BUN** Bunditos |
| Food | **CHH** Chihuahua Hotdogs · **CHY** Chacey's · **CLK** Cluckin' Bell · **CPP** Cherry Popper · **HNK** Hank's Waffles |
| Food | **HTB** Hotbox · **MRB** Marbles · **POL** Pollo Diablo · **PSC** Plane & Simple · **PWE** Peewees |
| Food | **SIP** Sipster · **TKB** Taco Bomb · **TTM** Tasty Temaki |
| Fuel | **ARR** Arrow Gasoline · **GLO** Globe Oil · **LTD** LTD · **RON** RON · **TFS** 24/7 |
| Fuel | **XRO** Xero |
| Hospitality | **STR** Starlet Motel · **VST** Visit Leonida · **YHT** Y Hotel |
| Insurance | **ESP** Esperanza |
| Logistics | **BLG** Bilgeco · **BOX** Boxtrax · **GP** GoPostal · **KWD** Kirkwood Distribution · **SHR** Sahara Mirage |
| Media | **FFM** Flash FM · **MGM** Megamundo · **WZL** Weazel News |
| Retail | **APS** Alpha Sports · **FTU** Ferruccio Tucci · **GHD** Game Horde · **KRP** Krapea · **LCH** Le Chien |
| Retail | **PPC** Paperclips · **SUB** Suburban |
| Sector Index | **AVX** Independent Motors · **CLX** Fashion · **CVX** Convenience Retail · **FDX** Dining · **FGX** Independent Fuel |
| Sector Index | **JWX** Jewelry Retail · **LDX** Leonida Digital 6 · **MRX** Marine Fuel · **PNX** Pawn Shops · **RTX** Local Retail |
| Sector Index | **TCX** Electronics |
| Security | **BVS** Bravo Security · **GRP** Gruppe Sechs |
| Technology | **BLT** Bleeter · **LFI** LifeInvader · **RNT** Ranter · **SNP** Snapmatic · **WHZ** Whiz |
| Transport | **FLY** FlyUS · **RME** RydeMe · **SCO** Scooter Bros |

## Troubleshooting

**Phone stuck on a keypad or repeating the intro?** With the phone open, press F6 once. Share the redacted [LX] F6 phone state line from vise.log in [#14](https://github.com/Geovannisz/leonida-exchange/issues/14) or [#15](https://github.com/Geovannisz/leonida-exchange/issues/15).

Still stuck? See [how to report a problem](docs/Issues.md) or [open an issue](https://github.com/Geovannisz/leonida-exchange/issues/new/choose).

Run **Diagnose.cmd** against the executable you actually launch. Save the report from the window. The **Get support · Fluxer** button opens the [mod forum](https://fluxer.com/channels/1574511353316511744/1582249230783741953) without posting anything. Share the filtered report, your runner version and the last action before the problem. Keep raw logs, personal paths and saves private.

A clean file check establishes what is on disk. Start Story Mode and open Market once. A fresh VISE bootstrap, an LX load line, tile registration and an opened phone screen are separate milestones. Check the newest session after switching runners. A missing or old log can mean the wrong folder, a different loader or a game that has yet to start.

For a black screen or missing app, try the same runner in a clean copy and add optional plugins one at a time. Check ViceHook, Kerosene, VISE Menu and additional XInput or graphics proxies. One player traced a failure to a Cop Blips installation. The exact build is unknown. Detection alone cannot identify a conflicting version.

- **Balance looks sufficient but a trade fails?** Check that BuckMe is unlocked, the main account can cover the order and the story save is available. If transfers lock after a failed bank operation, check the balance before reloading.
- **Loader conflict** means the runner already has a different `xinput1_4.dll`. The installer leaves it alone. Use a separate compatible runner folder. The same applies to other VISE versions.
- **Phone stops responding?** Hold **F10** (also opens VODKA settings) to exit even from the trading controls. If the display fails to attach or refresh, the app closes after two seconds of script time. These safeguards require script ticks to be running.
- **Missing after a VISE update?** Check for the public GameUI v1 or 1.2.5 verified UI startup message. Check `vise.log` for LeonidaExchange plugin load errors. If incompatible, try the bundled 1.2.5 runtime in a separate runner folder.
- **No phone icon?** Check the selected directory for `vise.log` and look for `[LX] 1.4.4 loaded` and `native tile registered`. If the log is missing, the runner may not load the proxy. If it reports a different game profile, this package cannot establish compatibility.
- **Trading disabled?** Wait for Story Mode to finish loading. Missing or inconsistent pages suspend trading. See [story save recovery](#story-save-recovery). VISE shares 16 blocks of 4 KiB across scripts. Keep a backup of your save.
- **Remove the app** with the game closed by moving `plugins/LeonidaExchange.asi`, `LeonidaExchange/` and `scripts/leonida_exchange/` outside the runner. Leave shared VISE files in place.

## Credits

Built on [VISE 1.2.5](https://github.com/letilav0/VISE/releases/tag/v1.2.5) with phone, rendering and banking support inside a separate plugin. Location data comes from [LeonidaPedia](https://www.leonidapedia.wiki/map/). Selected badges use the supplied Breen Studio sheet and project artwork. Other issuers retain custom icons. Sources and crop coordinates are catalogued in [badges.csv](i18n/badges.csv). Third-party notices are included in the ZIP. This is an independent story mode mod.

## License

You can play, make personal changes, share the unchanged release for free with credit, and publish separate community patches. Any launcher or port, including Americas Launcher and Jaxe, may bundle, install and update the official mod without asking first. Keep the mod free and credit [Leonida Exchange by Geovannisz](https://github.com/Geovannisz/leonida-exchange) in the listing or credits. Monetized gameplay videos are welcome. Selling the mod or distributing a modified build requires written permission. See the [Leonida Exchange Community License](LICENSE) for details.

Releases through 1.3.3 and material previously released under [MIT](https://github.com/Geovannisz/leonida-exchange/blob/v1.3.3/LICENSE) keep their original terms. Third-party components retain their own licenses. See the notices in the Windows ZIP.

## Contributing

**By submitting a contribution to Leonida Exchange, you acknowledge that you have read and agree to the [Contributor License Agreement (CLA)](CLA.md).** This applies to new contributions submitted after the agreement takes effect, including code, translations, fixes, documentation and assets. No separate signature or confirmation is required.

You keep ownership of your work. Contributions are voluntary and unpaid. Bug reports and support questions are welcome without a CLA. See [how to contribute](CONTRIBUTING.md) for details.

## Support the project

Leonida Exchange is free to play. If you enjoy the mod, you can help me spend more time testing updates, fixing bugs and building new features. Thank you for supporting the project!

<a href="https://buymeacoffee.com/geovanni"><img src="https://cdn.buymeacoffee.com/buttons/v2/default-yellow.png" alt="Buy me a coffee" width="166"></a>
