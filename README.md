<p align="center">
  <img src=".github/readme/koogo.png" width="96" alt="koogo"><br>
  koogo tracks token usage and estimated costs for codex, claude code, and pi in the macos menu bar.
</p>

<p align="center">
  <a href="https://github.com/revolt-mono/koogo/releases/download/latest/Koogo-macos-arm64.zip">download for apple silicon</a> · macos 26 or later
</p>

<p align="center">
  <img src=".github/readme/usage.png" width="33.33%" alt="daily costs, token counts, and plan limits"><img src=".github/readme/activity.png" width="33.33%" alt="cpu, gpu, and memory usage with an expanded process tree"><img src=".github/readme/inbox.png" width="33.33%" alt="inbox with open and completed todos"><br>
  <sub><a href="https://unsplash.com/photos/green-grass-field-under-blue-sky--nYBR0LFTvQ">wallpaper by chris barbalis</a></sub>
</p>

unzip the download, move `Koogo.app` to applications, and open the app. macos blocks the first launch because the app isn't notarized. to allow it, open privacy & security in system settings, click `Open Anyway`, and confirm. then click the bar chart in the menu bar. swipe sideways or click the dots to switch pages.

- hover over a chart to see one day's tokens, cost, and top models. click a period below the chart to compare models.
- expand an app to see which processes use the most cpu and memory.
- press `return` to save a todo. double-click to edit or right-click to change priority.

koogo reads local session logs to estimate api costs. the dollar amounts don't reflect subscription charges.

for plan limits and reset times, sign in to the `codex` or `claude` cli. koogo checks the network region through `api.ip.sb` before querying either tool.

from a git checkout, `SIGNING_IDENTITY=- script/build.sh` builds `dist/Koogo.app` with xcode 27 beta.
