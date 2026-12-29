# Production cell (challenging)

A PLC, two drives, two cameras and a 100 Mbit/s sensor cell with periods that do not divide each other. Run all three scheduling options and compare.

![Drawing of the network: 14 devices](network.svg)

| Devices | of them switches | Cables | Streams |
|---:|---:|---:|---:|
| 14 | 4 | 13 | 13 |

**There is no schedule here on purpose.** The local scheduler of AutoTSN Studio does not find one that keeps every limit with a window for every stream. Try it with your own scheduler: the network model is described in the [schemas](../../schemas/) and in the [reference](https://realtime-it.de/autotsn/model).

| File | What it is |
|---|---|
| [`production-cell-challenging.autotsn.json`](production-cell-challenging.autotsn.json) | the network and its streams; open it in [AutoTSN Studio](https://realtime-it.de/studio) (*Project → Open project file…*) |
