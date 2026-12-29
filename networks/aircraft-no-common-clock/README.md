# Aircraft, no common clock

The avionics devices with messages of 1 to 16 frames that repeat every 10 to 80 ms and tolerate jitter. Made for “Fixed send times: For none” in the Schedule step: worst cases instead of exact times, and no clock synchronisation. 24 devices, 56 streams.

![Drawing of the network: 24 devices](network.svg)

| Devices | of them switches | Cables | Streams |
|---:|---:|---:|---:|
| 24 | 4 | 34 | 56 |

This network has no common clock. No stream has fixed send times; the bandwidth is shared out with IEEE 802.1Qav, and the certificate states a worst-case latency for every stream.

| File | What it is |
|---|---|
| [`aircraft-no-common-clock.autotsn.json`](aircraft-no-common-clock.autotsn.json) | the network and its streams; open it in [AutoTSN Studio](https://realtime-it.de/studio) (*Project → Open project file…*) |
| [`linux.sh`](linux.sh) | shaping and forwarding for Linux (`tc`, `bridge`) |
| [`netconf-yang.xml`](netconf-yang.xml) | the same after the published IEEE 802.1 YANG modules |
| [`gate-lists.json`](gate-lists.json) | the same as plain data, for your own tools |
| [`certificate.json`](certificate.json) | every rule that was checked, 430 in all, with its numbers |

Computed with the local scheduler and the default settings of AutoTSN Studio.
