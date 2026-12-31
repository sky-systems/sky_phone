# Phone integrations

Optional banking and invoice providers are configured in Phone. See the
[finance setup guide](FINANCE.md) for supported providers, required updates and limits.

## Phone battery

The [optional battery](../PHONE_INSTALLATION_IMPORTANT.md#optional-phone-battery)
starts at 100% per IMEI. Only the equipped phone drains, including while its
screen is off. Switching phones, leaving the server or disabling the feature
ends charging and preserves the level. With multiple phones, use the intended
phone item first. Even a failed open at 0% selects it for the power bank.

### Client exports

Read the latest server update for the local phone. Before synchronization,
after a device is removed or when disabled, these return 100, false and false.

```lua
local phone = exports["sky_phone"]
local percent = phone:GetBattery()
local connected = phone:IsCharging()
local empty = phone:IsPhoneDead()
```

### Server exports

Use the player's numeric server ID. Calls can yield while resolving a device.
Wait for `IsApiReady()` to avoid `nil, "api_not_ready"`.
`GetApiCapabilities().features.battery` reports API support on either side.

```lua
local phone = exports["sky_phone"]
local percent = phone:GetBattery(source) -- integer 0–100, nil without a phone, 100 when disabled
local connected = phone:IsCharging(source) -- boolean
local empty = phone:IsPhoneDead(source) -- boolean, true only at 0%
```

Only server scripts can change charge. Check permission and proximity in your
own charger before starting it. Stop charging when the player leaves its range.

```lua
local started = exports["sky_phone"]:ToggleCharging(source, true)
-- When the charging session ends
local stopped = exports["sky_phone"]:ToggleCharging(source, false)
```

`ToggleCharging` requires a boolean. Starting at full charge returns false.
At 100% charging stops automatically. A device at 0% becomes usable as soon
as it gains charge. External chargers work without a power bank.

```lua
local applied = exports["sky_phone"]:SetBattery(source, 50)
```

`SetBattery` accepts whole percentages from 0 to 100. Setting 0 closes the
phone and setting 100 stops charging. Both write exports return true on
success and false for invalid input, a missing phone or a disabled battery.

## Phone voice controls

All controls execute in `sky_phone`. No script entry, patch or extension in `pma-voice` is required.

| Provider | Mute | Speaker |
| --- | --- | --- |
| PMA | Mumble voice target 0 and input distance 0, enforced while muted | Public `setPlayerCall` export adds nearby players to the call |
| SaltyChat | `GetPlayerAlive` / `SetPlayerAlive(false)` | `SetPhoneSpeaker` |
| Yaca | `muteOnPhone` | `enablePhoneSpeaker` |

Yaca call, radio and realtime adapters cover the official API families from 1.0.0 through 3.6.0. Versions before 3.0.7 have no `isEnabled` export; a started resource uses the documented legacy path. Newer status exports accept boolean values and numeric `1`/`0`, while failures and invalid values remain unavailable with an English diagnostic. Early radio APIs use `changeActiveRadioChannel` and raw secondary reception without the newer secondary transmission selector. Joining a frequency uses Yaca's own unmuted membership instead of invoking old toggle-only mute exports. Version 3.3.0 alone uses reversed radio-volume arguments. Realtime uses current getters when available and Yaca's official speaking/mute events and speaking state otherwise.

The [Yaca compatibility audit](https://github.com/sky-systems/sky_phone/blob/1.5.0/docs/yaca-voice-compatibility.md) records exact upstream changes and runtime limits. This does not certify every TeamSpeak/plugin configuration or custom fork. No Yaca files need patching.

PMA speaker guests within three metres and the same routing bucket can both hear and speak. Players with an existing/pending phone call or a different PMA call channel are excluded. Overlapping speakers pick the closest handset (channel ID breaks ties). Walking away, disabling speaker, ending a call, disconnecting or stopping the phone releases guest membership without taking players out of a different call.

PMA mute affects all outgoing microphone audio, including proximity and radio. Incoming playback and call membership remain enabled. Unmute restores PMA's normal voice target and the current talker proximity, including voice-range changes made while muted.

SaltyChat mute uses its general alive voice state, so proximity/radio speech is also affected. Call membership remains intact. The previous state is remembered and restored on unmute/hangup/resource stop; a dead/downed player is never marked alive by the phone. Standard replicated death flags (`isDead`, `dead`, `isdead`, `inlaststand`) and server ped health are respected. A custom death resource that only writes SaltyChat's already-false state must also publish a death flag, otherwise a second false write cannot be distinguished from the phone's own mute.

Lua tests cover call membership, range/buckets, overlapping speakers, mute and state restoration. Browser tests cover supported controls and their active colors. Actual audio, including SaltyChat/TeamSpeak behavior while dead and PMA radio transmission, still needs multiplayer FiveM testing.


## Player restrictions and radio item requirement

The shared, editable checks live in `config/functions.lua`. See
[Player checks and opening cancellation](PLAYER_CHECKS.md) to customize death,
handcuffs or cancel phone opening with `PhoneFunctions.CanOpenPhone`.

All three switches default to `true`. In SQL mode, use **Phone configurator →
General → Phone use** for the two phone restrictions and the Radio detail section
for the item requirement, then save. In file mode, edit Part 2 of `config/config.lua`
and restart. The Lua hooks in `config/functions.lua` always remain file-owned.

| Setting | Effect |
| --- | --- |
| `Phone.BlockWhenDead` | Blocks phone use during death, unconsciousness and laststand; ends ringing/active calls, video calls, livestreams and both radio frequencies. |
| `Phone.BlockWhenCuffed` | Applies the same restrictions while handcuffed. |
| `Radio.RequirePhoneItem` | Requires `Phone.Item` at manual/automatic radio join. Losing the last phone disconnects both frequencies, including background radio. |

Generic death and restraint flags are normalized by the phone. General `invBusy`, `inv_busy` and `busy` flags do not indicate death or cuffs. Other Sky resources are not queried.

QBCore and Qbox read `isdead`, `inlaststand` and `ishandcuffed` from player metadata using their player APIs. ESX reads its player data/death events and replicated state. Legacy `esx_policejob` sets the ped handcuff flag: `IsPedCuffed` handles cuff/uncuff, automatic cuff expiry and resource restarts without guessing a toggle event. Legacy ESX statuses without a server API are reported only for the sending player; a client clear cannot override server metadata, replicated state or server ped health. This compatibility fallback is not an anti-cheat authority.

Status changes close the UI and release call/camera focus locally. Server checks reject new operations and remove existing sessions, calls and radio membership. PMA speaker guests who are dead/cuffed are excluded. SaltyChat mute restoration also reads medical state independently of the restriction switches; `SaltyChat_IsAlive = false` alone is never considered death.

Radio membership is cleared using PMA `setPlayerRadio(source, 0)`, SaltyChat `SetPlayerRadioChannel(source, "", true/false)` and Yaca `setPlayerRadioChannel(source, 1/2, "0")`. The client also clears provider channels, HUD, speaker state and pending joins. Forced disconnect clears the saved auto-rejoin frequencies; revival does not automatically resume a call or radio session.

Radio joins and connected radio users are checked through the inventory adapter. The background interval is one second. With the optional battery enabled, radio checks the equipped device for charge even when `Radio.RequirePhoneItem` is off. If both settings are off, radio skips inventory checks. State polling uses 250 ms locally, 500 ms for open phone sessions and the existing one-second call/live checks. Configuration changes apply immediately through Phonepanel and persist in SQL.

Run `tests/player_restrictions.lua`, `tests/server_calls_ring_all.lua`, `tests/client_radio_restrictions.lua` and `tests/phone_configurator.lua` with Lua 5.4 from the repository root. The tests cover transitions, missing items, delayed joins, provider cleanup and SQL configuration roundtrips. Verify actual audio and job transitions with two players in FiveM before deployment.
