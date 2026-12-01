# DST Mobile Console Clipboard & Button Placer

A lightweight, mobile-friendly web clipboard and companion toolset for **Don't Starve Together (DST) Mobile** Lua console commands—built to make copying, positioning, managing, and pasting macros on mobile quick, ergonomic, and syntax-safe.

* **Clipboard & Command Cards:** [Commands Clipboard](https://jarlini69420-bit.github.io/Read-only-Public-Clipboard-/)
* **In-Game Macro Manager:** `commandscreen.lua` (see below)
* **In-Game Button Placer:** `btnplacer.lua` (see below)
* **YouTube Channel:** [@starvedSteve](https://www.youtube.com/@starvedSteve)
* **Ko-fi:** [Support starvedsteve on Ko-fi](https://ko-fi.com/starvedsteve)
* **Button Placer (web):** [BTN Placer](https://jarlini69420-bit.github.io/Read-only-Public-Clipboard-/dst-button-placer)
* **Macro Manager (web):** [Macro Compare](https://jarlini69420-bit.github.io/Read-only-Public-Clipboard-/mw-compare.html)

---

## Features
- **One-Tap Copy Cards:** Copy Lua console snippets straight to your clipboard without fighting mobile text-selection handles.
- **In-Game Macro Manager:** Install, enable, disable, and run commands from a screen inside DST, no browser needed.
- **In-Game Button Placer:** Nudge your custom HUD buttons (and chat-screen buttons) into place on your own screen and have the positions re-applied automatically on every start.
- **Mobile Quote-Safe Formatting:** Uses Lua long brackets (`[[...]]`) so mobile autocorrect won't turn straight quotes into curly quotes and break syntax.
- **Button Placer:** Visually position/configure buttons and export or copy the resulting console setup, on the web page or directly in game.
- **Filter Box:** Find commands you want to use quickly.
- **Browser Macro Management:** Manage your saved commands on your default browser using 8.5 to automatically upload and fetch from your macro file using freepastebin. This also compares your saved commands against our command list to identify them easily. View/Add/Edit/Delete/Reorder commands easily. Download and update your macro by following the instructions below the macro page.


---

## For iOS
**Turn off the immensely annoying Allow Paste Message**
1. Open the Settings app on your iPhone or iPad.
2. Scroll down to the bottom and tap Apps (or scroll directly to the app list on older iOS versions).
3. Find and tap the specific app (e.g., Don't Starve Together, Safari, Chrome).
4. Tap Paste from Other Apps.
5. Select Allow (instead of Ask).

You may also want to turn off smart/auto punctuation to avoid iOS messing up Lua comments (--)

## How to Use
1. Open the [Clipboard Page](https://jarlini69420-bit.github.io/Read-only-Public-Clipboard-/) in your mobile browser and tap **Copy** on the command card you want.
2. Use the [Button Placer](https://jarlini69420-bit.github.io/Read-only-Public-Clipboard-/dst-button-placer) to set up custom screen button placement before copying.
3. Open the in-game console in **Don't Starve Together** on mobile by double tapping the day clock.
4. Switch the mode from local to remote if the card label says local.
5. Paste the command, and run it.
6. Change the comment tags when needed:
   - **--M** tagged to save and run
   - **--M:charactername,charactername2** Filter for macro runner to skip character-specific commands to avoid unexpected errors. Note that Maxwell in game code is waxwell
   - **--RUN** tagged to only run once

> **Note:** Client-side UI, camera, and audio commands run locally, while world or entity changes generally require host or admin permissions. Commands marked **(host required)** in the in-game manager use remote execution, so they only work if you host the world or have admin rights.

---

## In-Game Macro Manager (`commandscreen.lua`)
A screen inside DST that reads your saved macro (`mw_macro`) and the command list (`contents.json`), and lists one row per command with its status and two buttons.

**Load it** from the console (local mode) with a loader such as:
```lua
_G.MW_TB = [[https://raw.githubusercontent.com/jarlini69420-bit/Read-only-Public-Clipboard-/main/]] function MW_L(u) u = u or [[https://raw.githubusercontent.com/jarlini69420-bit/Read-only-Public-Clipboard-/main/commandscreen.lua]] TheSim:QueryServer(u, function(a,b,c) if b and a then loadstring(a)() else print([[MW_L fetch failed]]) end end) end MW_L()
```
**Offline use** 
1. While online, open the manager and tap **Save Offline**. It stores `commandscreen.lua`, `btnplacer.lua` and `contents.json` on your device and checks each copy.
2. Tap the source button until it says **Local first**. The manager then uses the stored copies first and falls back to the network if they are missing or damaged. **Online first** does the opposite.
3. To open it later without internet, open the console (local mode), press the up arrow once, and run. Tapping **Save Offline** or **Local first** puts that command into the console history for you.
4. Tap **Save Offline** again whenever the repo changes. The stored copy never updates itself.

**Statuses**
| Status | Meaning |
|---|---|
| enabled | Saved in your macro (`(edited)` if your saved copy differs slightly) |
| disabled | Moved out of your macro, can be re-enabled |
| not installed | Not in your macro |
| partial a/b | Some parts saved, some missing or MORE likely the macro manager didn't recognize the command after the buttons/UI for it was moved with button placer |
| tool | One-shot command, nothing to save |

**Buttons**
- **Install / Add missing:** saves the command into your macro in list order. Edited lines are never duplicated or overwritten.
- **Disable / Enable:** moves the command's lines out of / back into your macro. A disabled command keeps running until the game restarts.
- **Run:** runs the command right now (local or remote as needed, respecting character tags). Tool commands ask "Sure?" first.
- **Sub-rows:** parts labelled *Alternative* (swap in place of the part before it), *Remove* (one-shot, never saved), or *Optional* (separate install, doesn't affect the status).
- **Filter:** All / Enabled / Disabled / Not installed / Partial / Tools.
- **Scrolling:** swipe the list, use the Up/Down buttons, or drag the scrollbar.
- **(host required)** label: shown next to any command that needs remote execution.
- Redundant or macro-maintenance commands are pushed to the bottom of every filter.
- A backup of your macro (`mw_macro_sv`) is written before the first change each time the screen opens.

> The screen is a real game screen, so it auto-pauses a solo game while open.

---

## In-Game Button Placer (`btnplacer.lua`)
Opens from the **Button Placer** button in the macro manager, or load it on its own the same way as above.

- Pick a button with `<` / `>`, choose a step size (1, 5, 10, 25, 50), and nudge it into place. Hold a nudge button to repeat.
- **Save** writes positions to `mw_bp_pos` and keeps exactly **one** single-line apply snippet in your macro. At startup that snippet re-applies your positions, so they survive restarts and stay separate per device (handy if you play on both Android and iPad).
- **Reset** returns the current button to its last saved position. **Rescan** refreshes the button list. **Apply all** applies everything now.
- **Chat: off/on** lets you place buttons on the chat screen too (Day, Fig, and so on). Chat positions are re-applied each time chat opens.
- Saving HUD buttons never wipes chat positions, and the other way around.

---

## Tips
- **One line per paste.** Never put a line break inside a command you want to save; the saver treats every line as its own command.
- **Press-and-copy probes (for testing):** if `MW_P` is installed, probe commands print to chat and open a browser page whose text you can select and copy (the game itself can't copy text).
  
---

## Disclaimer
Fan-made utility and console scripts for *Don't Starve Together*. Not affiliated with or endorsed by Klei Entertainment.
