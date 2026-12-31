# chuckit

Thank you so much for taking a look at one of my first PUBLIC projects.

I believe everyone has the right to fully remove software they no longer want. Too often, deleted apps leave pieces of themselves scattered across your system, lingering like something you never invited in. Chuckit exists to change that: when you decide an app is gone, it should be gone …… completely gone. Please enjoy it, and let me know what you think.

All I ask in return: chuckit is free for you to use and enjoy, but please do not copy, redistribute, or sell it, in whole or in part, without my written permission. See the LICENSE file for the full terms.

## What it does

Drag one or more apps onto the can (or straight onto chuckit's Dock icon) and chuckit investigates: it scans supported macOS application-data folders (Application Support, Preferences, Caches, Logs, Saved Application State, LaunchAgents, Containers, Group Containers, and more) and shows why each candidate matched. A wider Deep Scan mode searches additional internal-drive locations including hidden dotfiles. File attribution is based on matching evidence; review every candidate before removing.

## Highlights

- **100% offline & zero telemetry:** No analytics SDKs, no network calls, no tracking.
- **Evidence-first review:** Verified app/helper identifier matches come pre-selected; name-only matches (including exact app-name folders and files) and shared app groups stay unchecked for your review.
- **Fast or cautious, your choice:** Keep the per-attempt confirmation sheet on by default, or enable optional **Quick Chuck** (clearly badged when active) for 1-click moves to recoverable Trash.
- **Multi-app queue & Dock drop:** Drop multiple `.app` bundles onto the window or Dock icon to step through them in sequence.
- **4 Studio Themes:** Switch between Classic Studio, Midnight Alley (Dark Mode), Warm Paper, and Mint Clean from the toolbar or App menu.
- **Recoverable by design:** Moves items to macOS Trash with verified receipts, Undo Last Chuck, and a size-capped local history log (`~/Library/Logs/chuckit/history.log`). Never permanently deletes or empties Trash.

## Requirements

- macOS 14.0 or later (Sonoma, Sequoia, Tahoe)
- Xcode 16 or later to build
- Full Disk Access (optional but recommended): lets chuckit inspect protected app containers. Without it, protected containers are skipped during scans.
- Finder automation permission and possibly administrator approval, which macOS handles. Chuckit never asks for or touches your password.

## Building

Open `chuckit.xcodeproj` in Xcode and run the chuckit scheme. Select your own signing team for distribution builds. The `chuckit/` folder contains the application source and resources.

## Project layout

```text
chuckit.xcodeproj/    Xcode project and shared build scheme
chuckit/             Application source, assets and bundled instructions
ChuckitWidget/       Widget extension source and assets
Tests/               Regression suite and runner
DEVELOPMENT.md       RFO2 workflow notes and file map
ChuckitInfo.plist     Application configuration
Chuckit.entitlements Application entitlements
README.md            Project documentation
LICENSE              Usage terms
```

Application and widget asset catalogs and configuration files serve separate targets. Each application Swift source has one canonical copy.

## Tests

Run `bash Tests/run-tests.sh` from the repository root, or supply a writable output path. Tests use disposable fixtures and never uninstall real applications.

## Developer notes

Read [How Chuckit is built](DEVELOPMENT.md) for the workflow, file map, thread boundaries, animation and testing notes signed **RFO2**.

## License

Free to download and use. Selling it, redistributing it, or reusing any of its code requires my written permission. See LICENSE for the full terms.
