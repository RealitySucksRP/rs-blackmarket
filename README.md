# RS Black Market — 1.2.6

<p align="center">
  <a href="https://reality-sucks-rp-webstore.tebex.io/package/7506182"><img src="https://dunb17ur4ymx4.cloudfront.net/packages/images/75cf8f115f8ff0542a122ed90c280209813a7f2d.png" alt="RS Black Market cover showing the dealer terminal and shopping cart" width="900"></a>
</p>

<p align="center">
  <a href="https://github.com/RealitySucksRP/rs-blackmarket/releases/latest/download/rs-blackmarket.zip"><img src="https://img.shields.io/badge/DOWNLOAD-ZIP-238636?style=for-the-badge" alt="Download RS Black Market ZIP from GitHub"></a>
  <a href="https://reality-sucks-rp-webstore.tebex.io/package/7506182"><img src="https://img.shields.io/badge/GET%20RS%20BLACK%20MARKET-TEBEX-e86621?style=for-the-badge" alt="Get RS Black Market on Tebex"></a>
  <a href="https://youtu.be/IRbK0EHCSSY"><img src="https://img.shields.io/badge/WATCH-VIDEO%20PREVIEW-a82424?style=for-the-badge" alt="Watch the RS Black Market video preview"></a>
</p>

<p align="center">
  <a href="https://reality-sucks-rp-webstore.tebex.io/category/free-scripts"><img src="https://img.shields.io/badge/FREE-SCRIPTS-238636?style=flat-square" alt="Browse free scripts"></a>
  <a href="https://realitysucksrp.github.io/"><img src="https://img.shields.io/badge/RS-WEBSITE-202830?style=flat-square" alt="RealitySucksRP website"></a>
  <a href="https://reality-sucks-rp-webstore.tebex.io/"><img src="https://img.shields.io/badge/TEBEX-STORE-b55418?style=flat-square" alt="RealitySucksRP Tebex store"></a>
  <a href="https://discord.gg/e9V3rPHySx"><img src="https://img.shields.io/badge/JOIN-DISCORD-5865F2?style=flat-square" alt="Join the RealitySucksRP Discord"></a>
  <a href="https://www.youtube.com/@RealitySucksRP"><img src="https://img.shields.io/badge/RS-YOUTUBE-a82424?style=flat-square" alt="RealitySucksRP YouTube channel"></a>
  <a href="https://github.com/RealitySucksRP/rs-blackmarket"><img src="https://img.shields.io/badge/VIEW-GITHUB-30363d?style=flat-square" alt="RS Black Market GitHub repository"></a>
</p>

A cinematic black-market dealer and configurable shopping cart for FiveM. This package is supplied with **readable Lua, HTML, CSS, and JavaScript source** under the included free-use license.

## Screenshot gallery

| **Dealer storefront** | **Tools and components** |
|:---:|:---:|
| <a href="https://dunb17ur4ymx4.cloudfront.net/packages/images/f3d966a276bd7a084f77add515a20bdde9b9af2f.png"><img src="https://dunb17ur4ymx4.cloudfront.net/packages/images/f3d966a276bd7a084f77add515a20bdde9b9af2f.png" alt="Dealer storefront" width="410"></a> | <a href="https://dunb17ur4ymx4.cloudfront.net/packages/images/e44debe09fd058a28d751db314f6c4591a8eb442.png"><img src="https://dunb17ur4ymx4.cloudfront.net/packages/images/e44debe09fd058a28d751db314f6c4591a8eb442.png" alt="Tools and components" width="410"></a> |

| **Vehicle mods** | **Cart and checkout** |
|:---:|:---:|
| <a href="https://dunb17ur4ymx4.cloudfront.net/packages/images/8b3077acb788d9400541563e5b17a38521c81f36.png"><img src="https://dunb17ur4ymx4.cloudfront.net/packages/images/8b3077acb788d9400541563e5b17a38521c81f36.png" alt="Vehicle mods" width="410"></a> | <a href="https://dunb17ur4ymx4.cloudfront.net/packages/images/ff0e40cdc8d39a8c60704b544bda4bd795af7cbe.png"><img src="https://dunb17ur4ymx4.cloudfront.net/packages/images/ff0e40cdc8d39a8c60704b544bda4bd795af7cbe.png" alt="Cart and checkout" width="410"></a> |

## Requirements

- FiveM server running GTA V Legacy or Enhanced with OneSync enabled.
- `ox_lib` started before `rs-blackmarket`.
- Qbox, QBCore, or ESX with a supported money/inventory provider. Qbox is preferred when detected.
- Optional: `ox_inventory`, `qb-inventory`, `qs-inventory`, `ox_target`, `qb-target`, and `rs-vehiclecrime` as applicable. Each integration requires its own installed and correctly configured resource.

**Compatibility:** The manifest supports both GTA V builds. Validate your actual framework/inventory combination on the target build; a manifest declaration alone is not a live test.

## Install

1. Extract the single `rs-blackmarket` folder into your FiveM server's resources directory.
2. In `shared/config.lua`, configure the catalog, item names, prices, stock, jobs, security distances, and `Config.Payment.mode`. Supported payment modes are `cash`, `bank`, `item`, and `none` (for tests/free purchases only).
3. In `server/locations.lua`, configure each dealer's coordinates, heading, model and optional routing bucket. Default bucket is `0`.
4. Register every configured item in the chosen inventory provider. The resource does **not** create your inventory items or their icons.
5. Start framework/inventory/`ox_lib` before the resource. Add this to `server.cfg`:

   ```cfg
   ensure ox_lib
   ensure rs-blackmarket
   ```

   Start an optional `rs-vehiclecrime` resource before `rs-blackmarket` if you use that integration.
6. Test at least one purchase and a multi-item purchase in a staging server before releasing to players.

## What you can customize

- `shared/config.lua`: categories, catalog items, labels, item quantities, prices, accepted currency, access/security options and optional features.
- `server/locations.lua`: dealers, coordinates, headings, routing buckets.
- `web/`: local NUI, images, video backgrounds and intro cutscene.
- `bridge/`: framework and inventory provider integrations; edits here require testing.

All Lua source is readable. This is **not** an encrypted/escrowed package.

## Current operation and limitations

- Prices, purchase totals, quantity limits, dealer authorization and stock reservations are verified on the server.
- A session is valid for 180 seconds and is periodically renewed during browsing after rechecking location, player state and routing bucket.
- If a multi-item delivery fails, the resource attempts to reverse item grants and refund undelivered items. It prints an unconditional `CRITICAL` warning when compensation is incomplete; server staff must reconcile those cases.
- Purchases are **not** durably journaled: a crash, disconnect or provider reporting a wrong result may leave an unresolved transaction. Do not advertise crash-safe or fully atomic transactions.
- Stock is memory-resident and **resets on restart**. There is no stock persistence database.
- `ox_inventory` combined weight checks are available. Combined slot/weight validation on other providers is not guaranteed; test each provider's inventory-full behavior.
- `markedbills` appears in the default catalog at **$3,000**. Check any scripts that redeem or launder this item; disable or reprice it before deployment if redemption creates profit.
- Use `rsblackmarketdiag` in player F8 and server console to inspect synchronization, callbacks and sessions. Keep `Config.Debug` disabled in production unless investigating a specific issue.
- Local H.264 videos are included. The UI unloads video resources when closed. No third-party streaming is required.

## Testing and updates

Before publishing changes, validate: multiple buyers purchasing the final stock, inventory-full behavior, failed payment, multi-item delivery failure, refund failure, different routing buckets, an open market for over four minutes, restart and disconnect cleanup. Test Legacy and Enhanced separately.

Use `refresh` and `restart rs-blackmarket` after replacing the resource. Back up custom config files before upgrading.

## License

See `LICENSE`. The free package grants access to source for private server customization; redistribution, rehosting and resale of the source are not permitted without permission. It is not an OSI open-source license.

Developer: RealitySucksRP — Reality Sucks Scripts.
