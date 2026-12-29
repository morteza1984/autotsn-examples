#!/bin/sh
# Digital substation: IEEE 802.1Qbv gate control lists and forwarding entries

# All ports start their 2000000 ns cycle at base time 0 ns (PTP time); talkers send their frames at the offsets of their windows, counted from the same base time.
# Base time 0 lies in the past: every device starts at its next whole cycle counted from the PTP epoch, so all of them stay aligned.

# Destination MAC, VLAN and priority (PCP) each talker must use. The gate lists and forwarding entries only work with this tagging:
#   stream  talker  destination MAC    VLAN  PCP  class
#   S1      MU-1    91:E0:F0:00:00:01  1     7    scheduled, own windows
#   S2      MU-1    91:E0:F0:00:00:02  1     7    scheduled, own windows
#   S3      MU-1    91:E0:F0:00:00:03  1     7    scheduled, own windows
#   S4      MU-2    91:E0:F0:00:00:04  1     7    scheduled, own windows
#   S5      MU-2    91:E0:F0:00:00:05  1     7    scheduled, own windows
#   S6      MU-2    91:E0:F0:00:00:06  1     7    scheduled, own windows
#   S7      MU-3    91:E0:F0:00:00:07  1     7    scheduled, own windows
#   S8      MU-3    91:E0:F0:00:00:08  1     7    scheduled, own windows
#   S9      MU-3    91:E0:F0:00:00:09  1     7    scheduled, own windows
#   S10     MU-1    91:E0:F0:00:00:0A  1     7    scheduled, own windows
#   S11     MU-2    91:E0:F0:00:00:0B  1     7    scheduled, own windows
#   S12     IED-1A  91:E0:F0:00:00:0C  1     7    scheduled, own windows
#   S13     IED-1B  91:E0:F0:00:00:0D  1     7    scheduled, own windows
#   S14     IED-BB  91:E0:F0:00:00:0E  1     7    scheduled, own windows
#   S15     CB-1    91:E0:F0:00:00:0F  1     7    scheduled, own windows
#   S16     CB-1    91:E0:F0:00:00:10  1     7    scheduled, own windows
#   S17     BAY-1   91:E0:F0:00:00:11  1     7    scheduled, own windows
#   S18     IED-1A  91:E0:F0:00:00:12  1     7    scheduled, own windows
#   S19     CC-1    91:E0:F0:00:00:13  1     7    scheduled, own windows
#   S20     BAY-1   91:E0:F0:00:00:14  1     7    scheduled, own windows
#   S21     IED-1A  91:E0:F0:00:00:15  1     7    scheduled, own windows
#   S22     IED-2A  91:E0:F0:00:00:16  1     7    scheduled, own windows
#   S23     IED-2B  91:E0:F0:00:00:17  1     7    scheduled, own windows
#   S24     IED-BB  91:E0:F0:00:00:18  1     7    scheduled, own windows
#   S25     CB-2    91:E0:F0:00:00:19  1     7    scheduled, own windows
#   S26     CB-2    91:E0:F0:00:00:1A  1     7    scheduled, own windows
#   S27     BAY-2   91:E0:F0:00:00:1B  1     7    scheduled, own windows
#   S28     IED-2A  91:E0:F0:00:00:1C  1     7    scheduled, own windows
#   S29     CC-1    91:E0:F0:00:00:1D  1     7    scheduled, own windows
#   S30     BAY-2   91:E0:F0:00:00:1E  1     7    scheduled, own windows
#   S31     IED-2A  91:E0:F0:00:00:1F  1     7    scheduled, own windows
#   S32     IED-3A  91:E0:F0:00:00:20  1     7    scheduled, own windows
#   S33     IED-3B  91:E0:F0:00:00:21  1     7    scheduled, own windows
#   S34     IED-BB  91:E0:F0:00:00:22  1     7    scheduled, own windows
#   S35     CB-3    91:E0:F0:00:00:23  1     7    scheduled, own windows
#   S36     CB-3    91:E0:F0:00:00:24  1     7    scheduled, own windows
#   S37     BAY-3   91:E0:F0:00:00:25  1     7    scheduled, own windows
#   S38     IED-3A  91:E0:F0:00:00:26  1     7    scheduled, own windows
#   S39     CC-1    91:E0:F0:00:00:27  1     7    scheduled, own windows
#   S40     BAY-3   91:E0:F0:00:00:28  1     7    scheduled, own windows
#   S41     IED-3A  91:E0:F0:00:00:29  1     7    scheduled, own windows
#   S42     MTR-1   91:E0:F0:00:00:2A  1     7    scheduled, own windows
#   S43     MTR-2   91:E0:F0:00:00:2B  1     7    scheduled, own windows
#   S44     CC-1    91:E0:F0:00:00:2C  1     7    scheduled, own windows
#   S45     INV-3   91:E0:F0:00:00:2D  1     7    scheduled, own windows
#   S46     CC-1    91:E0:F0:00:00:2E  1     7    scheduled, own windows
#   S47     RTU-1   91:E0:F0:00:00:2F  1     7    scheduled, own windows
# 
# When each talker sends: its frames start at these offsets after the start of every cycle (base time + whole cycles),
# within a window of the given length. Talkers that run the gate list of their own port above do this by themselves.
#   stream  talker port  window   sends at
#   S1      MU-1-p0    14400 ns  1000 ns, then every 250000 ns (8 per cycle)
#   S2      MU-1-p0    14400 ns  15400 ns, then every 250000 ns (8 per cycle)
#   S3      MU-1-p0    14400 ns  39540 ns, then every 250000 ns (8 per cycle)
#   S4      MU-2-p0    14400 ns  1000 ns, then every 250000 ns (8 per cycle)
#   S5      MU-2-p0    14400 ns  15400 ns, then every 250000 ns (8 per cycle)
#   S6      MU-2-p0    14400 ns  29800 ns, then every 250000 ns (8 per cycle)
#   S7      MU-3-p0    14400 ns  1000 ns, then every 250000 ns (8 per cycle)
#   S8      MU-3-p0    14400 ns  15400 ns, then every 250000 ns (8 per cycle)
#   S9      MU-3-p0    14400 ns  44540 ns, then every 250000 ns (8 per cycle)
#   S10     MU-1-p0    14400 ns  53940 ns, then every 250000 ns (8 per cycle)
#   S11     MU-2-p0    14400 ns  44200 ns, then every 250000 ns (8 per cycle)
#   S12     IED-1A-p1  1760 ns  1000 ns, then every 1000000 ns (2 per cycle)
#   S13     IED-1B-p1  1760 ns  18600 ns, then every 1000000 ns (2 per cycle)
#   S14     IED-BB-p1  1760 ns  30640 ns, then every 1000000 ns (2 per cycle)
#   S15     CB-1-p0    17600 ns  2800 ns, then every 1000000 ns (2 per cycle)
#   S16     CB-1-p0    17600 ns  20400 ns
#   S17     BAY-1-p0   17600 ns  37960 ns
#   S18     IED-1A-p1  1760 ns  2760 ns, then every 1000000 ns (2 per cycle)
#   S19     CC-1-p1    2208 ns  7184 ns
#   S20     BAY-1-p0   42560 ns  55560 ns
#   S21     IED-1A-p1  12160 ns  7820 ns
#   S22     IED-2A-p1  1760 ns  1000 ns, then every 1000000 ns (2 per cycle)
#   S23     IED-2B-p1  1760 ns  18600 ns, then every 1000000 ns (2 per cycle)
#   S24     IED-BB-p1  1760 ns  25580 ns, then every 1000000 ns (2 per cycle)
#   S25     CB-2-p0    17600 ns  2800 ns, then every 1000000 ns (2 per cycle)
#   S26     CB-2-p0    17600 ns  20400 ns
#   S27     BAY-2-p0   17600 ns  37960 ns
#   S28     IED-2A-p1  1760 ns  2760 ns, then every 1000000 ns (2 per cycle)
#   S29     CC-1-p1    2208 ns  2184 ns
#   S30     BAY-2-p0   42560 ns  55560 ns
#   S31     IED-2A-p1  12160 ns  4520 ns
#   S32     IED-3A-p1  1760 ns  1000 ns, then every 1000000 ns (2 per cycle)
#   S33     IED-3B-p1  1760 ns  18600 ns, then every 1000000 ns (2 per cycle)
#   S34     IED-BB-p1  1760 ns  32400 ns, then every 1000000 ns (2 per cycle)
#   S35     CB-3-p0    17600 ns  2800 ns, then every 1000000 ns (2 per cycle)
#   S36     CB-3-p0    17600 ns  20400 ns
#   S37     BAY-3-p0   17600 ns  39720 ns
#   S38     IED-3A-p1  1760 ns  12820 ns, then every 1000000 ns (2 per cycle)
#   S39     CC-1-p1    2208 ns  4976 ns
#   S40     BAY-3-p0   42560 ns  68116 ns
#   S41     IED-3A-p1  12160 ns  52330 ns
#   S42     MTR-1-p0   42560 ns  21830 ns
#   S43     MTR-2-p0   42560 ns  34338 ns
#   S44     CC-1-p1    1184 ns  1000 ns, then every 1000000 ns (2 per cycle)
#   S45     INV-3-p0   22080 ns  53620 ns, then every 1000000 ns (2 per cycle)
#   S46     CC-1-p1    8160 ns  9392 ns
#   S47     RTU-1-p3   4256 ns  1000 ns
# On a Linux talker, set the socket priority (SO_PRIORITY) of each stream and map it to the PCP with
#   ip link set dev <vlan-interface> type vlan egress-qos-map <priority>:<pcp>

# BAY-1 → SW-B1  ·  cycle 2000000 ns  ·  4 entries
tc qdisc replace dev BAY-1-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 37960 \
  sched-entry S 0x80 60160 \
  sched-entry S 0x7f 1816480 \
  sched-entry S 0x00 85400 \
  flags 0x2

# BAY-2 → SW-B2  ·  cycle 2000000 ns  ·  4 entries
tc qdisc replace dev BAY-2-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 37960 \
  sched-entry S 0x80 60160 \
  sched-entry S 0x7f 1816480 \
  sched-entry S 0x00 85400 \
  flags 0x2

# BAY-3 → SW-B3  ·  cycle 2000000 ns  ·  6 entries
tc qdisc replace dev BAY-3-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 39720 \
  sched-entry S 0x80 17600 \
  sched-entry S 0x00 10796 \
  sched-entry S 0x80 42560 \
  sched-entry S 0x7f 1805684 \
  sched-entry S 0x00 83640 \
  flags 0x2

# CB-1 → SW-B1  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev CB-1-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 2800 \
  sched-entry S 0x80 35200 \
  sched-entry S 0x7f 841440 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 17600 \
  sched-entry S 0x7f 859040 \
  sched-entry S 0x00 120560 \
  flags 0x2

# CB-2 → SW-B2  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev CB-2-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 2800 \
  sched-entry S 0x80 35200 \
  sched-entry S 0x7f 841440 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 17600 \
  sched-entry S 0x7f 859040 \
  sched-entry S 0x00 120560 \
  flags 0x2

# CB-3 → SW-B3  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev CB-3-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 2800 \
  sched-entry S 0x80 35200 \
  sched-entry S 0x7f 841440 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 17600 \
  sched-entry S 0x7f 859040 \
  sched-entry S 0x00 120560 \
  flags 0x2

# CC-1 → SW-ST  ·  cycle 2000000 ns  ·  9 entries
tc qdisc replace dev CC-1-p1 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 1000 \
  sched-entry S 0x80 3392 \
  sched-entry S 0x00 584 \
  sched-entry S 0x80 12576 \
  sched-entry S 0x7f 971112 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x7f 986480 \
  sched-entry S 0x00 11336 \
  flags 0x2

# IED-1A → SW-B1  ·  cycle 2000000 ns  ·  9 entries
tc qdisc replace dev IED-1A-p1 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 1000 \
  sched-entry S 0x80 3520 \
  sched-entry S 0x00 3300 \
  sched-entry S 0x80 12160 \
  sched-entry S 0x7f 968684 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 3520 \
  sched-entry S 0x7f 984144 \
  sched-entry S 0x00 11336 \
  flags 0x2

# IED-1B → SW-B1  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev IED-1B-p1 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 6264 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 1760 \
  sched-entry S 0x7f 985904 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 1760 \
  sched-entry S 0x7f 979640 \
  flags 0x2

# IED-2A → SW-B2  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev IED-2A-p1 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 1000 \
  sched-entry S 0x80 15680 \
  sched-entry S 0x7f 971984 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 3520 \
  sched-entry S 0x7f 984144 \
  sched-entry S 0x00 11336 \
  flags 0x2

# IED-2B → SW-B2  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev IED-2B-p1 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 6264 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 1760 \
  sched-entry S 0x7f 985904 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 1760 \
  sched-entry S 0x7f 979640 \
  flags 0x2

# IED-3A → SW-B3  ·  cycle 2000000 ns  ·  14 entries
tc qdisc replace dev IED-3A-p1 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 1000 \
  sched-entry S 0x80 1760 \
  sched-entry S 0x00 10060 \
  sched-entry S 0x80 1760 \
  sched-entry S 0x7f 25414 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 12160 \
  sched-entry S 0x7f 924174 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 1760 \
  sched-entry S 0x00 10060 \
  sched-entry S 0x80 1760 \
  sched-entry S 0x7f 974084 \
  sched-entry S 0x00 11336 \
  flags 0x2

# IED-3B → SW-B3  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev IED-3B-p1 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 6264 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 1760 \
  sched-entry S 0x7f 985904 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 1760 \
  sched-entry S 0x7f 979640 \
  flags 0x2

# IED-BB → SW-ST  ·  cycle 2000000 ns  ·  11 entries
tc qdisc replace dev IED-BB-p1 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 13244 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 1760 \
  sched-entry S 0x00 3300 \
  sched-entry S 0x80 3520 \
  sched-entry S 0x7f 979084 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 1760 \
  sched-entry S 0x00 3300 \
  sched-entry S 0x80 3520 \
  sched-entry S 0x7f 965840 \
  flags 0x2

# INV-3 → SW-B3  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev INV-3-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 53620 \
  sched-entry S 0x80 22080 \
  sched-entry S 0x7f 854560 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 22080 \
  sched-entry S 0x7f 854560 \
  sched-entry S 0x00 69740 \
  flags 0x2

# MTR-1 → SW-B1  ·  cycle 2000000 ns  ·  4 entries
tc qdisc replace dev MTR-1-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 21830 \
  sched-entry S 0x80 42560 \
  sched-entry S 0x7f 1834080 \
  sched-entry S 0x00 101530 \
  flags 0x2

# MTR-2 → SW-B2  ·  cycle 2000000 ns  ·  4 entries
tc qdisc replace dev MTR-2-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 34338 \
  sched-entry S 0x80 42560 \
  sched-entry S 0x7f 1834080 \
  sched-entry S 0x00 89022 \
  flags 0x2

# MU-1 → SW-B1  ·  cycle 2000000 ns  ·  41 entries
# WARNING: 41 entries, but the tc tool takes at most 30 in one command. It ends with an error, and this port gets no gate list.
tc qdisc replace dev MU-1-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 1000 \
  sched-entry S 0x80 28800 \
  sched-entry S 0x00 9740 \
  sched-entry S 0x80 28800 \
  sched-entry S 0x7f 59300 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 28800 \
  sched-entry S 0x00 9740 \
  sched-entry S 0x80 28800 \
  sched-entry S 0x7f 59300 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 28800 \
  sched-entry S 0x00 9740 \
  sched-entry S 0x80 28800 \
  sched-entry S 0x7f 59300 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 28800 \
  sched-entry S 0x00 9740 \
  sched-entry S 0x80 28800 \
  sched-entry S 0x7f 59300 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 28800 \
  sched-entry S 0x00 9740 \
  sched-entry S 0x80 28800 \
  sched-entry S 0x7f 59300 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 28800 \
  sched-entry S 0x00 9740 \
  sched-entry S 0x80 28800 \
  sched-entry S 0x7f 59300 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 28800 \
  sched-entry S 0x00 9740 \
  sched-entry S 0x80 28800 \
  sched-entry S 0x7f 59300 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 28800 \
  sched-entry S 0x00 9740 \
  sched-entry S 0x80 28800 \
  sched-entry S 0x7f 59300 \
  sched-entry S 0x00 122360 \
  flags 0x2

# MU-2 → SW-B2  ·  cycle 2000000 ns  ·  25 entries
tc qdisc replace dev MU-2-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 1000 \
  sched-entry S 0x80 57600 \
  sched-entry S 0x7f 69040 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 57600 \
  sched-entry S 0x7f 69040 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 57600 \
  sched-entry S 0x7f 69040 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 57600 \
  sched-entry S 0x7f 69040 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 57600 \
  sched-entry S 0x7f 69040 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 57600 \
  sched-entry S 0x7f 69040 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 57600 \
  sched-entry S 0x7f 69040 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 57600 \
  sched-entry S 0x7f 69040 \
  sched-entry S 0x00 122360 \
  flags 0x2

# MU-3 → SW-B3  ·  cycle 2000000 ns  ·  41 entries
# WARNING: 41 entries, but the tc tool takes at most 30 in one command. It ends with an error, and this port gets no gate list.
tc qdisc replace dev MU-3-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 1000 \
  sched-entry S 0x80 28800 \
  sched-entry S 0x00 14740 \
  sched-entry S 0x80 14400 \
  sched-entry S 0x7f 68700 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 28800 \
  sched-entry S 0x00 14740 \
  sched-entry S 0x80 14400 \
  sched-entry S 0x7f 68700 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 28800 \
  sched-entry S 0x00 14740 \
  sched-entry S 0x80 14400 \
  sched-entry S 0x7f 68700 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 28800 \
  sched-entry S 0x00 14740 \
  sched-entry S 0x80 14400 \
  sched-entry S 0x7f 68700 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 28800 \
  sched-entry S 0x00 14740 \
  sched-entry S 0x80 14400 \
  sched-entry S 0x7f 68700 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 28800 \
  sched-entry S 0x00 14740 \
  sched-entry S 0x80 14400 \
  sched-entry S 0x7f 68700 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 28800 \
  sched-entry S 0x00 14740 \
  sched-entry S 0x80 14400 \
  sched-entry S 0x7f 68700 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 28800 \
  sched-entry S 0x00 14740 \
  sched-entry S 0x80 14400 \
  sched-entry S 0x7f 68700 \
  sched-entry S 0x00 122360 \
  flags 0x2

# RTU-1 → SW-ST  ·  cycle 2000000 ns  ·  4 entries
tc qdisc replace dev RTU-1-p3 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 1000 \
  sched-entry S 0x80 4256 \
  sched-entry S 0x7f 1983408 \
  sched-entry S 0x00 11336 \
  flags 0x2

# SW-B1 → BAY-1  ·  cycle 2000000 ns  ·  6 entries
tc qdisc replace dev SW-B1-p7 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 18450 \
  sched-entry S 0x80 22080 \
  sched-entry S 0x00 1070 \
  sched-entry S 0x80 17600 \
  sched-entry S 0x7f 1835890 \
  sched-entry S 0x00 104910 \
  flags 0x2

# SW-B1 → CB-1  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev SW-B1-p6 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 5810 \
  sched-entry S 0x80 70400 \
  sched-entry S 0x7f 806240 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 52800 \
  sched-entry S 0x7f 823840 \
  sched-entry S 0x00 117550 \
  flags 0x2

# SW-B1 → IED-1A  ·  cycle 2000000 ns  ·  29 entries
tc qdisc replace dev SW-B1-p3 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 6664 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 1440 \
  sched-entry S 0x00 3560 \
  sched-entry S 0x80 1760 \
  sched-entry S 0x7f 230904 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 1440 \
  sched-entry S 0x7f 236224 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 1440 \
  sched-entry S 0x7f 236224 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 1440 \
  sched-entry S 0x7f 236224 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 1440 \
  sched-entry S 0x00 3560 \
  sched-entry S 0x80 1760 \
  sched-entry S 0x7f 230904 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 1440 \
  sched-entry S 0x7f 236224 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 1440 \
  sched-entry S 0x7f 236224 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 1440 \
  sched-entry S 0x7f 229560 \
  flags 0x2

# SW-B1 → IED-1B  ·  cycle 2000000 ns  ·  25 entries
tc qdisc replace dev SW-B1-p1 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 21064 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 1440 \
  sched-entry S 0x7f 236224 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 1440 \
  sched-entry S 0x7f 236224 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 1440 \
  sched-entry S 0x7f 236224 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 1440 \
  sched-entry S 0x7f 236224 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 1440 \
  sched-entry S 0x7f 236224 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 1440 \
  sched-entry S 0x7f 236224 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 1440 \
  sched-entry S 0x7f 236224 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 1440 \
  sched-entry S 0x7f 215160 \
  flags 0x2

# SW-B1 → MTR-1  ·  cycle 2000000 ns  ·  25 entries
tc qdisc replace dev SW-B1-p9 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 71940 \
  sched-entry S 0x80 14400 \
  sched-entry S 0x7f 112240 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 14400 \
  sched-entry S 0x7f 112240 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 14400 \
  sched-entry S 0x7f 112240 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 14400 \
  sched-entry S 0x7f 112240 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 14400 \
  sched-entry S 0x7f 112240 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 14400 \
  sched-entry S 0x7f 112240 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 14400 \
  sched-entry S 0x7f 112240 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 14400 \
  sched-entry S 0x7f 112240 \
  sched-entry S 0x00 51420 \
  flags 0x2

# SW-B1 → SW-B2  ·  cycle 2000000 ns  ·  10 entries
tc qdisc replace dev SW-B1-p5 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 1114 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 7956 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 1760 \
  sched-entry S 0x7f 985904 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 1760 \
  sched-entry S 0x7f 962290 \
  flags 0x2

# SW-B1 → SW-ST  ·  cycle 2000000 ns  ·  61 entries
# WARNING: 61 entries, but the tc tool takes at most 30 in one command. It ends with an error, and this port gets no gate list.
tc qdisc replace dev SW-B1-p4 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 7570 \
  sched-entry S 0x80 1760 \
  sched-entry S 0x00 3300 \
  sched-entry S 0x80 1760 \
  sched-entry S 0x00 8640 \
  sched-entry S 0x80 24320 \
  sched-entry S 0x00 5190 \
  sched-entry S 0x80 1440 \
  sched-entry S 0x00 3560 \
  sched-entry S 0x80 1440 \
  sched-entry S 0x00 8560 \
  sched-entry S 0x80 4256 \
  sched-entry S 0x7f 3472 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 4256 \
  sched-entry S 0x00 9310 \
  sched-entry S 0x80 4256 \
  sched-entry S 0x00 3300 \
  sched-entry S 0x80 4256 \
  sched-entry S 0x7f 177222 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 1440 \
  sched-entry S 0x00 3560 \
  sched-entry S 0x80 1440 \
  sched-entry S 0x7f 231224 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 1440 \
  sched-entry S 0x00 3560 \
  sched-entry S 0x80 1440 \
  sched-entry S 0x7f 231224 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 1440 \
  sched-entry S 0x00 3560 \
  sched-entry S 0x80 1440 \
  sched-entry S 0x7f 186254 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 1760 \
  sched-entry S 0x00 3300 \
  sched-entry S 0x80 1760 \
  sched-entry S 0x7f 25814 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 1440 \
  sched-entry S 0x00 3560 \
  sched-entry S 0x80 1440 \
  sched-entry S 0x7f 231224 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 1440 \
  sched-entry S 0x00 3560 \
  sched-entry S 0x80 1440 \
  sched-entry S 0x7f 231224 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 1440 \
  sched-entry S 0x00 3560 \
  sched-entry S 0x80 1440 \
  sched-entry S 0x7f 231224 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 1440 \
  sched-entry S 0x00 3560 \
  sched-entry S 0x80 1440 \
  sched-entry S 0x7f 186254 \
  sched-entry S 0x00 4766 \
  flags 0x2

# SW-B2 → BAY-2  ·  cycle 2000000 ns  ·  6 entries
tc qdisc replace dev SW-B2-p11 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 18958 \
  sched-entry S 0x80 22080 \
  sched-entry S 0x00 562 \
  sched-entry S 0x80 17600 \
  sched-entry S 0x7f 1836398 \
  sched-entry S 0x00 104402 \
  flags 0x2

# SW-B2 → CB-2  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev SW-B2-p6 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 5810 \
  sched-entry S 0x80 70400 \
  sched-entry S 0x7f 806240 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 52800 \
  sched-entry S 0x7f 823840 \
  sched-entry S 0x00 117550 \
  flags 0x2

# SW-B2 → IED-2A  ·  cycle 2000000 ns  ·  29 entries
tc qdisc replace dev SW-B2-p3 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 6664 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 1440 \
  sched-entry S 0x00 3560 \
  sched-entry S 0x80 1760 \
  sched-entry S 0x7f 230904 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 1440 \
  sched-entry S 0x7f 236224 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 1440 \
  sched-entry S 0x7f 236224 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 1440 \
  sched-entry S 0x7f 236224 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 1440 \
  sched-entry S 0x00 3560 \
  sched-entry S 0x80 1760 \
  sched-entry S 0x7f 230904 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 1440 \
  sched-entry S 0x7f 236224 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 1440 \
  sched-entry S 0x7f 236224 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 1440 \
  sched-entry S 0x7f 229560 \
  flags 0x2

# SW-B2 → IED-2B  ·  cycle 2000000 ns  ·  25 entries
tc qdisc replace dev SW-B2-p1 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 21064 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 1440 \
  sched-entry S 0x7f 236224 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 1440 \
  sched-entry S 0x7f 236224 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 1440 \
  sched-entry S 0x7f 236224 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 1440 \
  sched-entry S 0x7f 236224 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 1440 \
  sched-entry S 0x7f 236224 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 1440 \
  sched-entry S 0x7f 236224 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 1440 \
  sched-entry S 0x7f 236224 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 1440 \
  sched-entry S 0x7f 215160 \
  flags 0x2

# SW-B2 → MTR-2  ·  cycle 2000000 ns  ·  25 entries
tc qdisc replace dev SW-B2-p9 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 62200 \
  sched-entry S 0x80 14400 \
  sched-entry S 0x7f 112240 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 14400 \
  sched-entry S 0x7f 112240 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 14400 \
  sched-entry S 0x7f 112240 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 14400 \
  sched-entry S 0x7f 112240 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 14400 \
  sched-entry S 0x7f 112240 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 14400 \
  sched-entry S 0x7f 112240 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 14400 \
  sched-entry S 0x7f 112240 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 14400 \
  sched-entry S 0x7f 112240 \
  sched-entry S 0x00 61160 \
  flags 0x2

# SW-B2 → SW-B1  ·  cycle 2000000 ns  ·  39 entries
# WARNING: 39 entries, but the tc tool takes at most 30 in one command. It ends with an error, and this port gets no gate list.
tc qdisc replace dev SW-B2-p7 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 7570 \
  sched-entry S 0x80 1760 \
  sched-entry S 0x00 10400 \
  sched-entry S 0x80 12160 \
  sched-entry S 0x7f 3574 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 1440 \
  sched-entry S 0x7f 18472 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 4256 \
  sched-entry S 0x7f 4530 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 4256 \
  sched-entry S 0x7f 180038 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 1440 \
  sched-entry S 0x7f 236224 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 1440 \
  sched-entry S 0x7f 236224 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 1440 \
  sched-entry S 0x7f 195994 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 1760 \
  sched-entry S 0x7f 26134 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 1440 \
  sched-entry S 0x7f 236224 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 1440 \
  sched-entry S 0x7f 236224 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 1440 \
  sched-entry S 0x7f 236224 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 1440 \
  sched-entry S 0x7f 195994 \
  sched-entry S 0x00 4766 \
  flags 0x2

# SW-B3 → BAY-3  ·  cycle 2000000 ns  ·  6 entries
tc qdisc replace dev SW-B3-p11 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 16242 \
  sched-entry S 0x80 22080 \
  sched-entry S 0x00 3278 \
  sched-entry S 0x80 17600 \
  sched-entry S 0x7f 1833682 \
  sched-entry S 0x00 107118 \
  flags 0x2

# SW-B3 → CB-3  ·  cycle 2000000 ns  ·  11 entries
tc qdisc replace dev SW-B3-p6 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 5810 \
  sched-entry S 0x80 35200 \
  sched-entry S 0x00 1760 \
  sched-entry S 0x80 35200 \
  sched-entry S 0x7f 804480 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 35200 \
  sched-entry S 0x00 1760 \
  sched-entry S 0x80 17600 \
  sched-entry S 0x7f 822080 \
  sched-entry S 0x00 117550 \
  flags 0x2

# SW-B3 → IED-3A  ·  cycle 2000000 ns  ·  29 entries
tc qdisc replace dev SW-B3-p3 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 6664 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 1440 \
  sched-entry S 0x00 3560 \
  sched-entry S 0x80 1760 \
  sched-entry S 0x7f 230904 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 1440 \
  sched-entry S 0x7f 236224 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 1440 \
  sched-entry S 0x7f 236224 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 1440 \
  sched-entry S 0x7f 236224 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 1440 \
  sched-entry S 0x00 3560 \
  sched-entry S 0x80 1760 \
  sched-entry S 0x7f 230904 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 1440 \
  sched-entry S 0x7f 236224 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 1440 \
  sched-entry S 0x7f 236224 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 1440 \
  sched-entry S 0x7f 229560 \
  flags 0x2

# SW-B3 → IED-3B  ·  cycle 2000000 ns  ·  25 entries
tc qdisc replace dev SW-B3-p1 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 21064 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 1440 \
  sched-entry S 0x7f 236224 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 1440 \
  sched-entry S 0x7f 236224 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 1440 \
  sched-entry S 0x7f 236224 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 1440 \
  sched-entry S 0x7f 236224 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 1440 \
  sched-entry S 0x7f 236224 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 1440 \
  sched-entry S 0x7f 236224 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 1440 \
  sched-entry S 0x7f 236224 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 1440 \
  sched-entry S 0x7f 215160 \
  flags 0x2

# SW-B3 → INV-3  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev SW-B3-p5 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 10218 \
  sched-entry S 0x80 11840 \
  sched-entry S 0x7f 864800 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 11840 \
  sched-entry S 0x7f 864800 \
  sched-entry S 0x00 113142 \
  flags 0x2

# SW-B3 → SW-ST  ·  cycle 2000000 ns  ·  39 entries
# WARNING: 39 entries, but the tc tool takes at most 30 in one command. It ends with an error, and this port gets no gate list.
tc qdisc replace dev SW-B3-p4 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 5294 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 1760 \
  sched-entry S 0x7f 30814 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 1440 \
  sched-entry S 0x00 3560 \
  sched-entry S 0x80 14368 \
  sched-entry S 0x7f 19482 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 4256 \
  sched-entry S 0x7f 182222 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 1440 \
  sched-entry S 0x7f 236224 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 1440 \
  sched-entry S 0x7f 236224 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 1440 \
  sched-entry S 0x7f 191314 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 1760 \
  sched-entry S 0x7f 30814 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 1440 \
  sched-entry S 0x7f 3384 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 218296 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 1440 \
  sched-entry S 0x7f 236224 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 1440 \
  sched-entry S 0x7f 236224 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 1440 \
  sched-entry S 0x7f 186020 \
  flags 0x2

# SW-ST → CC-1  ·  cycle 2000000 ns  ·  17 entries
tc qdisc replace dev SW-ST-p7 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 8356 \
  sched-entry S 0x80 4256 \
  sched-entry S 0x7f 60710 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 8974 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 4256 \
  sched-entry S 0x00 3300 \
  sched-entry S 0x80 4256 \
  sched-entry S 0x00 744 \
  sched-entry S 0x80 4256 \
  sched-entry S 0x7f 947334 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 908154 \
  sched-entry S 0x00 3980 \
  flags 0x2

# SW-ST → IED-BB  ·  cycle 2000000 ns  ·  71 entries
# WARNING: 71 entries, but the tc tool takes at most 30 in one command. It ends with an error, and this port gets no gate list.
tc qdisc replace dev SW-ST-p4 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 744 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 1760 \
  sched-entry S 0x00 3300 \
  sched-entry S 0x80 1760 \
  sched-entry S 0x00 3240 \
  sched-entry S 0x80 1760 \
  sched-entry S 0x7f 20494 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 1440 \
  sched-entry S 0x00 3560 \
  sched-entry S 0x80 1440 \
  sched-entry S 0x00 3560 \
  sched-entry S 0x80 1440 \
  sched-entry S 0x7f 226224 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 1440 \
  sched-entry S 0x00 3560 \
  sched-entry S 0x80 1440 \
  sched-entry S 0x00 3560 \
  sched-entry S 0x80 1440 \
  sched-entry S 0x7f 226224 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 1440 \
  sched-entry S 0x00 3560 \
  sched-entry S 0x80 1440 \
  sched-entry S 0x00 3560 \
  sched-entry S 0x80 1440 \
  sched-entry S 0x7f 226224 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 1440 \
  sched-entry S 0x00 3560 \
  sched-entry S 0x80 1440 \
  sched-entry S 0x00 3560 \
  sched-entry S 0x80 1440 \
  sched-entry S 0x7f 181574 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 1760 \
  sched-entry S 0x00 3300 \
  sched-entry S 0x80 1760 \
  sched-entry S 0x00 3240 \
  sched-entry S 0x80 1760 \
  sched-entry S 0x7f 20494 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 1440 \
  sched-entry S 0x00 3560 \
  sched-entry S 0x80 1440 \
  sched-entry S 0x00 3560 \
  sched-entry S 0x80 1440 \
  sched-entry S 0x7f 226224 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 1440 \
  sched-entry S 0x00 3560 \
  sched-entry S 0x80 1440 \
  sched-entry S 0x00 3560 \
  sched-entry S 0x80 1440 \
  sched-entry S 0x7f 226224 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 1440 \
  sched-entry S 0x00 3560 \
  sched-entry S 0x80 1440 \
  sched-entry S 0x00 3560 \
  sched-entry S 0x80 1440 \
  sched-entry S 0x7f 226224 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 1440 \
  sched-entry S 0x00 3560 \
  sched-entry S 0x80 1440 \
  sched-entry S 0x00 3560 \
  sched-entry S 0x80 1440 \
  sched-entry S 0x7f 180830 \
  flags 0x2

# SW-ST → RTU-1  ·  cycle 2000000 ns  ·  4 entries
tc qdisc replace dev SW-ST-p5 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 8316 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 8160 \
  sched-entry S 0x7f 1971188 \
  flags 0x2

# SW-ST → SRV-1  ·  cycle 2000000 ns  ·  8 entries
tc qdisc replace dev SW-ST-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 26604 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 24320 \
  sched-entry S 0x00 12286 \
  sched-entry S 0x80 4256 \
  sched-entry S 0x00 3648 \
  sched-entry S 0x80 16416 \
  sched-entry S 0x7f 1900134 \
  flags 0x2

# SW-ST → SW-B1  ·  cycle 2000000 ns  ·  16 entries
tc qdisc replace dev SW-ST-p2 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 7492 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 2792 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 3404 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 1760 \
  sched-entry S 0x00 3300 \
  sched-entry S 0x80 1760 \
  sched-entry S 0x7f 980844 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 1760 \
  sched-entry S 0x00 3300 \
  sched-entry S 0x80 1760 \
  sched-entry S 0x7f 957896 \
  sched-entry S 0x00 4844 \
  flags 0x2

# SW-ST → SW-B3  ·  cycle 2000000 ns  ·  15 entries
tc qdisc replace dev SW-ST-p6 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 5284 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 12432 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 1760 \
  sched-entry S 0x7f 953928 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x7f 18456 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 1760 \
  sched-entry S 0x7f 953928 \
  sched-entry S 0x00 7052 \
  flags 0x2

# ---- Forwarding: static entries so every stream takes its scheduled route ----
# Needs VLAN filtering on the bridge:  ip link set dev <bridge> type bridge vlan_filtering 1
# Static entries take precedence over learned addresses.
# The network has loops. Take the stream VLANs out of spanning-tree control (e.g. map them to the traffic-engineering tree, MSTID 4094), otherwise spanning tree may block links these entries need.
# NOTE: Streams use VLAN 1, which is the default untagged VLAN (PVID 1) on many Linux bridges and managed switches: 'bridge vlan add … vid 1' can alter a port's default VLAN or mix scheduled streams with untagged traffic. Consider switching to a dedicated stream VLAN (e.g. 100) before deploying.
# Group addresses (bridge mdb) need Linux 5.11 or newer and multicast snooping on the bridge (mcast_snooping 1, the default).
# Name of the bridge interface on the switches; to use another one:  BRIDGE=<name> sh <this file>
BRIDGE="${BRIDGE:-br0}"

# SW-B1
bridge vlan add dev SW-B1-p1 vid 1
bridge vlan add dev SW-B1-p2 vid 1
bridge vlan add dev SW-B1-p3 vid 1
bridge vlan add dev SW-B1-p4 vid 1
bridge vlan add dev SW-B1-p5 vid 1
bridge vlan add dev SW-B1-p6 vid 1
bridge vlan add dev SW-B1-p7 vid 1
bridge vlan add dev SW-B1-p9 vid 1
bridge mdb add dev "$BRIDGE" port SW-B1-p3 grp 91:E0:F0:00:00:01 permanent vid 1   # S1
bridge mdb add dev "$BRIDGE" port SW-B1-p1 grp 91:E0:F0:00:00:02 permanent vid 1   # S2
bridge mdb add dev "$BRIDGE" port SW-B1-p4 grp 91:E0:F0:00:00:03 permanent vid 1   # S3
bridge mdb add dev "$BRIDGE" port SW-B1-p4 grp 91:E0:F0:00:00:06 permanent vid 1   # S6
bridge mdb add dev "$BRIDGE" port SW-B1-p9 grp 91:E0:F0:00:00:0A permanent vid 1   # S10
bridge mdb add dev "$BRIDGE" port SW-B1-p6 grp 91:E0:F0:00:00:0C permanent vid 1   # S12
bridge mdb add dev "$BRIDGE" port SW-B1-p6 grp 91:E0:F0:00:00:0D permanent vid 1   # S13
bridge mdb add dev "$BRIDGE" port SW-B1-p6 grp 91:E0:F0:00:00:0E permanent vid 1   # S14
bridge mdb add dev "$BRIDGE" port SW-B1-p3 grp 91:E0:F0:00:00:0F permanent vid 1   # S15
bridge mdb add dev "$BRIDGE" port SW-B1-p7 grp 91:E0:F0:00:00:10 permanent vid 1   # S16
bridge mdb add dev "$BRIDGE" port SW-B1-p6 grp 91:E0:F0:00:00:11 permanent vid 1   # S17
bridge mdb add dev "$BRIDGE" port SW-B1-p4 grp 91:E0:F0:00:00:12 permanent vid 1   # S18
bridge mdb add dev "$BRIDGE" port SW-B1-p7 grp 91:E0:F0:00:00:13 permanent vid 1   # S19
bridge mdb add dev "$BRIDGE" port SW-B1-p4 grp 91:E0:F0:00:00:14 permanent vid 1   # S20
bridge mdb add dev "$BRIDGE" port SW-B1-p4 grp 91:E0:F0:00:00:15 permanent vid 1   # S21
bridge mdb add dev "$BRIDGE" port SW-B1-p5 grp 91:E0:F0:00:00:18 permanent vid 1   # S24
bridge mdb add dev "$BRIDGE" port SW-B1-p4 grp 91:E0:F0:00:00:1C permanent vid 1   # S28
bridge mdb add dev "$BRIDGE" port SW-B1-p5 grp 91:E0:F0:00:00:1D permanent vid 1   # S29
bridge mdb add dev "$BRIDGE" port SW-B1-p4 grp 91:E0:F0:00:00:1E permanent vid 1   # S30
bridge mdb add dev "$BRIDGE" port SW-B1-p4 grp 91:E0:F0:00:00:1F permanent vid 1   # S31
bridge mdb add dev "$BRIDGE" port SW-B1-p4 grp 91:E0:F0:00:00:2A permanent vid 1   # S42
bridge mdb add dev "$BRIDGE" port SW-B1-p4 grp 91:E0:F0:00:00:2B permanent vid 1   # S43

# SW-B2
bridge vlan add dev SW-B2-p1 vid 1
bridge vlan add dev SW-B2-p2 vid 1
bridge vlan add dev SW-B2-p3 vid 1
bridge vlan add dev SW-B2-p6 vid 1
bridge vlan add dev SW-B2-p7 vid 1
bridge vlan add dev SW-B2-p9 vid 1
bridge vlan add dev SW-B2-p11 vid 1
bridge mdb add dev "$BRIDGE" port SW-B2-p3 grp 91:E0:F0:00:00:04 permanent vid 1   # S4
bridge mdb add dev "$BRIDGE" port SW-B2-p1 grp 91:E0:F0:00:00:05 permanent vid 1   # S5
bridge mdb add dev "$BRIDGE" port SW-B2-p7 grp 91:E0:F0:00:00:06 permanent vid 1   # S6
bridge mdb add dev "$BRIDGE" port SW-B2-p9 grp 91:E0:F0:00:00:0B permanent vid 1   # S11
bridge mdb add dev "$BRIDGE" port SW-B2-p6 grp 91:E0:F0:00:00:16 permanent vid 1   # S22
bridge mdb add dev "$BRIDGE" port SW-B2-p6 grp 91:E0:F0:00:00:17 permanent vid 1   # S23
bridge mdb add dev "$BRIDGE" port SW-B2-p6 grp 91:E0:F0:00:00:18 permanent vid 1   # S24
bridge mdb add dev "$BRIDGE" port SW-B2-p3 grp 91:E0:F0:00:00:19 permanent vid 1   # S25
bridge mdb add dev "$BRIDGE" port SW-B2-p11 grp 91:E0:F0:00:00:1A permanent vid 1   # S26
bridge mdb add dev "$BRIDGE" port SW-B2-p6 grp 91:E0:F0:00:00:1B permanent vid 1   # S27
bridge mdb add dev "$BRIDGE" port SW-B2-p7 grp 91:E0:F0:00:00:1C permanent vid 1   # S28
bridge mdb add dev "$BRIDGE" port SW-B2-p11 grp 91:E0:F0:00:00:1D permanent vid 1   # S29
bridge mdb add dev "$BRIDGE" port SW-B2-p7 grp 91:E0:F0:00:00:1E permanent vid 1   # S30
bridge mdb add dev "$BRIDGE" port SW-B2-p7 grp 91:E0:F0:00:00:1F permanent vid 1   # S31
bridge mdb add dev "$BRIDGE" port SW-B2-p7 grp 91:E0:F0:00:00:2B permanent vid 1   # S43

# SW-B3
bridge vlan add dev SW-B3-p1 vid 1
bridge vlan add dev SW-B3-p2 vid 1
bridge vlan add dev SW-B3-p3 vid 1
bridge vlan add dev SW-B3-p4 vid 1
bridge vlan add dev SW-B3-p5 vid 1
bridge vlan add dev SW-B3-p6 vid 1
bridge vlan add dev SW-B3-p11 vid 1
bridge mdb add dev "$BRIDGE" port SW-B3-p3 grp 91:E0:F0:00:00:07 permanent vid 1   # S7
bridge mdb add dev "$BRIDGE" port SW-B3-p1 grp 91:E0:F0:00:00:08 permanent vid 1   # S8
bridge mdb add dev "$BRIDGE" port SW-B3-p4 grp 91:E0:F0:00:00:09 permanent vid 1   # S9
bridge mdb add dev "$BRIDGE" port SW-B3-p6 grp 91:E0:F0:00:00:20 permanent vid 1   # S32
bridge mdb add dev "$BRIDGE" port SW-B3-p6 grp 91:E0:F0:00:00:21 permanent vid 1   # S33
bridge mdb add dev "$BRIDGE" port SW-B3-p6 grp 91:E0:F0:00:00:22 permanent vid 1   # S34
bridge mdb add dev "$BRIDGE" port SW-B3-p3 grp 91:E0:F0:00:00:23 permanent vid 1   # S35
bridge mdb add dev "$BRIDGE" port SW-B3-p11 grp 91:E0:F0:00:00:24 permanent vid 1   # S36
bridge mdb add dev "$BRIDGE" port SW-B3-p6 grp 91:E0:F0:00:00:25 permanent vid 1   # S37
bridge mdb add dev "$BRIDGE" port SW-B3-p4 grp 91:E0:F0:00:00:26 permanent vid 1   # S38
bridge mdb add dev "$BRIDGE" port SW-B3-p11 grp 91:E0:F0:00:00:27 permanent vid 1   # S39
bridge mdb add dev "$BRIDGE" port SW-B3-p4 grp 91:E0:F0:00:00:28 permanent vid 1   # S40
bridge mdb add dev "$BRIDGE" port SW-B3-p4 grp 91:E0:F0:00:00:29 permanent vid 1   # S41
bridge mdb add dev "$BRIDGE" port SW-B3-p5 grp 91:E0:F0:00:00:2C permanent vid 1   # S44
bridge mdb add dev "$BRIDGE" port SW-B3-p4 grp 91:E0:F0:00:00:2D permanent vid 1   # S45

# SW-ST
bridge vlan add dev SW-ST-p0 vid 1
bridge vlan add dev SW-ST-p2 vid 1
bridge vlan add dev SW-ST-p4 vid 1
bridge vlan add dev SW-ST-p5 vid 1
bridge vlan add dev SW-ST-p6 vid 1
bridge vlan add dev SW-ST-p7 vid 1
bridge mdb add dev "$BRIDGE" port SW-ST-p4 grp 91:E0:F0:00:00:03 permanent vid 1   # S3
bridge mdb add dev "$BRIDGE" port SW-ST-p4 grp 91:E0:F0:00:00:06 permanent vid 1   # S6
bridge mdb add dev "$BRIDGE" port SW-ST-p4 grp 91:E0:F0:00:00:09 permanent vid 1   # S9
bridge mdb add dev "$BRIDGE" port SW-ST-p2 grp 91:E0:F0:00:00:0E permanent vid 1   # S14
bridge mdb add dev "$BRIDGE" port SW-ST-p4 grp 91:E0:F0:00:00:12 permanent vid 1   # S18
bridge mdb add dev "$BRIDGE" port SW-ST-p2 grp 91:E0:F0:00:00:13 permanent vid 1   # S19
bridge mdb add dev "$BRIDGE" port SW-ST-p7 grp 91:E0:F0:00:00:14 permanent vid 1   # S20
bridge mdb add dev "$BRIDGE" port SW-ST-p0 grp 91:E0:F0:00:00:15 permanent vid 1   # S21
bridge mdb add dev "$BRIDGE" port SW-ST-p2 grp 91:E0:F0:00:00:18 permanent vid 1   # S24
bridge mdb add dev "$BRIDGE" port SW-ST-p4 grp 91:E0:F0:00:00:1C permanent vid 1   # S28
bridge mdb add dev "$BRIDGE" port SW-ST-p2 grp 91:E0:F0:00:00:1D permanent vid 1   # S29
bridge mdb add dev "$BRIDGE" port SW-ST-p7 grp 91:E0:F0:00:00:1E permanent vid 1   # S30
bridge mdb add dev "$BRIDGE" port SW-ST-p0 grp 91:E0:F0:00:00:1F permanent vid 1   # S31
bridge mdb add dev "$BRIDGE" port SW-ST-p6 grp 91:E0:F0:00:00:22 permanent vid 1   # S34
bridge mdb add dev "$BRIDGE" port SW-ST-p4 grp 91:E0:F0:00:00:26 permanent vid 1   # S38
bridge mdb add dev "$BRIDGE" port SW-ST-p6 grp 91:E0:F0:00:00:27 permanent vid 1   # S39
bridge mdb add dev "$BRIDGE" port SW-ST-p7 grp 91:E0:F0:00:00:28 permanent vid 1   # S40
bridge mdb add dev "$BRIDGE" port SW-ST-p0 grp 91:E0:F0:00:00:29 permanent vid 1   # S41
bridge mdb add dev "$BRIDGE" port SW-ST-p0 grp 91:E0:F0:00:00:2A permanent vid 1   # S42
bridge mdb add dev "$BRIDGE" port SW-ST-p0 grp 91:E0:F0:00:00:2B permanent vid 1   # S43
bridge mdb add dev "$BRIDGE" port SW-ST-p6 grp 91:E0:F0:00:00:2C permanent vid 1   # S44
bridge mdb add dev "$BRIDGE" port SW-ST-p7 grp 91:E0:F0:00:00:2D permanent vid 1   # S45
bridge mdb add dev "$BRIDGE" port SW-ST-p5 grp 91:E0:F0:00:00:2E permanent vid 1   # S46
bridge mdb add dev "$BRIDGE" port SW-ST-p7 grp 91:E0:F0:00:00:2F permanent vid 1   # S47
