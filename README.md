# Control Deck for REDMAGIC NX789J

Control Deck is a KernelSU module for the REDMAGIC 10 Pro series (NX789J). Use it to monitor temperatures, fan RPM and battery power, or let it run an adaptive fan curve when your ROM allows it.

[**Download v0.5.7**](https://github.com/snigdho48/NX789j-Adaptive-Fan/releases/tag/v0.5.7)

Download **REDMAGIC-Control-Deck-v0.5.7.zip**. It is the only KernelSU ZIP you need. Do not use GitHub’s automatic “Source code” ZIP.

## What it does

- **Overview:** CPU, GPU, and battery temperatures; fan level, measured RPM, and a short explanation of what is driving the fan or why it is waiting; charging and discharge power. Battery history shows Android’s per-app estimates, including system apps. Charger limits are labeled separately from measured battery power.
- **Cooling:** Start or stop adaptive cooling, enable Auto-start, or adjust the CPU temperature thresholds. It uses stock fan levels 0–5. It does not overclock the fan or change your performance profile, clocks, or thermal limits.
- **Games:** Find and select games, auto-add detected games, or request stock full-speed cooling for selected games.
- **Logs:** Check what the module last requested and why it is waiting. Logs stay on the phone.

## Compatibility

| Setup | Status |
| --- | --- |
| **NX789J, Evolution X 17, Android 17 (SDK 37)** | v0.5.7 installation verified after reboot on build `EvolutionX-17.0-20261215-nx789j-12.5-Unofficial`. Guarded fan control can remain in Standby if the ROM does not report its live cooling profile. |
| **NX789J, Evolution X 16 / Android 16** | Earlier releases ran on this setup. v0.5.7 has not been verified on it. |
| **NX789J, Android 15, stock REDMAGIC OS, or other ROMs** | Not verified for v0.5.7. Use native cooling unless your setup passes readiness checks. |
| **Other device IDs** | Not supported. |

You need **KernelSU or KernelSU Next Manager** with root, BusyBox, and WebUI support, plus the unlocked Android owner profile. Fan control also needs compatible fan readings and an ownership check. Android version alone does not determine compatibility.

## Install or update

1. On a cool phone, stop any running Control Deck session before updating.
2. Open **KernelSU Manager → Modules**, install the release ZIP, reboot, then unlock the phone. Do not flash it in recovery.
3. Open the module’s WebUI. Go to **Cooling → Fan ownership & diagnostics → Run check**.

On fresh installs, Auto-start, game full speed, and Auto-add are on. Updates keep your saved choices. Turning **Auto-start** off prevents future automatic starts but does not stop a running session; use **Stop** for that.

## Who controls the fan?

| You want | What to do |
| --- | --- |
| **REDMAGIC Tools controls the fan** | Stop Control Deck’s cooling and turn off its Auto-start. Leave native **Fan in games** and **Fan while charging** enabled as you prefer. Control Deck’s dashboard still works. |
| **Control Deck controls the fan on an unpatched ROM** | Keep the **built-in** REDMAGIC Tools app. On a cool phone, turn off its **Manual fan**, **Fan in games**, **Fan while charging**, and **Temperature fan** if present. If you installed the separate REDMAGIC Tools add-on, disable the add-on only. Run the readiness check again. |
| **Control Deck requests cooling while keeping Performance or Extreme** | This requires a compatible ROM with the optional **NubiaParts bridge**. The same ZIP detects it; the ZIP does not add it to your ROM. NubiaParts keeps the final say and can request a higher speed. This path is experimental and only tested in simulation so far. |

**Active + 0 RPM** can be normal when the phone is cool. **Standby** means Control Deck has not taken over. For example, after reboot the ROM may leave its live profile blank while Performance is saved. You can keep Performance and use native cooling, or select Balanced to try guarded control. If the readiness check fails, restore native cooling rather than forcing a takeover.

## Source and build

- [Build instructions](BUILD.md)
- [NubiaParts bridge prototype for ROM maintainers](docs/FAN-BRIDGE.md)

This community project is not affiliated with REDMAGIC, Nubia, Evolution X, or KernelSU.
