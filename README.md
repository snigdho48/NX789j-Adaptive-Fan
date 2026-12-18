# NX789J Adaptive Fan

**Control Deck** is a KernelSU module for the REDMAGIC 10 Pro series (NX789J). It adds temperature-based cooling, live fan readings, and per-game cooling controls. It uses stock fan levels 0–5 and does not change Android's thermal protections, CPU/GPU clocks, or display refresh rate.

[**Download v0.5.5 Release**](https://github.com/snigdho48/NX789j-Adaptive-Fan/releases/tag/v0.5.5) · Install the named **Release.zip**, not GitHub's auto-generated source archive.

## Which phones, ROMs, and Android versions work?

| Setup | Status for v0.5.5 |
| --- | --- |
| **NX789J · Evolution X 17 · Android 17 (SDK 37)** | Tested development setup, build `EvolutionX-17.0-20261215-nx789j-12.5-Unofficial`. The cooling controller, battery readings, Android battery history, and installed app icons were checked on this setup. |
| **NX789J · Android 16 / Evolution X 16** | Earlier Control Deck builds were used on this setup. v0.5.5 itself is not validated here. |
| **NX789J · Android 15, other Android builds, or other custom ROMs** | Unverified. Matching the Android version alone does not establish compatibility. |
| **NX789J · stock REDMAGIC OS** | Not supported by this release unless it exposes the specific system NubiaParts interface listed below. Use the stock fan controls. |
| **Any other device ID** | Unsupported. Do not flash on the basis of a similar retail name. |

v0.5.5 does not whitelist Android SDK versions or ROM fingerprints. It checks hardware identity and the cooling interfaces on the running ROM. The Release label is not a claim of compatibility with all NX789J variants or ROMs.

## Requirements

- A rooted phone whose Android device **and vendor device** both report `NX789J`.
- **KernelSU or KernelSU Next** with a working root WebUI and its bundled BusyBox. KernelSU Next was used for on-device testing. Magisk, APatch, and recovery flashing are not supported by this release.
- The **unlocked Android owner profile** (user 0).
- Compatible built-in **REDMAGIC Tools / NubiaParts** shipped by the ROM. The module expects `org.lineageos.nubia.parts` at `/system_ext/app/NubiaParts/NubiaParts.apk` with readable settings, readable/writable fan enable and level controls, and live Android thermal data. Do not sideload an APK or change SELinux to make the checks pass.
- Real RPM is displayed only if the kernel exposes a readable tachometer. No RPM is estimated from a fan level.

## REDMAGIC Tools: which fan switches should be on?

| What you want | What to set |
| --- | --- |
| **REDMAGIC Tools controls cooling** | Leave the native **Fan in games** and **Fan while charging** options as you prefer. Stop Control Deck, and turn off its Auto-start if you don't want it to retry after reboot. The module does not override active native controls or fill an idle-cooling gap in this mode. |
| **Control Deck controls cooling** | Keep the **built-in** REDMAGIC Tools / NubiaParts app. On a cool phone, turn off its **manual fan**, **fan in games**, **fan while charging**, and **temperature fan** if offered. Then open **Cooling → Fan ownership & diagnostics → Run check**, and start adaptive cooling only when ready. |
| **A separate REDMAGIC Tools add-on is installed** | If the separately installed add-on `com.evolution.redmagictools` is enabled, Control Deck won't take over. Disable it if you want Control Deck to own the fan. **Do not disable or uninstall the built-in NubiaParts app.** |

Physical slider assignments can stay as they are. A slider assigned to **Fan** or **Performance** must be physically off for Control Deck to take over. A selected or active raised profile, or a profile the module cannot verify, may keep it in **Waiting**. Control Deck does not change the ROM profile. While native cooling owns the fan, it doesn't write fan levels.

**Don't leave both cooling options unavailable.** If readiness fails, or you stop, disable, or remove Control Deck, restore the built-in game and charging fan settings you normally use. Don't turn the fan off just to test while the phone is hot or fast charging.

## Install and use

1. On a cool phone, stop any running Control Deck session before updating.
2. In **KernelSU Manager → Modules**, select the Release ZIP. Reboot and unlock the phone.
3. Open the module's WebUI. Check readings in **Overview**, then run the ownership check in **Cooling**.
4. **Auto-start** is on for fresh installs and retries after owner unlock when takeover is possible. Check readiness after installing. Upgrades keep previously saved choices. Turning it **off** doesn't end a running session. **Stop** ends the session when safe and pauses automatic restarts for that boot.
5. In **Games**, choose which foreground games may request full stock fan speed. Full-speed game cooling and Auto-add are on for fresh installs. Changes in the WebUI are saved across reloads and supported updates. When Control Deck owns cooling, detected gaming requests at least level 2 and detected fast charging at least level 3. **Cooling → Temperature curve** shows the editable CPU thresholds; custom settings can start cooling earlier than the defaults, not later.

RPM and fan level update about once a second and temperatures about every three seconds while Overview is visible. Overview also shows charging and discharge measurements plus Android battery-use estimates by app, including system/shared UIDs. Measured battery-pack power is not USB input; any charger limit is labeled separately. Games and battery history show installed icons where available. **Logs** has local diagnostics; the Manager **Action** button prints status and recent module logs without starting the fan. When reporting an issue, share the ROM build, Android version, module version, and relevant module log lines only. Review logs for personal data before posting.

## Source and build

- `module/`: files packaged into the v0.5.5 release.
- `module/webroot/`: offline WebUI.
- `source/GameCatalog.java`: source for the game catalog and installed-app icon helper. See [BUILD.md](BUILD.md) for packaging and helper build steps.

This community project is not affiliated with REDMAGIC, Nubia, Evolution X, or KernelSU.
