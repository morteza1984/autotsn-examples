# Digital substation

A station switch and three bays in one 1 Gbit/s ring, with merging units, protection relays, breakers and a solar inverter. 26 devices, 47 streams from 250 µs measured values to 2 ms reports.

![Drawing of the network: 26 devices](network.svg)

| Devices | of them switches | Cables | Streams | Cycle |
|---:|---:|---:|---:|---:|
| 26 | 4 | 26 | 47 | 2 ms |

| File | What it is |
|---|---|
| [`digital-substation.autotsn.json`](digital-substation.autotsn.json) | the network and its streams; open it in [AutoTSN Studio](https://realtime-it.de/studio) (*Project → Open project file…*) |
| [`linux.sh`](linux.sh) | gate control lists and forwarding for Linux (`tc … taprio`, `bridge`) |
| [`netconf-yang.xml`](netconf-yang.xml) | the same after the published IEEE 802.1 YANG modules |
| [`gate-lists.json`](gate-lists.json) | the same as plain data, for your own tools |
| [`certificate.json`](certificate.json) | every rule that was checked, 4,585 in all, with its numbers |
| [`proof.lean`](proof.lean) | a proof of the schedule for [Lean 4](https://lean-lang.org): `lean proof.lean` |

Computed with the local scheduler and the default settings of AutoTSN Studio.

> **Linux:** the `tc` tool takes at most 30 gate list entries per port. 6 of 46 ports have more; they are marked in `linux.sh`, and `tc` refuses them. NETCONF/YANG and JSON have no such limit.
