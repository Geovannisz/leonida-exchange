## 📈 Leonida Exchange 1.4.4 · Back to Market

### 📱 Phone access · #20
- Rebuilt the plugin for official VISE 1.2.5. The matching Windows core restores grid recovery and custom phone prompts after the runtime update.
- On the phone home screen, use RB / LB or Page Down / Page Up to turn pages even when the grid loses focus. Hold both bumpers for half a second or press F8 to open Market directly. Other apps keep their slots.

### 💼 Your portfolio at a glance
- With open positions, the first visit of the session shows a 4.2-second animated recap after the intro. It returns after **more than six in-game hours** away.
- Watch your result count up or down, follow recent market value on the chart, and see open positions, net dividends and the top contributor. New principal does not count as profit. Dividends are already included in the result.
- Press Select once to finish the animation, then again to continue. All 14 languages are supported.
- Comparisons use a local cache matched to the save. Without a match, the recap shows results since tracking began. The LX6 story format is unchanged.

### 🎮 Controller and installation
- Improved active controller selection when a virtual pad is idle, controller prompts, short presses and menu input recovery. F6 logs input diagnostics.
- Windows and experimental Wine/Proton installers update managed VFS components with the new table merge DLL, preserve recognized partial ViceHook installations and detect more runner layouts including Vodka Continued and Bloody. Kelvaroq and Coroq use the official hook package.
- Keeps 1.4.3 banking, receipt protection, chart history repair, high-resolution Chinese glyphs and risk warnings. Thanks again to @MrHuangJser for #16.

### 🛠️ Before updating
Back up the runner, story saves, history and cache together. Close the game and launcher. Choose one install method. Use the CMD or full Windows ZIP for setup, or install VISE 1.2.5 separately for the manual plugin. The Linux archive targets Windows runners under Wine/Proton only.

Darner verified in game. Other ports require working GameUI, story saves and script ticks on profile 1.0.2.1. Installation tests do not establish gameplay on every fork. WingVIn and native Linux ELF are unsupported.

# 📈 Leonida Exchange 1.4.3 · Bank transfers & chart history

### 🏦 Trade directly from Leonida Account
With [Leonida Account](https://github.com/wnonymoux-rgb/leonida-account) connected, buys use Bank first and BuckMe covers the remainder. Quick sales and manual position closes, including partial closes, credit Bank. Without the app, BuckMe works as before and no Bank row appears. Automatic settlements still use the existing flow.

A pending deposit is recorded before submission. If a reply is missing, check the bank history before acknowledging a receipt. The Exchange will not automatically send an uncertain payment again. Never acknowledge an unverified transfer.

### 📱 Phone, charts and trading
- #14 · Reduced image usage when other apps occupy phone resources. Added automatic diagnostics for failed rendering. Thanks @tranco447 for narrowing down the app order. The Darner restart fix from #15 remains in place.
- 📊 Market previews and charts now fill missing history across 1H, 1D and 1W. Generated prices are illustrative. Existing observations take priority.
- ⚠️ #17 · The confirmation screen now warns that death or arrest forfeits the full margin on open 5× and 10× positions, even with a Stop Loss. The rule itself is unchanged.
- 🧾 Keeps extended Take Profit targets and the BuckMe pending receipt review introduced in 1.4.2.

### 🌏 Community contribution
Huge thanks to @MrHuangJser for [PR #16](https://github.com/Geovannisz/leonida-exchange/pull/16). His Simplified Chinese translation, high-resolution Chinese glyphs, banking bridge, handset work and Take Profit and receipt tests shaped this release. The final integration uses the Exchange settlement and save safeguards. Noto Sans SC is distributed under the SIL Open Font License.

### 🛠️ Installation and compatibility
- Full Windows and experimental Wine packages include official VISE 1.2.2 for supported Windows runners. Manual ZIP requires VISE separately. Use a single installation method.
- Improved detection of nested Bogdy installs. Version 3.3 still needs in-game confirmation. For Tequila Standard (#18), use Install.cmd with tequila.exe if Americas omits the option. WingVIn 0.1.21 remains unsupported.
- 💾 Close the game and launcher. Back up your story profile, runner, LeonidaExchange.history and cache together. Finish pending transfers before upgrading. Older builds may reject extended targets or pending Bank receipts. Restore the matching backup before downgrading.

---

# 📱 Leonida Exchange 1.4.2 · Phone stability & trading fixes

Open Market, check an ATM and come back to your portfolio. This update focuses on keeping the right screen on your phone, especially when another app or a native menu used it last.

## 🔧 Phone fixes

- 🔐 [#14 · Passcode screen after switching apps](https://github.com/Geovannisz/leonida-exchange/issues/14) — Market checks the phone and its display before reusing a previous session. It waits through temporary screen changes and avoids restoring over another app. Thanks to @braapso for narrowing this down to opening an ATM and backing out without a transaction.
- 🔄 [#15 · Loading screen appearing repeatedly](https://github.com/Geovannisz/leonida-exchange/issues/15) — The renderer now sends each frame in eight strips on every input backend, including keyboard and mouse on Darner. This addresses older frames reappearing during play. Thanks to @a15819456774-dot for the video and setup details.
- 🎛️ **F6** records the phone state while the phone is open. If either symptom returns, press it once and share the redacted `[LX] F6 phone state` line from `vise.log` in the matching issue. Include the runner version and the last screen you opened.

## 📈 Trading Desk

- Take Profit can now exceed 95% on new orders and open positions. At 5× leverage, a short starts with a 495% ceiling. Adding collateral can lower that ceiling. Long targets can go higher.
- Larger targets survive saving and reloading. Fine adjustment remains available. Stop Loss and the 95% margin liquidation rule are unchanged.
- BuckMe remains the settlement account. No additional banking mod is required.

## 🎮 Runners & installation

- The full packages include [VISE 1.2.1](https://github.com/letilav0/VISE/releases/tag/v1.2.1) for supported Windows x64 runners on profile 1.0.2.1, including Windows runners under Wine/Proton. VISE also fixes stale phone focus after story loads and reduces periodic input stalls.
- 🍺 **Beer** — Run Install.cmd and select Beer. Check the path if you have multiple copies. The installer locates bin/beer.exe behind the launcher.
- 🔎 Added detection for Suspect Native and CoinTosser layouts. Updated the Vodka adapter and the Coroq/Kelvaroq hook package. Wine upgrades now recognize a 1.2.0 installation as older.
- Compatible newer VISE installations are preserved. They must still provide the expected game profile, loader and public GameUI interface. A future change to these interfaces may require an update.

## 💾 Before you update

Back up your story save, runner, LeonidaExchange.history and its cache together. **Older releases can reject portfolios with Take Profit above 95%.** To roll back, restore the matching backup. Close the game and launcher, then use one installation method per runner.

## 🏦 BuckMe pending after Take Profit

- 🔎 Pending credits are checked more frequently. Confirmed receipts are saved immediately.
- 📱 If a second transaction changed the total, wait 30 seconds in gameplay and press F6 in My Portfolio. Compare your current balance with the expected balance and verify the original debit or credit independently.
- 🔐 Only if it settled, wait two seconds and press F7 to clear the reservation. No money moves. A changed balance cancels the confirmation. Press Esc or wait 20 seconds to cancel. If unsure, leave it pending and keep your save and vise.log for support.

## 🧪 Verification

Beer 0.15.6 was tested in game on Windows before the final BuckMe change. Receipt recovery was tested offline. Automated checks covered phone transitions, keyboard and controller input, extended orders, save migration, all 14 languages, installer upgrades and rollback. The original LMB and Darner reports still need confirmation on the affected setups. Wine/Proton and newly detected layouts remain experimental.

## 📦 Downloads

| Package | Use |
| --- | --- |
| [Windows setup](https://github.com/Geovannisz/leonida-exchange/releases/download/v1.4.2/Leonida-Setup.cmd) | Download and verify the latest stable Windows build |
| [Full Windows ZIP](https://github.com/Geovannisz/leonida-exchange/releases/download/v1.4.2/Leonida-Exchange-1.4.2-win64.zip) | Extract everything and run Install.cmd |
| [Manual ZIP](https://github.com/Geovannisz/leonida-exchange/releases/download/v1.4.2/Leonida-Exchange-1.4.2-manual.zip) | Existing compatible VISE installation |
| [Wine/Proton archive](https://github.com/Geovannisz/leonida-exchange/releases/download/v1.4.2/Leonida-Exchange-1.4.2-linux-wine.tar.gz) | Extract and run sh Install.sh |

Thanks to MrHuangJser for the phone and Take Profit findings in [#16](https://github.com/Geovannisz/leonida-exchange/pull/16). The additional language assets and external banking integration remain under review.

---

# 📈 Leonida Exchange 1.4.1 — Market Expansion

A delivery van goes missing. A retailer feels the supply squeeze. Open the follow-up story to see which companies took a hit, then check your exposure in Wallet.

## 🏙️ 36 new listings, 143 instruments

- Explore 36 new listings, including Boxtrax, Kirkwood Distribution, Marbles and Y Hotel. Existing holdings keep their original order.
- Spot companies faster with 129 HD badges, revised colors and sharper notification portraits.
- Sahara Mirage now trades under Logistics. BuckMe moves to Banking, Crowex and Cellerica to Consumer, Marbles and Allied Crystal to Food, and Game Horde and Ferruccio Tucci to Retail.

## 🚚 From the street to the market

- Observed thefts and losses involving Shifter, Boxville and Packer vehicles can put pressure on SHR, GP, BOX and KWD. The simulation models shared delivery capacity. It cannot identify the operator from the paintwork.
- Supplier contracts connect the new listings to demand. Freight, weather, airport, port and industrial disruptions can trigger follow-up reports on affected companies.
- A vehicle shop visit can refresh observations without moving prices by itself.

## 📰 Phone and portfolio fixes

- Fixed the first article closing the app when the runtime lacked a text library. Tested first-open layouts in all 14 languages.
- Improved controller confirmation during phone grid refreshes, restored tiled uploads on Darner and fixed screen handoff on exit. The first intro lasts one second, then a quarter second on manual reopens.
- Whole shares now display as **28** instead of **28.0000**. Fractional shares still show up to four decimal places.
- Reduced temporary save allocations. If space runs short, the checkpoint trims chart history and older headlines before sacrificing any financial data. Offline stress tests covered 1,000 simulated days with all 143 instruments and a separate 12,000-action trading run.

## 🎮 VISE 1.2.0

- Windows and Wine/Proton packages include **VISE 1.2.0** for all supported runners. Updated the standalone and VI Apps plugins for ABI 1.11, the Vodka 0.8.0 adapter and the Coroq/Kelvaroq hook.
- Setup shows installed and bundled versions separately. Updated detection covers launcher-managed installs. Detection alone does not establish in-game compatibility.
- The phone distinguishes an offline story save service from damaged data. If Tequila Native reports this warning, try the standard renderer with the same campaign. See [VISE #508](https://github.com/letilav0/VISE/issues/508). Thanks to Glooms2828 for testing Tequila Standard.

## 📦 Install or update

**Back up your campaign, runner, LeonidaExchange.history and its cache together.** Close the game and launcher. The existing 1.4.0 story key and settings carry forward. Older versions cannot read expanded portfolios. Restore the matching backup if you roll back.

- 🪟 Windows — run [Leonida-Setup.cmd](https://github.com/Geovannisz/leonida-exchange/releases/download/v1.4.1/Leonida-Setup.cmd) or extract the [full Windows ZIP](https://github.com/Geovannisz/leonida-exchange/releases/download/v1.4.1/Leonida-Exchange-1.4.1-win64.zip) and run Install.cmd.
- 🐧 Linux — [experimental Wine/Proton ZIP](https://github.com/Geovannisz/leonida-exchange/releases/download/v1.4.1/Leonida-Exchange-1.4.1-linux-experimental.zip) or Leonida-Setup.sh. Native Linux ELF runners lack the required Windows GameUI plugin.
- Coroq and Kelvaroq — register VISE-Hook/vise_kelvaroq_hook.dll under Mods → Script hooks.

[Controls and orders](https://github.com/Geovannisz/leonida-exchange/blob/v1.4.1/docs/Trading-Desk.md) · [Installation guide](https://github.com/Geovannisz/leonida-exchange/blob/v1.4.1/README.md)

# 📈 Leonida Exchange 1.4.0 — Trading Desk

A headline lands. Open it from the notification, inspect the price move, plan your entry and see how the trade changed your portfolio. Trading Desk connects those steps on the phone.

🧭 **Market → Chart → Desk → Wallet → News** · Quick Buy and Sell stay on Chart. Open a holding in Wallet and Back takes you home to that holding.

## 📰 From the headline to the price

- 🔔 Follow a news alert through the one-second opening screen straight into its article. Switch between the chart and sector links just below the headline. Return to the same reading position.
- 🗞️ Read expanded stories in all 14 languages. Alternate versions, local place names when available and links between related events give follow-ups context. An article can distinguish the immediate reaction from later trading. Other events can affect the same price.
- 📉 Compare the featured company, its price before and after the event and its peers. The reader groups quotes and timestamps, clips partially visible graphics at the panel edge and scrolls smoothly with the D-pad or mouse wheel. Language-aware wrapping includes Brazilian Portuguese hyphenation.

## 🪪 Your investor profile

- 📊 Profile replaces the old Return page. The style summary reflects your mix of event trading, income, focused holdings and diversified positions. A new account builds its profile as you trade.
- 📰 **Entries after news** measures timing within 30 in-game minutes. Timing alone cannot establish why you traded.
- 🧩 **Sector diversification** shows how much is invested outside your largest sector. **Dividends in gains** shows the contribution of income. Each bar has five localized descriptions in 20-point bands. Read these alongside your results and sample size.

## 📱 Phone and controls

- 🏝️ [#11 · Dynamic Island](https://github.com/Geovannisz/leonida-exchange/issues/11) — press **F9** inside the app for 40 logical pixels of clearance under the Real Florida Overhaul island. Press again to restore the standard layout. Starts off each session.
- 🎮 Revised tile registration, opening and closing, dialer masking, navigation and input handling. The opening image is prepared while the tile has focus. X/Square stays free for reminders. Reach Favorites from Market, use the stick to switch Desk sections and click the right stick for Wallet performance.
- 🧠 Rapid purchases could close the phone after BuckMe confirmed a debit. The default script budget rises from 22 to 32 MiB with earlier garbage collection under pressure. No extra purchase is submitted by this change.

## 🔌 New Windows runner support

- 🛠️ [#12 · VISE 1.1.0](https://github.com/Geovannisz/leonida-exchange/issues/12) — the new plugin supports the public GameUI v1 phone, image and save interfaces. Confirmed startup on Darner. The reported LMB mod combination still needs confirmation. Update the ASI and scripts together. Look for `[LX] public GameUI v1` in `vise.log`.
- 🔎 Tequila uses the launcher configuration or adjacent tequila.exe. Anachronic targets bin/larp.exe or bin/hustler.exe. LMB 0.9.1 prefers the native runner. Darner checks recent logs and resolves native/darner.exe without moving folders.
- 🧰 Coroq and Kelvaroq install into VISE-Hook. Register vise_kelvaroq_hook.dll in **Mods → Script hooks**. These six Windows routes use VISE 1.1.0. Classic routes retain 0.9.10. Detection was tested with simulated layouts for the five additional runners.
- 🐧 Linux distribution now focuses on Wine and Proton. Direct PengVIn support has ended.

## 💼 My Portfolio

- Find your holdings independently of Favorites. Inspect average cost, current value, open and realized results, dividends, allocation and available funds.
- Sort the list, check sector weight and open a company straight from your holdings. Track invested equity while keeping margin, reserves and outstanding payments separate.
- Thank you **@dividendlover93** for requesting a dedicated portfolio and for inspiring Living Dividends.

## 🎯 Plan an entry

- Trade, Positions, Pending, History and Performance replace the old Order form. Switch sections with Q/E or the right stick. Follow the prompts for finer adjustments and confirmation.
- Move a stop and watch the mini chart update. Labeled levels show entry, market price, targets, triggers, trailing protection and estimated liquidation. Arrows flag levels outside the chart.
- Preview units, exposure, risk, potential gain and loss at 1×, 2×, 5× or 10×. A quote change can send a trade back for review.

## ⏱️ Leave instructions

- Choose Market, Limit, Stop, Stop Limit or One Cancels the Other. Set a 24-hour or seven-day deadline, or leave an instruction open until canceled. Armed stop limits survive a reload.
- Fund up to 52 daily or weekly purchases in advance. Pause, resume or cancel a plan in Pending. Spare cash returns through settlement.
- Orders follow observed market quotes, including during accelerated time. Stops can fill past their trigger. A limit can remain open after a gap.

## 🛡️ Manage a position

- Scale in, close a percentage or exit in full. Adjust margin independently of size where allowed. Update stops and targets, lock protection at entry or follow a favorable move with a trailing stop.
- Inspect time held, extremes and realized results. Linked exits follow the remaining position and clear on closure.
- Read current market sentiment, volatility, event exposure and dividend timing alongside the relevant headlines. Review forced exits and trade receipts even after a long time jump.

## 📊 Check your record

- Compare portfolio returns with LDX. Inspect win rate, average result and duration, streaks, drawdown, liquidation losses, leading companies and sectors, and long versus short results.
- Partial exits count toward realized results without inflating the closed trade count. New statistics start with tracked activity. Existing saves keep their investments.
- View the latest 96 events in History. Select an entry to see its receipt.

## 🔧 Installation and compatibility

- The Windows installer recognizes the Darner launcher and its native runner. This experimental route selects VISE 1.1.0 and uses public phone interfaces. The standard bundle keeps VISE 0.9.10 and the existing runner-specific checks.
- Wine and Proton remain experimental.
- The phone and installer support 14 languages. The desk includes keyboard, Xbox and PlayStation prompts.
- Transfers record their intent before the bank call. Uncertain outcomes suspend further settlement until reconciliation. The new save extension protects updated accounts from older readers.

**Before upgrading**, back up your runner, story saves, history and cache together. An older plugin needs its matching pre-upgrade save. Use the full Windows ZIP for offline installation. Confirm the new load entry in vise.log before trading.

---

# 🧭 Leonida Exchange 1.3.4 — Wayfinder

**Which runner actually starts your game?** Wayfinder helps you find it, check what loaded and get support when Market is missing. Your trading rules, portfolio format and market balance stay the same.

## 📍 Choose the right runner

- The Windows installer checks launcher settings, active executables, installed copies and known libraries. It recognizes more Americas Launcher layouts, including Jaxe and ReVictory, and checks selected Bogdy versions.
- Drop a folder or executable onto Install.cmd. Large executable sections are sampled where runtime strings can occur. Renamed tools, build intermediates and small launcher wrappers are filtered out.
- Multiple results stay visible for your selection. Experimental detection still needs a working VISE phone interface.

## 🔌 VISE 0.9.10

- The standalone plugin uses the 0.9.10 SDK. Exact 0.9.9 and 0.9.10 Windows cores enable the private HUD, phone prompts and grid repair. Other compatible builds retain public GameUI v1.
- The optional adapter checks the specific Vodka 0.8.0 executable and recognized XInput proxies. Leave it to the installer.
- Updated component inventories cover earlier releases and independent bundles. Reinstalling recognizes its own runtime, so missing files can be repaired without replacing custom settings. The installer preserves compatible newer runtimes.

## 🩺 Diagnose a missing app

- Diagnose.cmd checks files and the latest VISE session separately. It flags old logs, loader chains, missing phone registration, duplicate scripts and common startup errors. A first launch can still be pending after a successful installation.
- Save a filtered report locally. The **Get support · Fluxer** button opens the [mod forum](https://fluxer.com/channels/1574511353316511744/1582249230783741953). You decide what to share.
- A Windows process snapshot replaces the recovery helper’s timed external process query. Keep the game and launcher closed for save repair.

## 📦 Pick your package

- **Windows** includes offline setup, repair, diagnostics and removal. Use the full ZIP for updates from earlier versions.
- **🎮 Built-in launcher options.** Use Americas Launcher or Jaxe to manage the mod directly. Manual Windows instructions now use the same Windows ZIP.
- **🐧 Experimental Linux needs more testers.** Wine/Proton includes SteamOS discovery, verification, rollback and ZIP recovery.
- **🌐 Linux updates.** The SHA-256 verified updater and offline menu share a dynamic port catalog, status labels and 14 languages. The viewer supports those languages too. Technical diagnostics may appear in English.

## 📜 Community License

Free official redistribution and launcher integration are welcome with credit and a link. Earlier releases through 1.3.3 and previously MIT-licensed material retain their original terms. See LICENSE, [the legacy MIT notice](docs/licenses/MIT-Legacy.txt) and the third-party notices.

---

# 🛟 Leonida Exchange 1.3.3 — Lifeline

**Market missing from your phone after installing another mod? Seeing Story Save Unavailable before your first trade?** Lifeline fixes two ways those problems can happen and brings save repair into the installer. Your trading rules, economy and portfolio format stay the same.

## 📲 Getting Market back on the phone

- **VISE 0.9.8 is included.** The standalone plugin now uses the updated phone layout. Private phone controls and grid repair run only on the verified Windows core. Compatible public GameUI runtimes keep their standard prompts.
- A registration received while the home screen is closed can be pending. Leonida keeps its ID and retries by name when you open the phone. A lost registration gets a fresh ID after a short delay. A temporary outage keeps the existing one.
- On the verified core, Leonida can restore a missing tile in an empty, previously allocated single slot. It leaves occupied slots and multipage layouts alone. A missing icon now produces a repair hint in vise.log.
- **Income and Dividends** now show ← → to switch views and ↑ ↓ to scroll, alongside the reinvestment or payout control on keyboard and controller.

## 🔌 Playing alongside other mods

- A ViceHook installation can replace the XInput loader that starts VISE. In that case the entire app disappears before Leonida can log anything. Install.cmd now recognizes the tested ViceHook loader, backs it up and keeps it working as xinput1_4_orig.dll behind the VISE proxy.
- A conflicting existing chain or an unknown replacement loader stops the repair. Keep those files and review the reported path. Other ViceHook builds may need a separate setup.
- **Do not copy LeonidaViseVodka.dll into mods by hand.** The adapter checks the exact Vodka 0.8.0 executable and supported official proxies. Setup archives recognized misplaced copies and protects unknown files.
- Repair supports the official 0.9.8 bundle and upgrades from 0.9.7. Compatible newer runtimes are preserved.

## 💾 Story save repair, even before your first trade

- **Run Install.cmd again even if you are up to date.** It checks eligible Vodka slots after installation or repair. A portable runner takes priority over AppData. Ambiguous profiles, unfinished writes and changed saves are skipped.
- An older LX5 portfolio can run out of shared VISE entries before the game can convert it. The offline repair can compact a complete portfolio into LX6 and retain matching chart history externally. One regression case went from 16 pages to 11 with all 3 positions, 55 records and 10,700 candles preserved.
- A different LX5 failure left the final chart page short on an account that had never traded. Recovery can now keep the verified account section and omit damaged charts in this narrowly defined case. It refuses this shortcut if trades or balances are present.
- Automatic repair checks the latest eligible version of each slot even when older versions remain. Background recovery follows the same profile selection. Manual recovery gives clearer reasons for skipped saves and distinguishes an empty search from a failed scan.
- **Originals stay backed up.** Check Leonida-Recovery in your Windows user folder for backups, repaired copies and logs. Verify your campaign and holdings before removing backups. Missing financial data or unreadable pages may still require an earlier complete save. Never delete numbered save files.

## 🧹 Uninstall and reinstall

- **Uninstall.cmd** lists recognized installations and checks ownership before removal. Leftover history alone does not qualify. Modified files, other mods, VISE, backups and campaign saves stay in place.
- Keep external market history by default or explicitly remove shared charts and cache for that runner. Removing the app does not erase portfolio data embedded in a story save.
- Installation and removal are available in all 14 supported languages.

## 🚀 Updating from 1.3.2 or earlier

Back up your runner, saves and external market history. Close the game and launcher. Extract the entire Windows ZIP and run **Install.cmd** against the executable you play. Keep the recovery option enabled for a save check. Open your usual campaign and verify Market before trading.

For a missing icon, check that vise.log was updated during this launch and look for **[LX] 1.3.3 loaded**. An old log can mean VISE never started.

🖥️ Windows x64 · Profile 1.0.2.1 · VISE 0.9.8 included in the full Windows package

# Leonida Exchange 1.3.2 · Safety Net

**A blocked upgrade or an oversized save should never cost you a portfolio.** Safety Net focuses on getting back into Market with your holdings, payments and history intact. Gameplay and controls carry over from After Hours.

## Updating from an older release

Close the game and launcher. Back up your story saves, runner and both Leonida history locations. Run Setup or extract the full ZIP and launch `Install.cmd`. Choose the executable you actually play. Reopen your usual save and check your holdings before trading.

[Leonida Setup](https://github.com/Geovannisz/leonida-exchange/releases/download/v1.3.2/Leonida-Setup.cmd) · [Full Windows ZIP](https://github.com/Geovannisz/leonida-exchange/releases/download/v1.3.2/Leonida-Exchange-1.3.2-win64.zip) · [Recovery guide](https://github.com/Geovannisz/leonida-exchange#automatic-recovery)

The installer recognizes the VISE components shipped with every previous Windows release, including 0.5.2 and 0.6.0, plus independent official bundles such as 0.9.5. It stages replacements and checks their hashes. If installation stops halfway, run it again to restore the previous files before retrying. Keep unfamiliar loaders intact. Modified files require review.

## When a portfolio no longer fits

If the game repeatedly runs out of shared save entries while reading a portfolio, the recovery helper looks for a unique matching Vodka save. **Close the game and launcher to let recovery finish.** The helper checks the slot again, exports a compact LX6 copy and backs up the original before installing the next version. Check `Leonida-Recovery/automatic.log` in your Windows user folder before restarting.

- Ambiguous or changed saves stay untouched. Missing pages or damaged data may require an earlier backup.
- For manual recovery, run `Recover.cmd` from the extracted ZIP. Choose by date. The action shown beside the save runs immediately. A ZIP-only entry leaves the game unchanged.
- Vodka can prune earlier versions when loading. Keep the external backup. To disable automatic recovery, create `disable-auto-recovery.txt` in the installed `LeonidaExchange` folder.

## What we checked

We tested direct upgrades from all 14 previous Windows releases in isolated installations, including repeat installs, loader conflicts and interrupted writes. A recovered portfolio went from 16 pages to 11 while retaining 10,700 candles with its matching cache. It stayed within 12 pages across 300 simulated days. Automatic insertion was tested in a temporary profile. These checks do not establish compatibility with every custom runner or mod combination.

Windows x64 · Game profile 1.0.2.1 · VISE 0.9.7 included

## Additional fixes

- Story loading distinguishes missing, unread, malformed and stale pages. It protects previously seen roots, retries late reads and registers pages in order. Failed writes restore earlier pages where supported. The VISE API cannot make multi-page updates atomic.
- Fixed provisional cash left by an interrupted order and compensation that could include unrelated balance changes. Pending credits remain protected against resubmission. Dividend validation rejects overlapping income allocations.
- Applied the existing reserve check to sector funds depleted by accelerated calendar jumps. The digital basket still tracks its constituents.
- Restricted the production plugin to its two VISE entry points. History access skips linked cache entries and linked history files. Phone artwork, controls and translations carry forward from After Hours.

# 🌆 Leonida Exchange 1.3.1 · After Hours

**Your portfolio goes wherever your story goes.** This update gives long campaigns more room to save, keeps market alerts timely and makes opening and closing the exchange more reliable.

## 💾 More room for long campaigns

A busy portfolio and detailed chart history could fill the space shared by VISE plugins. That could leave you looking at **Story save unavailable** when you wanted to sell.

- Your holdings, pending dividends, account records and recent headlines stay in the **LX6 story save**. Existing portfolios load automatically.
- The writer now aims for 12 of the 16 shared pages and can use fewer when space is tight. It reduces stored chart detail first. If essential records still cannot fit, the exchange refuses the order.
- An optional folder named `LeonidaExchange.history.cache` keeps up to 128 rotating chart snapshots. A snapshot has to match the loaded save before the app uses it. Loading an earlier save cannot pull a newer portfolio from the cache.
- Keep `LeonidaExchange.history` when moving to another runner. If the cache is missing or damaged, the app can still read your portfolio. Some older candles may have less detail if the history file is also missing.

## 📱 A new opening and a cleaner exit

The first second belongs to the Leonida skyline. While the sun sets over the waterfront, the app prepares Market and requests company logos. Confirm is ignored during the opening so the same press cannot select a stock. Back still works.

The exchange now retries a rejected phone release, checks for a leftover overlay when the phone reopens and gives control back if rendering stalls or a required interface disappears. **F10** is the emergency exit while the plugin is running.

## 🚘 News while you drive

A restriction on opening the phone could also silence market reports. Fresh alerts can now reach the HUD on foot or in a vehicle, subject to your alert settings and gameplay restrictions. Overlapping market stories share a HUD slot, with urgent financial alerts taking priority. Check **News** for the individual reports.

Opening the phone clears pending market alerts. Stories from phone use, sleep or restricted scenes stay off the HUD when you return. The market keeps moving in the background.

## 🛠️ A smarter installer

The new runner picker shows the executable path, detected VISE version and installed exchange version. Existing installations are easier to spot. Manual selection, folder search, keyboard navigation and all 14 installer languages remain available.

**Windows x64 · game profile 1.0.2.1.** The full ZIP includes VISE 0.9.7. For recognized newer bundles, the installer preserves the existing runtime. The plugin checks the host ABI and required GameUI functions at startup. Compatible newer cores use stock phone prompts and grid refresh. The custom phone integration stays exclusive to the verified 0.9.7 core. Future releases and changed XInput loaders may still require an update.

## 📥 Updating from 1.3.0 or earlier

1. Close the game. Back up your story saves, `LeonidaExchange.history` and current runner files together.
2. Run [Leonida Setup](https://github.com/Geovannisz/leonida-exchange/releases/download/v1.3.1/Leonida-Setup.cmd) or extract the [full Windows ZIP](https://github.com/Geovannisz/leonida-exchange/releases/download/v1.3.1/Leonida-Exchange-1.3.1-win64.zip) and run `Install.cmd`. Use the **full update** so the plugin and scripts match.
3. Choose the executable you actually launch. If migration is blocked, keep the existing loader intact and use a separate compatible runner folder.
4. Load your usual story save, open Market and check your holdings before trading. To roll back, restore the matching backup set.

## 🧪 What we tested

A 300-day accelerated simulation using a copy of an existing portfolio peaked at **49,117 bytes** in the story save. Each day included a reload, a missing-cache check and a sale on a separate copy. We also tested keyboard and controller input, 12 installation layouts and simulated newer VISE manifests. These are offline checks. VISE 0.9.7 remains the tested release.

📖 [Controls and troubleshooting](https://github.com/Geovannisz/leonida-exchange#readme) · 🌴 [Living Dividends](https://github.com/Geovannisz/leonida-exchange/releases/tag/v1.3.0) · 💡 [The original dividend discussion](https://github.com/Geovannisz/leonida-exchange/issues/3)

# 🌴 Leonida Exchange 1.3.0 · Living Dividends

**What happens if you never press Sell?** Your shares can now earn income, buy more shares and keep working while you sleep. Trading still works. Holding a business through good days and bad news now gives you something else to watch.

💡 This update grew out of [issue #3](https://github.com/Geovannisz/leonida-exchange/issues/3). Thank you, [@dividendlover93](https://github.com/dividendlover93), for explaining how you evaluate income stocks, why yield moves with price and what would make a buy-and-hold portfolio worth building. Those ideas shaped the entire release.

## 📱 Your first payment

1. Open **Market** and press **I / click RS / R3**. The calendar lists eligible symbols alphabetically. Select one to check its next cutoff and payment time. Use **Left / Right** to switch to the statement.
2. Buy a cash long before the cutoff. For a 09:00 cutoff, buying at 08:55 qualifies. Buying after 09:00 starts you on the next cycle. There is no minimum holding period or hourly proration.
3. Hold through the cutoff. You can then sell and keep the payment you earned. Sell earlier and the units you sold no longer qualify. There is no scheduled trading lock.
4. Check the statement 30 minutes later. **BuckMe** is the default destination. Press **F / Y / Triangle** on either dividend page to switch future payments to reinvestment. The screen shows the current destination and the button names the next action.

**Example** · 100 shares paying $0.50 earn $50 gross. The exchange withholds $5 and you receive $45 net. With reinvestment on and a payment price of $14, you get three more shares and $3 goes to BuckMe. The purchase uses the quote at payment, not the quote at cutoff.

## 📊 How income and prices interact

- **88 dividend-paying stocks and 11 indices** have payout policies. Six other companies retain their earnings. The two crypto assets pay nothing. Banking, fuel and consumer businesses can pay very different amounts. Conditions can raise, cut, suspend or restore a distribution.
- **One daily decision per issuer.** The six cutoff times are 09:00, 10:30, 12:00, 14:00, 16:00 and 18:00. Estimates become declarations an hour before cutoff. The calendar shows the amount per share and yield for that cycle.
- **Yield changes with price.** A $1 payment on a $50 share yields 2%. At $40 the same payment yields 2.5%. A higher yield can reflect a falling price. Check the company report before chasing it.
- **Ex-dividend pricing.** The quote falls by the distribution at cutoff. Owning a share just before cutoff does not create free profit. Charts mark the event. Alerts and protective thresholds account for the adjustment. Shorts and leveraged positions receive no income and the mechanical drop is excluded from their result.
- **Eligibility.** Unleveraged 1× longs qualify, including protected positions. Reinvestment opens or adds to an ordinary, unprotected cash holding in that symbol. If you have exited entirely, the price is too high or the purchase cannot fit, the available net amount goes to BuckMe. No automatic re-entry.
- **Tax and accounting.** A fictional 10% withholding applies to distributions at payment. Fractional tax cents carry forward. The statement separates confirmed claims, pending cash, net earnings, tax, reinvested income and the last 12 receipts. Total P&L counts income once. BuckMe settles whole dollars and the save retains the change.
- **Reports.** On a live chart press **F / Y / Triangle**, then use Up / Down to switch report pages. The same shortcut in **Order** opens the statement. Back returns you to where you came from.

## 🏢 Corporate actions

- **Special dividends** can accompany the regular payment for a healthy company on its staggered 11-day review. The extra is capped at the smaller of 0.9% of the quote and half the ordinary distribution. It does not become the next regular payment.
- **Buybacks** can retire 1% of remaining shares on a qualifying 13-day review, up to ten times. A profitable issuer trading below its reference can qualify. The model passes part of the effect into price and future per-share payouts. Your own share count stays unchanged.
- **2-for-1 splits** can occur once per qualifying company at or above 170% of its base price. Ten shares at $200 become twenty at $100. Cost basis, candles, alerts and contract adjustments follow the split. It waits when contract prices cannot be halved exactly.
- **Index distributions** use independent baseline rates of 0.65%–1.55% per cycle before adjustments. LDX also considers its constituents. The exchange adjusts its basket tracking so a constituent’s ex-date does not cause a second mechanical drop.
- **Longer campaigns** use rising valuation references for companies and sector indices. Mature issuers retain more earnings over time to moderate compounding. Prices can still fall, payments can stop and reinvestment increases exposure. These are simulation settings, never guaranteed returns.

## 🎮 Trading, sleep and the HUD

- The live chart now buys and sells **whole units**. Tap Up / Down for one unit or hold to accelerate. Buy respects spendable funds. Sell defaults to your full available position immediately, remembers a smaller manual selection per symbol and resets after exit or reload. Advanced orders retain margin controls. Unprotected 1× lots sell in order. Old quick-position fractions convert to cash at the saved quote.
- **Sleep and time skips** process elapsed minutes in order, including prices, candles, news, declarations, payments, stops and alerts. Wait for catch-up before trading. Buybacks and ex-dates stay chronological. Rewinding the clock does not repay a distribution. Loading an earlier save restores that timeline.
- **News and alerts** add corporate stories, pink and turquoise highlights, company badges and localized reports across 14 languages. In News, **F / Y / Triangle** changes alert level. Opening any phone screen clears outstanding notices. Only new events after closing can notify you. The news archive and account records remain available.
- **In vehicles**, passive alerts work independently of permission to open the phone. Leaving a vehicle clears pending tips so old headlines do not flood the HUD. Missions and cutscenes still take priority.
- Eligible notices use the **VISE 0.9.7 native phone feed and notification sound**, with card and toast fallbacks. A confirmed BuckMe movement shows a signed whole-dollar amount on the right for three seconds. Credits use white with a purple badge. Debits use red. The amount uses one reusable texture and no second payment sound.
- Rejected orders show a red explanation and play a short cue. Right-stick drift no longer steals confirmation in the action bar. The Market page and log identify the installed version.

## 🛠️ Settlement, saves and upgrading from 1.2.5

- Sales and distributions handle an empty BuckMe account and limited capacity. Unpaid proceeds remain pending. When a native credit is required, the exchange saves a reservation first and waits for confirmation without resending it. Check the statement before repeating an order.
- Purchases retain verified synchronous debits. Removed redundant balance scans after trades. Slow settlements and migration counts are logged. Incomplete portfolio reads retry before trading is enabled.
- **LX6** imports previous saves through LX5 and stores claims, tax, payout preference, company state and a compact ledger. When space is tight, embedded candle history is reduced first. Keep the matching story save and `LeonidaExchange.history` together. Older versions cannot read LX6.
- The standalone plugin and VODKA adapter were rebuilt for **VISE 0.9.7 · Windows x64 · profile 1.0.2.1**. Verified standalone 0.8.0, 0.9.0, 0.9.1 and 0.9.5 installations can upgrade in place. A missing 0.9.5 manifest can be recovered when the required components match. Unknown loaders, altered profiles and conflicting plugins can block migration. The installer preserves settings and backs up changed files.

## 📦 Install or update

1. Close the game. Back up your story saves and `LeonidaExchange.history` together.
2. Run **Leonida-Setup.cmd** or extract the entire **Leonida-Exchange-1.3.0-win64.zip** and run **Install.cmd**. Pick your runner executable. The full ZIP includes VISE. Use the full installer when upgrading the runtime.
3. If migration is blocked, keep the reported DLL intact. Use a separate clean runner or [open an issue](https://github.com/Geovannisz/leonida-exchange/issues) with the runner version, VISE version and the exact error. Never overwrite an unknown loader to force installation.
4. Check **Market** for 1.3.0. Let the portfolio finish loading and verify holdings before your first trade. To roll back, restore the matching pre-upgrade save, history and runner files.

📖 [Full controls and compatibility guide](https://github.com/Geovannisz/leonida-exchange#readme) · 💬 [Dividend discussion](https://github.com/Geovannisz/leonida-exchange/issues/3)

# Leonida Exchange 1.2.5 - VISE 0.9.5

- Rebuilt the Windows plugin and VODKA adapter for the official VISE 0.9.5 Windows x64 bundle.
- Settle purchases and sales on the same BuckMe stack without the queued credit slot check. Verify the resulting balance before recording an order.
- Upgrade verified Leonida 0.8.0, 0.9.0 and 0.9.1 runtimes with backups. Preserve existing settings, portfolio history and the 14-language installer.
- Recognize 14 additional runner families from VISE 0.9.5 and follow the active phone grid when recovering a relocated tile.
- Verify trades against the spendable stack, avoiding duplicate payouts when the HUD balance lags.
- Release phone input when the home screen closes and bound recovery retries.
- Request a native money HUD refresh once after each saved trade that changes the bank balance.
- Delay local player incident headlines and repricing by 2–5 game minutes. Most of the response arrives in the first half of the candles.
- Spread the leading rival’s gain across 4–10 uneven candles, with a Gaussian response averaging two thirds of the percentage loss and a 0.1% chance of exceeding it before rounding.
- Independent outlet losses give local brands a smaller demand lift. Active effects resume from the saved candle.
- The story save format remains LX5.

# Leonida Exchange 1.2.4 · Windows installer

- Choose from 14 languages, with Windows language detection.
- Search local libraries with custom folder names. Scan a specific folder for a deeper search.
- Show the VISE version and location before installation. Retry with a different runner after a conflict.
- Upgrade verified VISE 0.8.0 mouse/keyboard and virtual filesystem plugins when already present.
- Verify backups before updating. Report the exact files if recovery fails.

The game plugin and scripts are unchanged from 1.2.3. The in-game log still reports 1.2.3.

# Leonida Exchange 1.2.3 · Market Signals

A fuel truck goes down. A distributor loses capacity. A rival starts picking up customers. **Market Signals** lets you follow that sequence from the first notification to the exact candle where each story broke. A rival can gain business while its stock still falls in a weak market. The marker tells you what happened, and the candle tells you how the price moved.

### Follow a story through the chart

- Select a company headline in **News** to open its chart. If the story is outside the current window, the app brings the relevant interval into view. Return to live prices or go back to the story you selected.
- Green and red arrows indicate positive and negative events. Blue marks neutral reports, amber flags conflicting signals, and a white outline identifies the selected story. A short underline means several reports share the candle.
- Markers follow the hourly, daily and weekly views. They use the latest 24 retained headlines, so older price history can extend beyond the news coverage. Archived stories do not create new signals.
- Simultaneous reports now keep the same game minute. A late-night incident and its immediate price reaction no longer drift across midnight just to keep the feed in order.

### Decide how much news reaches you

In **News**, press **F**, **Y** or **Triangle** to cycle through four settings for the current story save.

- **Essential** is the default for new saves. It prioritizes price triggers, liquidations, protective orders, tracked assets and significant events. Direct losses caused by your actions can now surface below the old 10.5% threshold.
- **Expanded** adds broader market, economy and supply-chain updates with a separate cooldown for lower-priority stories.
- **All** queues individual headlines, including smaller incidents and manual sales. The queue holds up to 24 reports and spaces deliveries at least 5.5 seconds apart.
- **Off** clears pending notices. Trading, order processing and the in-app news feed continue.

Close the phone to receive cards during normal play. Missions, cutscenes and phone restrictions can delay delivery. News already displayed in the app drops out of the HUD queue. Unseen stories stay eligible, and price and position alerts retain their own priority. A later event involving the same company can still reach you.

### Know who is affected

- Native GameUI cards replace the icon-only banner. The message itself identifies the company, sector or whole market, including a signed move when reported. Linked stories name both sides when known. If the game refuses a card, the app retries with a text toast.
- Reworked 98 symbols with more legible silhouettes, sector pictograms and consistent spacing. Circular company portraits use a colored rim to distinguish the direction of the report. Native artwork remains available where supported.
- Context and percentages follow all 14 supported languages. Thanks to [FranciscoGP92](https://github.com/Geovannisz/leonida-exchange/issues/4) for following up on controller behavior and missing notifications.

### Phone, controllers and installation

- Rebuilt the standalone plugin for **VISE 0.9.0**. The app rechecks the home grid when it moves in memory, restores the link to its tile and recognizes Shift when the tile has focus.
- Controller recovery combines input signals, guards against accidental shoulder-button presses and waits for release before accepting a command.
- Setup checks launcher settings, versioned folders and registered installs. It highlights the selected Bogdy version and filters candidates by executable name, architecture and runner signatures. Manual selection remains available.
- The Windows installer includes a native loading adapter for the tested VODKA 0.8.0 executable only. It loads the verified VISE proxy when Windows supplies XInput instead. Leave native mods enabled on that build.

### Updating from 1.2.2

Close the game and back up your story saves and `LeonidaExchange.history` together. Run **Leonida-Setup.cmd** or extract the full Windows ZIP and run **Install.cmd**. The installer can upgrade a verified standalone VISE 0.8.0 installation. For a shared or customized runtime, use a separate runner folder with the official Windows VISE 0.9.0 files. Existing notification preferences are preserved. The account format remains LX5.

# Leonida Exchange 1.2.2 · Controller recovery

Thanks to [@FranciscoGP92](https://github.com/FranciscoGP92) for reporting a Bluetooth DualSense that stopped responding inside Leonida Exchange on VODKA via Americas Launcher and for following up with details in [issue #4](https://github.com/Geovannisz/leonida-exchange/issues/4).

### What changed

- Moving the mouse or pressing an unrelated Windows key no longer replaces controller prompts while a controller is connected. Using a phone keyboard shortcut still switches prompts.
- A new optional input path reads ten menu actions directly from the game. It waits for all buttons to be released before accepting input and treats overlapping signals for the same button as one press.
- The app logs the controller type and input backend on opening and records when recovery activates. No edits to bindings.ini are required.

### Controller recovery

If the game responds to your controller but Leonida Exchange only responds to the keyboard, open the app and hold **L1 + R1** (Xbox **LB + RB**) together for about a second. Release both buttons and let the other buttons go before navigating. Try the D-pad first, then open a chart and return. No trade is needed to test this.

- The fallback reads the game's menu actions when VISE misses the shoulder buttons. It needs both tab actions to be available in the game. If your usual controls work, keep using them.
- On PlayStation, use Cross to confirm, Circle to go back, Square for the secondary action and Triangle for the company report on Chart. The right stick is unavailable in this mode. Generic button labels can appear if the controller model is unknown.
- A phone navigation key on the keyboard or closing the app returns you to normal input. Hold the shoulders again to reactivate recovery.
- If the shortcut does nothing, check `vise.log` for `[LX] opened from native phone tile` and `[LX] game menu controls enabled by shoulder chord`. Include the runner version, USB or Bluetooth connection and those lines in a report. Remove personal paths first.

### Compatibility and testing

Keep VISE 0.8.0. Close the game and back up your story saves and LeonidaExchange.history before updating. The Windows ZIP includes the runtime. The Vice Mods VI plugin requires it separately. The LX5 save format and trading rules are unchanged.

Tested with simulated inputs, including overlapping confirmation signals and keyboard handoff. The original Bluetooth setup still needs player confirmation. Feedback on [issue #4](https://github.com/Geovannisz/leonida-exchange/issues/4) is welcome.

# Leonida Exchange 1.2.1 · Phone and trading performance

A small performance update for Living Economy. Thanks to the players who reported pauses when opening the app and trading.

- Opening Leonida Exchange now reads the live BuckMe balance without requesting a full HUD resync.
- Buying, selling, automatic settlements and refunds no longer request a second display refresh after VISE processes a payment. This removes a redundant script-memory search on the game thread.
- Trades still check the live balance, verify settlement and commit the portfolio before reporting success. A failed save still triggers rollback. The LX5 save format, prices and trading rules are unchanged.

**Updating from 1.2.0** — Close the game, back up your story saves and LeonidaExchange.history, then run Install.cmd from the extracted Windows ZIP. Keep VISE 0.8.0. If you use an older runtime, follow the [upgrade guide](https://github.com/Geovannisz/leonida-exchange#installation) and use a clean runner folder.

# Leonida Exchange 1.2.0 · Living Economy

[Previous release 1.1.1](https://github.com/Geovannisz/leonida-exchange/releases/tag/v1.1.1) · [Player guide](README.md)

**Living Economy** brings the market out of the phone. Lose a fuel shipment and the distributor can run short, a rival can pick up customers and freight costs can rise. Open the company report to see who supplies whom and follow the recovery in News.

### Before you update

Use **VISE 0.8.0 for Windows x64**. The full ZIP includes it. Close the game and back up your story saves and `LeonidaExchange.history`. If your runner uses an older VISE or another loader, use a clean runner folder and copy your history alongside the new runner. The installer protects existing loaders. LX5 imports older accounts through LX4. Older versions cannot read LX5, so keep both backups together.

### A market that remembers

- Inventory, capacity, supplier exposure and regional disruptions persist across saves. Shortages can spread downstream and ease over time. Economic conditions change how individual stocks react.
- 72 reciprocal rival pairs can share displaced demand after 3–5 in-game minutes. Repeated sabotage has diminishing returns. A delivery van and a fuel shipment carry different risks.
- Open a report from Chart with **F, Y or Triangle**. Follow suppliers, competitors and operational changes across 240 event combinations. Reports keep these details off the trading controls.

### What moves prices

- Spending at identifiable checkouts can help businesses. Jewelry robberies take priority over generic shop reports. Suspected vehicle or cargo theft needs a recent interaction plus a cash gain or an increase in wanted level. These are inferred signals.
- Vehicle coverage grows from 208 to 244 models, including 45 service and freight classifications. Unidentified tankers affect the sector. Proximity to a station no longer decides ownership.
- Fires, sustained pursuits, severe weather and incidents near mapped facilities can affect local businesses. Four story signals establish a baseline on first load to avoid replaying earlier events.
- Optional HUD tips cover price alerts, automatic exits and selected news. Toggle them with F or Y in News. The game can defer tips while the phone is unavailable.

### Trading and controls

- Trade **LDX**, a weighted index tracking six companies. Its report shows each constituent's weight and return. The market now has 107 symbols across 16 sectors.
- Sell eligible holdings directly from Chart in 10% steps. Sales start at 100%. Large trades add volume and briefly change volatility without guaranteeing a price direction.
- A 1024 × 2048 phone canvas sharpens text and curves. Six logos use game textures when available. Compatible PlayStation controllers get matching prompts. Opening a report while driving blocks the exit action, and Back returns to the phone menu.
- All 14 languages include the new controls and reports. Vehicle checks now span multiple frames, closed-phone input work is reduced and unchanged chart data can be reused during trades.
- The standalone plugin uses official VISE interfaces for phone rendering and BuckMe. Install the scripts and plugin together.

# Leonida Exchange 1.1.1

[Changes since 1.1.0](https://github.com/Geovannisz/leonida-exchange/releases/tag/v1.1.0) · [Player guide](https://github.com/Geovannisz/leonida-exchange#readme)

**Updating** — Back up your story saves and LeonidaExchange.history, close the game and run Leonida-Setup.cmd against the same runner. You can keep your existing positions. Keep the backup if you might return to 1.1.0.

## Repeated purchases

- Fixed the 13th quick buy being refused even with sufficient BuckMe funds. Chart purchases now accumulate in one holding per ticker, allowing a quick holding in each of the 106 assets alongside 12 separate orders and 12 alerts.
- Buying at different prices adds the fractional units acquired at each price. The average entry is total cost divided by total units. The save retains fractional price precision and the original opening time. Corrected rounding at whole-cent boundaries.
- Every purchase still debits BuckMe and records a separate transaction in the rolling ledger. A failed payment or save restores the previous holding. The quick bar stays active between purchases.
- Existing lots and orders stay separate. A grouped position can be closed from Order. Sell all still closes all eligible unleveraged longs for the selected ticker, including earlier lots without a stop or target. Shorts, leveraged positions and protected orders remain separate.

## Smoother trading

- Removed a redundant search for the bank display on each trade. The plugin updates the combined BuckMe display after transaction verification and checkpointing. It reuses a cached field only after checking its location, object type and balances, with a fresh lookup when needed.
- Cached compressed history for completed candles. The open candle is still encoded on every save. The writer checks the time slot and frozen bars before reuse, including after a rollover, rewind or reload. Account checks, save checksums and rollback remain active.

## News and compatibility

- Added a 24-hour game clock below the News counter, visible even with an empty feed. Headlines retain their individual timestamps.
- Extended the LX4 portfolio records for grouped holdings and increased the portfolio text allowance within the same 64 KiB save budget. Reads previous LX1–LX4 saves. **1.1.0 cannot read a save with grouped quick holdings.** Restore a matching backup to downgrade.
- Updated the Windows plugin, scripts, installer and guide. VISE 0.6.0 and game profile 1.0.2.1 remain unchanged. Documented conditional support for Larp More Better, VIctory-Bogdy and GIMZZY based on simulated installer layouts. Gameplay on these ports remains unverified.

---

# Leonida Exchange 1.1.0

Changes since [1.0.3](https://github.com/Geovannisz/leonida-exchange/releases/tag/v1.0.3) · [Player guide](https://github.com/Geovannisz/leonida-exchange#readme)

**Before updating**, close the game and back up your story saves. Run **Leonida-Setup.cmd** against the same runner. Load your existing save, let BuckMe connect, check your positions and save the game. Keep your pre-update backup if you plan to go back to 1.0.3.

## One balance, four tabs

- The phone opens on **Market**, with all sectors visible. The bottom bar now runs **Market → Chart → Order → News**. Each tab has its own icon, active highlight and contextual controls. The dark layout uses compact cards, dividers, status messages and green/red price changes.
- Removed Wallet, deposits and withdrawals. The displayed balance comes from BuckMe. Quick buys and advanced orders debit the principal or margin immediately. Manual sales and automatic exits return the full remaining proceeds, including returned margin and profit or loss. There is no transfer fee.
- BuckMe settles whole dollars. The mod carries leftover cents forward, retries pending credits when the bank and save become available and returns old uninvested Wallet cash through the same mechanism. BuckMe can display secondary funds that the main account cannot spend.
- Trades check save availability and verify bank changes. Failed checkpoints trigger rollback. A bank reconciliation failure blocks further transfers to avoid repeating a debit or credit.
- **Order** now houses realized and unrealized results, open lots, individual closes and alert cancellation below the ticket. The ticket keeps direction, margin, leverage, stops, targets, market orders and price alerts. The scroll counter includes positions and alerts.

## Finding and comparing assets

- Added sector filters, a Favorites view and per-save stars. Market rows combine logo, ticker, localized name, price, return and sparkline. The period selector updates all visible rows together. Empty favorites cannot open a stale asset.
- All 106 symbols sort **A–Z by ticker** in the full list, each sector and Favorites. Chart left/right cycles through the full alphabetical list and wraps at either end. Catalog and ledger IDs stay in their original order.
- Selecting a Market row opens Chart. Back restores the source selection, period and filter. A chart opened from News returns to that story. News → sector → chart also unwinds one level at a time. Switching tabs manually clears that route.

## Charts and recorded history

- Rebuilt Chart around the price, percent change, company, sector, period, visible date/time range and Live state. Removed the separate open/high/low/close strip, cursor mode and redundant quick-bar Back action. Candles still encode all four prices.
- Expanded the plot and aligned the grid, candle bodies, wicks, volume bars, timestamps and moving averages. Gold marks SMA 8 and purple marks EMA 13. The right axis reserves space based on the widest price label. Volume and the indicative-history notice sit below the plot.
- Pan **three candles** per step with Alt + Left/Right or the right stick. Hold to repeat at a steady pace. A calendar month is the oldest boundary and live time is the newest. Confirm while browsing to return to Live before trading.
- Quick trading shows BuckMe, the selected buy amount and eligible sale value. Confirm to focus Buy or Sell all, then confirm the action. The bar stays focused for repeat orders. Sell all covers only this symbol's 1× longs without stops or targets.
- Added reproducible indicative history before the first recorded quote and across missing intervals. Short windows use irregular paths between known prices. Longer windows aggregate the underlying movement. Recorded bars take priority over estimates.
- Fixed flat 1H starts after loading, including gaps in older histories. Market previews and full charts now share the same time windows. Uniform candle spacing prevents short or incomplete histories from bunching against the right edge.
- Added a bounded chart cache and a local append-only history file. Save-specific references allow different playthroughs to branch from an earlier save. Calendar changes and rewinds no longer require treating later quotes as part of the earlier timeline.

## Market simulation

- Replaced repetitive wave-like movement with shared market and sector factors plus issuer-specific moves. Trends, volatility clusters, occasional jumps and stronger volatility after declines create different trading conditions.
- Activity varies at the open, midday, close and overnight. Recent highs and lows can trigger breakouts or reversals. Crypto responds to night activity, crime and wanted levels. Simulated volume varies with activity and the size of price moves.
- Rare positive and negative shocks can affect a company, a sector or the whole exchange. They coexist with world incidents, rival reactions and supply disruptions. Publishing the report does not apply a second price shock.

## News that leads to the market

- News keeps the latest 24 reports across saves and reloads. Cards show date, time, source or sector, headline and direction where applicable. New arrivals preserve the story being read. Archived story events use discovery time.
- Reports sharing a minute receive successive display times in causal order, such as incident → company loss → rival gain. Saved story state prevents replaying previously recorded events on load.
- Added **36 economic causes** across the three scopes, with positive and negative variants in all 14 languages. Reports match the direction of the observed move and use average returns for group reports. Expanded incident, robbery and competitor wording.
- Select a company report to open its chart, including the beneficiary in rival stories. A sector report opens all its members. A market-wide report clears filters. A destination hint identifies linked reports. Unlinked items stay in News.
- Saved reports retain structured data so they can be displayed in another supported language. Updated translations, labels and glyph coverage for the redesigned screens.

## Input and sound

- Hints now follow the last active input device. Keyboard and mouse activity selects PC prompts. Controller activity selects colored Xbox buttons and directional symbols. Updated detection handles focus changes and ignores idle stick noise.
- The right stick controls sectors in Market and history in Chart. A dead zone and recenter threshold separate taps from held input. Camera input is suppressed while the app is visible, including vehicle look controls. History leaves both driving triggers free.
- Added nine distinct local sound cues for tabs, selection, purchases, sales, Market rows, sector/filter changes, favorites, period changes and Chart symbols. Trade sounds follow successful confirmation. History scrolling and Back remain quiet.

## Save and installer changes

- LX4 reads LX1, LX2 and LX3. Existing symbols, balances, positions, alerts, results, trade records and available chart data retain their identities. New fields include favorites, news and history references. Earlier releases cannot read LX4.
- The checksummed story payload keeps up to 256 transactions within 16 pages of 4 KiB. Recent chart depth can shrink to protect account data. Extended history lives in `LeonidaExchange.history` beside the runner. Copy it with your saves when moving PCs. Missing history can be estimated but exact older bars cannot be recovered from estimates.
- Updated the standalone plugin, scripts, audio files and installer together. The Windows package retains stock VISE 0.6.0 and the 1.0.2.1 profile. Existing settings and unrelated loaders remain protected.
- Replaced the phone screenshots and expanded the guide with navigation, settlement, history, news, recovery and upgrade instructions.
