# Factory floor, eight lines

Eight different U-shaped lines (press shop, body shop, paint shop, machining, battery, final and electronics assembly, packaging) on a redundant plant backbone of distribution switches with MES and SCADA. 333 devices and 384 streams.

![Drawing of the network: 333 devices](network.svg)

| Devices | of them switches | Cables | Streams | Cycle |
|---:|---:|---:|---:|---:|
| 333 | 80 | 343 | 384 | 2 ms |

| File | What it is |
|---|---|
| [`factory-floor-eight-lines.autotsn.json`](factory-floor-eight-lines.autotsn.json) | the network and its streams; open it in [AutoTSN Studio](https://realtime-it.de/studio) (*Project → Open project file…*) |
| [`linux.sh`](linux.sh) | gate control lists and forwarding for Linux (`tc … taprio`, `bridge`) |
| [`netconf-yang.xml`](netconf-yang.xml) | the same after the published IEEE 802.1 YANG modules |
| [`gate-lists.json`](gate-lists.json) | the same as plain data, for your own tools |
| [`certificate.json`](certificate.json) | every rule that was checked, 44,297 in all, with its numbers |
| [`proof.lean`](proof.lean) | a proof of the schedule for [Lean 4](https://lean-lang.org): `lean proof.lean` |

Computed with the local scheduler and the default settings of AutoTSN Studio.

> **Linux:** the `tc` tool takes at most 30 gate list entries per port. 72 of 531 ports have more; they are marked in `linux.sh`, and `tc` refuses them. NETCONF/YANG and JSON have no such limit.
