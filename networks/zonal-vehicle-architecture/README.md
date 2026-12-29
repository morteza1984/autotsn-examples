# Zonal vehicle architecture

Central compute with ADAS and vehicle computers, four zone switches on a multi-gig backbone and ring, and twenty cameras, radars, lidar and by-wire ECUs: fifty streams from 125 µs camera frames to 2 ms body signals in a 2 ms cycle, small enough for switches with 256 gate entries per port.

![Drawing of the network: 30 devices](network.svg)

| Devices | of them switches | Cables | Streams | Cycle |
|---:|---:|---:|---:|---:|
| 30 | 5 | 33 | 50 | 2 ms |

| File | What it is |
|---|---|
| [`zonal-vehicle-architecture.autotsn.json`](zonal-vehicle-architecture.autotsn.json) | the network and its streams; open it in [AutoTSN Studio](https://realtime-it.de/studio) (*Project → Open project file…*) |
| [`linux.sh`](linux.sh) | gate control lists and forwarding for Linux (`tc … taprio`, `bridge`) |
| [`netconf-yang.xml`](netconf-yang.xml) | the same after the published IEEE 802.1 YANG modules |
| [`gate-lists.json`](gate-lists.json) | the same as plain data, for your own tools |
| [`certificate.json`](certificate.json) | every rule that was checked, 5,663 in all, with its numbers |
| [`proof.lean`](proof.lean) | a proof of the schedule for [Lean 4](https://lean-lang.org): `lean proof.lean` |

Computed with the local scheduler and the default settings of AutoTSN Studio.

> **Linux:** the `tc` tool takes at most 30 gate list entries per port. 9 of 48 ports have more; they are marked in `linux.sh`, and `tc` refuses them. NETCONF/YANG and JSON have no such limit.
