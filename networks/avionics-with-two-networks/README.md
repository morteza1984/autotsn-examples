# Avionics with two networks

Flight computers, sensors, displays, engines and actuators are connected to two separate networks, so flight control streams can get a second path. 24 devices, 48 streams from 250 µs to 2 ms.

![Drawing of the network: 24 devices](network.svg)

| Devices | of them switches | Cables | Streams | Cycle |
|---:|---:|---:|---:|---:|
| 24 | 4 | 34 | 48 | 2 ms |

| File | What it is |
|---|---|
| [`avionics-with-two-networks.autotsn.json`](avionics-with-two-networks.autotsn.json) | the network and its streams; open it in [AutoTSN Studio](https://realtime-it.de/studio) (*Project → Open project file…*) |
| [`linux.sh`](linux.sh) | gate control lists and forwarding for Linux (`tc … taprio`, `bridge`) |
| [`netconf-yang.xml`](netconf-yang.xml) | the same after the published IEEE 802.1 YANG modules |
| [`gate-lists.json`](gate-lists.json) | the same as plain data, for your own tools |
| [`certificate.json`](certificate.json) | every rule that was checked, 3,151 in all, with its numbers |
| [`proof.lean`](proof.lean) | a proof of the schedule for [Lean 4](https://lean-lang.org): `lean proof.lean` |

Computed with the local scheduler and the default settings of AutoTSN Studio.

> **Linux:** the `tc` tool takes at most 30 gate list entries per port. 3 of 52 ports have more; they are marked in `linux.sh`, and `tc` refuses them. NETCONF/YANG and JSON have no such limit.
