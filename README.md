# NX789J Adaptive Fan / Control Deck

A KernelSU module for the REDMAGIC 10 Pro series (NX789J), with adaptive fan control, live temperatures and RPM, per-game fan boost, and battery telemetry. It uses stock fan levels 0–5 and does not change the ROM, clocks, performance profile, or thermal limits.

[**Download v0.5.6 Combined**](https://github.com/snigdho48/NX789j-Adaptive-Fan/releases/tag/v0.5.6) · One KernelSU ZIP. Download **REDMAGIC-Control-Deck-v0.5.6-Combined.zip**, not GitHub’s automatic source ZIP.

## Compatibility

| Setup | What to expect |
| --- | --- |
| **NX789J · Evolution X 17 · Android 17 (SDK 37)** | Tested on `EvolutionX-17.0-20261215-nx789j-12.5-Unofficial`. v0.5.6 and saved settings were verified after reboot. This unpatched ROM uses guarded fan control; it does not provide the bridge. |
| **NX789J · Evolution X 16 / Android 16** | Earlier Control Deck builds ran on Android 16. v0.5.6 is unverified on it. |
| **NX789J · Android 15, other Android versions or custom ROMs** | Unverified. A matching Android version is not enough; the ROM’s fan interface and ownership checks must pass. |
| **Stock REDMAGIC OS** | Not validated; use the stock fan controls. The current guarded backend expects the system NubiaParts interface used by the tested Evolution X build. |
| **Any device ID other than NX789J** | Unsupported. Do not install based on a similar model name. |

**Requirements:** NX789J reported as both Android device and vendor device, KernelSU or KernelSU Next Manager with a working root WebUI and its BusyBox, and the unlocked owner profile (user 0). The guarded backend needs the built-in system NubiaParts app, its readable preferences, access to the fan control nodes, and current Android thermal data. KernelSU Next is the tested setup. Do not sideload a substitute app, change SELinux, or flash this ZIP in recovery.

## Install or update

1. On a cool phone, stop any active Control Deck fan session before updating. Use **KernelSU Manager → Modules** to install the Combined ZIP.
2. Reboot and unlock the owner profile. Open Control Deck from the module list.
3. Go to **Cooling → Fan ownership & diagnostics → Run check**. Check which mode applies below before relying on adaptive cooling.

Fresh installs turn on **Auto-start**, **Full-speed fan in games**, and **Auto-add games**. Updates keep your choices, including anything you turned off. Auto-start does not force ownership. **Stop** ends a session when safe and pauses automatic starts for that boot; turning Auto-start off alone does not end an active session.

## Fan modes and REDMAGIC Tools settings

| Mode | What to leave on or off |
| --- | --- |
| **Guarded control on an unpatched ROM** | Keep the built-in REDMAGIC Tools / NubiaParts app installed. To let Control Deck take over safely, turn off its **Manual fan**, **Fan in games**, **Fan while charging**, and **temperature fan** toggle if present. If separately installed **REDMAGIC Tools add-on** `com.evolution.redmagictools` is enabled, disable that add-on only. Leave the stock fan policy in charge if ownership cannot be confirmed. |
| **ROM bridge** *(experimental; requires a compatible patched ROM)* | The same module ZIP can detect and use a verified NubiaParts bridge. Keep native protections on. Control Deck requests a minimum; NubiaParts applies the higher of its own and Control Deck’s requests. Performance and Extreme aren’t changed. This ZIP **does not install** a bridge into your ROM, and the patched path has been simulated but not verified on a phone. See [the maintainer guide](docs/FAN-BRIDGE.md). |
| **Native cooling / monitoring only** | Stop Control Deck cooling, turn off its Auto-start if you don’t want retries, and turn native **Fan in games** and **Fan while charging** back on. Temperature, RPM, and battery views remain available. |

On an unpatched ROM, **Standby** or **Waiting** means Control Deck has not taken over. If a Fan/Performance slider is active, a raised native profile may own cooling. After a reboot the ROM may also leave the live profile blank while a saved raised profile is still selected. Don't force a takeover. Use native cooling, or select **Balanced** and check again if you want to test guarded adaptive control. Restore native cooling if ownership checks fail, or when stopping or removing the module.

## Dashboard and diagnostics

- **Overview:** RPM and fan level update about once a second; temperatures and battery telemetry about every three seconds while visible. Live battery volts, amps and watts are measured at the battery, not at the USB port. Limits reported for the charger are labeled separately.
- **Battery use by app:** Android’s estimated drain in mAh, including system apps. Shared user IDs are grouped. Installed icons are shown where available; nothing is uploaded.
- **Cooling:** Start/Stop, Auto-start, an editable CPU curve, and owner/readiness details. A game exit keeps a five-second hold. After fast charging ends or a thermal warning clears, the fan can follow the next fresh CPU reading. Active thermal warnings still take priority.
- **Games:** Search for installed apps, auto-add detected games, and optionally request stock full speed for selected foreground games.
- **Logs:** Local events, including the current fan request and why a session is waiting. The KernelSU **Action** button prints a read-only snapshot. Share only relevant lines when reporting bugs; review logs for private data first.

See [BUILD.md](BUILD.md) for packaging and the local app-icon helper. This community project is not affiliated with REDMAGIC, Nubia, Evolution X, or KernelSU.
