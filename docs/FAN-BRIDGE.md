# Fan bridge for ROM maintainers

**The public Combined ZIP is the only KernelSU ZIP.** It contains the bridge client and the guarded backend; it does not contain or install a signed NubiaParts APK.

## ROM-side prototype

The source-only [NubiaParts patch](nubiaparts-cnb-fan-bridge.patch) targets [devnotcc's public NX789J cnb revision](https://github.com/devnotcc/android_device_nubia_nx789j/tree/99cb04f084784635ad860d847516f2bcb795c9f1/NubiaParts). It is not a match verified against the December 15 unofficial binary. The patch must be integrated with the correct ROM source and built with the appropriate platform signing. Keep SELinux enforcing. Do not overlay a differently signed APK over the stock package.

- The ROM exposes a versioned root-only fan request interface in its existing NubiaParts process.
- NubiaParts remains the sole hardware writer and selects the higher of the native cooling floor and Control Deck's temporary minimum. The module never changes clocks, profile selection, or thermal limits.
- Requests expire without renewal. Stopping clears only the Control Deck request, not native protection.
- The module checks for the system package, provider, and handshake before selecting bridge mode. If a known bridge fails, it does not fall back to direct writes.

## Before distributing a patched ROM

Verify the owner/signed-package boundary and confirm that only the ROM writes the fan. Check all stock levels, Performance/Extreme changes, gaming exit, fast charging, thermal warnings, suspend/resume, and bridge loss on the exact device. The host simulations verify selection and handoff logic; they are not a substitute for live fan and thermal validation. The tested unmodified Evolution X build does not have the bridge.

Related upstream source remains under its original license. This patch adds only the bridge integration and fan-request logic.
