# NX789J Adaptive Fan

**Control Deck** is a KernelSU module for the REDMAGIC 10 Pro series (NX789J). It uses the stock fan levels and leaves the ROM's thermal protections and performance settings in place.

## Download and install

1. Download [v0.5.1 Release](https://github.com/snigdho48/NX789j-Adaptive-Fan/releases/tag/v0.5.1).
2. On a cool phone, stop any active Control Deck session before updating. Install the ZIP in KernelSU or KernelSU Next Manager, not in recovery. Reboot, unlock, and open Control Deck from the module list.
3. In **Cooling**, run **Fan ownership & diagnostics → Run check**. Use stock cooling if takeover is blocked. Leave Auto-start off until you've verified the first session.

The first screen shows RPM, fan level, and CPU/GPU/battery temperatures. Fan readings refresh about once a second and temperature readings about every three seconds while Overview is visible. **Cooling** holds Start/Stop, Auto-start, and the editable CPU curve. **Games** has searchable per-game boost settings. **Logs** shows local module events.

## Compatibility and safety

- Intended for NX789J only. The cooling interface was tested on Evolution X 17 for NX789J. Other ROMs and hardware variants aren't validated.
- The module checks device identity, fan driver access, live temperatures, and native cooling ownership. It waits when it cannot safely take over. Do not force writes or bypass native cooling; restore stock game and charging cooling when you aren't using the module.
- Level 5 is the highest supported stock level. This module does not overclock the fan, alter thermal limits, flash a ROM, or patch the kernel.
- Not affiliated with REDMAGIC, Nubia, Evolution X, or KernelSU.

## Source layout

- `module/`: the exact files packaged in the published release.
- `module/webroot/`: the offline WebUI.
- `source/GameCatalog.java`: readable source reconstructed from the bundled game catalog DEX. See [build notes](BUILD.md) for rebuild and packaging steps.

If you report a problem, include the model, ROM, module version, and relevant module log lines. Review any logs before posting. Do not post full phone logs or screenshots containing personal data.
