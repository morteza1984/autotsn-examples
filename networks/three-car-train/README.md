# Three-car train

A 1 Gbit/s ring along three cars, with train control and protection, traction, brakes, doors and cameras. 31 devices, 48 streams from 500 µs video to 4 ms climate control.

![Drawing of the network: 31 devices](network.svg)

| Devices | of them switches | Cables | Streams | Cycle |
|---:|---:|---:|---:|---:|
| 31 | 6 | 31 | 48 | 4 ms |

| File | What it is |
|---|---|
| [`three-car-train.autotsn.json`](three-car-train.autotsn.json) | the network and its streams; open it in [AutoTSN Studio](https://realtime-it.de/studio) (*Project → Open project file…*) |
| [`linux.sh`](linux.sh) | gate control lists and forwarding for Linux (`tc … taprio`, `bridge`) |
| [`netconf-yang.xml`](netconf-yang.xml) | the same after the published IEEE 802.1 YANG modules |
| [`gate-lists.json`](gate-lists.json) | the same as plain data, for your own tools |
| [`certificate.json`](certificate.json) | every rule that was checked, 5,797 in all, with its numbers |
| [`proof.lean`](proof.lean) | a proof of the schedule for [Lean 4](https://lean-lang.org): `lean proof.lean` |

Computed with the local scheduler and the default settings of AutoTSN Studio.

> **Linux:** the `tc` tool takes at most 30 gate list entries per port. 9 of 56 ports have more; they are marked in `linux.sh`, and `tc` refuses them. NETCONF/YANG and JSON have no such limit.
