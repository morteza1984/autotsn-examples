# Industrial production line

A U-shaped assembly line: main control cabinet and eight stations in one 1 Gbit/s ring, with line and press PLCs, safety controller, servo drives, three robots, cameras, welding, test and remote I/O. Forty-two devices, fifty streams from a 250 µs servo loop to 2 ms HMI data.

![Drawing of the network: 42 devices](network.svg)

| Devices | of them switches | Cables | Streams | Cycle |
|---:|---:|---:|---:|---:|
| 42 | 9 | 42 | 50 | 2 ms |

| File | What it is |
|---|---|
| [`industrial-production-line.autotsn.json`](industrial-production-line.autotsn.json) | the network and its streams; open it in [AutoTSN Studio](https://realtime-it.de/studio) (*Project → Open project file…*) |
| [`linux.sh`](linux.sh) | gate control lists and forwarding for Linux (`tc … taprio`, `bridge`) |
| [`netconf-yang.xml`](netconf-yang.xml) | the same after the published IEEE 802.1 YANG modules |
| [`gate-lists.json`](gate-lists.json) | the same as plain data, for your own tools |
| [`certificate.json`](certificate.json) | every rule that was checked, 6,167 in all, with its numbers |
| [`proof.lean`](proof.lean) | a proof of the schedule for [Lean 4](https://lean-lang.org): `lean proof.lean` |

Computed with the local scheduler and the default settings of AutoTSN Studio.

> **Linux:** the `tc` tool takes at most 30 gate list entries per port. 13 of 66 ports have more; they are marked in `linux.sh`, and `tc` refuses them. NETCONF/YANG and JSON have no such limit.
