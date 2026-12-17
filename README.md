# StarterTweak

A complete, working iOS jailbreak tweak built with [Theos](https://theos.dev) — a template you can rename, learn from and turn into your own tweaks.

## What it does

- After every respring, SpringBoard shows a short alert (default: **“Hello from StarterTweak!”**).
- **Settings → StarterTweak** has an **Enabled** switch and a **Message** text field. Changes are saved automatically and the tweak picks them up immediately (no respring needed to save; the alert appears on the next respring).
- One codebase builds both:
  - **Rootless** — Dopamine / palera1n rootless, iOS 15+, files under `/var/jb` (`iphoneos-arm64`)
  - **Rootful** — checkra1n / unc0ver / Taurine, iOS 14+ (`iphoneos-arm`)

## How it gets built (no Mac needed)

Theos needs macOS or Linux to compile, and this PC is Windows without WSL — so GitHub builds it for you on a macOS runner. The workflow lives in `.github/workflows/build.yml`.

1. Create a new **public** empty repo on GitHub (for example `StarterTweak`). Don't add a README or .gitignore there.
2. From this folder, push the code:

   ```powershell
   git remote add origin https://github.com/chasewyrick/StarterTweak.git
   git push -u origin main
   ```

3. Open the repo's **Actions** tab. The **Build** workflow runs one macOS job that builds both variants in turn:
   - rootless → `gmake clean package FINALPACKAGE=1 THEOS_PACKAGE_SCHEME=rootless`
   - rootful → `gmake clean package FINALPACKAGE=1`

   The job clones `https://github.com/theos/theos.git` (cached between runs), installs the patched `iPhoneOS16.5.sdk` with Theos' own `install-sdk iPhoneOS16.5` script, installs `make`, `ldid` and `xz` with Homebrew, and compiles for `arm64` + `arm64e` using Xcode's toolchain. The SDK version is pinned in `Build.common.mk` (`TARGET = iphone:clang:16.5:...`) so Theos doesn't pick Xcode's newer SDK, which lacks private frameworks like `Preferences.framework`. Building both on a single runner avoids needing two (sometimes busy) macOS runners at once.
4. Open the finished run and download the `.deb` from **Artifacts**:
   - `StarterTweak-rootless` → `com.wyrick.startertweak_0.1.0_iphoneos-arm64.deb`
   - `StarterTweak-rootful` → `com.wyrick.startertweak_0.1.0_iphoneos-arm.deb`
5. **Releases:** push a tag and the `release` job attaches both `.deb` files to a GitHub Release:

   ```powershell
   git tag v0.1.0
   git push origin v0.1.0
   ```

The first run takes a few minutes (Theos + SDK download). Later runs are much faster because `theos/` is cached. To pull a newer Theos/SDK later, bump the cache key in the workflow (`theos-...-v1` → `-v2`).

## Installing on your device

- **Rootless (iOS 15+, Dopamine / palera1n rootless):** install `..._iphoneos-arm64.deb` with Sileo, Zebra or Filza. Files land in `/var/jb/Library/...`.
- **Rootful (iOS 14+, checkra1n / unc0ver / Taurine):** install `..._iphoneos-arm.deb`. Files land in `/Library/...`.

`INSTALL_TARGET_PROCESSES = SpringBoard` makes Theos add a `postinst` script that resprings automatically after install, so the alert should appear a few seconds later. After installing, look for **StarterTweak** at the bottom of the Settings app.

> Install only the package that matches your jailbreak type. Both use the same package ID (`com.wyrick.startertweak`), which is the Theos-recommended setup — Sileo and Zebra show the compatible one.

## Adding it to Wyrick's Repo

1. Copy the `.deb` from the Actions artifact into `ChaseGithubIO/debs/`.
2. In `ChaseGithubIO`, run `python tools/build_repo.py` to regenerate `Packages`, depictions and site data.
3. Add an icon at `ChaseGithubIO/assets/icons/com.wyrick.startertweak.png` (and optionally a banner) if you want custom artwork.
4. Commit and push `ChaseGithubIO` as usual.

## Project layout

| Path | What it is |
| --- | --- |
| `Makefile` | Main Theos makefile: tweak name, source files, frameworks, subprojects, respring-on-install. |
| `Build.common.mk` | Shared settings for both makefiles. Picks `ARCHS`/`TARGET` based on `THEOS_PACKAGE_SCHEME`. |
| `Tweak.x` | The tweak itself, written in [Logos](https://theos.dev/docs/logos-syntax) (Objective-C hooking). |
| `StarterTweak.plist` | MobileSubstrate filter — only inject into SpringBoard (`com.apple.springboard`). |
| `control` | Debian package metadata: ID, name, version, dependencies. |
| `Preferences/Makefile` | Builds the Settings bundle (`StarterTweakPrefs.bundle`). |
| `Preferences/StarterTweakPrefsRootListController.{h,m}` | `PSListController` subclass that loads `Root.plist`. |
| `Preferences/Resources/Info.plist` | Bundle info; `NSPrincipalClass` points at the controller class. |
| `Preferences/Resources/Root.plist` | The Settings UI: a switch and a text field, wired to preference keys. |
| `Preferences/Resources/icon*.png` | Settings icon (1x/2x/3x). |
| `layout/Library/PreferenceLoader/Preferences/StarterTweakPrefs.plist` | Adds the **StarterTweak** row to Settings via PreferenceLoader. |
| `.github/workflows/build.yml` | Cloud build for rootless + rootful, artifact upload, tag releases. |
| `.gitignore` | Keeps build output (`.theos/`, `packages/`, `*.deb`) out of git. |

## How the code works

### 1. The hook (`Tweak.x`)

```objc
%hook SpringBoard
- (void)applicationDidFinishLaunching:(UIApplication *)application {
    %orig;                       // run SpringBoard's original method
    reloadPreferences();
    ...
    dispatch_after(..., ^{
        showWelcomeAlert(gMessage);   // present a UIAlertController after 3 s
    });
}
%end
```

- Logos turns `%hook ClassName ... %end` into a runtime hook; `%orig` calls the original implementation.
- The filter plist means this dylib is only loaded inside SpringBoard, so `SpringBoard` is guaranteed to exist.
- `%ctor { ... }` is the tweak's constructor: it runs when the dylib loads, loads preferences, and registers a Darwin notification observer so the cached `gEnabled` / `gMessage` stay fresh when you edit them in Settings.

### 2. Preferences

- The Settings bundle writes to the `com.wyrick.startertweak` preference domain (the `defaults` key on every cell in `Root.plist`, and `PREFS_DOMAIN` in `Tweak.x`).
- `Tweak.x` reads them with `CFPreferencesCopyAppValue(CFSTR("key"), CFSTR("com.wyrick.startertweak"))`. This works on both rootful and rootless because user preferences stay in `/var/mobile/Library/Preferences/`.
- Every cell has `PostNotification` = `com.wyrick.startertweak/preferences.changed`, so changing a setting instantly updates the tweak's cached values.
- The PreferenceLoader plist points at the bundle (`StarterTweakPrefs`) and its principal class; Theos installs everything under `/Library/...` for rootful and automatically moves it under `/var/jb/Library/...` for rootless.

### 3. Rootful vs rootless

`Build.common.mk` reads `THEOS_PACKAGE_SCHEME`:

| Scheme | `THEOS_PACKAGE_SCHEME` | `ARCHS` | Deployment target | Package arch | Files |
| --- | --- | --- | --- | --- | --- |
| Rootful | *(empty)* | `arm64 arm64e` | iOS 14.0 | `iphoneos-arm` | `/Library` |
| Rootless | `rootless` | `arm64 arm64e` | iOS 15.0 | `iphoneos-arm64` | `/var/jb/Library` |

Theos does the rest (staging prefix, `@rpath` linking, `libroot`). Always `make clean` when switching scheme — the workflow runs `gmake clean package` every time.

## Make it yours

Rename these when you turn the starter into your own tweak:

1. **Package ID** `com.wyrick.startertweak` → `control`, `Root.plist` (`defaults`, `PostNotification`), `Tweak.x` (`PREFS_DOMAIN`, `PREFS_CHANGED_NOTIFICATION`), `Preferences/Resources/Info.plist` (`CFBundleIdentifier`).
2. **Names** `StarterTweak`, `StarterTweakPrefs`, `StarterTweakPrefsRootListController` → rename files and update references in both `Makefile`s, `Info.plist`, the PreferenceLoader plist and `Tweak.x`.
3. **Version** → `Version:` in `control` (and the `CFBundleShortVersionString`/`CFBundleVersion` in `Preferences/Resources/Info.plist`).
4. **What it hooks** → replace the `SpringBoard` hook and update the filter plist if you target a different process/app (for example `com.apple.MobileSMS`). See `C:\Users\chase\theos\vendor\include\SpringBoard\` and the other header folders in `C:\Users\chase\theos\vendor\include\` for class/method names.

Ideas for next steps:

- Add more Settings cells: `PSLinkListCell` (choices), `PSSliderCell`, `PSButtonCell` with an `action` method in the controller.
- Hook an app method you can observe: use Theos' `logify.pl` (`C:\Users\chase\theos\bin\logify.pl` on a header) to log calls, or inspect headers and try `%orig`.
- Use `%group` / `%init` for conditionally enabled hooks, or `%subclass` to override methods without hooking.
- Read the docs: [Logos syntax](https://theos.dev/docs/logos-syntax), [Packaging](https://theos.dev/docs/packaging), [Rootless](https://theos.dev/docs/rootless), [Variables](https://theos.dev/docs/variables).

## Local Theos copy on this PC

`C:\Users\chase\theos` is a clone of [theos/theos](https://github.com/theos/theos.git) with its vendor submodules (`logos`, `nic`, `include`, `lib`, `templates`, …). It is here for **reference/browsing** (headers, templates, makefiles) — Windows can't compile iOS tweaks without a Linux/macOS toolchain.

- GitHub Actions installs its own Theos + SDK on the runner; it does not use this Windows folder.
- If you later install **WSL 2 + Ubuntu** and run the [Theos Linux installer](https://theos.dev/docs/installation-linux), you could also build locally with `make package` / `make package THEOS_PACKAGE_SCHEME=rootless`.
- The SDK is not installed in the Windows clone (the runner downloads `iPhoneOS16.5.sdk` through `theos/bin/install-sdk`).

## Troubleshooting

- **Workflow fails downloading the SDK:** `install-sdk iPhoneOS16.5` asks the GitHub API for the SDK release assets; the workflow passes `GITHUB_TOKEN` to avoid rate limits. Re-run the job if it was a transient error. To move to a newer patched SDK later, change `16.5` in both `Build.common.mk` and the workflow, then bump the cache key.
- **`ld: framework 'Preferences' not found`:** Theos picked an SDK without private frameworks. Keep the SDK version pinned in `TARGET` (not `latest`).
- **Alert doesn't appear:** make sure the tweak is enabled in Settings, wait ~3 seconds after a respring, or respring manually. Check the **Enabled** switch and try a non-empty message. Crash logs are in the Settings app's Analytics Data / Console.
- **Make sure you installed the right .deb for your jailbreak type** (see the table above).
- **Updating Theos later:** bump the cache key in `.github/workflows/build.yml`, or run the workflow with a cleared cache.
