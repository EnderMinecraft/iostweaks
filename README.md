# LocketTweaks (LocketTools & LocketCKFix)

Standalone, zero-dependency tweaks for decrypted **Locket** running inside **LiveContainer** on iOS 15.0+.

---

## Overview

| Tweak | Package ID | Version | Output Binary | Purpose |
| :--- | :--- | :--- | :--- | :--- |
| **LocketTools** | `com.3nderdev.lockettools` | `1.1.2` | `LocketTools.dylib` | Telemetry/ad blocker, review/popup hider, camera & UX utilities, Media Studio, History Hub, and privacy tools |
| **LocketCKFix** | `com.3nderdev.locketckfix` | — | `LocketCKFix.dylib` | Disables CloudKit calls and redirects background `NSURLSession` configs to default sessions so Locket runs and uploads in jailed LiveContainer |


---

## LocketTools
---
### Features

#### Camera & Capture

* **Camera 3x3 Grid Overlay**
* **Camera Level Line**
* **Default to Back Camera**
* **Camera Torch Hold** *(see Known Limitations)*
* **Full Photo Fit (Aspect)**
* **Full-Screen Brightness** *(standalone mode only)*
* **Pocket Touch Lock** *(standalone mode only)*
* **Auto-Save Captured Photos**
* **JPEG Capture Quality** (slider, `0–100%`)
* **Volume Button Action** (Off / Capture / Zoom; press-and-hold video recording)

#### Appearance & Quality of Life

* **Keep Screen Awake**
* **Pure Black OLED Background**
* **Custom Accent Color**
* **Mute Touch Haptics**
* **Lock Portrait Orientation** *(standalone mode only)*
* **Hide Review Prompts**
* **Force 120 Hz / ProMotion**
* **Hide Popups, Tips & Banners**
* **Hide Gold / Referral Prompts**
* **Double-Tap Like in History**
* **Unmute History Videos**
* **Upload Failure Notice Banner**
* **Show Debug Banners** (off by default; vertical stack capped at 5)

#### Privacy & Security

* **Block Ad & Analytics Hosts**
* **Local App Lock (Face ID)**
* **App-Switcher Privacy Shield**
* **Hide Notification Previews** *(local notifications only in LiveContainer)*
* **Mask Profile Contact Info**
* **Ghost Mode (Block Read/View)**

#### Local Tools

* **Offline Caption Phrases**
* **Friend Nicknames**
* **Media Studio (Square / Trim / Still / Strip)**
* **History Hub (Search / Saved / Friends / ZIP)** — stores local data in `Documents/LocketPlus/` (`seen_moments.json`, `bookmarks.json`, `Media/`)


## LocketCKFix

* **Folder:** `locketfix/`
* **Package ID:** `com.3nderdev.locketckfix`
* **Output Binary:** `LocketCKFix.dylib`
* **Companion Debug Dylib:** `LocketNetLog.dylib` (v4, deduplicated delegate callbacks for diagnosing upload/session behavior)
* **Frameworks (`Tweak.m`):** `Foundation`, `CloudKit`, `<objc/runtime.h>`

### How It Works (`LocketCKFixInit`)

On load, the `__attribute__((constructor))` initializer replaces four methods via `method_setImplementation`:

1. **`CKContainer +defaultContainer`** → returns `nil` (`hook_nilContainer`)
2. **`CKContainer +containerWithIdentifier:`** → returns `nil` (`hook_nilContainerWithID`)
3. **`CKContainer -accountStatusWithCompletionHandler:`** → invokes the completion handler with `CKAccountStatusNoAccount` and `NSError` (`CKErrorDomain`, `CKErrorNotAuthenticated`) (`hook_accountStatus`)
4. **`NSURLSessionConfiguration +backgroundSessionConfigurationWithIdentifier:`** → returns `[NSURLSessionConfiguration defaultSessionConfiguration]` (`hook_bgConfig`)

Redirecting background sessions to default sessions allows Firebase Storage uploads to complete inside jailed LiveContainer, while stubbing `CKContainer` prevents CloudKit failures when running without CloudKit entitlements.

### Build Environment

* Built via **Theos** on GitHub Actions (`ubuntu-latest`) with `swift-5.8-ubuntu22.04` and `iPhoneOS16.5.sdk`
* Command: `make package FINALPACKAGE=1`

---

## Installation (LiveContainer)

1. Obtain `LocketTools.dylib` and/or `LocketCKFix.dylib` from your GitHub Actions build artifacts.
2. Add the `.dylib` file(s) to Locket's `Tweaks/` folder in LiveContainer (no MobileSubstrate `.plist` filter is needed).
3. Launch Locket. Use a **3-finger long-press (0.5s)** to open `LocketTools` settings.

---

## Known Limitations & Troubleshooting

* **Camera Torch Hold (`LocketTools`):** Currently requires a manual camera switch before engaging.
* **Multitask Mode (`LocketTools`):** **Full-Screen Brightness**, **Pocket Touch Lock**, and **Lock Portrait Orientation** only work in LiveContainer standalone (non-multitask) mode.
* **Local Notifications (`LocketTools`):** LiveContainer supports **local** notifications only (not remote APNs). Enable per-app via long-press → Settings → *"Fix Local Notifications"*.
* **Open Issue (`LocketTools`, pending retest):** Touch responsiveness on the Retry button, Delete button (next to Retry), caption text box, and intermittent pinch-to-zoom in History are under active investigation. Recent updates restrict `dt`, `lp`, and window appearance hooks to `UIWindowLevelNormal` app windows (`LTIsNormalAppWindow()`), set `lp.delaysTouchesEnded = NO`, and tighten double-tap hit-testing.

---

## References

* [LiveContainer](https://github.com/LiveContainer/LiveContainer)
* [LiveContainer + SideStore Installation Guide](https://livecontainer.github.io/docs/installation/lc_sidestore)
* [LiveContainer Issue #362 (Local Notifications)](https://github.com/LiveContainer/LiveContainer/issues/362)
