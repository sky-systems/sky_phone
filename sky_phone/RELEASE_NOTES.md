# Sky Phone 1.8.0

> [!WARNING]
> **For server installation, download [sky_phone-1.8.0.zip](https://github.com/sky-systems/sky_phone/releases/download/1.8.0/sky_phone-1.8.0.zip) under Assets.**
> Verify it with the [SHA-256 checksum](https://github.com/sky-systems/sky_phone/releases/download/1.8.0/sky_phone-1.8.0.zip.sha256). GitHub's source archives require a separate frontend build.

## Changes

- Run Sky Phone without a roleplay framework or inventory. Standalone mode includes a virtual phone and persistent cash and bank balances per Rockstar license.
- Let companies close when the last employee goes off duty and become Available when the first one returns. You can enable either behavior independently.
- Use Sky Voice for calls and radio, including microphone mute during calls and a receive-only secondary radio channel.
- Phone and Messages now tell players when a call or message fails because they have no signal.
- Show both SIM icons in ox_inventory directly from the phone resource.
- The database bridge now uses oxmysql exports directly. Qbox and TGIANN housing queries go through the same bridge.

## Update from 1.7.0

For older installations, follow the intervening update instructions below first.

1. Stop resources that use Sky Phone, then stop `sky_phone`. Back up the installed folder and database.
2. Extract **sky_phone-1.8.0.zip**. Replace the entire `source/` folder, including its built UI. Copy `fxmanifest.lua`, `SOURCE.txt`, the four Markdown files listed below and `sql/install.sql`. Keep your existing configuration, credentials and server peppers. Both stream folders are unchanged.
3. Update `config/locales/de.lua` and `config/locales/en.lua`. Reapply any custom wording to the bundled versions.
4. In file mode, merge the two new `Config.Companies` options from `config/config.lua` and review `Config.Calls.VoiceProvider`. With the Phone Configurator enabled, use `/phonepanel` to review your saved settings. Both company options default to off.
5. Keep `oxmysql` running before Sky Phone. Start your chosen framework, inventory and voice provider first. Run `refresh`, then `ensure sky_phone` and restart dependent resources. Startup creates `sky_phone_standalone_wallets` automatically. Use `sql/install.sql` only for fresh installations.
6. Reconnect and check phone access, your active SIM and a call between two players. If you change ox_inventory item definitions, restart the full server before checking the icons.

## Optional settings

- **Standalone** — Set both `Config.Bridge.Framework` and `Config.Bridge.Inventory` to `"standalone"` in file mode or select both under **Phone configurator → General**. Save and restart Sky Phone. With `auto`, the phone falls back to standalone if no supported framework is running. The virtual inventory disables unique devices and physical SIMs. Disable Garage unless you configure a custom vehicle table. See [installation](https://github.com/sky-systems/sky_phone/blob/1.8.0/sky_phone/INSTALL.md#standalone-mode) for starting balances and the restricted `phonemoney` command.
- **Companies** — `AutoCloseWhenNoStaffOnDuty` closes unstaffed companies at startup, when enabled and when the last employee goes off duty. Reopening requires staff on duty. `AutoOpenOnFirstDuty` sets the company to Available on the first arrival. Later arrivals preserve the current status.
- **Voice** — Calls now default to `auto`, as radio already did. Both check Sky Voice, PMA Voice, YACA and SaltyChat in that order. Existing `pma` selections also prefer a running Sky Voice. Set `Config.Calls.VoiceProvider` and `Config.Radio.VoiceProvider` to `"sky"` to select it explicitly.
- **SIM icons** — Existing local icons still work. To serve them from Sky Phone, use the `client.image` entries in the bundled `PHONE_INSTALLATION_IMPORTANT.md` examples.

## Changed shipped files

- `fxmanifest.lua`, `SOURCE.txt`, `README.md`, `INSTALL.md`, `PHONE_INSTALLATION_IMPORTANT.md` and `RELEASE_NOTES.md`
- `config/config.lua`, `config/locales/{de,en}.lua` and `sql/install.sql`
- `source/bridge/{inventory,shared}.lua`
- `source/bridge/client/{calls,framework,helpnotify,inventory,notifications,radio}.lua`
- `source/bridge/server/{database,framework,inventory,inventory_contract,permissions,voice}.lua`
- `source/bridge/server/frameworks/*.lua`, `source/bridge/server/inventory/*.lua` and `source/bridge/server/housing/{qbx_properties,tgiann}.lua`
- `source/client/{notifications,radio}.lua` and `source/server/{banking,calls,companies,db_migrate,garage,phone_configurator,radio}.lua`
- `source/shared/config_default.lua` and the rebuilt `source/html/`

[All changes since 1.7.0](https://github.com/sky-systems/sky_phone/compare/1.7.0...1.8.0)

---

# Sky Phone 1.7.0

> [!WARNING]
> **For server installation, download [sky_phone-1.7.0.zip](https://github.com/sky-systems/sky_phone/releases/download/1.7.0/sky_phone-1.7.0.zip) under Assets.**
> The GitHub source archives require a separate frontend build.

## Changes

- Choose FiveManage, Qbox CDN or a FiveManage V3-compatible custom provider for Camera photos, videos and Voice Memos. The phone remembers the provider for each upload so it can delete the file from the original service.
- Enable image-only Discord embeds for FiveManage Camera photos in the **Media uploads** admin webhook. This setting defaults to off.
- Run Sky Phone on FiveM Enhanced with Lua 5.5 and matching phone, cell tower and KnoWay assets. The release includes the Legacy assets as well.
- Clean up expired SkyPic messages, stories and spotlights in smaller database batches.

## Update from 1.6.3

For older installations, follow the intervening update instructions below first.

1. Schedule maintenance. Stop resources that use Sky Phone, then stop `sky_phone`. Back up the installed `sky_phone` folder and database.
2. Extract **sky_phone-1.7.0.zip**. Replace the complete `source/` directory and copy `fxmanifest.lua`, `LOGGING.md`, `RELEASE_NOTES.md` and `SOURCE.txt` into your installed `sky_phone` folder. Copy the complete `stream_enhanced/` folder next to `stream/`.
3. Replace `config/locales/de.lua` and `config/locales/en.lua` with the bundled versions. For customized translations, carry your wording into the new files so they include the new media provider and webhook labels.
4. In file mode, open your existing `config/media.lua`. Copy the `Provider` field above `FiveManage` and the `Qbox` and `Custom` blocks between `FiveManage` and `Import` from the bundled file. Keep your existing provider keys and import settings. Copy `CameraPhotoImageOnly = false` after `Enabled` in your existing `config/WebHooks.lua` if you manage webhook settings in that file.
5. Run `refresh`, start `sky_phone` and restart the resources that use it in their usual order. On startup, the phone adds `sky_phone_media.upload_provider` to existing databases and assigns FiveManage to existing rows. The bundled `sql/install.sql` includes the column for fresh installations.
6. Take a Camera photo and play back a short Voice Memo to check your active provider. On Enhanced, verify that the phone prop and any enabled physical cell towers appear.

## Optional settings

- With the Phone Configurator enabled, open `/phonepanel` → **Phone configurator** → **Media** → **General** to choose a provider. Set its credentials in the matching section and save with the checkmark. In file mode, set `Config.Media.Provider` to `fivemanage`, `qbox` or `custom`, fill in the matching section in `config/media.lua`, then restart `sky_phone`. Keep credentials for earlier providers configured if the phone still needs to delete files from them.
- Give your [Qbox CDN API key](https://docs.qbox.re/dashboard/cdn) access to the media types you use. Enable deletion on the key if the phone should remove files from the CDN. For a custom provider, use an HTTPS FiveManage V3-compatible file endpoint and enter the exact hostnames in `AllowedApiHosts` and `AllowedMediaHosts`.
- In `/phonepanel` → **Webhooks** → **General settings**, enable **Show camera photos without log text** to send FiveManage Camera photos as image-only embeds. Set the **Media uploads** destination under **Admin logs**. In the file, the setting is `CameraPhotoImageOnly`.

## Changed shipped files

- `fxmanifest.lua`, `LOGGING.md`, `RELEASE_NOTES.md` and `SOURCE.txt`
- `config/media.lua`, `config/WebHooks.lua` and `config/locales/{de,en}.lua`
- `source/server/{db_migrate,finance_providers,logging,logging_media,logging_settings,media,media_provider_config,memos,phone_configurator,skypic}.lua`
- `source/shared/config_default.lua` and the rebuilt `source/html/`
- `sql/install.sql` and the complete `stream_enhanced/` directory

[All changes since 1.6.3](https://github.com/sky-systems/sky_phone/compare/1.6.3...1.7.0)

---

# Sky Phone 1.6.3

> [!WARNING]
> **For server installation, download [sky_phone-1.6.3.zip](https://github.com/sky-systems/sky_phone/releases/download/1.6.3/sky_phone-1.6.3.zip) under Assets.**
> GitHub's source archives require a separate frontend build.

## Changes

- Restore the Companies inbox so employees can filter, claim and reply to service requests and service-line messages. Company settings now open in a separate Workspace screen.
- Deliver company request notifications to eligible employees with a carried phone, including when their phone is closed or locked. Customer replies on unassigned requests notify eligible employees.
- When the Camera app cannot access the microphone at the start of a video, it explains how to allow microphone access or mute it before recording.

## Update from 1.6.2

For older installations, follow the intervening update instructions below first.

1. Schedule maintenance. Stop resources that use Sky Phone, then stop `sky_phone`. Back up the installed `sky_phone` folder.
2. Extract **sky_phone-1.6.3.zip**. Replace the complete `source/` directory and copy `fxmanifest.lua`, `RELEASE_NOTES.md` and `SOURCE.txt` into your installed `sky_phone` folder.
3. Update `config/locales/de.lua`, `config/locales/en.lua` and `config/locales/es.lua` from the ZIP. If you customized them, copy `directory.categories`, `work.settingsTitle` and `work.queue` from `Nui.Apps.companies` in the matching bundled file into the same sections of your file.
4. Run `refresh` in the server console, start `sky_phone` and restart the resources that use it in their usual order.
5. Send a request to a configured company and check that an eligible employee can open it in **Companies**, claim it and reply. In **Camera** → **Video**, tap the mic icon until it is crossed out, then record a short clip and check that it appears in **Photos**.

## Changed shipped files

- `fxmanifest.lua`, `RELEASE_NOTES.md` and `SOURCE.txt`
- `config/locales/{de,en,es}.lua`
- `source/server/companies.lua`
- `source/html/` with the rebuilt phone UI

[All changes since 1.6.2](https://github.com/sky-systems/sky_phone/compare/1.6.2...1.6.3)

---

# Sky Phone 1.6.2

> [!WARNING]
> **For server installation, download [sky_phone-1.6.2.zip](https://github.com/sky-systems/sky_phone/releases/download/1.6.2/sky_phone-1.6.2.zip) under Assets.**
> GitHub's source archives require a separate frontend build.

## Changes

- Show a Feather notification when another eligible profile publishes a new post, including profiles outside your follow list. Tap the notification to open the post. Profile blocks and phone notification preferences still apply.
- Keep incoming personal and company SMS notifications when the server confirms reception before the phone's signal display updates. Tap the notification to open the conversation.
- Keep PMA Voice push-to-talk available while the phone camera is active.

## Update from 1.6.1

For older installations, follow the intervening update instructions below first.

1. Schedule maintenance. Stop resources that use Sky Phone, then stop `sky_phone`. Back up the installed resource and its database.
2. Extract **sky_phone-1.6.2.zip**. Replace the complete `source/` directory and copy `fxmanifest.lua`, `RELEASE_NOTES.md` and `SOURCE.txt` into your installed `sky_phone` folder.
3. Update `config/locales/en.lua` and `config/locales/de.lua` from the ZIP. If you customized either file, copy the new `post` entry from `Nui.Apps.feather.notifications` in the matching bundled file into that section in your file. Keep your existing settings, saved Phone Configurator values, inventory definitions and database.
4. Run `refresh` in the server console, start `sky_phone` and restart the consuming resources in their usual order.
5. With two players on different Feather profiles and the receiving phone closed, send it a text while it has reception, then publish a Feather post. Check that each notification opens the correct conversation or post. If you use PMA Voice, check push-to-talk with the phone camera active.

## Changed shipped files

- `fxmanifest.lua`, `RELEASE_NOTES.md` and `SOURCE.txt`
- `config/locales/{de,en}.lua`
- `source/client/{focus,notifications}.lua` and `source/server/{companies,feather,messages,phone}.lua`
- `source/html/` with the rebuilt phone UI

[All changes since 1.6.1](https://github.com/sky-systems/sky_phone/compare/1.6.1...1.6.2)

---

# Sky Phone 1.6.1

> [!WARNING]
> **Server installation: download [sky_phone-1.6.1.zip](https://github.com/sky-systems/sky_phone/releases/download/1.6.1/sky_phone-1.6.1.zip) under Assets.**
> GitHub's **Source code (zip / tar.gz)** archives contain developer sources without the built phone UI.

## Changes

- Fix phone opening on Qbox when `qbx_medical` reports the player alive but an older death flag is still set. The phone checks the current Medical status for Last Stand and death.

## Update from 1.6.0

For older installations, also follow the intervening release instructions below.

1. During maintenance, stop resources that consume Phone, then stop `sky_phone`. Back up `sky_phone/config/functions.lua`.
2. Extract **sky_phone-1.6.1.zip** and copy `fxmanifest.lua`, `RELEASE_NOTES.md` and `SOURCE.txt` from the new `sky_phone` folder into your installed resource.
3. If you use the bundled player checks, replace your installed `config/functions.lua` with the new file. If you customized the file, copy the new `death_keys` table and `has_death_flag` helper above `PhoneFunctions.IsDead`, then update that function and reapply your custom death checks inside it. Keep your existing cuff and opening checks.
4. Run `refresh`, start `sky_phone`, then restart consuming resources in their normal order. On Qbox, verify that an alive player can open the phone, that Last Stand blocks opening when the restriction is enabled, and that opening works again after a revive.

No SQL migration or settings update is required.

[All changes since 1.6.0](https://github.com/sky-systems/sky_phone/compare/1.6.0...1.6.1)

---

# Sky Phone 1.6.0

> [!WARNING]
> **Server installation: download [sky_phone-1.6.0.zip](https://github.com/sky-systems/sky_phone/releases/download/1.6.0/sky_phone-1.6.0.zip) under Assets.**
> GitHub's **Source code (zip / tar.gz)** and **Code → Download ZIP** contain developer sources without the built phone UI.

## Changes

- Add optional invoice and banking providers with settings in file configuration and the Phone Configurator. Existing Phone invoices and framework banking remain the defaults.
- Display and pay received Jobs Base invoices through its optional adapter. Jobs Base retains invoice ownership, payment checks and society settlement. Use Jobs Base to pay item-currency invoices and manage sent invoices and disputes.
- Personal transfers continue to use framework money once and log the completed transfer to the selected banking provider.
- Add a Quasar Banking Creator adapter for held-fund checks on personal transfers, read-only QBCore/Qbox boss company balances and transaction logging. Phone shows transactions recorded in its own statement.
- Show partially paid and expired invoices. Confirm the amount shown when the payment dialog opens. If the provider reports a changed amount, reopen the invoice before confirming. A successful bank transfer still shows as completed when its statement update fails.
- Fix VMS Housing lists and waypoints for installations where the key check returns no value. Property permissions still apply.
- Bundle the `radiotowerparts.png` inventory icon for the optional physical cell tower repair item.
- Include setup guidance and interface translations in all 16 bundled locales.

## Update from 1.5.0

For older installations, also apply the intervening release instructions below.

1. Back up the resource and database, including saved Phone Configurator settings. Keep your `config/config.lua`, `config/media.lua`, `config/WebHooks.lua`, `config/functions.lua`, server peppers, custom translations, tones, music and custom assets.
2. Schedule maintenance with players disconnected. Stop consuming Phone integrations and custom-app resources, then stop `sky_phone`. Extract **sky_phone-1.6.0.zip** into a clean `sky_phone` folder and replace the installed folder. Restore your backed-up settings and custom files. Keep the full new `source/` directory so the server loads the matching Lua and NUI.
3. Copy the bundled `config/locales/` files. If you maintain your own translations, merge the new banking, billing and Configurator strings into those translations before restoring them.
4. With SQL configuration enabled, keep the saved settings. Missing provider fields use the shipped defaults. In file mode, open your retained `config/config.lua`. Add `Provider = "framework",` directly below `Config.Banking = {` and `Provider = "phone",` directly below `Config.Billing = {`. Keep the other settings in those blocks.
5. Run `refresh` in the server console. Start Phone and its consuming integrations in their normal order before reconnecting players. Verify that the phone opens, existing invoices are visible and a small transfer works. For consumers using a phone alias, follow the [compatibility lifecycle guide](https://github.com/sky-systems/sky_phone/blob/1.6.0/sky_phone/integrations/COMPATIBILITY_LIFECYCLE.md).

The default setup continues to use framework banking and Phone invoices. Keep the existing database and inventory definitions. For VMS with item-based keys, check that `house_key` is registered and confirm that Housing still opens for a player without a key.

## Optional setup

- **Banking and invoices.** Install the selected provider update first. For Jobs Base billing, use Jobs Base 1.55.0 or a later build with its Phone adapter and billing enabled. For Quasar, use Banking Creator with the documented server exports. Then select your provider in `/phonepanel` → **Phone Configurator** → **Banking** or **Billing** and save with the checkmark. The [finance setup guide](https://github.com/sky-systems/sky_phone/blob/1.6.0/sky_phone/integrations/FINANCE.md) covers file mode, supported payment actions and society accounts. Existing invoices stay with the provider that issued them.
- **Physical tower repairs.** Copy `sky_phone/config/images/radiotowerparts.png` from the ZIP into your inventory's item image directory. If you customized the repair item ID, use the image filename your inventory definition expects. See [physical tower items](https://www.sky-systems.net/docs/scripts/free-phone/inventory-items#physical-tower-items).

## Changed shipped files

Relative to the installed `sky_phone` directory:

- `fxmanifest.lua`, `INSTALL.md`, `README.md`, `PHONE_INSTALLATION_IMPORTANT.md`, `RELEASE_NOTES.md`, `SOURCE.txt` and `integrations/{README,FINANCE}.md` — version 1.6.0, setup and package provenance.
- `config/config.lua`, `config/locales/*.lua`, `source/shared/config_default.lua` — provider defaults, translations and generated defaults.
- `config/images/radiotowerparts.png` — repair item icon.
- `source/server/{finance_providers,banking,billing,phone_configurator,public_api}.lua` — optional providers, validated settlement delegation, configuration and API capability.
- `source/bridge/server/finance_quasar.lua`, `source/bridge/server/frameworks/{qb,qbox}.lua` — Banking Creator adapter and framework-owned boss flags.
- `source/bridge/server/housing/vms.lua` — VMS key checks.
- `source/html/` — complete rebuilt UI with company balances, statement warnings and invoice status support.

[All changes since 1.5.0](https://github.com/sky-systems/sky_phone/compare/1.5.0...1.6.0)

---

# Sky Phone 1.5.0

> [!WARNING]
> **Server installation: download [sky_phone-1.5.0.zip](https://github.com/sky-systems/sky_phone/releases/download/1.5.0/sky_phone-1.5.0.zip) under Assets.**
> GitHub's **Source code (zip / tar.gz)** and **Code → Download ZIP** contain developer sources without the built phone UI. They are not the prebuilt resource.

## Changes

- Add the optional **KnoWay** robotaxi app: choose a map/GPS destination, review a fixed fare, book a pickup and start the ride after boarding. Closing the phone keeps the trip running. SkyRide remains the service for real player drivers.
- Include the **KnoWay E-Stride** vehicle (`knowayest`) with its handling and isolated seat layouts. KnoWay stays disabled by default and requires OneSync; select and test the bundled or a custom model on your server before enabling it for players.
- Keep ride ownership, fares, cancellation and refunds on the server. Existing ride controls remain available without reception; payment recovery continues while KnoWay is disabled. Uncertain payment results require operator review instead of an automatic second charge or refund.
- Add KnoWay settings to both file configuration and the Phone Configurator, with help and interface translations in all 16 bundled locales.
- Fix the Ember cryptocurrency logo.
- Include a short **INSTALL.md**, replace the outdated duplicate package README with a setup entry point, and explain the correct download in the repository, package and missing-UI console warning. Future GitHub releases show these update instructions automatically.

## Update from 1.4.1

For older installations, also follow the intervening release instructions below.

1. Back up your resource and database. Preserve `config/config.lua`, `config/media.lua`, `config/WebHooks.lua`, custom translations, all server peppers, saved Phone Configurator settings and custom files, including tones and app assets.
2. Schedule maintenance with players disconnected. Stop integrations and custom-app resources that consume Phone, then stop `sky_phone`. Extract **sky_phone-1.5.0.zip** and keep the folder named `sky_phone`.
3. Replace `fxmanifest.lua`, the complete `source/`, `data/` and `stream/` directories, `sql/install.sql` and the included Markdown/license files from the release. Keep your existing configuration and restore custom files. Replace generated `source/html/` as a complete directory so old hashed bundles do not remain mixed with the new UI.
4. Update the bundled `config/locales/*.lua` files, or copy the new KnoWay app, error and Configurator translations into your custom versions. Keep your chosen language and other saved settings.
5. With **SQL configuration enabled** (the default), retain your database settings. The new KnoWay defaults are supplied automatically; do not reset SQL or edit `source/shared/config_default.lua`. With **file configuration enabled**, open the new release's `config/config.lua`: copy `knoway = false,` from its `Config.Apps` table into the same table in your retained file, then copy the complete new `Config.Knoway = { ... }` block between `Config.Calendar` and `Config.SkyRide` into that position in your retained file. Keep the other app switches and settings unchanged.
6. Run `refresh`, start `sky_phone`, then start consuming integrations and custom-app resources in their normal order before reconnecting players. The additive migration creates `sky_phone_knoway_rides` automatically; do not manually import `install.sql` over an existing installation. Keep the fare journal even if KnoWay is disabled.
7. Reconnect and verify normal phone opening, calls/messages and saved configuration. Follow the optional KnoWay steps below only if you want to offer robotaxi rides.

No new inventory item or mandatory provider upgrade is required. Existing devices, accounts and SQL-managed configuration are retained. Integrations using compatibility aliases still require the coordinated maintenance restart described in [compatibility lifecycle](https://github.com/sky-systems/sky_phone/blob/1.5.0/sky_phone/integrations/COMPATIBILITY_LIFECYCLE.md).

## Optional: enable KnoWay

1. Enable OneSync. Remove or stop any separately installed copy of the same `knowayest` model/layouts before using the bundled vehicle; a verified custom vehicle may remain configured instead.
2. In SQL mode, open `/phonepanel` → **Phone configurator** → **KnoWay**, set **Vehicle model** to `knowayest` (or your verified model), and review the payment account, fares and refund settings. Under **Apps**, enable **KnoWay** and save with the checkmark. In file mode, set `Config.Knoway.VehicleModel`, review the same `Config.Knoway` settings, set `Config.Apps.knoway = true`, then restart Phone and its consuming integrations during maintenance.
3. Reconnect and test model streaming, passenger seats, pickup, driving, cancellation, refunds and multiplayer cleanup on your actual game build before enabling access for players. Install KnoWay from the phone's App Store if it is not already installed.

See the [KnoWay guide](https://github.com/sky-systems/sky_phone/blob/1.5.0/docs/knoway.md) for configuration and payment recovery. The bundled vehicle has [separate attribution and distribution terms](https://github.com/sky-systems/sky_phone/blob/1.5.0/THIRD_PARTY_ASSETS.md); it may not be redistributed in paid or paywalled bundles.

## Changed shipped files

Relative to the installed `sky_phone` directory:

- `fxmanifest.lua` — version `1.5.0`, KnoWay client/server entries and four vehicle metadata mounts; remove the obsolete Lua 5.4 opt-in.
- `INSTALL.md`, `README.md`, `RELEASE_NOTES.md`, `SOURCE.txt` — setup, download, update instructions and exact source reference.
- `config/config.lua`, `config/locales/*.lua`, `source/shared/config_default.lua` — KnoWay defaults, translations and generated defaults.
- `data/{vehiclelayouts,handling,vehicles,carvariations}.meta`, `stream/knowayest.yft`, `stream/knowayest_hi.yft`, `stream/knowayest.ytd`, `stream/knowayest+hi.ytd` — bundled vehicle and metadata.
- `source/client/knoway.lua`, `source/server/knoway.lua` — new ride lifecycle.
- `source/server/{admin,app_database,db_migrate,phone_configurator,nui_build_check}.lua`, `source/shared/{cellular,custom_apps}.lua`, `sql/install.sql` — app integration, persistence, validation and the missing-UI warning.
- `source/html/` — complete rebuilt UI, including KnoWay and the corrected Ember logo.

No installed files are removed or renamed outside the rebuilt NUI. The redundant repository-root `inventory_images` copies are removed; the shipped icons remain in `config/images`.

[All changes since 1.4.1](https://github.com/sky-systems/sky_phone/compare/1.4.1...1.5.0)

---

# Sky Phone 1.4.1

## Changes

- Stop emitting fabricated FiveM resource start/stop events for compatibility aliases when Sky Phone starts or stops. These events could execute unrelated resources' lifecycle handlers.
- Notify integrations through the Phone-owned `sky_phone:client:compatReady` and `sky_phone:server:compatReady` events after the compatibility exports are registered. Existing provider-specific ready notifications remain available.

## Update instructions

These steps cover upgrading from 1.4.0. For older installations, also apply the intervening release instructions.

1. Back up the resource and preserve configuration, translations, server peppers, hooks and custom files.
2. Schedule maintenance with players disconnected. Stop consuming Phone integrations and custom-app resources, then stop `sky_phone`. Extract **sky_phone-1.4.1.zip**, keeping the folder named `sky_phone`, and restore custom files.
3. Run `refresh`, start `sky_phone`, then restart consuming integrations and custom-app resources in their normal startup order before reconnecting players. Consumers using an alias such as `lb-phone` can retain stale export references after a Phone-only restart. The new ready events do not reset those caches. See [compatibility lifecycle](integrations/COMPATIBILITY_LIFECYCLE.md).

No configuration, SQL, locale, streamed-asset or dependency update is required. Existing Phone data is preserved. This update removes a confirmed lifecycle side effect; resolution of a particular customer's GTA session disconnect still requires testing in that environment.

## Changed shipped files

Relative to the installed `sky_phone` directory:

- `fxmanifest.lua` - version 1.4.1.
- `SOURCE.txt` and `RELEASE_NOTES.md` - package provenance and update instructions.
- `source/bridge/phones/shared.lua`, `source/bridge/phones/client/lifecycle.lua` and `source/bridge/phones/server/lifecycle.lua` - removal of fabricated lifecycle events and Phone-owned readiness notifications.
- `README.md` and `integrations/COMPATIBILITY_LIFECYCLE.md` - compatibility startup and restart contracts.
- `source/html/` - complete rebuilt NUI. Replace it as a unit, including generated asset filenames, and restore custom files afterward.

Frontend application source and dependency versions are unchanged; the normal release workflow rebuilds the packaged NUI. No files are removed or renamed outside the rebuilt NUI bundle. Regression tests remain outside the deployable resource.

---

# Sky Phone 1.4.0

## Changes

- Add persistent Phonepanel activity history for confirmed Phone actions, with player/app filters, stable pagination, readable local timestamps and expandable details. Recording starts with this update; earlier actions cannot be reconstructed. The existing AdminPanel permission protects reads, and local history works without a Discord webhook.
- Inspect the accounts, complete text, statuses and attachments associated with a selected player's devices in Feather, FlipTok, Picstagram, SkyPic Spotlight, SkyPic Stories and Weazel News. Scoped moderation includes drafts, archived content and private Stories. Global moderation lists published/active content; global SkyPic Stories are public and unexpired. These are authorized staff views, not a player's personalized feed or follow graph.
- Replace oversized activity cards with compact rows and matching panel controls. Remove the small heading overlines throughout the panel. Preserve the selected player when asynchronous requests finish late, and retry the page that actually failed.
- Batch the player/device directory, separate lightweight statistics polling from full bootstrap, index registered-SIM ownership and history reads, and validate only matching account-notification recipients. Matching recipients still pass the original ownership and restriction checks.
- Skip optional app startup/schema work while an app is disabled, initialize it when enabled, and return localized unavailable/initializing errors during transitions. Retain storage shared by core features and foreign keys. Keep financial settlement and refund recovery available, clear disabled radio membership, and reject new disabled-app uploads/activity without blocking cleanup.
- Add the SkyPic switch to the Phone Configurator and file configuration, enabled by default. Preserve saved SQL settings and existing app data when an app is disabled.
- Fix Flare profile-photo validation: accept one to six verified owned photos, distinguish unavailable media from ownership/provider verification failures, and allow the credential-free public FiveManage URL check after a 401/403 metadata response. Ownership, host, MIME and size validation remain enforced.
- Replace the three synthesized notification alerts with recorded sounds, retaining existing preference IDs. Align their names across the sixteen locales and the frontend fallback. Include the audio source/license notices; custom notification sounds and ringtone selection remain supported.

## Update instructions

These steps cover upgrading from 1.3.0. For older installations, also apply the intervening release instructions.

1. Back up the resource and database. Preserve configuration, translations, server peppers, hooks and custom files, including custom sounds under `source/html/sounds`.
2. Schedule maintenance and have players disconnect before stopping resources registering Phone apps and then `sky_phone`. Use **sky_phone-1.4.0.zip**, keeping the folder named `sky_phone`. Replace `fxmanifest.lua`, `SOURCE.txt`, `RELEASE_NOTES.md`, `THIRD_PARTY_NOTICES.md`, `sql/install.sql` and the complete `source/` directory, then restore custom files. Install the rebuilt NUI and Lua together, including the new notification WAV files.
3. In Lua file mode, merge `skypic = true` into `Config.Apps` in `config/config.lua`. In SQL mode, review **Phonepanel -> Phone configurator -> Apps -> SkyPic**. Missing values receive the default; existing saved values remain intact. Do not reset saved configuration. Disabling an app preserves its data and does not stop required shared storage or financial recovery.
4. Merge the Phonepanel activity/social, Flare photo-error, notification-sound and shared `Common.appDisabled`/`Common.appInitializing` entries from `config/locales/` into every language you maintain. Keep the English fallback installed. Source installations must rebuild the frontend after updating locales and sound assets.
5. The normal additive migration creates `sky_phone_activity_log` and the new indexes. No manual SQL is required for an upgrade; `sql/install.sql` remains the clean-install schema. Local history records new actions while `Config.AdminPanel.Enabled` is enabled. Batched maintenance removes records older than 30 days during mutation traffic; a backlog or idle server can retain older records longer. Disabling the panel stops new local history without deleting existing records or changing Discord logging settings.
6. With players still disconnected, run `refresh`, start `sky_phone`, then start app resources in their normal order. Reconnect players after startup so clients load the manifest and streamed Phone assets afresh. Verify Phonepanel access, player-scoped content and activity, one-to-six-photo Flare profiles, notification sounds and any app toggles you use. Existing paid rides and pending refunds must still settle when SkyRide is disabled. No mandatory framework, voice-provider or inventory-item update is required.

There is no destructive SQL migration, streamed-model change or dependency-version update. Public Phone API versions and stored notification preference IDs remain compatible. Published ZIP installations do not need Node.js or pnpm; source installations use the existing lockfile and pnpm 10.33.0.

## Changed shipped files

Relative to the installed `sky_phone` directory:

- `fxmanifest.lua` - version 1.4.0 and the activity/app-database server modules.
- `SOURCE.txt`, `RELEASE_NOTES.md` and `THIRD_PARTY_NOTICES.md` - package provenance, update instructions and recorded-audio notices.
- `config/config.lua` and `config/locales/*.lua` - the default-enabled SkyPic switch, Phonepanel/Flare/error labels and notification-sound names.
- `sql/install.sql`, `source/server/db_migrate.lua`, `source/server/app_database.lua` and `source/shared/config_default.lua` - additive history/index migrations, optional-app initialization, shared-storage dependencies and aligned defaults.
- `source/bridge/server/callbacks.lua`, `source/client/nui_server_bridge.lua` and affected `source/server/` modules - activity, social administration, batched reads, media validation and disabled-app lifecycle/settlement handling. Replace the complete `source/` directory rather than mixing Lua versions.
- `source/html/` - complete rebuilt NUI and the three new files under `sounds/notifications/`: `glass.wav`, `ripple.wav` and `triad.wav`. Replace this directory as a unit and restore custom files afterward.

No files are removed or renamed outside the rebuilt NUI bundle. Raw recording sources, frontend source, tests and repository-only verification reports remain outside the deployable resource.

Included pull requests: [#151](https://github.com/sky-systems/sky_phone/pull/151), [#152](https://github.com/sky-systems/sky_phone/pull/152), [#153](https://github.com/sky-systems/sky_phone/pull/153), [#154](https://github.com/sky-systems/sky_phone/pull/154), [#155](https://github.com/sky-systems/sky_phone/pull/155).

---

# Sky Phone 1.3.0

## Changes

- Add an optional radio HUD roster that keeps connected channel members visible. Configure separate primary and secondary talking colors; silent members stay gray. The existing talk-only mode remains the default. PMA Voice and SaltyChat now supply speaker highlights alongside Yaca.
- Keep radio rosters consistent when joining, saving configuration, disconnecting or switching channels. Ignore late configuration refreshes from an old connection and retain the correct SaltyChat channel color when another transmission ends.
- Add personal Phonepanel size controls from 80% to 160%. The percentage button resets to 100%; the local NUI cache remembers the preference without saving server settings or discarding configuration drafts.
- Add the optional TK Housing provider for personally owned properties and individual keys, entrance waypoints, permission-based door locking and key management. The server checks permissions and recipients again before each mutation. Motel restrictions remain enforced; CCTV, garage counts and membership-only job/business properties are unavailable through this provider.
- Restore Sky Cloud sign-in inside Flare after logout, including the existing profile, likes and matches. Keep complete English and German onboarding photo-button labels inside their controls.
- Add the new radio and Phonepanel labels to all sixteen bundled locales. Update Vite to 7.3.7, DOMPurify to 3.4.17 and the development dependency patches, retaining the lockfile security overrides and matching third-party notices.

## Update instructions

These steps cover upgrading from 1.2.1. For older installations, also apply the intervening release instructions.

1. Back up the resource and database. Preserve configuration, translations, server peppers, hooks and custom files, including custom sounds under `source/html/sounds`.
2. Stop resources registering Phone apps, then stop `sky_phone`. Use **sky_phone-1.3.0.zip**, keeping the folder named `sky_phone`. Replace `fxmanifest.lua`, `SOURCE.txt`, `RELEASE_NOTES.md`, `THIRD_PARTY_NOTICES.md` and the complete `source/` directory, then restore custom files. Install the rebuilt NUI and Lua together.
3. In Lua file mode, merge the new `Config.Radio.Hud` keys: `AlwaysShowMembers = false`, `PrimaryTalkColor = "#4ade80"` and `SecondaryTalkColor = "#facc15"`. Colors use `#RRGGBB`. In SQL mode, review them under **Phonepanel -> Phone configurator -> Radio -> Hud**; missing fields receive defaults while saved values are preserved. The linger duration applies only to talk-only mode.
4. TK Housing is optional. Start a version exposing the documented [server exports](https://tk-scripts.gitbook.io/docs/tk_housing/exports/server) before the phone, then select `tk_housing` in the active Housing configuration. Fresh automatic priorities include it last; existing saved priorities retain their order, so explicitly select it or add it to your priority list when needed. No other housing server needs to change providers.
5. Merge the new radio HUD and Phonepanel size entries from every language you maintain in `config/locales/`. Keep the English fallback installed. The personal size controls are in the Phonepanel header and require no server configuration.
6. Run `refresh`, start `sky_phone`, then start app resources in their normal order. Check your configured voice provider, channel changes, Flare sign-in and Phonepanel size controls. TK Housing users should also check owner/keyholder permissions, motel restrictions and key grants/revocation.

There is no SQL schema migration, new inventory item, streamed asset change or mandatory framework/voice-provider upgrade. Existing public Phone APIs remain compatible. Source installations must use the updated lockfile with pnpm 10.33.0 and rebuild the frontend; published ZIP installations do not need Node.js or pnpm.

## Changed shipped files

Relative to the installed `sky_phone` directory:

- `fxmanifest.lua` - version 1.3.0.
- `SOURCE.txt` and `RELEASE_NOTES.md` - package provenance and these update instructions.
- `THIRD_PARTY_NOTICES.md` - patched DOMPurify notice inventory.
- `config/config.lua` - new radio HUD fields and the optional TK Housing selection/priority.
- `config/locales/*.lua` - radio HUD and personal Phonepanel size labels in all sixteen locales.
- `source/bridge/client/housing/tk_housing.lua` and `source/bridge/server/housing/tk_housing.lua` - new optional housing adapters.
- `source/client/radio.lua`, `source/server/radio.lua`, `source/server/phone_configurator.lua` and `source/shared/config_default.lua` - radio state, validation and configuration defaults.
- `source/html/` - complete rebuilt NUI, locales and dependency bundles. Replace this directory as a unit and restore custom files afterward.

No files are removed or renamed outside the rebuilt NUI bundle. Frontend source, tests and repository documentation are outside the deployable resource.

Included pull requests: [#144](https://github.com/sky-systems/sky_phone/pull/144), [#145](https://github.com/sky-systems/sky_phone/pull/145), [#147](https://github.com/sky-systems/sky_phone/pull/147), [#148](https://github.com/sky-systems/sky_phone/pull/148), [#149](https://github.com/sky-systems/sky_phone/pull/149).

---

# Sky Phone 1.2.1

## Changes

- Add progress feedback and a working animation when lockpicking or repairing physical cell towers. Press **X** to cancel; interrupted actions consume no items. The server validates the duration, player state, distance and inventory before completing an action and consuming its item.
- Add `CellTowers.Props.LockpickSeconds`, defaulting to 5 seconds. Set it in Lua file mode or under **Phonepanel -> Cell towers -> Physical towers**; Phonepanel accepts 1 to 300 seconds. Existing saved configurations receive the new default while retaining their other values.
- Use supported installed help, notification and progress providers through standalone Phone bridges, with native fallbacks. Show tower completion, cancellation and error feedback without requiring another Sky resource.
- Route payphone interaction and active-call hints through the same help provider. Ending or leaving one interaction releases its own hint without clearing another interaction's prompt.
- Add the action feedback and lockpicking-duration entries to all sixteen bundled locales and rebuild the Phonepanel interface.

## Update instructions

These steps cover upgrading from 1.2.0. For older installations, also apply the intervening release instructions, including the physical tower asset update in 1.2.0.

1. Back up the installed resource and database. Preserve configuration, translations, server peppers, custom hooks and custom files, including files under `source/html/sounds`.
2. Stop resources registering Phone apps, then stop `sky_phone`. Replace `fxmanifest.lua`, `SOURCE.txt`, `RELEASE_NOTES.md`, `PHONE_INSTALLATION_IMPORTANT.md` and the complete `source/` directory from **sky_phone-1.2.1.zip**, then restore custom files. Keep the folder named `sky_phone`; install the rebuilt NUI together with the Lua changes.
3. In file mode, add `LockpickSeconds = 5` inside `Config.CellTowers.Props` in `config/config.lua`, or choose the duration you want. In SQL mode, review the new duration under **Phonepanel -> Cell towers -> Physical towers**; do not reset saved Phonepanel configuration. Physical tower props remain disabled by default.
4. Merge the new tower feedback and Phone Configurator entries from `config/locales/` into your translations. Keep both your selected language and the English fallback installed.
5. Run `refresh`, then `start sky_phone`. Start consuming app resources afterward in their normal order. Existing supported UI providers are detected automatically; installing an additional provider is optional.
6. If physical props are enabled, check lockpicking and repair completion, **X** cancellation, walking away and item consumption. Check payphone interaction and call hints with your selected UI providers.

There is no SQL schema migration, new inventory item, mandatory dependency upgrade or public API version change. Existing `LockpickItem`, `RepairItem`, `RepairSeconds` and repair job restrictions remain in use. Streamed tower assets are unchanged from 1.2.0. See the [cell tower guide](https://github.com/sky-systems/sky_phone/blob/dev/assets/cell-towers/README.md) for configuration and operation.

## Changed shipped files

Relative to the installed `sky_phone` directory:

- `fxmanifest.lua` - version `1.2.1` and the three standalone client feedback bridges.
- `SOURCE.txt` - generated source-commit reference in the release package.
- `RELEASE_NOTES.md`, `PHONE_INSTALLATION_IMPORTANT.md` - update and tower item instructions.
- `config/config.lua` - new `CellTowers.Props.LockpickSeconds` default.
- `config/locales/` - tower action feedback and Phone Configurator entries in every bundled locale.
- `source/` - timed tower actions, server completion checks, client feedback bridges, payphone hints, Phone Configurator validation/defaults and rebuilt NUI. Delete and reinsert the complete directory, then restore custom files.

No files are removed or renamed outside the rebuilt `source/html/` bundle. Tests, frontend source and the editable cell tower guide remain outside the deployable resource.

Included pull request: [#142](https://github.com/sky-systems/sky_phone/pull/142).

---

# Sky Phone 1.2.0

## Changes

- Garage vehicles stored as numeric model hashes now receive the configured vehicle preview image, including signed hashes and registered custom models. Explicit image overrides and the existing placeholder remain supported.
- New SMS notifications show the sender's saved contact name on the lock screen and notification banner. Contact lookup stays within the receiving device's local or cloud-account contacts; unknown senders keep their number. Existing notification history is unchanged.
- Load the selected server language and English fallback when needed. Reuse unchanged realtime call and broadcast snapshots while preserving chat updates, participant changes and delivery revisions.
- Add optional physical cell towers with cabinets, lockpicking, weapon damage and timed repairs. An opened cabinet consumes one configured lockpick; a successful repair consumes one configured repair part. Damaged towers stop supplying reception, while overlapping healthy towers can still provide coverage.
- Configure physical towers, destructibility, repair jobs, item names, repair time, models, offsets and door angles in Phonepanel or Lua. Physical props remain disabled by default.
- Add a current-location action to Phonepanel tower positions, company locations, SkyRide quick locations and custom payphones.
- Move the 18 default coverage sites to rooftops and hills. Matching legacy defaults are migrated; custom sites are preserved. These coordinate changes can affect coverage boundaries even when physical props are disabled.

## Update instructions

These steps cover upgrading from 1.1.7. For older installations, also apply the intervening release instructions.

1. Back up the installed resource and database. Preserve configuration, translations, server peppers, custom hooks and custom files, including files under `source/html/sounds`.
2. Schedule maintenance and have players disconnect before stopping `sky_phone` and resources registering Phone apps. Replace `fxmanifest.lua`, `SOURCE.txt`, `RELEASE_NOTES.md`, `PHONE_INSTALLATION_IMPORTANT.md`, the complete `source/` directory and the bundled `stream/` directory from the 1.2.0 package, then restore custom files. Keep the folder named `sky_phone`; install the rebuilt NUI together with the Lua and streamed assets.
3. Update `config/init.lua` and merge the new entries from the bundled locale files into your translations. The server now loads locale files on demand, so keep the selected language and English locale installed.
4. In file mode, merge the new `Config.CellTowers.Props` block and review `Config.CellTowers.Towers`. In SQL mode, use **Phonepanel -> Cell towers**; do not reset saved Phonepanel configuration. Review the migrated default coverage sites on your map before enabling physical props. Custom tower models require separate mast, hinged-door, intact-panel and damaged-panel models, with matching offsets and door angles.
5. When enabling physical towers, register `CellTowers.Props.LockpickItem` and `CellTowers.Props.RepairItem` in the active inventory catalogue and provide them through your normal distribution flow. The defaults are `lockpick` and `radiotowerparts`; they are ordinary count-based items. See the [inventory setup guide](https://www.sky-systems.net/docs/scripts/free-phone/inventory-items#physical-tower-items). `RepairJobs = {}` allows everyone to repair; set job names to restrict it. Disabling `Destructible` prevents new weapon damage but does not repair existing damage.
6. With players still disconnected, run `refresh`, then `start sky_phone` so FiveM loads the updated manifest and streamed assets. Start consuming app resources afterward in their normal order, then reconnect clients to release cached model collision.
7. Verify garage previews, saved and unknown SMS senders, the configured language and any realtime calls or broadcasts you use. Check coverage on your map. If physical props are enabled, also check cabinet access, item consumption, damage, repair timing and configured job restrictions.

There is no SQL schema migration, mandatory dependency upgrade or public API version change. Existing stored notifications are not rewritten. The new inventory items and physical tower gameplay are only required when physical props are enabled. Placement and operation details are in the [cell tower guide](https://github.com/sky-systems/sky_phone/blob/dev/assets/cell-towers/README.md).

## Changed shipped files

Relative to the installed `sky_phone` directory:

- `fxmanifest.lua` - version `1.2.0`, server locale loading and cell tower modules/assets.
- `SOURCE.txt` - generated source-commit reference in the release package.
- `RELEASE_NOTES.md`, `PHONE_INSTALLATION_IMPORTANT.md` - update and installation instructions.
- `config/init.lua`, `config/config.lua` - server locale loading support and physical tower configuration/default sites.
- `config/locales/` - new tower interaction and Phonepanel entries in every bundled locale.
- `source/` - garage previews, SMS sender labels, lazy server locales, realtime snapshots, tower gameplay, Phonepanel location actions and rebuilt NUI. Replace the complete directory and restore custom files.
- `stream/sky_phone_cell_tower.ydr`, `stream/sky_phone_cell_door.ydr`, `stream/sky_phone_cell_panel.ydr`, `stream/sky_phone_cell_panel_broken.ydr`, `stream/sky_phone_cell_towers.ytyp` - new physical tower models and archetypes.

No files are removed or renamed outside the rebuilt `source/html/` bundle. Tests, editable Blender sources, frontend source and asset validation reports remain outside the deployable resource.

Included pull requests: [#137](https://github.com/sky-systems/sky_phone/pull/137), [#138](https://github.com/sky-systems/sky_phone/pull/138), [#139](https://github.com/sky-systems/sky_phone/pull/139), [#140](https://github.com/sky-systems/sky_phone/pull/140).

---

# Sky Phone 1.1.7

## Changes

- Add Japanese as the sixteenth bundled locale, including Phone Configurator selection. Regional `ja-JP` codes resolve to `ja`; `jp` is also accepted. English remains the fallback for unknown languages.
- Accept existing phone numbers with 1 to 24 digits independently of new-SIM generation settings. Preserve leading zeroes and every digit when dialing, formatting, saving contacts and resolving calls, messages or transfers. Newly generated SIMs still follow the configured length and prefix; company service numbers remain reserved.
- Add the read-only server export `ValidatePhoneNumberChange(source, number)` and the `features.phoneNumberValidation` capability. Integrations can validate before charging; the final number change still rechecks ownership, format and availability and may fail if another change claims the number first.
- Stop abandoned CrewLink and live-broadcast views from leaving polling timers behind. Prevent overlapping timer requests and share concurrent CrewLink presence rebuilds instead of repeating full-player SQL scans.
- Reuse unchanged mirrored-screen pixels and stop JPEG header decoding once dimensions are known. Keep the existing delivery cadence, quality, input/scroll updates and animated canvas/video/CSS capture.
- Update QB/Qbox restriction metadata from framework events instead of fetching complete PlayerData on every poll. Preserve login, logout, provider restart and immediate status updates.
- Respect `Config.Bridge.Debug` for routine media-upload progress on the server and client. Warnings and errors remain visible. Align the new Japanese number-change error with the accepted number format.
- Update Vue to 3.5.42 and patch the transitive selector parser, shell quoting and development-server query parser. Rebuild the NUI and regenerate matching third-party notices; the existing `nanoid` override remains intact.

## Update instructions

These steps cover upgrading from 1.1.6. For older installations, also apply the intervening release instructions.

1. Back up the installed resource and database. Preserve configuration, translations, server peppers, custom hooks and custom files under `source/`, including `source/html/sounds`.
2. Schedule maintenance and have players disconnect before stopping `sky_phone` and resources registering Phone apps. Replace `fxmanifest.lua`, `SOURCE.txt`, `README.md`, `LOGGING.md`, `RELEASE_NOTES.md`, `THIRD_PARTY_NOTICES.md`, `integrations/NUMBER_API.md` and the complete `source/` directory from **sky_phone-1.1.7.zip**, then restore custom files. Keep the folder named `sky_phone`; install the rebuilt NUI together with the Lua changes.
3. Update `config/init.lua` and the bundled English/German locales. Add `config/locales/ja.lua` to use Japanese, or install all sixteen bundled locale files while preserving custom translations. No existing configuration default changes. In SQL mode select `ja` under **Phone configurator → General → Framework & integrations**; in file mode set `Config.Bridge.Locale = "ja"`. Do not reset saved Phonepanel configuration.
4. With players still disconnected, run `refresh`, then `restart sky_phone` so FiveM reloads the manifest. Restart consuming integrations and app resources afterward in their normal startup order, then reconnect clients. Avoid unloading the streamed Phone prop during active gameplay. Preflight consumers must check API readiness and `features.phoneNumberValidation`, preserve numbers as strings and handle the final authoritative change result. See [NUMBER_API.md](https://github.com/sky-systems/sky_phone/blob/1.1.7/sky_phone/integrations/NUMBER_API.md).
5. Verify opening/closing the phone, configured locale selection and short/long numbers with leading zeroes. If used, check occupied/reserved-number rejection, media uploads with the existing debug flag disabled/enabled, CrewLink reopen behavior and multiplayer screen mirroring.

There is no SQL schema migration, new inventory item, new custom asset requirement or mandatory dependency upgrade. The public API version stays `1.0.0`; the preflight export and capability are additive. Preflight reserves no number and does not replace the final change.

## Changed shipped files

Relative to the installed `sky_phone` directory:

- `fxmanifest.lua` — version `1.1.7`.
- `SOURCE.txt` — generated source-commit reference.
- `README.md`, `LOGGING.md`, `RELEASE_NOTES.md`, `THIRD_PARTY_NOTICES.md` — locale, logging, update documentation and regenerated dependency notices.
- `config/init.lua`, `config/locales/en.lua`, `config/locales/de.lua` — locale alias registration and number-change feedback.
- `config/locales/ja.lua` — new complete Japanese locale.
- `integrations/NUMBER_API.md` — format-independent numbers and read-only preflight.
- `source/` — framework metadata, media logging, number handling, CrewLink presence, JPEG validation and rebuilt NUI. Replace the complete directory and restore custom files.

No files are removed or renamed outside `source/html/`. Generated NUI filenames are replaced by the rebuilt bundle. Tests, frontend source and review reports remain outside the deployable resource.

[All changes since 1.1.6](https://github.com/sky-systems/sky_phone/compare/1.1.6...1.1.7)

---

# Sky Phone 1.1.6

## Changes

- Add a server API for changing the number of a player's equipped phone. Phone validates the configured number format and availability, preserves the SIM identity and other inventory metadata, and refreshes the equipped-number cache and active device after completion. Invalid, occupied or unchanged numbers return a failure result.
- Let trusted server integrations answer incoming calls and manage company call readiness through the same authoritative call flow as the phone UI. Call snapshots and local lifecycle events distinguish company service calls and confirmed connections.
- Match General settings to the Phonepanel's compact typography, fields, spacing and toggles using the shared UI controls.
- Add **Phone → Blocked GTA controls** in the Phone configurator. The defaults block the weapon wheel and weapon switching while the mobile phone is open; administrators can add, edit or remove control IDs, including clearing the list. Camera and closed-phone notification input keep their existing rules.
- Update the frontend dependency lockfile and matching third-party notices for `source-map-js` 1.2.2 and the development server's `proxy-addr` 2.0.8. The existing `nanoid` override remains in place.

## Update instructions

These steps cover upgrading from 1.1.5. For older installations, also apply the intervening release instructions.

1. Back up the installed resource and database. Preserve configuration, translations, server peppers, custom hooks and custom files under `source/`, including `source/html/sounds`.
2. Stop `sky_phone` and resources registering Phone apps. Install `fxmanifest.lua`, `SOURCE.txt`, `README.md`, `RELEASE_NOTES.md`, `THIRD_PARTY_NOTICES.md`, the complete `source/` directory and the integration guides from the **sky_phone-1.1.6.zip** release package. Restore your custom files. Keep the folder named `sky_phone`.
3. Merge the new `Config.Phone.DisabledControls` setting from the bundled `config/config.lua` into a retained file configuration. Its default is `{ 14, 15, 16, 17, 37, 99, 100, 115, 116, 261, 262 }`; `{}` disables these additional filters. In SQL mode, existing configurations receive the default when the field is absent. Edit it through `/phonepanel` → Phone configurator → **Phone** → **Blocked GTA controls**, then save with the checkmark. An explicitly saved empty or shortened list remains intact.
4. Update all fifteen bundled `config/locales/*.lua` files, or merge their new blocked-control labels and descriptions into your custom translations. Do not reset saved Phonepanel configuration.
5. Run `refresh`, then `restart sky_phone` in the server console so FiveM reloads the manifest. Restart consuming integrations and app resources afterward in their normal startup order. Number-change consumers must check `features.phoneNumberChange` and the completed result; call-control consumers must check `features.calls.externalControl`. Both require the server API to be ready. See [NUMBER_API.md](https://github.com/sky-systems/sky_phone/blob/1.1.6/sky_phone/integrations/NUMBER_API.md) and [CALL_API.md](https://github.com/sky-systems/sky_phone/blob/1.1.6/sky_phone/integrations/CALL_API.md).
6. Verify opening/closing the phone, editing and reopening the saved control list, and the normal movement/camera behavior. If an integration changes numbers, check a successful change and an occupied-number rejection with the equipped phone. If using server call controls, test actual recipients, simultaneous answers and two-way audio with two players before production use.

There is no SQL schema migration, new inventory item, asset requirement or mandatory dependency upgrade. The public API version remains `1.0.0`; capability flags identify the additive exports. A separate resource using its own key mapping or reading disabled inputs must handle its own input; the control list filters native GTA actions.

## Changed shipped files

Relative to the installed `sky_phone` directory:

- `fxmanifest.lua` — version `1.1.6`.
- `SOURCE.txt` — generated source-commit reference.
- `README.md`, `RELEASE_NOTES.md`, `THIRD_PARTY_NOTICES.md` — API/update documentation and dependency notices.
- `config/config.lua` — the new `Phone.DisabledControls` default.
- `config/locales/` — new blocked-control labels and descriptions in all fifteen bundled locales.
- `integrations/CALL_API.md` and `integrations/NUMBER_API.md` — new server API guides.
- `source/` — updated focus/configuration handling, server call/number APIs, shipped defaults and rebuilt NUI. Replace the complete directory and restore custom files.

There are no removals or renames outside `source/`. Generated NUI filenames are replaced with the rebuilt bundle as part of the complete source update. Repository tests, frontend source and audit screenshots are outside the deployable resource folder.

## Validation boundary

The number-change flow was tested on restarted local ESX with ox_inventory: an occupied number was rejected, a successful change agreed across SIM, inventory metadata, equipped-number cache and source lookup, and the managed fixture confirmed cleanup. The Phonepanel change has separately recorded local CEF/OAL control-state evidence. Automated Lua and frontend checks, theme browser tests, production builds and package/copy comparisons provide additional source and artifact evidence. Qbox gameplay, the full purchase UI, physical controller input and multiplayer call audio are not covered by these local results.

[All changes since 1.1.5](https://github.com/sky-systems/sky_phone/compare/1.1.5...1.1.6)

---

The following notes describe earlier releases.

# Sky Phone 1.1.5

## Changes

- Fix Yaca calls being rejected with "configured voice service is unavailable" when its enabled export returns numeric `1` instead of boolean `true`. Disabled and invalid provider states still block calls.
- Preserve compatibility with Yaca releases before `isEnabled` existed, and adapt older radio selectors and realtime speaking/mute APIs. Calls, speaker and mute keep using Yaca's stable server exports.
- Fix radio volume with Yaca 3.3.0's reversed export arguments. Reconnecting older Yaca no longer invokes toggle-only channel mute exports.
- Record the API changes across all 53 official tags from 1.0.0 through 3.6.0 in the [Yaca compatibility audit](https://github.com/sky-systems/sky_phone/blob/1.1.5/docs/yaca-voice-compatibility.md). This is source/API coverage; live multiplayer Yaca/TeamSpeak acceptance remains pending.

## Update instructions

These steps cover upgrading from 1.1.4. For older installations, also apply the intervening release instructions.

1. Back up the installed resource, retained configuration and custom files under `source/`, including `source/html/sounds`.
2. Replace `fxmanifest.lua`, `SOURCE.txt`, `README.md`, `RELEASE_NOTES.md`, `integrations/README.md` and the complete `source/` directory from the 1.1.5 release ZIP, then restore your custom files. The new shared `source/bridge/yaca.lua` must be installed together with the manifest that loads it. Preserve existing configuration and locale overrides.
3. Keep the intended voice resource running before Phone. Yaca requires its normal `yaca-voice` resource name; choose `yaca`, `yaca-voice` or `auto` through your existing Phone configuration/Configurator. No Yaca patch or forced Yaca upgrade is needed for this change.
4. Run `refresh`, then `restart sky_phone` in the server console so FiveM reloads the manifest. Restart resources that register external Phone apps afterward, or use a full server restart in the normal startup order.
5. With two players on a Yaca test server, accept and end a mobile/payphone call, check mute and speaker audio, reconnect both radio frequencies and move the volume slider. If using realtime microphone capture, check speaking, microphone mute/disable and Phone/provider restarts before updating players.

No configuration, Configurator, SQL, item, locale, custom asset or mandatory dependency migration is required. Dedicated secondary radio transmission still depends on Yaca's own 3.x selector support; earlier releases retain primary transmission and raw secondary reception.

## Changed shipped files

- `fxmanifest.lua` — version 1.1.5 and the shared Yaca bridge entry.
- `SOURCE.txt` — release source-commit reference.
- `README.md` and `integrations/README.md` — voice compatibility documentation.
- `RELEASE_NOTES.md` — current update instructions, with the older 1.1.1 notes retained.
- `source/bridge/yaca.lua` — new shared provider compatibility bridge.
- `source/bridge/server/voice.lua`, `source/bridge/client/radio.lua`, `source/client/realtime.lua` — adapter changes.

The CI resource package was compared against the published 1.1.4 ZIP. The rebuilt NUI files are byte-identical; there are no shipped removals or renames. Configuration, locales, SQL, assets, LICENSE and THIRD_PARTY_NOTICES keep their contents. Repository tests and audit sources are not included in the deployable resource folder.

---

The following historical notes apply to the earlier 1.1.0 to 1.1.1 update.

# Sky Phone 1.1.1

## What changed

- External app registration after closing the phone no longer saves app state without an open device session or changes the previous device's layout. The next phone opening applies the current catalog to that device.
- Improved registration compatibility for LB Phone, 17Movement, High Phone, Quasar and YSeries: function-only LB apps, supplied store metadata and screenshots, prices, job restrictions, notification suppression and permanent 17Movement uninstall requests.
- Paid and job-restricted apps enforce owning-resource server policies before installation, launch and custom storage access. Bank purchases are recorded per device and app owner; ordinary uninstall/reinstall preserves the entitlement.
- External store pages show the supplied description, developer, rating, size, banner and previews without invented version history or review counts. Installation failures have translated feedback in all 15 bundled locales.
- Database startup reads migration column metadata in bounded pages, avoiding oversized result sets while inspecting every column before schema changes.
- Expanded inventory setup documentation for all 17 adapters, including native item formats, provider version limits and the ox-only phone/SIM use handlers.

## Update from 1.1.0

1. Stop `sky_phone` and resources registering custom apps. Back up your resource and database. Preserve custom assets, Lua hooks, translations, existing configuration and all server peppers.
2. Use **sky_phone-1.1.1.zip**. Replace `fxmanifest.lua` and the complete `source` directory, including generated NUI. Keep the resource folder named `sky_phone`.
3. Merge the new app installation/access error translations into custom locales, or replace the bundled locale files.
4. For paid or job-restricted custom apps, register a matching server policy from the same owning resource using `AddCustomAppPolicy` / `UpdateCustomAppPolicy`: `store.price`, `store.allowedJobs` and/or `store.disabledJobs`. Free, unrestricted apps do not need this companion policy. See the [registration guide](https://github.com/sky-systems/sky_phone/blob/1.1.1/docs/custom-app-registration-audit.md).
5. Start Phone, then the app resources. Verify registration while closed, reopening and device switching, installation errors, restricted access and any real bank purchase/refund flow used by your apps.

No configuration reset, manual SQL migration, new inventory items, dependencies or custom assets are required. Existing SQL-managed settings remain authoritative. The new server-only purchase ledger uses the existing device-data table; factory reset keeps its existing data-deletion behavior.

Framework bank transactions and Phone SQL are separate systems. A crash or uncertain payment/refund result leaves the purchase pending and blocks another automatic charge. Reconcile against framework payment evidence before changing a pending record; the registration guide explains this boundary.

## Changed package paths

Relative to the resource directory:

- `fxmanifest.lua`
- `source/bridge/phones/client/seventeen.lua` and `source/bridge/phones/shared/{high,lb,quasar,seventeen,yseries}.lua`
- `source/bridge/server/migrations.lua`
- `source/client/custom_apps.lua`, `source/client/nui_server_bridge.lua`
- `source/server/custom_app_installations.lua` (new), `custom_app_storage.lua`, `custom_apps.lua`, `phone.lua`, `phone_persistence.lua`
- `source/shared/custom_apps.lua`
- Generated `source/html/*`
- All 15 `config/locales/*.lua` files
- `README.md`, `PHONE_INSTALLATION_IMPORTANT.md`, `RELEASE_NOTES.md`

The archive includes unchanged license notices and a `SOURCE.txt` identifying its commit, with a separate SHA-256 checksum. Configuration files, SQL schema and inventory definitions remain unchanged.

## Validation boundary

Frontend unit tests, Lua contracts, light/dark browser tests, production builds, archive inspection and local ESX/Qbox copy checks provide automated/source evidence. Restarted FiveM/CEF/OAL, real database concurrency, real framework payments/refunds and vendor startup timing still require in-game verification; no live runtime result is claimed.

[All changes since 1.1.0](https://github.com/sky-systems/sky_phone/compare/1.1.0...1.1.1)
