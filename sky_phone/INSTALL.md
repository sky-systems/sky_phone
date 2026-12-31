# Sky Free Phone — Installation

Use the published **release package** with its built UI. GitHub's automatic Source code ZIP is not the installed package. Copy the complete `sky_phone` folder into `resources/`; keep its name. Stop another phone resource handling the same item.

Sky Phone requires `oxmysql`. For calls and radio, start Sky Voice, PMA Voice, YACA or SaltyChat. Use ESX, QBCore or Qbox with a supported inventory, or follow the [standalone setup](#standalone-mode) to run without either.

1. If using an inventory resource, register the phone item and, when physical SIM mode is enabled, `sky_phone_sim_registered` and `sky_phone_sim_anonymous`. Use your inventory's exact definitions and copy `config/images` icons. Unique devices/SIMs require supported metadata handling. **The ox use exports belong only in ox_inventory.**
2. Put both lines before Phone starts in `server.cfg`:

```cfg
add_ace resource.sky_phone command.add_ace allow
add_ace resource.sky_phone command.remove_ace allow
```

3. Start `oxmysql` and your selected providers, then `ensure sky_phone`. Verify that administrator ACE membership matches `Config.CommandPermissions`.
4. With `Config.PhoneConfigurator.Enabled = true`, use `/phonepanel > Phone configurator`. Check framework, inventory, language, phone/SIM/unique-device mode and voice, then save with the checkmark. Managed Part 2/media file values are ignored in SQL mode. Part 1 remains file-owned.
5. Fully restart after startup permission/provider changes and reconnect. Migrations normally run automatically; a manual SQL import is not required. Test item use, SIM/device identity, a two-player call/message and persistence.

Back up SQL/configuration and persistent files before updating. Merge settings and retain devices/accounts. Complete provider compatibility checks before enabling unique devices or physical SIMs.

## Standalone mode

To run without a framework or inventory, start `oxmysql` and your voice provider before `sky_phone`. Under **/phonepanel → Phone configurator → General**, select `standalone` for both framework and inventory, save and restart Sky Phone. In file mode, set `Config.Bridge.Framework` and `Config.Bridge.Inventory` to `"standalone"`. With automatic detection, Sky Phone uses standalone mode if no supported framework has started. It selects the virtual inventory when it also finds no compatible inventory.

Each Rockstar license gets a virtual phone and persistent cash and bank balances. Press the phone key (default `F1`) to open it. Skip inventory item setup. The virtual inventory disables unique devices and physical SIM cards. Disable Garage unless you set `Config.Garage.System = "custom"` and supply the vehicle table and owner column.

To change starting balances for new wallets, set `sky_phone_start_cash` (default `1000`) and `sky_phone_start_bank` (default `10000`) in `server.cfg` before starting Sky Phone. Existing balances stay intact.

Run `phonemoney <player ID> <cash|bank> <amount>` in the server console for an online player. Use a negative amount to subtract funds. In-game use requires the dedicated `sky_phone.phonemoney` ACE. Only grant it to trusted administrators, for example with `add_ace group.admin sky_phone.phonemoney allow`.

## More setup guides

The phone battery is off by default. Before enabling it, [set up the reusable power bank](PHONE_INSTALLATION_IMPORTANT.md#optional-phone-battery) or provide a charging point through the server exports. The standalone inventory has no power bank.

For optional physical cell towers, copy `config/images/radiotowerparts.png` to your inventory's image directory when registering the repair item. Use the existing inventory icon for `lockpick`. [Physical tower item setup](https://www.sky-systems.net/docs/scripts/free-phone/inventory-items#physical-tower-items)

- [Full installation and compatibility](https://www.sky-systems.net/docs/scripts/free-phone/installation)
- [Provider-specific inventory definitions](https://www.sky-systems.net/docs/scripts/free-phone/inventory-items)
- [Configuration and admin access](https://www.sky-systems.net/docs/scripts/free-phone/configuration)
- [Support](https://discord.gg/sky-systems)
