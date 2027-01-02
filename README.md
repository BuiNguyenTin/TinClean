<img src="Docs/TinClean-Icon.png" alt="TinClean app icon" width="96" align="right">

# TinClean

TinClean helps you review caches and logs, uninstall apps and their related files, and browse files and folders on your Mac.

## What's new in 1.5.1

TinClean has a new icon in Finder and the Dock. The mint brush and sparkles sit on a charcoal background that matches TinPDF.

## Download and install

Requires an Apple Silicon Mac (M1 or newer) running macOS 13 or later.

1. Download [TinClean 1.5.1 for Apple Silicon (.dmg)](https://github.com/BuiNguyenTin/TinClean/releases/download/v1.5.1/TinClean-1.5.1-Apple-Silicon.dmg).
2. Quit TinClean if it's running. Open the disk image and drag **TinClean** into **Applications**. Choose **Replace** if an older version is installed.
3. Open TinClean from **Applications**.

The app is ad hoc signed and has not been notarized by Apple. macOS may display a warning on first launch.

## Use TinClean

| Feature | How to use it |
| --- | --- |
| **Cleanup** | Click **Scan** to find caches and logs for your macOS account. Check **Scan Scope** to see what TinClean will scan. |
| **Uninstall Apps** | Choose an app to see its related files. **Scan Scope** displays the selected app's name. Review app data and preferences before selecting files. |
| **Disk Browser** | Choose a starting point in **Locations**. Click **Browse** to open a folder in TinClean or **Finder** to reveal an item in Finder. To refresh a folder's size, select it on its own and click **Calculate Size**. |
| **Dark Mode / Light Mode** | Use the button in the upper-right corner to change the appearance. TinClean remembers your choice. |

### Review the selected size

The **Selected** total shows the number and combined size of checked items. It updates as you check or uncheck items, use **Select All**, or clear the selection. In **Disk Browser**, TinClean calculates folder sizes automatically when you check them.

1. Check the items you want to remove in the **Select** column.
2. Review the **Selected** total. If some sizes are unavailable, TinClean shows the known total and the number of unknown sizes. If all sizes are unavailable, it displays **Size unavailable**.
3. Click **Move to Trash** and review the total before confirming. You can restore files from the Trash until you empty it. They still take up disk space while in the Trash.

After cleanup, TinClean reports the size of the items it successfully moved to the Trash. For example, if you select 12 MB and a 2 MB file fails to move, the result shows 10 MB moved and leaves the failed file checked.

### Resolve a permissions error

If TinClean reports a permissions error while removing an app, click **Show App in Finder**. Move the app to the Trash from Finder and authenticate if macOS prompts you. Return to TinClean and click **Scan Again** to review any remaining files.

## Uninstall TinClean

Open **Uninstall Apps**, choose **TinClean (this app)**, check the app, and click **Move to Trash**. Review the result, then click **Quit TinClean**.

## Build from source

Install Xcode Command Line Tools, then run this command from the repository root.

```sh
zsh build.sh
```

The app bundle and disk image are written to `build/`.
