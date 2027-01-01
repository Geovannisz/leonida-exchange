# Trading Desk · 1.4.4

**🍺 Beer 0.15.6** · Open Install.cmd, select Beer and check the path to bin/beer.exe. If your portable copy is missing, use the folder picker. Suspect Native and CoinTosser detection is experimental.

**Darner update** · Run Install.cmd directly. It checks the latest Darner logs for the native runner and preselects a validated match. The native runner uses the official VISE 1.2.5 core.

**Dynamic Island** · Press F9 inside the app to move the header down 40 logical pixels and fit the remaining page below it. Press again to restore the standard layout. This session setting starts off. Inspired by [issue #11](https://github.com/Geovannisz/leonida-exchange/issues/11).


## Your first minute

Start in **Market**. Pick a symbol and open **Chart** for the familiar whole-unit Buy and Sell controls. Go one tab right from Desk to **Wallet** for My Portfolio. Favorites still make a separate watchlist. Open a holding to inspect its lots, income and chart. Use the sorting arrows to explore allocation, including sectors.

Go one tab right from Chart for **Desk**. The ticket follows the selected symbol. Move through Trade, Positions, Pending, History and Profile using these defaults.

| Action | Keyboard | Xbox | PlayStation |
| --- | --- | --- | --- |
| Main tabs | Page Up / Down | LB / RB | L1 / R1 |
| Desk sections | Q / E | Right stick left / right | Right stick left / right |
| Wallet performance | G | RS click | R3 |
| Move and change value | Up / down and left / right | D-pad | D-pad |
| Change step on the ticket | I | RS click | R3 |
| Income statement | F | Y | Triangle |
| Select, review, confirm | Enter | A | Cross |
| Back | R | B | Circle |

Follow the footer as focus changes. Review the price and cost before confirming. A changed quote can require another review. The ticket uses the same position calculations as the execution engine. Conditional entries show a scenario at the selected level. Actual exposure and units follow the execution quote. Choose how to read protection levels in price, dollars or percent. Adjustments use the underlying percentage steps.

## Reading the chart

The blue quote moves with the market. White marks entry, green the target, red the stop, pink the trailing stop and orange the estimated liquidation level. Trigger labels identify conditional orders. Arrows beside prices indicate levels beyond the visible range. The highlighted label follows the field being edited. Switch period for a different slice of history.

A $500 margin at 5× starts with $2,500 of exposure. A 2% adverse move costs about $50 before rounding. A stop set to 10% here means 10% of margin. A trailing distance of 2% follows the **quote**. Reward divided by estimated loss is available when both amounts permit it. The risk score rounds ten times current exposure divided by margin, adds ten without a stop or trail and caps at 100. A liquidation level within 5% of the quote also scores 100. This is a gauge of exposure. It cannot predict the next move.

## When orders fill

| Instruction | Rule |
| --- | --- |
| Market | Use the current confirmed quote. |
| Limit | Buy at or below the limit, sell at or above it. |
| Stop | Buy at or above the trigger, sell at or below it. A gap fills at the observed quote. |
| Stop Limit | A stop arms a limit. The armed state survives saving. A gap can leave the order waiting. |
| OCO | Pair a limit and a stop for the same side. One fill cancels its sibling. One entry reserve covers the pair. |
| Recurring | Fund 1–52 daily or weekly installments in advance. Each due date buys as many whole units as the budget covers. Unused cash returns through settlement. An unaffordable unit skips that installment. |

Long entries and short exits buy. Short entries and long exits sell. Choose good until canceled, 24 hours or seven in-game days where available. In Pending, select an order to inspect or cancel it. Pausing a plan keeps its reserve. Resuming starts a fresh interval. Cancellation releases unused funds. A plan needs the full budget when created and never requests a new bank debit in the background.

The simulation samples prices every two seconds of active market time. Accelerated catch-up processes three price steps per simulated minute in bounded batches and advances the calendar. Only observed quotes count. Candle extremes cannot prove a fill. There is no simulated order book. A stop can lose more than the displayed estimate. A limit can wait indefinitely.

During a sweep the engine checks open positions newest first, prioritizing forced liquidation over protective exits. It then processes pending orders in creation order, checking expiry before a fill, and evaluates alerts. A full exit removes linked instructions. Partial exits leave protection on the remaining position. Corporate adjustments move affected price levels with the instrument. Ordinary market moves, including buybacks, can still trigger a trade.

## Managing risk

- Select a position to change its stop, target or trail. A long trail follows new highs and a short trail follows new lows. Widening the distance cannot undo protection already reached. Switching it off resets it. Break Even moves protection to entry once the position is in profit. A gap can still produce a loss.
- Close a quarter, half, three quarters, all or a custom percentage. Quick holdings use whole units. Increasing a contract updates its average cost. Changing collateral holds the contract size constant. A withdrawal that would leave the position at liquidation is refused.
- Leveraged trades liquidate when the loss reaches 95% of margin. The existing death and arrest rules apply to 5× and 10× contracts. Review the exit reason and result in History.
- Eligible 1× longs earn dividends with 10% withholding. Selling before the cut reduces eligible units. Selling after the cut preserves the recorded entitlement. Check the calendar in Market with I, RS click or R3. Shorts and leveraged trades receive no payout for the mechanical price adjustment.
- The desk tracks up to 12 advanced positions, one quick holding per symbol, 24 pending instructions and 12 alerts. A pending entry still needs an available position slot.

## Measuring results

Wallet combines bank funds, position equity, reserves, unsettled proceeds and net outstanding claims. Available cash depends on the spendable account. Exposure describes the market value controlled by a trade. Adding that figure to equity would count borrowed exposure as wealth. The compact curve samples invested equity hourly and retains 48 points. Outside spending can move net worth independently.

While a news banner is on screen, press the phone control (D-pad Up or Up arrow) to open that article after the splash. Back returns to the feed. Balance changes and notification previews have no article. Opening an order ticket from a Wallet holding keeps its selection for the return trip.

A nearby carjacking can affect insurance and security through the simulated market. The detector checks the driver, a non-player attacker, the change of driver and the stolen status of the same tracked vehicle. It ignores missions and cutscenes. A parked stolen vehicle is insufficient. The player robbery counters do not identify NPC robberies at stores or banks.

**Profile** shows trading style alongside hit rate, realized results, return, LDX and drawdown. Confirm opens the detailed records and advances one page per press. Back restores the profile. Arrow keys leave it in place.

The blue bar measures the share of current positive sector equity outside the largest sector. The income bar divides cumulative dividends by those dividends plus positive realized totals per asset. The amber bar compares recent entries and increases with local news for the same symbol in the preceding 30 game minutes. It uses retained headlines and the latest 96 desk events. When the feed fills up, entries without a complete window are excluded. Timing alone cannot establish intent.

Three or more eligible entries with at least half matching local news give the event profile priority. Otherwise, dividends accounting for at least half of gains indicate income investing. Three or more sectors with at least half the equity outside the largest indicate diversification. A sector weight of 75% or more indicates concentration. Other established profiles are balanced. Missing data appears as dashes.

Performance begins with the first tracked state. It chains changes in trading results and net dividend entitlements relative to previously invested equity and claims. New funding, withdrawals and external BuckMe changes do not create returns. A depleted account can start another funded period while retaining its recorded drawdown. LDX is a price benchmark. The portfolio includes income. Partial results accrue as realized, and a lot contributes once to closed-trade statistics when fully closed. Missing history stays unavailable. History keeps the latest 96 desk events. Aggregate statistics survive that window. The separate transaction ledger holds up to 256 entries.

Sentiment, event exposure and volatility use market observations and published stories. Open the related headline for context. Alerts respect the existing HUD preference and long jumps can group events. History keeps receipts even if a notification is missed.

## Saves and rollback

Before upgrading, copy the runner, story profile, history and cache as a set. Existing portfolios migrate on load. Take Profit above 95% requires 1.4.4. Short targets are capped at 99% of exposure divided by margin. Adding collateral can reduce the target. Restoring older plugin files alone cannot downgrade an updated campaign. Restore the matching pre-upgrade profile and history as well.

A transfer records its intent before contacting BuckMe and checks both total and spendable balances. Missing or contradictory replies can suspend transfers. Let the story finish loading, check the statement and keep the affected save. Never repeat a debit by hand to clear a pending entry. A process interruption can separate a game save from its bank transaction. If the state remains unresolved, restore a matched backup. Shared VISE page exhaustion can also prevent saving. The external chart cache contains price history only.

## Darner · Windows preview

Close both processes. Drop the root darner.exe onto Install.cmd from the extracted Windows package. Check the selected native directory. The installer resolves the launcher to native/darner.exe and selects [VISE 1.2.5](https://github.com/letilav0/VISE/releases/tag/v1.2.5) for the recognized Darner layout. The official 1.2.5 core enables the verified phone UI. Keep the original launcher as your entry point. Leave unrelated mods and the shared loader in place. Treat recovery on this port as export only. Verify a fresh bootstrap, plugin startup, tile registration, input, a small bank transaction and save reload on your own copy.

Keep the backup ID under native/Leonida-backups. To roll back the recorded file changes, close both processes and run Windows PowerShell from the extracted package, substituting the actual launcher path and the 32-character backup folder name.

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\Install.ps1 -Runner "D:\Game\darner.exe" -Rollback "BACKUP_ID"
```

Restore the matching story backup separately before launching an older build. A failed file check requires inspection of the modified files before retrying.

## News reader

Open a headline with Enter or A. Choose a link directly below the title with Left or Right. Open a chart for the company or browse the affected sector. Back returns to the report. Press Back again to return to the feed. Scroll with the mouse wheel or hold Up or Down. The published move and the latest one-hour change cover different intervals. Stories without a named security link to the market.

## BuckMe pending after Take Profit

- 🔎 Pending credits are checked more frequently. Confirmed receipts are saved immediately.
- 📱 If a second transaction changed the total, wait 30 seconds in gameplay and press F6 in My Portfolio. Compare your current balance with the expected balance and verify the original debit or credit independently.
- 🔐 Only if it settled, wait two seconds and press F7 to clear the reservation. No money moves. A changed balance cancels the confirmation. Press Esc or wait 20 seconds to cancel. If unsure, leave it pending and keep your save and vise.log for support.
