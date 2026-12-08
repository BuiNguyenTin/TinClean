# TinClean

TinClean is a macOS utility for clearing caches and logs, finding files related to apps you want to uninstall, and browsing files and folders.

## Download and install

Requires an Apple Silicon Mac (M1 or newer) running macOS 13 or later.

1. Download [TinClean 1.4.2 (.dmg)](TinClean-1.4.2-Apple-Silicon.dmg?raw=true).
2. Open the disk image and drag **TinClean** into **Applications**. Choose **Replace** if an older version is installed.
3. Open TinClean from **Applications**.

The app is ad hoc signed and has not been notarized by Apple. macOS may display a warning on first launch.

## Use TinClean

| Feature | How to use it |
| --- | --- |
| **Cleanup** | Click **Scan** to find caches and logs for your macOS account. Check **Scan Scope** to see what TinClean will scan. |
| **Uninstall Apps** | Choose an app to see its related files. **Scan Scope** displays the selected app's name. Review app data and preferences before selecting files. |
| **Disk Browser** | Use **Locations** to choose a starting point. Click **Browse** to open a folder in TinClean or **Finder** to reveal an item in Finder. Select a folder and click **Calculate Size** to measure it. |
| **Dark Mode / Light Mode** | Use the button in the upper-right corner to change the appearance. TinClean remembers your choice. |

Check the items you want to remove in the **Select** column, click **Move to Trash**, and confirm. TinClean shows the result. You can restore items from the Trash before emptying it.

If TinClean reports a permissions error while removing an app, click **Show App in Finder**. Move the app to the Trash from Finder and authenticate if macOS prompts you. Return to TinClean and click **Scan Again** to review any remaining files.

## Uninstall TinClean

Open **Uninstall Apps**, choose **TinClean (this app)**, check the app, and click **Move to Trash**. Review the result, then click **Quit TinClean**.

## Build from source

Install Xcode Command Line Tools and run the following command from the repository root:

```sh
zsh build.sh
```

The app bundle and disk image are written to `build/`.
