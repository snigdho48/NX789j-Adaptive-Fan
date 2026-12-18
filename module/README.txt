REDMAGIC 10 Pro Control Deck 0.5.7
Community module. Not affiliated with REDMAGIC, Nubia, Evolution X or KernelSU.
Not an all-device release. This build requires a supervised on-device test.

Compatibility
-------------
Model for telemetry: NX789J, if the ROM exposes the documented Linux/Android readings.
Fan compatibility uses NX789J device and vendor identity, the supported system
NubiaParts interface and explicit ownership settings, readable/writable driver
nodes, and live Android thermal data. ROM build strings are not used for fan
control. If checks fail, use built-in cooling; do not force hardware writes.
Game list preferences are local to the module and do not write fan hardware.
KernelSU or KernelSU Next Manager with WebUI support is required. This is not
a guarantee of support on stock RedMagicOS, every custom ROM or another model.
If reporting an issue, share module logs, not private Android logcat output.

Auto-start retries after owner unlock and when built-in cooling settings allow
safe takeover. Stop pauses auto-start for this boot. A driver readback fault
requires manual review and does not auto-retry. No native settings are changed.

Edit levels 1–5 in Fan → CPU fan curve. The defaults are 50/60/67/75/82°C. Custom values must rise strictly, use whole degrees, and may only start cooling earlier. Saves are atomic and applied on the next sample. No ownership, charging, game or Android thermal rules are changed.

A saved Performance profile can remain selected when the slider is off, live tuning confirms Balanced, and no native thermal override is mounted. Control Deck never sets the ROM profile; it waits if evidence is missing or if Performance becomes active.

Install
-------
Stop any active fan session before updating in KernelSU Manager.
Select this ZIP under Modules; do not use recovery. Open the WebUI in Manager.
Fresh installs turn on Auto-start. Existing users keep their saved choices.
It waits for the first owner unlock and requires a live CPU
reading and the same readiness checks as manual Start. Disabling Auto-start
does not end the current session. Inspect the Logs tab for a skipped start.
There are no system mounts, kernel patches, or changes to thermal limits,
FPS caps, refresh rates, or vendor settings.

Screens and logs
----------------
Overview shows sampled CPU usage, RAM, Android thermal status, available
temperatures, actual fan RPM/level, and display override status. Unavailable
sensors are labeled rather than substituted. Fan has direct start/stop buttons and readiness checks.
Evolver and Restart into Debian stay where they are in the ROM, untouched.
The Logs screen polls module-only events every 2 seconds while visible and
supports pause and copy. The Manager Action button prints a read-only snapshot
and recent module events. It never starts fan control. Logs stay
local, retain up to 80 entries per component and do not store game IDs, tap
coordinates, raw input events, or unrelated phone logs.

Adaptive fan and stock handoff
------------------------------
Keep the built-in REDMAGIC Tools app; only disable/remove the separate add-on
if it is installed. On a cool phone, follow Check readiness. The three native
fan toggles still need to be off only immediately before a supervised module
session. Restore stock game and charging cooling when not using the module
or if checks fail. The module supports keeping the slider assigned to Performance.
While the slider is physically on in Fan/Performance mode, or while a raised
native performance profile claims cooling, the module stays in standby and
never lowers native cooling. When both native ownership and actual fan state have
been clear for two checks, it can take over again during the same session.
If sensor state is unknown or another process writes the driver, the module
waits or stops safely. No promise of an unconditional override: the unmodified
ROM and kernel expose no shared atomic fan-ownership lock.
The hottest live CPU0–CPU7 reading sets a minimum fan level: below 50°C
no CPU minimum; 50°C level 1; 60°C level 2; 67°C level 3; 75°C level 4;
82°C level 5. At 90°C and above, level 5 remains the verified driver maximum.
If Android reports normal thermals, the first CPU-only reading of 82°C or higher
CPU-only requests for levels 4 and 5 are confirmed by a fresh second reading after about 2 seconds.
Game boost and Android thermal protection have no added delay.
Normal gaming requests at least level 2; fast charging requests at least level 3.
These are preview fan triggers, not hardware safety thresholds. The higher
of that minimum and the existing Android thermal/activity level wins.
The controller ignores cached HAL data; if live CPU data disappears during
a session it keeps the last known CPU minimum. CPU-only downshifts wait 10 seconds. Leaving a game keeps a five-second hold. After fast charging or Android thermal stress ends, the next fresh CPU reading sets the cooling demand without an extra hold. Active charging, thermal protections, and any remaining game hold take priority. Stale CPU readings cannot cause a downshift.
With Auto-start on, new sessions have no fixed time limit. With Auto-start
off, new manual sessions last up to 45 minutes plus cooldown. Stop still
ends the current session, and the ROM can take priority at any time. The
module can still stop or refuse to start if readiness checks fail. Charging is estimated from
reported power (15 W start, 8 W hold). No wake lock is held; deep suspend may
delay readings. Prefer stock cooling until a real-device supervised test passes.

Games
-----
The Games tab scans owner-profile launcher apps locally. It can auto-add games
identified by Android or listed in Game Space; search by app name or package
to add an unrecognized game. Remove excludes the app from full-speed cooling
until added again. Turning off Auto-add restricts full-speed cooling to explicit
selections. The existing Game Space minimum remains independent of boost.
Full-speed game cooling and Auto-add are on for fresh installs. Existing choices are preserved. Once enabled, a selected game must be the unlocked
foreground app on the main display and adaptive cooling must own the fan.
It requests level 5 immediately on detection; after leaving the game, the
normal downshift delay applies. No overclocking or thermal policy changes.
On an OS where name lookup fails, the picker falls back to package IDs.
The controller verifies Android game classification on foreground transitions.
Nothing in the game list is uploaded. No game is launched by the module.

Validation
----------
WebUI browser mock, fan handoff with a simulated driver, shell and ZIP checks.
Real-device enable/stop, gaming, charging, and alternate ROMs
still need user-supervised verification before broad distribution.


Charging values distinguish measured battery-pack power from the reported Android charger limit. Missing values are not estimated.


Optional ROM fan bridge: one ZIP includes both fan backends. If the built-in ROM exposes the authenticated bridge, Control Deck requests cooling through NubiaParts without changing profiles. Unpatched ROMs use the original guarded backend. A known bridge that stops responding never triggers direct takeover. No ROM or APK is replaced by this ZIP; Performance/Extreme integration requires the ROM-side bridge.


Overview includes a WHY line for the latest verified Control Deck fan decision. If no session controls the fan or status cannot be checked, it says so instead of guessing.
