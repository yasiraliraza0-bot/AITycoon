# AI Tycoon — Hardware and Infrastructure

Phase 6 infrastructure lets a company buy historical hardware, assemble and host servers, rent cloud capacity, build and expand data centers, and track the resulting operating costs. All rules live in `Scripts/Infrastructure/Infrastructure.gd`; definitions and balance values live in `Data/hardware.json`. The UI only issues commands and renders results.

## Files

| File | Purpose |
| --- | --- |
| `Data/hardware.json` | Global constants, local office site, cloud pricing, component/server/rack/data-center catalogue, release dates. |
| `Scripts/Infrastructure/Infrastructure.gd` | Static domain rules, validation, metrics, costs, daily wear, save/load of hardware state. |
| `Scripts/UI/InfrastructurePages.gd` | Infrastructure screens (statistics, inventory, catalogue, servers, data centers, cloud, expenses). |
| `Tests/run_infrastructure.gd` | Automated checks for purchasing, upgrades, capacity, costs, cloud, data centers and saves. |

## Starting point

A new company starts with no hardware and no infrastructure bills. The base "office computer" capacity is `baseline_compute` (10 CU) and active research uses `research_demand` (10 CU), so research runs at exactly the normal speed until hardware or other compute demand changes the balance. This keeps existing Phase 1/2 balance and tests unchanged.

## Catalogue and historical availability

Every component, server, rack, data-center type and cloud contract can carry a `"release"` value in `YYYY-MM` form (first day of that month). Items cannot be bought before that in-game date; the Catalogue and Cloud tabs show the release date instead of a Buy button. The timeline starts in January 2014 and progresses through later CPU, GPU, memory, storage, networking and cloud generations.

Component categories (`cpu`, `gpu`, `ram`, `storage`, `network`) each define:

- `price`: one-off purchase cost (ledger category `infrastructure`).
- `performance`: CPU/GPU compute score, or speed score for storage.
- `capacity`: GB (RAM or GPU memory), TB (storage) or Gbps (network).
- `power`: watts added to the server while installed.
- `upkeep`: daily maintenance dollars while installed.
- `reliability`: 0–1 multiplier on the server's uptime.
- `release`: availability month.

Spare parts are stored in `company.components` as `{component_id: count}`. Selling a spare pays `resale_rate` (30%) of its price into the ledger as revenue.

Servers (`hw.servers`) define price, rack height in U (`capacity`), chassis power, daily upkeep, base reliability, slot counts per component category, and release date. Racks (`hw.racks`) define height in U, rack power strip limit, overhead power, upkeep, reliability and price.

## Servers and computing capacity

Buying a server creates an unplaced server with empty slots and 100% condition. A server needs parts installed before it produces compute:

- `raw = cpu_performance * cpu_weight + gpu_performance` (0 without a CPU).
- RAM must cover GPU memory (`ram_gb >= vram_gb * ram_per_gpu_vram`), networking must cover `raw * network_gbps_per_compute`, and storage must cover `raw * storage_tb_per_compute`; otherwise those ratios scale compute down and the server reports the bottleneck.
- A condition multiplier (`0.35 + 0.65 * condition/100`) applies.
- The server must be placed in a rack, the rack must be placed in the office server room or a data center, and reliability is `server_reliability * average(part reliability) * rack_reliability * site_reliability`.
- `effective = raw * min(ram, network, storage ratios) * condition_factor * reliability`.

Only hosted servers add capacity. Unplaced servers and racks still cost upkeep but produce nothing and still consume a rack's units and power if installed in an unplaced rack.

### Installing and upgrading

`install_component(company, hw, server_id, comp_id)` consumes a spare part. When all slots of that category are full, installing a strictly better part (higher compute score for CPU/GPU, higher capacity for RAM/storage/network) swaps out the weakest installed part, which returns to spares. Weaker or equal parts are rejected. Installing checks rack power-strip, site power and site cooling limits before committing; removing a part (`remove_component`) returns it to spares.

### Racks, power and sites

- A rack holds servers up to its U capacity and its own power strip limit (`power_capacity`).
- A site (office server room or a data center) limits the number of placed racks (`racks`), total power draw (`power_w`) and cooling (`cooling_w`). Moving a rack with servers already inside checks the destination site limits.
- The office server room is cheap but limited to one rack and 4,000 W.
- Racks and servers can exist unplaced (`LOCATION_UNPLACED`); moving a rack there removes its site load but keeps upkeep.

### Repair, wear and decommissioning

Hosted servers lose `wear_per_day` (scaled 0.5–1.0 by overall utilisation) each day of simulation in `Infrastructure.advance_day`, called from `Simulation.advance_day` after finance. `repair_server` restores condition to 100% for `ceil((100 - condition)/100 * server.price * repair_fraction)` charged to the `maintenance` ledger category. `decommission_server` returns every installed part to spares and pays salvage value scaled by condition into revenue.

## Research speed and compute demand

`Simulation.compute_demand(c)` is `research_demand` while research is active and unfinished, plus `c.extra_compute_demand` (the hook for future product/market systems). `Simulation.research_speed(c)` already includes `Infrastructure.research_compute_factor`:

- `capacity >= demand`: multiplier `1.0 + surplus_factor * min(1, (capacity - demand) / demand)`, capped at `1 + surplus_factor` (35% faster).
- `capacity < demand`: multiplier `0.5 + 0.5 * capacity / demand` (slows toward 50%).
- Zero demand leaves the multiplier at 1.0.

For the Research System (Claude's assignment, not modified here), call `Infrastructure.research_compute_factor(c, hardware, demand)` with whatever demand the research project needs, or add product demand through `extra_compute_demand`. `Infrastructure.total_capacity(c, hw)` returns current capacity. These are pure functions over company state.

## Cloud services

`Data/hardware.json` defines `cloud.payg` (on-demand units, price per unit-day, step, max units, reliability) and `cloud.contracts` (monthly reserved contracts with release dates, max 4 active).

- On-demand: the player sets a maximum burst (`cloud_payg_units`, step 5, 0–120). Only units actually needed after owned servers and reserved contracts are billed: `price_per_unit_day` per effective unit-day. Capacity is scaled by cloud reliability.
- Reserved contracts: fixed monthly price, billed daily as `round(monthly_cost / 30)` regardless of use; each contract adds `units * reliability` capacity. Cancelling removes it from the next day's billing. Contracts unlock over time and duplicate or over-limit subscriptions are rejected.
- Hybrid use is automatic: owned capacity is consumed first, then reserved contracts, then on-demand up to the configured limit. `summary()` reports coverage so capacity shortfalls are visible in the UI.

## Data centers

Data-center types (`colocation_cage`, `warehouse_dc`, `hyperscale_dc`) each have three levels. Constructing buys level 0; `expand_datacenter` pays the next level's cost up to the maximum. Each level defines rack slots, power capacity, cooling capacity, reliability and daily upkeep; the type sets the electricity rate ($/kWh) and PUE. Construction and expansion are recorded as `infrastructure` expenses; daily upkeep is recorded as `maintenance`.

## Operating costs and ledgers

`Infrastructure.operating_costs` computes:

- Server, part and rack upkeep plus data-center upkeep → `maintenance` (reduced by the office infrastructure/savings staff effect in `Simulation.daily_costs`, like existing office upkeep).
- Electricity = site watts × 24 / 1000 × site $/kWh; cooling = electricity × (PUE − 1) → `utilities`.
- Reserved contract daily price + on-demand metered cost → `cloud`.

`Finance.CATEGORIES` gained `infrastructure`, `cloud` and `utilities`. Purchases, construction and expansion go to `infrastructure`; spare salvage, decommission salvage and contract/on-demand costs go to their respective ledgers. The Finance page and Infrastructure Expenses tab display all categories.

## UI

The **Infrastructure** page in the side navigation is a tabbed screen (`Game.infra_tab`):

- **Overview**: capacity, demand, utilisation, research speed, reliability, power, hardware totals and today's infrastructure costs.
- **Hardware**: spare components with sell buttons (buying is in Catalogue), owned servers with decommission, owned racks with move controls.
- **Catalogue**: CPU / GPU / RAM / Storage / Network / Servers / Racks with prices, stats, release dates and Buy buttons when available.
- **Servers**: per-server condition, compute metrics, power, repair, decommission, rack placement, installed parts (remove) and spare installation.
- **Data centers**: office server room limits, owned data centers with expand and rack lists, and construction options.
- **Cloud**: current cloud capacity/cost, on-demand controls, and contract subscribe/cancel buttons.
- **Expenses**: infrastructure cost breakdown, total daily running costs, and all finance ledger categories.

All buttons call `Game.run()` which dispatches to the static `Infrastructure` commands and shows their error message; there are no placeholder controls.

## Save format

The unified save version 4 stores `components`, `servers`, `racks`, `data_centers`, `cloud_payg_units`, `cloud_contracts` and `next_infra_id` alongside the Phase 5 marketing state. Infrastructure was originally introduced as an infrastructure-only version 3 layout; loading a version 3 save detects whether it is the marketing layout, the infrastructure layout or both, keeps whichever state is present and fills the missing block with defaults. Version 1 and 2 saves load with empty infrastructure, default marketing state and new ledger categories defaulted to zero. Migrated saves are rewritten as version 4 on the next save. Version 4 saves are validated on load: both blocks must be present, and ids, model references, rack locations, slot lists, component categories, condition, cloud limits, contract ids and `next_infra_id` ordering are checked; any violation rejects the save with a warning.

## Known limitations and balance notes

- Investment offers, equity, loans and acquisitions from Phase 6 are not implemented yet.
- Only research currently consumes compute capacity; products and markets can use the `extra_compute_demand` hook later.
- Wear is a simple daily condition loss; there is no random failure event or parts failure model yet.
- Operating costs are rounded to whole dollars per day in `Simulation.daily_costs`, so fractional upkeep/electricity for very small setups can round to zero or one dollar.
- Balance values (`Data/hardware.json`) are an initial pass and have not been tuned through long playtests.
- Opening the project in the Godot editor may re-import assets and touch `.import`/`project.godot`; do not commit those generated changes.

## Products
Products use the same capacity as research. A development or update only occupies compute while it has a team and a budget. When demand exceeds capacity, development slows and released products lose reliability.
