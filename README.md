# TSN example networks for AutoTSN Studio

Example networks for **Time-Sensitive Networking (TSN)**, from a production line to an aircraft: topology and streams as plain JSON, together with finished **IEEE 802.1Qbv gate control lists** for Linux (`tc … taprio`) and NETCONF/YANG, and a certificate for every schedule.

Use them to try TSN configurations, to compare schedulers, for teaching, or as a starting point for your own network.

They were made with [AutoTSN Studio](https://realtime-it.de/studio), which plans, checks and configures TSN networks. It runs in the browser, is free, and needs no sign-up and no installation.

[![AutoTSN Studio: the schedule of the production line](images/autotsn-studio-schedule.jpg)](https://realtime-it.de/studio)

## The networks

<!-- networks:start -->
| Network | Devices | Streams | Schedule |
|---|---:|---:|---|
| [Industrial production line](networks/industrial-production-line/) | 42 | 50 | windows for all streams |
| [Factory floor, eight lines](networks/factory-floor-eight-lines/) | 333 | 384 | windows for all streams |
| [Zonal vehicle architecture](networks/zonal-vehicle-architecture/) | 30 | 50 | windows for all streams |
| [Three-car train](networks/three-car-train/) | 31 | 48 | windows for all streams |
| [Avionics with two networks](networks/avionics-with-two-networks/) | 24 | 48 | windows for all streams |
| [Aircraft, no common clock](networks/aircraft-no-common-clock/) | 24 | 56 | no fixed send times, no common clock |
| [Digital substation](networks/digital-substation/) | 26 | 47 | windows for all streams |
| [Production cell (challenging)](networks/production-cell-challenging/) | 14 | 13 | an open task, without a schedule |
<!-- networks:end -->

Every folder has its own description and a drawing.

## Open a network

1. Download a file that ends in `.autotsn.json`.
2. Open [AutoTSN Studio](https://realtime-it.de/studio), then *Project → Open project file…*
3. Go to *Schedule* and run the local scheduler. The network stays on your computer.

You can change everything: add devices, draw cables, edit streams, and export the files again.

## Use the data in your own tools

A project file is plain JSON. The interesting parts:

| Part | Content |
|---|---|
| `nodes` | devices: `id`, `data.kind` (`switch`, `station`, …), number of ports |
| `edges` | cables: both ends with their ports, `data.bandwidth` in Mbit/s, `data.length` in metres |
| `streams` | `talker`, `listener`, `route`, `size` in bytes, `period`, `latency` and `jitter` in µs |

For example, the streams with the shortest periods:

```bash
jq -r '.streams | sort_by(.period)[:5][] | "\(.id) \(.talker) → \(.listener): \(.size) B every \(.period) µs"' \
  networks/industrial-production-line/industrial-production-line.autotsn.json
```

The formats are described in the JSON Schemas in [`schemas/`](schemas/) and explained in the [network model reference](https://realtime-it.de/autotsn/model). You can also connect a scheduler of your own to the studio.

## Check a schedule yourself

You do not have to trust our scheduler. Every schedule comes with

- a **certificate** that lists every rule instance with both sides of the inequality and the margin between them, and
- a **proof** for the proof assistant [Lean 4](https://lean-lang.org), for every schedule with fixed send times: `lean proof.lean`.

What is checked, what is assumed about the hardware and what is not covered: [verifiable schedules](https://realtime-it.de/autotsn/verification).

## Good to know

- **Not tried on hardware.** The files were checked by calculation and read back against the schedule. We have not loaded these examples into real switches. Try them on a test network first.
- **Names of ports** such as `SW-1-p2` are the studio's. Your devices call them differently; rename them in the studio before you export.
- **Clocks:** gate control lists only line up when all devices are synchronised, for example with `ptp4l`.
- The networks are made up. They are modelled on typical installations, not copied from a customer.

## Learn more

- [Gate control lists for Linux, line by line](https://realtime-it.de/autotsn/linux-taprio)
- [Redundancy with IEEE 802.1CB](https://realtime-it.de/autotsn/redundancy)
- [Simulating failures in TSN networks](https://realtime-it.de/autotsn/fault-simulation)
- [TSN without clock synchronisation](https://realtime-it.de/autotsn/without-clock-synchronisation)

## Questions

Open an issue, or write to [RealtimeIT](https://realtime-it.de/contact). We develop TSN prototypes and give [training courses](https://realtime-it.de/training).

## License

[CC BY 4.0](LICENSE): you may use, change and share the content of this repository, also commercially, if you name the source, for example:

> TSN example networks, RealtimeIT, https://realtime-it.de

The license covers this repository only, not AutoTSN Studio, and not the names and logos of AutoTSN and RealtimeIT.
