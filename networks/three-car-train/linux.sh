#!/bin/sh
# Three-car train: IEEE 802.1Qbv gate control lists and forwarding entries

# All ports start their 4000000 ns cycle at base time 0 ns (PTP time); talkers send their frames at the offsets of their windows, counted from the same base time.
# Base time 0 lies in the past: every device starts at its next whole cycle counted from the PTP epoch, so all of them stay aligned.

# Destination MAC, VLAN and priority (PCP) each talker must use. The gate lists and forwarding entries only work with this tagging:
#   stream  talker  destination MAC    VLAN  PCP  class
#   S1      TCMS-1  91:E0:F0:00:00:01  1     7    scheduled, own windows
#   S2      BCU-1   91:E0:F0:00:00:02  1     7    scheduled, own windows
#   S3      TCMS-1  91:E0:F0:00:00:03  1     7    scheduled, own windows
#   S4      BCU-2   91:E0:F0:00:00:04  1     7    scheduled, own windows
#   S5      TCMS-1  91:E0:F0:00:00:05  1     7    scheduled, own windows
#   S6      BCU-3   91:E0:F0:00:00:06  1     7    scheduled, own windows
#   S7      TCMS-1  91:E0:F0:00:00:07  1     7    scheduled, own windows
#   S8      TRU-1   91:E0:F0:00:00:08  1     7    scheduled, own windows
#   S9      TCMS-1  91:E0:F0:00:00:09  1     7    scheduled, own windows
#   S10     TRU-3   91:E0:F0:00:00:0A  1     7    scheduled, own windows
#   S11     ETCS-1  91:E0:F0:00:00:0B  1     7    scheduled, own windows
#   S12     TCMS-1  91:E0:F0:00:00:0C  1     7    scheduled, own windows
#   S13     ETCS-1  91:E0:F0:00:00:0D  1     7    scheduled, own windows
#   S14     DMI-1   91:E0:F0:00:00:0E  1     7    scheduled, own windows
#   S15     ETCS-1  91:E0:F0:00:00:0F  1     7    scheduled, own windows
#   S16     ETCS-1  91:E0:F0:00:00:10  1     7    scheduled, own windows
#   S17     ETCS-1  91:E0:F0:00:00:11  1     7    scheduled, own windows
#   S18     TCMS-1  91:E0:F0:00:00:12  1     7    scheduled, own windows
#   S19     TCMS-3  91:E0:F0:00:00:13  1     7    scheduled, own windows
#   S20     TCMS-1  91:E0:F0:00:00:14  1     7    scheduled, own windows
#   S21     TCMS-3  91:E0:F0:00:00:15  1     7    scheduled, own windows
#   S22     DMI-1   91:E0:F0:00:00:16  1     7    scheduled, own windows
#   S23     TCMS-1  91:E0:F0:00:00:17  1     7    scheduled, own windows
#   S24     DCU-1L  91:E0:F0:00:00:18  1     7    scheduled, own windows
#   S25     TCMS-1  91:E0:F0:00:00:19  1     7    scheduled, own windows
#   S26     DCU-1R  91:E0:F0:00:00:1A  1     7    scheduled, own windows
#   S27     TCMS-1  91:E0:F0:00:00:1B  1     7    scheduled, own windows
#   S28     HVAC-1  91:E0:F0:00:00:1C  1     7    scheduled, own windows
#   S29     TCMS-1  91:E0:F0:00:00:1D  1     7    scheduled, own windows
#   S30     DCU-2L  91:E0:F0:00:00:1E  1     7    scheduled, own windows
#   S31     TCMS-1  91:E0:F0:00:00:1F  1     7    scheduled, own windows
#   S32     DCU-2R  91:E0:F0:00:00:20  1     7    scheduled, own windows
#   S33     TCMS-1  91:E0:F0:00:00:21  1     7    scheduled, own windows
#   S34     HVAC-2  91:E0:F0:00:00:22  1     7    scheduled, own windows
#   S35     TCMS-1  91:E0:F0:00:00:23  1     7    scheduled, own windows
#   S36     DCU-3L  91:E0:F0:00:00:24  1     7    scheduled, own windows
#   S37     TCMS-1  91:E0:F0:00:00:25  1     7    scheduled, own windows
#   S38     DCU-3R  91:E0:F0:00:00:26  1     7    scheduled, own windows
#   S39     TCMS-1  91:E0:F0:00:00:27  1     7    scheduled, own windows
#   S40     HVAC-3  91:E0:F0:00:00:28  1     7    scheduled, own windows
#   S41     SRV-2   91:E0:F0:00:00:29  1     7    scheduled, own windows
#   S42     SRV-2   91:E0:F0:00:00:2A  1     7    scheduled, own windows
#   S43     CAM-1   91:E0:F0:00:00:2B  1     7    scheduled, own windows
#   S44     CAM-3   91:E0:F0:00:00:2C  1     7    scheduled, own windows
#   S45     CAM-1   91:E0:F0:00:00:2D  1     7    scheduled, own windows
#   S46     RAD-2   91:E0:F0:00:00:2E  1     7    scheduled, own windows
#   S47     TCMS-1  91:E0:F0:00:00:2F  1     7    scheduled, own windows
#   S48     RAD-2   91:E0:F0:00:00:30  1     7    scheduled, own windows
# 
# When each talker sends: its frames start at these offsets after the start of every cycle (base time + whole cycles),
# within a window of the given length. Talkers that run the gate list of their own port above do this by themselves.
#   stream  talker port  window   sends at
#   S1      TCMS-1-p1  2208 ns  10416 ns, then every 1000000 ns (4 per cycle)
#   S2      BCU-1-p0   22080 ns  1000 ns, then every 1000000 ns (4 per cycle)
#   S3      TCMS-1-p1  2208 ns  5416 ns, then every 1000000 ns (4 per cycle)
#   S4      BCU-2-p0   22080 ns  1000 ns, then every 1000000 ns (4 per cycle)
#   S5      TCMS-1-p1  2208 ns  3208 ns, then every 1000000 ns (4 per cycle)
#   S6      BCU-3-p0   22080 ns  1000 ns, then every 1000000 ns (4 per cycle)
#   S7      TCMS-1-p1  2208 ns  15416 ns, then every 1000000 ns (4 per cycle)
#   S8      TRU-1-p0   22080 ns  21696 ns, then every 1000000 ns (4 per cycle)
#   S9      TCMS-1-p1  2208 ns  8208 ns, then every 1000000 ns (4 per cycle)
#   S10     TRU-3-p0   22080 ns  6000 ns, then every 1000000 ns (4 per cycle)
#   S11     ETCS-1-p1  22080 ns  1000 ns, then every 1000000 ns (4 per cycle)
#   S12     TCMS-1-p1  2208 ns  1000 ns, then every 1000000 ns (4 per cycle)
#   S13     ETCS-1-p1  81600 ns  58600 ns, then every 2000000 ns (2 per cycle)
#   S14     DMI-1-p1   11840 ns  13448 ns, then every 2000000 ns (2 per cycle)
#   S15     ETCS-1-p1  11840 ns  46760 ns, then every 1000000 ns (4 per cycle)
#   S16     ETCS-1-p1  11840 ns  34920 ns, then every 1000000 ns (4 per cycle)
#   S17     ETCS-1-p1  11840 ns  23080 ns, then every 1000000 ns (4 per cycle)
#   S18     TCMS-1-p1  12160 ns  27760 ns, then every 1000000 ns (4 per cycle)
#   S19     TCMS-3-p3  4256 ns  36254 ns, then every 1000000 ns (4 per cycle)
#   S20     TCMS-1-p1  8160 ns  17624 ns
#   S21     TCMS-3-p3  8160 ns  40510 ns
#   S22     DMI-1-p1   11840 ns  1000 ns, then every 2000000 ns (2 per cycle)
#   S23     TCMS-1-p1  1184 ns  12624 ns
#   S24     DCU-1L-p1  11840 ns  78310 ns, then every 2000000 ns (2 per cycle)
#   S25     TCMS-1-p1  1184 ns  39920 ns
#   S26     DCU-1R-p0  11840 ns  64096 ns, then every 2000000 ns (2 per cycle)
#   S27     TCMS-1-p1  1184 ns  26576 ns
#   S28     HVAC-1-p0  22080 ns  3038856 ns
#   S29     TCMS-1-p1  1184 ns  1026576 ns
#   S30     DCU-2L-p1  11840 ns  1676 ns, then every 2000000 ns (2 per cycle)
#   S31     TCMS-1-p1  1184 ns  999816 ns
#   S32     DCU-2R-p0  11840 ns  54772 ns, then every 2000000 ns (2 per cycle)
#   S33     TCMS-1-p1  1184 ns  52080 ns
#   S34     HVAC-2-p0  22080 ns  67484 ns
#   S35     TCMS-1-p1  1184 ns  1017624 ns
#   S36     DCU-3L-p1  11840 ns  49662 ns, then every 2000000 ns (2 per cycle)
#   S37     TCMS-1-p1  1184 ns  3026576 ns
#   S38     DCU-3R-p0  11840 ns  40448 ns, then every 2000000 ns (2 per cycle)
#   S39     TCMS-1-p1  1184 ns  3017624 ns
#   S40     HVAC-3-p0  22080 ns  1028160 ns
#   S41     SRV-2-p1   12160 ns  20764 ns, then every 2000000 ns (2 per cycle)
#   S42     SRV-2-p1   12160 ns  8604 ns, then every 2000000 ns (2 per cycle)
#   S43     CAM-1-p0   12160 ns  36616 ns, then every 500000 ns (8 per cycle)
#   S44     CAM-3-p0   12160 ns  48776 ns, then every 500000 ns (8 per cycle)
#   S45     CAM-1-p0   12160 ns  548776 ns, then every 2000000 ns (2 per cycle)
#   S46     RAD-2-p1   4256 ns  73498 ns
#   S47     TCMS-1-p1  8160 ns  43920 ns
#   S48     RAD-2-p1   12160 ns  54946 ns, then every 2000000 ns (2 per cycle)
# On a Linux talker, set the socket priority (SO_PRIORITY) of each stream and map it to the PCP with
#   ip link set dev <vlan-interface> type vlan egress-qos-map <priority>:<pcp>

# BCU-1 → SW-1B  ·  cycle 4000000 ns  ·  13 entries
tc qdisc replace dev BCU-1-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 4000000 \
  sched-entry S 0x00 1000 \
  sched-entry S 0x80 22080 \
  sched-entry S 0x7f 854560 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 22080 \
  sched-entry S 0x7f 854560 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 22080 \
  sched-entry S 0x7f 854560 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 22080 \
  sched-entry S 0x7f 854560 \
  sched-entry S 0x00 122360 \
  flags 0x2

# BCU-2 → SW-2B  ·  cycle 4000000 ns  ·  13 entries
tc qdisc replace dev BCU-2-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 4000000 \
  sched-entry S 0x00 1000 \
  sched-entry S 0x80 22080 \
  sched-entry S 0x7f 854560 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 22080 \
  sched-entry S 0x7f 854560 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 22080 \
  sched-entry S 0x7f 854560 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 22080 \
  sched-entry S 0x7f 854560 \
  sched-entry S 0x00 122360 \
  flags 0x2

# BCU-3 → SW-3B  ·  cycle 4000000 ns  ·  13 entries
tc qdisc replace dev BCU-3-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 4000000 \
  sched-entry S 0x00 1000 \
  sched-entry S 0x80 22080 \
  sched-entry S 0x7f 854560 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 22080 \
  sched-entry S 0x7f 854560 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 22080 \
  sched-entry S 0x7f 854560 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 22080 \
  sched-entry S 0x7f 854560 \
  sched-entry S 0x00 122360 \
  flags 0x2

# CAM-1 → SW-1B  ·  cycle 4000000 ns  ·  25 entries
tc qdisc replace dev CAM-1-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 4000000 \
  sched-entry S 0x7f 24280 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 12160 \
  sched-entry S 0x7f 475504 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 24320 \
  sched-entry S 0x7f 463344 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 12160 \
  sched-entry S 0x7f 475504 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 12160 \
  sched-entry S 0x7f 475504 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 12160 \
  sched-entry S 0x7f 475504 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 24320 \
  sched-entry S 0x7f 463344 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 12160 \
  sched-entry S 0x7f 475504 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 12160 \
  sched-entry S 0x7f 451224 \
  flags 0x2

# CAM-3 → SW-3B  ·  cycle 4000000 ns  ·  25 entries
tc qdisc replace dev CAM-3-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 4000000 \
  sched-entry S 0x7f 36440 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 12160 \
  sched-entry S 0x7f 475504 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 12160 \
  sched-entry S 0x7f 475504 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 12160 \
  sched-entry S 0x7f 475504 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 12160 \
  sched-entry S 0x7f 475504 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 12160 \
  sched-entry S 0x7f 475504 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 12160 \
  sched-entry S 0x7f 475504 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 12160 \
  sched-entry S 0x7f 475504 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 12160 \
  sched-entry S 0x7f 439064 \
  flags 0x2

# DCU-1L → SW-1A  ·  cycle 4000000 ns  ·  7 entries
tc qdisc replace dev DCU-1L-p1 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 4000000 \
  sched-entry S 0x00 78310 \
  sched-entry S 0x80 11840 \
  sched-entry S 0x7f 1864800 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 11840 \
  sched-entry S 0x7f 1864800 \
  sched-entry S 0x00 45050 \
  flags 0x2

# DCU-1R → SW-1B  ·  cycle 4000000 ns  ·  7 entries
tc qdisc replace dev DCU-1R-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 4000000 \
  sched-entry S 0x00 64096 \
  sched-entry S 0x80 11840 \
  sched-entry S 0x7f 1864800 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 11840 \
  sched-entry S 0x7f 1864800 \
  sched-entry S 0x00 59264 \
  flags 0x2

# DCU-2L → SW-2A  ·  cycle 4000000 ns  ·  7 entries
tc qdisc replace dev DCU-2L-p1 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 4000000 \
  sched-entry S 0x00 1676 \
  sched-entry S 0x80 11840 \
  sched-entry S 0x7f 1864800 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 11840 \
  sched-entry S 0x7f 1864800 \
  sched-entry S 0x00 121684 \
  flags 0x2

# DCU-2R → SW-2B  ·  cycle 4000000 ns  ·  7 entries
tc qdisc replace dev DCU-2R-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 4000000 \
  sched-entry S 0x00 54772 \
  sched-entry S 0x80 11840 \
  sched-entry S 0x7f 1864800 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 11840 \
  sched-entry S 0x7f 1864800 \
  sched-entry S 0x00 68588 \
  flags 0x2

# DCU-3L → SW-3A  ·  cycle 4000000 ns  ·  7 entries
tc qdisc replace dev DCU-3L-p1 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 4000000 \
  sched-entry S 0x00 49662 \
  sched-entry S 0x80 11840 \
  sched-entry S 0x7f 1864800 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 11840 \
  sched-entry S 0x7f 1864800 \
  sched-entry S 0x00 73698 \
  flags 0x2

# DCU-3R → SW-3B  ·  cycle 4000000 ns  ·  7 entries
tc qdisc replace dev DCU-3R-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 4000000 \
  sched-entry S 0x00 40448 \
  sched-entry S 0x80 11840 \
  sched-entry S 0x7f 1864800 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 11840 \
  sched-entry S 0x7f 1864800 \
  sched-entry S 0x00 82912 \
  flags 0x2

# DMI-1 → SW-1A  ·  cycle 4000000 ns  ·  11 entries
tc qdisc replace dev DMI-1-p1 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 4000000 \
  sched-entry S 0x00 1000 \
  sched-entry S 0x80 11840 \
  sched-entry S 0x00 608 \
  sched-entry S 0x80 11840 \
  sched-entry S 0x7f 1852352 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 11840 \
  sched-entry S 0x00 608 \
  sched-entry S 0x80 11840 \
  sched-entry S 0x7f 1852352 \
  sched-entry S 0x00 122360 \
  flags 0x2

# ETCS-1 → SW-1A  ·  cycle 4000000 ns  ·  13 entries
tc qdisc replace dev ETCS-1-p1 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 4000000 \
  sched-entry S 0x00 1000 \
  sched-entry S 0x80 139200 \
  sched-entry S 0x7f 737440 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 57600 \
  sched-entry S 0x7f 819040 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 139200 \
  sched-entry S 0x7f 737440 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 57600 \
  sched-entry S 0x7f 819040 \
  sched-entry S 0x00 122360 \
  flags 0x2

# HVAC-1 → SW-1B  ·  cycle 4000000 ns  ·  4 entries
tc qdisc replace dev HVAC-1-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 4000000 \
  sched-entry S 0x7f 2915496 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 22080 \
  sched-entry S 0x7f 939064 \
  flags 0x2

# HVAC-2 → SW-2B  ·  cycle 4000000 ns  ·  4 entries
tc qdisc replace dev HVAC-2-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 4000000 \
  sched-entry S 0x00 67484 \
  sched-entry S 0x80 22080 \
  sched-entry S 0x7f 3854560 \
  sched-entry S 0x00 55876 \
  flags 0x2

# HVAC-3 → SW-3B  ·  cycle 4000000 ns  ·  4 entries
tc qdisc replace dev HVAC-3-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 4000000 \
  sched-entry S 0x7f 904800 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 22080 \
  sched-entry S 0x7f 2949760 \
  flags 0x2

# RAD-2 → SW-2A  ·  cycle 4000000 ns  ·  9 entries
tc qdisc replace dev RAD-2-p1 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 4000000 \
  sched-entry S 0x7f 42610 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 12160 \
  sched-entry S 0x00 6392 \
  sched-entry S 0x80 4256 \
  sched-entry S 0x7f 1964856 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 12160 \
  sched-entry S 0x7f 1932894 \
  flags 0x2

# SRV-2 → SW-2A  ·  cycle 4000000 ns  ·  7 entries
tc qdisc replace dev SRV-2-p1 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 4000000 \
  sched-entry S 0x00 8604 \
  sched-entry S 0x80 24320 \
  sched-entry S 0x7f 1963344 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 24320 \
  sched-entry S 0x7f 1963344 \
  sched-entry S 0x00 3732 \
  flags 0x2

# SW-1A → DCU-1L  ·  cycle 4000000 ns  ·  4 entries
tc qdisc replace dev SW-1A-p1 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 4000000 \
  sched-entry S 0x00 16848 \
  sched-entry S 0x80 11840 \
  sched-entry S 0x7f 3864800 \
  sched-entry S 0x00 106512 \
  flags 0x2

# SW-1A → DMI-1  ·  cycle 4000000 ns  ·  15 entries
tc qdisc replace dev SW-1A-p4 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 4000000 \
  sched-entry S 0x00 28824 \
  sched-entry S 0x80 81600 \
  sched-entry S 0x00 32816 \
  sched-entry S 0x80 81600 \
  sched-entry S 0x7f 230966 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 121600 \
  sched-entry S 0x7f 1319114 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 81600 \
  sched-entry S 0x7f 230966 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 121600 \
  sched-entry S 0x7f 1204698 \
  sched-entry S 0x00 94536 \
  flags 0x2

# SW-1A → ETCS-1  ·  cycle 4000000 ns  ·  13 entries
tc qdisc replace dev SW-1A-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 4000000 \
  sched-entry S 0x00 6248 \
  sched-entry S 0x80 33920 \
  sched-entry S 0x7f 842720 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 22080 \
  sched-entry S 0x7f 854560 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 33920 \
  sched-entry S 0x7f 842720 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 22080 \
  sched-entry S 0x7f 854560 \
  sched-entry S 0x00 117112 \
  flags 0x2

# SW-1A → SW-1B  ·  cycle 4000000 ns  ·  56 entries
# WARNING: 56 entries, but the tc tool takes at most 30 in one command. It ends with an error, and this port gets no gate list.
tc qdisc replace dev SW-1A-p6 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 4000000 \
  sched-entry S 0x00 10664 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 2792 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 2792 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 7928 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 12160 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 4472 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 5320 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 4152 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x7f 928880 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 5440 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 2792 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 2792 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 14592 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 10656 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x7f 935504 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 2792 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 2792 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 14592 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 10656 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x7f 935504 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 2792 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 2792 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 14592 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 10656 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x7f 935504 \
  sched-entry S 0x00 1672 \
  flags 0x2

# SW-1A → SW-2A  ·  cycle 4000000 ns  ·  67 entries
# WARNING: 67 entries, but the tc tool takes at most 30 in one command. It ends with an error, and this port gets no gate list.
tc qdisc replace dev SW-1A-p5 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 4000000 \
  sched-entry S 0x00 8456 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 2792 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 9960 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 20320 \
  sched-entry S 0x00 3726 \
  sched-entry S 0x80 12160 \
  sched-entry S 0x7f 475504 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 12160 \
  sched-entry S 0x7f 416954 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 2792 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 6184 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 7768 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 5976 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 12160 \
  sched-entry S 0x00 11886 \
  sched-entry S 0x80 12160 \
  sched-entry S 0x7f 475504 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 12160 \
  sched-entry S 0x7f 416954 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 2792 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 9960 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 12160 \
  sched-entry S 0x00 11886 \
  sched-entry S 0x80 12160 \
  sched-entry S 0x7f 475504 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 12160 \
  sched-entry S 0x7f 416954 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 2792 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 6184 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 7768 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 5976 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 12160 \
  sched-entry S 0x00 11886 \
  sched-entry S 0x80 12160 \
  sched-entry S 0x7f 475504 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 12160 \
  sched-entry S 0x7f 416954 \
  sched-entry S 0x00 3880 \
  flags 0x2

# SW-1A → TCMS-1  ·  cycle 4000000 ns  ·  97 entries
# WARNING: 97 entries, but the tc tool takes at most 30 in one command. It ends with an error, and this port gets no gate list.
tc qdisc replace dev SW-1A-p7 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 4000000 \
  sched-entry S 0x7f 3544 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 4056 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 3030 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 3140 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 3140 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 2792 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 2792 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 4080 \
  sched-entry S 0x80 4256 \
  sched-entry S 0x00 5592 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 4256 \
  sched-entry S 0x00 744 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 8816 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 908386 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 3030 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 3140 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 3140 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 2792 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 2792 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 4080 \
  sched-entry S 0x80 4256 \
  sched-entry S 0x00 6616 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 932122 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 4056 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 3030 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 3140 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 3140 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 2792 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 2792 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 4080 \
  sched-entry S 0x80 4256 \
  sched-entry S 0x00 5592 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 8816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x7f 919410 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 3030 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 3140 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 3140 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 2792 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 2792 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 4080 \
  sched-entry S 0x80 4256 \
  sched-entry S 0x00 6616 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 928578 \
  flags 0x2

# SW-1B → BCU-1  ·  cycle 4000000 ns  ·  21 entries
tc qdisc replace dev SW-1B-p6 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 4000000 \
  sched-entry S 0x00 20902 \
  sched-entry S 0x80 22080 \
  sched-entry S 0x00 22872 \
  sched-entry S 0x80 11840 \
  sched-entry S 0x7f 819848 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 22080 \
  sched-entry S 0x00 22872 \
  sched-entry S 0x80 11840 \
  sched-entry S 0x7f 819848 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 22080 \
  sched-entry S 0x00 22872 \
  sched-entry S 0x80 11840 \
  sched-entry S 0x7f 819848 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 22080 \
  sched-entry S 0x00 22872 \
  sched-entry S 0x80 11840 \
  sched-entry S 0x7f 819848 \
  sched-entry S 0x00 102458 \
  flags 0x2

# SW-1B → DCU-1R  ·  cycle 4000000 ns  ·  4 entries
tc qdisc replace dev SW-1B-p5 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 4000000 \
  sched-entry S 0x00 48358 \
  sched-entry S 0x80 11840 \
  sched-entry S 0x7f 3864800 \
  sched-entry S 0x00 75002 \
  flags 0x2

# SW-1B → HVAC-1  ·  cycle 4000000 ns  ·  4 entries
tc qdisc replace dev SW-1B-p10 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 4000000 \
  sched-entry S 0x00 35014 \
  sched-entry S 0x80 11840 \
  sched-entry S 0x7f 3864800 \
  sched-entry S 0x00 88346 \
  flags 0x2

# SW-1B → SW-1A  ·  cycle 4000000 ns  ·  76 entries
# WARNING: 76 entries, but the tc tool takes at most 30 in one command. It ends with an error, and this port gets no gate list.
tc qdisc replace dev SW-1B-p4 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 4000000 \
  sched-entry S 0x7f 13784 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 3140 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 3140 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 2792 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 2792 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 2792 \
  sched-entry S 0x80 13344 \
  sched-entry S 0x00 8816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x7f 5456 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 439320 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 24320 \
  sched-entry S 0x7f 437648 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 3140 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 3140 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 2792 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 2792 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 2792 \
  sched-entry S 0x80 14368 \
  sched-entry S 0x7f 473296 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 12160 \
  sched-entry S 0x7f 449808 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 3140 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 3140 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 2792 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 2792 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 2792 \
  sched-entry S 0x80 13344 \
  sched-entry S 0x00 8816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x7f 459320 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 24320 \
  sched-entry S 0x7f 437648 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 3140 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 3140 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 2792 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 2792 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 2792 \
  sched-entry S 0x80 14368 \
  sched-entry S 0x7f 473296 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 12160 \
  sched-entry S 0x7f 436024 \
  flags 0x2

# SW-1B → SW-2B  ·  cycle 4000000 ns  ·  29 entries
tc qdisc replace dev SW-1B-p1 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 4000000 \
  sched-entry S 0x7f 3566 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 23568 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 5320 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x7f 934216 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 6464 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 23568 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x7f 948368 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 23568 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x7f 948368 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 23568 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x7f 944802 \
  flags 0x2

# SW-1B → TRU-1  ·  cycle 4000000 ns  ·  13 entries
tc qdisc replace dev SW-1B-p2 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 4000000 \
  sched-entry S 0x00 25902 \
  sched-entry S 0x80 22080 \
  sched-entry S 0x7f 854560 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 22080 \
  sched-entry S 0x7f 854560 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 22080 \
  sched-entry S 0x7f 854560 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 22080 \
  sched-entry S 0x7f 854560 \
  sched-entry S 0x00 97458 \
  flags 0x2

# SW-2A → DCU-2L  ·  cycle 4000000 ns  ·  4 entries
tc qdisc replace dev SW-2A-p1 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 4000000 \
  sched-entry S 0x7f 911764 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 11840 \
  sched-entry S 0x7f 2953036 \
  flags 0x2

# SW-2A → PIS-2  ·  cycle 4000000 ns  ·  7 entries
tc qdisc replace dev SW-2A-p4 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 4000000 \
  sched-entry S 0x00 35964 \
  sched-entry S 0x80 121600 \
  sched-entry S 0x7f 1755040 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 121600 \
  sched-entry S 0x7f 1755040 \
  sched-entry S 0x00 87396 \
  flags 0x2

# SW-2A → RAD-2  ·  cycle 4000000 ns  ·  4 entries
tc qdisc replace dev SW-2A-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 4000000 \
  sched-entry S 0x7f 54084 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 8160 \
  sched-entry S 0x7f 3925420 \
  flags 0x2

# SW-2A → SRV-2  ·  cycle 4000000 ns  ·  25 entries
tc qdisc replace dev SW-2A-p3 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 4000000 \
  sched-entry S 0x7f 57810 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 36480 \
  sched-entry S 0x7f 463344 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 24320 \
  sched-entry S 0x7f 463344 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 24320 \
  sched-entry S 0x7f 463344 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 24320 \
  sched-entry S 0x7f 451184 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 36480 \
  sched-entry S 0x7f 463344 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 24320 \
  sched-entry S 0x7f 463344 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 24320 \
  sched-entry S 0x7f 463344 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 24320 \
  sched-entry S 0x7f 393374 \
  flags 0x2

# SW-2A → SW-1A  ·  cycle 4000000 ns  ·  27 entries
tc qdisc replace dev SW-2A-p7 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 4000000 \
  sched-entry S 0x7f 4220 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x7f 20870 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 4256 \
  sched-entry S 0x7f 1328 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 10744 \
  sched-entry S 0x80 4256 \
  sched-entry S 0x7f 953560 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 4256 \
  sched-entry S 0x7f 949018 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x7f 20870 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 4256 \
  sched-entry S 0x7f 1328 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x7f 968560 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 4256 \
  sched-entry S 0x7f 944798 \
  flags 0x2

# SW-2A → SW-3A  ·  cycle 4000000 ns  ·  52 entries
# WARNING: 52 entries, but the tc tool takes at most 30 in one command. It ends with an error, and this port gets no gate list.
tc qdisc replace dev SW-2A-p5 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 4000000 \
  sched-entry S 0x7f 1468 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 2792 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 2792 \
  sched-entry S 0x80 12160 \
  sched-entry S 0x00 6320 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x7f 2456 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 12160 \
  sched-entry S 0x7f 931048 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 2792 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 5160 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x7f 2592 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x7f 2456 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 12160 \
  sched-entry S 0x7f 931048 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 2792 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 2792 \
  sched-entry S 0x80 12160 \
  sched-entry S 0x00 6320 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x7f 2456 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 12160 \
  sched-entry S 0x7f 931048 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 2792 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 5160 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 7768 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 5976 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x7f 2456 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 12160 \
  sched-entry S 0x7f 929580 \
  flags 0x2

# SW-2B → BCU-2  ·  cycle 4000000 ns  ·  21 entries
tc qdisc replace dev SW-2B-p6 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 4000000 \
  sched-entry S 0x00 21250 \
  sched-entry S 0x80 22080 \
  sched-entry S 0x00 15008 \
  sched-entry S 0x80 11840 \
  sched-entry S 0x7f 827712 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 22080 \
  sched-entry S 0x00 15008 \
  sched-entry S 0x80 11840 \
  sched-entry S 0x7f 827712 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 22080 \
  sched-entry S 0x00 15008 \
  sched-entry S 0x80 11840 \
  sched-entry S 0x7f 827712 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 22080 \
  sched-entry S 0x00 15008 \
  sched-entry S 0x80 11840 \
  sched-entry S 0x7f 827712 \
  sched-entry S 0x00 102110 \
  flags 0x2

# SW-2B → DCU-2R  ·  cycle 4000000 ns  ·  4 entries
tc qdisc replace dev SW-2B-p10 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 4000000 \
  sched-entry S 0x7f 889218 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 11840 \
  sched-entry S 0x7f 2975582 \
  flags 0x2

# SW-2B → HVAC-2  ·  cycle 4000000 ns  ·  4 entries
tc qdisc replace dev SW-2B-p2 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 4000000 \
  sched-entry S 0x00 64842 \
  sched-entry S 0x80 11840 \
  sched-entry S 0x7f 3864800 \
  sched-entry S 0x00 58518 \
  flags 0x2

# SW-2B → SW-1B  ·  cycle 4000000 ns  ·  45 entries
# WARNING: 45 entries, but the tc tool takes at most 30 in one command. It ends with an error, and this port gets no gate list.
tc qdisc replace dev SW-2B-p7 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 4000000 \
  sched-entry S 0x7f 13784 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 3140 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 2792 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 8640 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 8816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x7f 9432 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 918972 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 3140 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 2792 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 7616 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 952948 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 3140 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 2792 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 8640 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 8816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x7f 942948 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 3140 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 2792 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 961324 \
  flags 0x2

# SW-3A → DCU-3L  ·  cycle 4000000 ns  ·  4 entries
tc qdisc replace dev SW-3A-p3 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 4000000 \
  sched-entry S 0x7f 907136 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 11840 \
  sched-entry S 0x7f 2957664 \
  flags 0x2

# SW-3A → DMI-3  ·  cycle 4000000 ns  ·  4 entries
tc qdisc replace dev SW-3A-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 4000000 \
  sched-entry S 0x00 51710 \
  sched-entry S 0x80 81600 \
  sched-entry S 0x7f 3795040 \
  sched-entry S 0x00 71650 \
  flags 0x2

# SW-3A → PIS-3  ·  cycle 4000000 ns  ·  7 entries
tc qdisc replace dev SW-3A-p4 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 4000000 \
  sched-entry S 0x00 39104 \
  sched-entry S 0x80 121600 \
  sched-entry S 0x7f 1755040 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 121600 \
  sched-entry S 0x7f 1755040 \
  sched-entry S 0x00 84256 \
  flags 0x2

# SW-3A → SW-2A  ·  cycle 4000000 ns  ·  43 entries
# WARNING: 43 entries, but the tc tool takes at most 30 in one command. It ends with an error, and this port gets no gate list.
tc qdisc replace dev SW-3A-p7 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 4000000 \
  sched-entry S 0x7f 31214 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 4256 \
  sched-entry S 0x7f 4400 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x7f 1104 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 12160 \
  sched-entry S 0x7f 475504 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 12160 \
  sched-entry S 0x7f 439888 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 4256 \
  sched-entry S 0x7f 19024 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 12160 \
  sched-entry S 0x7f 475504 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 12160 \
  sched-entry S 0x7f 439888 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 4256 \
  sched-entry S 0x7f 4400 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x7f 1104 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 12160 \
  sched-entry S 0x7f 475504 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 12160 \
  sched-entry S 0x7f 439888 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 4256 \
  sched-entry S 0x7f 19024 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 12160 \
  sched-entry S 0x7f 475504 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 12160 \
  sched-entry S 0x7f 408674 \
  flags 0x2

# SW-3A → SW-3B  ·  cycle 4000000 ns  ·  36 entries
# WARNING: 36 entries, but the tc tool takes at most 30 in one command. It ends with an error, and this port gets no gate list.
tc qdisc replace dev SW-3A-p6 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 4000000 \
  sched-entry S 0x7f 6816 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 2792 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 7912 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x7f 959024 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 2792 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 7912 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x7f 959024 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 2792 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 7912 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x7f 959024 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 2792 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 4136 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 7768 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 5976 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x7f 952208 \
  flags 0x2

# SW-3A → TCMS-3  ·  cycle 4000000 ns  ·  13 entries
tc qdisc replace dev SW-3A-p5 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 4000000 \
  sched-entry S 0x7f 61224 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 12160 \
  sched-entry S 0x7f 975504 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 12160 \
  sched-entry S 0x7f 975504 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 12160 \
  sched-entry S 0x7f 975504 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 12160 \
  sched-entry S 0x7f 914280 \
  flags 0x2

# SW-3B → BCU-3  ·  cycle 4000000 ns  ·  21 entries
tc qdisc replace dev SW-3B-p6 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 4000000 \
  sched-entry S 0x00 24390 \
  sched-entry S 0x80 22080 \
  sched-entry S 0x00 4352 \
  sched-entry S 0x80 11840 \
  sched-entry S 0x7f 838368 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 22080 \
  sched-entry S 0x00 4352 \
  sched-entry S 0x80 11840 \
  sched-entry S 0x7f 838368 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 22080 \
  sched-entry S 0x00 4352 \
  sched-entry S 0x80 11840 \
  sched-entry S 0x7f 838368 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 22080 \
  sched-entry S 0x00 4352 \
  sched-entry S 0x80 11840 \
  sched-entry S 0x7f 838368 \
  sched-entry S 0x00 98970 \
  flags 0x2

# SW-3B → DCU-3R  ·  cycle 4000000 ns  ·  4 entries
tc qdisc replace dev SW-3B-p7 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 4000000 \
  sched-entry S 0x7f 2920302 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 11840 \
  sched-entry S 0x7f 944498 \
  flags 0x2

# SW-3B → HVAC-3  ·  cycle 4000000 ns  ·  4 entries
tc qdisc replace dev SW-3B-p2 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 4000000 \
  sched-entry S 0x7f 2911350 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 11840 \
  sched-entry S 0x7f 953450 \
  flags 0x2

# SW-3B → SW-2B  ·  cycle 4000000 ns  ·  30 entries
tc qdisc replace dev SW-3B-p3 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 4000000 \
  sched-entry S 0x7f 13784 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 2792 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 9664 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x7f 957272 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 2792 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 7616 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 958296 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 2792 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 9664 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x7f 957272 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 2792 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 966672 \
  flags 0x2

# SW-3B → SW-3A  ·  cycle 4000000 ns  ·  25 entries
tc qdisc replace dev SW-3B-p4 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 4000000 \
  sched-entry S 0x7f 51640 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 12160 \
  sched-entry S 0x7f 475504 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 12160 \
  sched-entry S 0x7f 475504 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 12160 \
  sched-entry S 0x7f 475504 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 12160 \
  sched-entry S 0x7f 475504 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 12160 \
  sched-entry S 0x7f 475504 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 12160 \
  sched-entry S 0x7f 475504 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 12160 \
  sched-entry S 0x7f 475504 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 12160 \
  sched-entry S 0x7f 423864 \
  flags 0x2

# SW-3B → TRU-3  ·  cycle 4000000 ns  ·  13 entries
tc qdisc replace dev SW-3B-p10 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 4000000 \
  sched-entry S 0x00 29390 \
  sched-entry S 0x80 22080 \
  sched-entry S 0x7f 854560 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 22080 \
  sched-entry S 0x7f 854560 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 22080 \
  sched-entry S 0x7f 854560 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 22080 \
  sched-entry S 0x7f 854560 \
  sched-entry S 0x00 93970 \
  flags 0x2

# TCMS-1 → SW-1A  ·  cycle 4000000 ns  ·  39 entries
# WARNING: 39 entries, but the tc tool takes at most 30 in one command. It ends with an error, and this port gets no gate list.
tc qdisc replace dev TCMS-1-p1 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 4000000 \
  sched-entry S 0x00 1000 \
  sched-entry S 0x80 6624 \
  sched-entry S 0x00 584 \
  sched-entry S 0x80 5600 \
  sched-entry S 0x00 1608 \
  sched-entry S 0x80 10368 \
  sched-entry S 0x00 792 \
  sched-entry S 0x80 14528 \
  sched-entry S 0x00 2816 \
  sched-entry S 0x80 9344 \
  sched-entry S 0x7f 934216 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 7808 \
  sched-entry S 0x00 584 \
  sched-entry S 0x80 4416 \
  sched-entry S 0x00 2792 \
  sched-entry S 0x80 3392 \
  sched-entry S 0x00 7768 \
  sched-entry S 0x80 13344 \
  sched-entry S 0x7f 948744 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 6624 \
  sched-entry S 0x00 584 \
  sched-entry S 0x80 4416 \
  sched-entry S 0x00 2792 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 10136 \
  sched-entry S 0x80 12160 \
  sched-entry S 0x7f 948744 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 6624 \
  sched-entry S 0x00 584 \
  sched-entry S 0x80 4416 \
  sched-entry S 0x00 2792 \
  sched-entry S 0x80 3392 \
  sched-entry S 0x00 7768 \
  sched-entry S 0x80 13344 \
  sched-entry S 0x7f 948744 \
  sched-entry S 0x00 11336 \
  flags 0x2

# TCMS-3 → SW-3A  ·  cycle 4000000 ns  ·  13 entries
tc qdisc replace dev TCMS-3-p3 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 4000000 \
  sched-entry S 0x7f 23918 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 12416 \
  sched-entry S 0x7f 975248 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 4256 \
  sched-entry S 0x7f 983408 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 4256 \
  sched-entry S 0x7f 983408 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 4256 \
  sched-entry S 0x7f 959490 \
  flags 0x2

# TRU-1 → SW-1B  ·  cycle 4000000 ns  ·  13 entries
tc qdisc replace dev TRU-1-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 4000000 \
  sched-entry S 0x00 21696 \
  sched-entry S 0x80 22080 \
  sched-entry S 0x7f 854560 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 22080 \
  sched-entry S 0x7f 854560 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 22080 \
  sched-entry S 0x7f 854560 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 22080 \
  sched-entry S 0x7f 854560 \
  sched-entry S 0x00 101664 \
  flags 0x2

# TRU-3 → SW-3B  ·  cycle 4000000 ns  ·  13 entries
tc qdisc replace dev TRU-3-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 4000000 \
  sched-entry S 0x00 6000 \
  sched-entry S 0x80 22080 \
  sched-entry S 0x7f 854560 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 22080 \
  sched-entry S 0x7f 854560 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 22080 \
  sched-entry S 0x7f 854560 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 22080 \
  sched-entry S 0x7f 854560 \
  sched-entry S 0x00 117360 \
  flags 0x2

# ---- Forwarding: static entries so every stream takes its scheduled route ----
# Needs VLAN filtering on the bridge:  ip link set dev <bridge> type bridge vlan_filtering 1
# Static entries take precedence over learned addresses.
# The network has loops. Take the stream VLANs out of spanning-tree control (e.g. map them to the traffic-engineering tree, MSTID 4094), otherwise spanning tree may block links these entries need.
# NOTE: Streams use VLAN 1, which is the default untagged VLAN (PVID 1) on many Linux bridges and managed switches: 'bridge vlan add … vid 1' can alter a port's default VLAN or mix scheduled streams with untagged traffic. Consider switching to a dedicated stream VLAN (e.g. 100) before deploying.
# Group addresses (bridge mdb) need Linux 5.11 or newer and multicast snooping on the bridge (mcast_snooping 1, the default).
# Name of the bridge interface on the switches; to use another one:  BRIDGE=<name> sh <this file>
BRIDGE="${BRIDGE:-br0}"

# SW-1A
bridge vlan add dev SW-1A-p0 vid 1
bridge vlan add dev SW-1A-p1 vid 1
bridge vlan add dev SW-1A-p4 vid 1
bridge vlan add dev SW-1A-p5 vid 1
bridge vlan add dev SW-1A-p6 vid 1
bridge vlan add dev SW-1A-p7 vid 1
bridge mdb add dev "$BRIDGE" port SW-1A-p6 grp 91:E0:F0:00:00:01 permanent vid 1   # S1
bridge mdb add dev "$BRIDGE" port SW-1A-p7 grp 91:E0:F0:00:00:02 permanent vid 1   # S2
bridge mdb add dev "$BRIDGE" port SW-1A-p6 grp 91:E0:F0:00:00:03 permanent vid 1   # S3
bridge mdb add dev "$BRIDGE" port SW-1A-p7 grp 91:E0:F0:00:00:04 permanent vid 1   # S4
bridge mdb add dev "$BRIDGE" port SW-1A-p5 grp 91:E0:F0:00:00:05 permanent vid 1   # S5
bridge mdb add dev "$BRIDGE" port SW-1A-p7 grp 91:E0:F0:00:00:06 permanent vid 1   # S6
bridge mdb add dev "$BRIDGE" port SW-1A-p6 grp 91:E0:F0:00:00:07 permanent vid 1   # S7
bridge mdb add dev "$BRIDGE" port SW-1A-p7 grp 91:E0:F0:00:00:08 permanent vid 1   # S8
bridge mdb add dev "$BRIDGE" port SW-1A-p5 grp 91:E0:F0:00:00:09 permanent vid 1   # S9
bridge mdb add dev "$BRIDGE" port SW-1A-p7 grp 91:E0:F0:00:00:0A permanent vid 1   # S10
bridge mdb add dev "$BRIDGE" port SW-1A-p7 grp 91:E0:F0:00:00:0B permanent vid 1   # S11
bridge mdb add dev "$BRIDGE" port SW-1A-p0 grp 91:E0:F0:00:00:0C permanent vid 1   # S12
bridge mdb add dev "$BRIDGE" port SW-1A-p4 grp 91:E0:F0:00:00:0D permanent vid 1   # S13
bridge mdb add dev "$BRIDGE" port SW-1A-p0 grp 91:E0:F0:00:00:0E permanent vid 1   # S14
bridge mdb add dev "$BRIDGE" port SW-1A-p6 grp 91:E0:F0:00:00:0F permanent vid 1   # S15
bridge mdb add dev "$BRIDGE" port SW-1A-p6 grp 91:E0:F0:00:00:10 permanent vid 1   # S16
bridge mdb add dev "$BRIDGE" port SW-1A-p5 grp 91:E0:F0:00:00:11 permanent vid 1   # S17
bridge mdb add dev "$BRIDGE" port SW-1A-p5 grp 91:E0:F0:00:00:12 permanent vid 1   # S18
bridge mdb add dev "$BRIDGE" port SW-1A-p7 grp 91:E0:F0:00:00:13 permanent vid 1   # S19
bridge mdb add dev "$BRIDGE" port SW-1A-p4 grp 91:E0:F0:00:00:14 permanent vid 1   # S20
bridge mdb add dev "$BRIDGE" port SW-1A-p7 grp 91:E0:F0:00:00:16 permanent vid 1   # S22
bridge mdb add dev "$BRIDGE" port SW-1A-p1 grp 91:E0:F0:00:00:17 permanent vid 1   # S23
bridge mdb add dev "$BRIDGE" port SW-1A-p7 grp 91:E0:F0:00:00:18 permanent vid 1   # S24
bridge mdb add dev "$BRIDGE" port SW-1A-p6 grp 91:E0:F0:00:00:19 permanent vid 1   # S25
bridge mdb add dev "$BRIDGE" port SW-1A-p7 grp 91:E0:F0:00:00:1A permanent vid 1   # S26
bridge mdb add dev "$BRIDGE" port SW-1A-p6 grp 91:E0:F0:00:00:1B permanent vid 1   # S27
bridge mdb add dev "$BRIDGE" port SW-1A-p7 grp 91:E0:F0:00:00:1C permanent vid 1   # S28
bridge mdb add dev "$BRIDGE" port SW-1A-p5 grp 91:E0:F0:00:00:1D permanent vid 1   # S29
bridge mdb add dev "$BRIDGE" port SW-1A-p7 grp 91:E0:F0:00:00:1E permanent vid 1   # S30
bridge mdb add dev "$BRIDGE" port SW-1A-p6 grp 91:E0:F0:00:00:1F permanent vid 1   # S31
bridge mdb add dev "$BRIDGE" port SW-1A-p7 grp 91:E0:F0:00:00:20 permanent vid 1   # S32
bridge mdb add dev "$BRIDGE" port SW-1A-p6 grp 91:E0:F0:00:00:21 permanent vid 1   # S33
bridge mdb add dev "$BRIDGE" port SW-1A-p7 grp 91:E0:F0:00:00:22 permanent vid 1   # S34
bridge mdb add dev "$BRIDGE" port SW-1A-p5 grp 91:E0:F0:00:00:23 permanent vid 1   # S35
bridge mdb add dev "$BRIDGE" port SW-1A-p7 grp 91:E0:F0:00:00:24 permanent vid 1   # S36
bridge mdb add dev "$BRIDGE" port SW-1A-p5 grp 91:E0:F0:00:00:25 permanent vid 1   # S37
bridge mdb add dev "$BRIDGE" port SW-1A-p7 grp 91:E0:F0:00:00:26 permanent vid 1   # S38
bridge mdb add dev "$BRIDGE" port SW-1A-p5 grp 91:E0:F0:00:00:27 permanent vid 1   # S39
bridge mdb add dev "$BRIDGE" port SW-1A-p7 grp 91:E0:F0:00:00:28 permanent vid 1   # S40
bridge mdb add dev "$BRIDGE" port SW-1A-p5 grp 91:E0:F0:00:00:2B permanent vid 1   # S43
bridge mdb add dev "$BRIDGE" port SW-1A-p4 grp 91:E0:F0:00:00:2D permanent vid 1   # S45
bridge mdb add dev "$BRIDGE" port SW-1A-p7 grp 91:E0:F0:00:00:2E permanent vid 1   # S46
bridge mdb add dev "$BRIDGE" port SW-1A-p5 grp 91:E0:F0:00:00:2F permanent vid 1   # S47

# SW-1B
bridge vlan add dev SW-1B-p1 vid 1
bridge vlan add dev SW-1B-p2 vid 1
bridge vlan add dev SW-1B-p4 vid 1
bridge vlan add dev SW-1B-p5 vid 1
bridge vlan add dev SW-1B-p6 vid 1
bridge vlan add dev SW-1B-p7 vid 1
bridge vlan add dev SW-1B-p10 vid 1
bridge mdb add dev "$BRIDGE" port SW-1B-p6 grp 91:E0:F0:00:00:01 permanent vid 1   # S1
bridge mdb add dev "$BRIDGE" port SW-1B-p4 grp 91:E0:F0:00:00:02 permanent vid 1   # S2
bridge mdb add dev "$BRIDGE" port SW-1B-p1 grp 91:E0:F0:00:00:03 permanent vid 1   # S3
bridge mdb add dev "$BRIDGE" port SW-1B-p4 grp 91:E0:F0:00:00:04 permanent vid 1   # S4
bridge mdb add dev "$BRIDGE" port SW-1B-p4 grp 91:E0:F0:00:00:06 permanent vid 1   # S6
bridge mdb add dev "$BRIDGE" port SW-1B-p2 grp 91:E0:F0:00:00:07 permanent vid 1   # S7
bridge mdb add dev "$BRIDGE" port SW-1B-p4 grp 91:E0:F0:00:00:08 permanent vid 1   # S8
bridge mdb add dev "$BRIDGE" port SW-1B-p4 grp 91:E0:F0:00:00:0A permanent vid 1   # S10
bridge mdb add dev "$BRIDGE" port SW-1B-p6 grp 91:E0:F0:00:00:0F permanent vid 1   # S15
bridge mdb add dev "$BRIDGE" port SW-1B-p1 grp 91:E0:F0:00:00:10 permanent vid 1   # S16
bridge mdb add dev "$BRIDGE" port SW-1B-p5 grp 91:E0:F0:00:00:19 permanent vid 1   # S25
bridge mdb add dev "$BRIDGE" port SW-1B-p4 grp 91:E0:F0:00:00:1A permanent vid 1   # S26
bridge mdb add dev "$BRIDGE" port SW-1B-p10 grp 91:E0:F0:00:00:1B permanent vid 1   # S27
bridge mdb add dev "$BRIDGE" port SW-1B-p4 grp 91:E0:F0:00:00:1C permanent vid 1   # S28
bridge mdb add dev "$BRIDGE" port SW-1B-p1 grp 91:E0:F0:00:00:1F permanent vid 1   # S31
bridge mdb add dev "$BRIDGE" port SW-1B-p4 grp 91:E0:F0:00:00:20 permanent vid 1   # S32
bridge mdb add dev "$BRIDGE" port SW-1B-p1 grp 91:E0:F0:00:00:21 permanent vid 1   # S33
bridge mdb add dev "$BRIDGE" port SW-1B-p4 grp 91:E0:F0:00:00:22 permanent vid 1   # S34
bridge mdb add dev "$BRIDGE" port SW-1B-p4 grp 91:E0:F0:00:00:26 permanent vid 1   # S38
bridge mdb add dev "$BRIDGE" port SW-1B-p4 grp 91:E0:F0:00:00:28 permanent vid 1   # S40
bridge mdb add dev "$BRIDGE" port SW-1B-p4 grp 91:E0:F0:00:00:2B permanent vid 1   # S43
bridge mdb add dev "$BRIDGE" port SW-1B-p4 grp 91:E0:F0:00:00:2D permanent vid 1   # S45

# SW-2A
bridge vlan add dev SW-2A-p0 vid 1
bridge vlan add dev SW-2A-p1 vid 1
bridge vlan add dev SW-2A-p3 vid 1
bridge vlan add dev SW-2A-p4 vid 1
bridge vlan add dev SW-2A-p5 vid 1
bridge vlan add dev SW-2A-p7 vid 1
bridge mdb add dev "$BRIDGE" port SW-2A-p5 grp 91:E0:F0:00:00:05 permanent vid 1   # S5
bridge mdb add dev "$BRIDGE" port SW-2A-p5 grp 91:E0:F0:00:00:09 permanent vid 1   # S9
bridge mdb add dev "$BRIDGE" port SW-2A-p5 grp 91:E0:F0:00:00:11 permanent vid 1   # S17
bridge mdb add dev "$BRIDGE" port SW-2A-p5 grp 91:E0:F0:00:00:12 permanent vid 1   # S18
bridge mdb add dev "$BRIDGE" port SW-2A-p7 grp 91:E0:F0:00:00:13 permanent vid 1   # S19
bridge mdb add dev "$BRIDGE" port SW-2A-p1 grp 91:E0:F0:00:00:1D permanent vid 1   # S29
bridge mdb add dev "$BRIDGE" port SW-2A-p7 grp 91:E0:F0:00:00:1E permanent vid 1   # S30
bridge mdb add dev "$BRIDGE" port SW-2A-p5 grp 91:E0:F0:00:00:23 permanent vid 1   # S35
bridge mdb add dev "$BRIDGE" port SW-2A-p7 grp 91:E0:F0:00:00:24 permanent vid 1   # S36
bridge mdb add dev "$BRIDGE" port SW-2A-p5 grp 91:E0:F0:00:00:25 permanent vid 1   # S37
bridge mdb add dev "$BRIDGE" port SW-2A-p5 grp 91:E0:F0:00:00:27 permanent vid 1   # S39
bridge mdb add dev "$BRIDGE" port SW-2A-p4 grp 91:E0:F0:00:00:29 permanent vid 1   # S41
bridge mdb add dev "$BRIDGE" port SW-2A-p5 grp 91:E0:F0:00:00:2A permanent vid 1   # S42
bridge mdb add dev "$BRIDGE" port SW-2A-p3 grp 91:E0:F0:00:00:2B permanent vid 1   # S43
bridge mdb add dev "$BRIDGE" port SW-2A-p3 grp 91:E0:F0:00:00:2C permanent vid 1   # S44
bridge mdb add dev "$BRIDGE" port SW-2A-p7 grp 91:E0:F0:00:00:2E permanent vid 1   # S46
bridge mdb add dev "$BRIDGE" port SW-2A-p0 grp 91:E0:F0:00:00:2F permanent vid 1   # S47
bridge mdb add dev "$BRIDGE" port SW-2A-p3 grp 91:E0:F0:00:00:30 permanent vid 1   # S48

# SW-2B
bridge vlan add dev SW-2B-p2 vid 1
bridge vlan add dev SW-2B-p5 vid 1
bridge vlan add dev SW-2B-p6 vid 1
bridge vlan add dev SW-2B-p7 vid 1
bridge vlan add dev SW-2B-p10 vid 1
bridge mdb add dev "$BRIDGE" port SW-2B-p6 grp 91:E0:F0:00:00:03 permanent vid 1   # S3
bridge mdb add dev "$BRIDGE" port SW-2B-p7 grp 91:E0:F0:00:00:04 permanent vid 1   # S4
bridge mdb add dev "$BRIDGE" port SW-2B-p7 grp 91:E0:F0:00:00:06 permanent vid 1   # S6
bridge mdb add dev "$BRIDGE" port SW-2B-p7 grp 91:E0:F0:00:00:0A permanent vid 1   # S10
bridge mdb add dev "$BRIDGE" port SW-2B-p6 grp 91:E0:F0:00:00:10 permanent vid 1   # S16
bridge mdb add dev "$BRIDGE" port SW-2B-p10 grp 91:E0:F0:00:00:1F permanent vid 1   # S31
bridge mdb add dev "$BRIDGE" port SW-2B-p7 grp 91:E0:F0:00:00:20 permanent vid 1   # S32
bridge mdb add dev "$BRIDGE" port SW-2B-p2 grp 91:E0:F0:00:00:21 permanent vid 1   # S33
bridge mdb add dev "$BRIDGE" port SW-2B-p7 grp 91:E0:F0:00:00:22 permanent vid 1   # S34
bridge mdb add dev "$BRIDGE" port SW-2B-p7 grp 91:E0:F0:00:00:26 permanent vid 1   # S38
bridge mdb add dev "$BRIDGE" port SW-2B-p7 grp 91:E0:F0:00:00:28 permanent vid 1   # S40

# SW-3A
bridge vlan add dev SW-3A-p0 vid 1
bridge vlan add dev SW-3A-p3 vid 1
bridge vlan add dev SW-3A-p4 vid 1
bridge vlan add dev SW-3A-p5 vid 1
bridge vlan add dev SW-3A-p6 vid 1
bridge vlan add dev SW-3A-p7 vid 1
bridge mdb add dev "$BRIDGE" port SW-3A-p6 grp 91:E0:F0:00:00:05 permanent vid 1   # S5
bridge mdb add dev "$BRIDGE" port SW-3A-p6 grp 91:E0:F0:00:00:09 permanent vid 1   # S9
bridge mdb add dev "$BRIDGE" port SW-3A-p6 grp 91:E0:F0:00:00:11 permanent vid 1   # S17
bridge mdb add dev "$BRIDGE" port SW-3A-p5 grp 91:E0:F0:00:00:12 permanent vid 1   # S18
bridge mdb add dev "$BRIDGE" port SW-3A-p7 grp 91:E0:F0:00:00:13 permanent vid 1   # S19
bridge mdb add dev "$BRIDGE" port SW-3A-p0 grp 91:E0:F0:00:00:15 permanent vid 1   # S21
bridge mdb add dev "$BRIDGE" port SW-3A-p3 grp 91:E0:F0:00:00:23 permanent vid 1   # S35
bridge mdb add dev "$BRIDGE" port SW-3A-p7 grp 91:E0:F0:00:00:24 permanent vid 1   # S36
bridge mdb add dev "$BRIDGE" port SW-3A-p6 grp 91:E0:F0:00:00:25 permanent vid 1   # S37
bridge mdb add dev "$BRIDGE" port SW-3A-p6 grp 91:E0:F0:00:00:27 permanent vid 1   # S39
bridge mdb add dev "$BRIDGE" port SW-3A-p4 grp 91:E0:F0:00:00:2A permanent vid 1   # S42
bridge mdb add dev "$BRIDGE" port SW-3A-p7 grp 91:E0:F0:00:00:2C permanent vid 1   # S44

# SW-3B
bridge vlan add dev SW-3B-p2 vid 1
bridge vlan add dev SW-3B-p3 vid 1
bridge vlan add dev SW-3B-p4 vid 1
bridge vlan add dev SW-3B-p5 vid 1
bridge vlan add dev SW-3B-p6 vid 1
bridge vlan add dev SW-3B-p7 vid 1
bridge vlan add dev SW-3B-p10 vid 1
bridge mdb add dev "$BRIDGE" port SW-3B-p6 grp 91:E0:F0:00:00:05 permanent vid 1   # S5
bridge mdb add dev "$BRIDGE" port SW-3B-p3 grp 91:E0:F0:00:00:06 permanent vid 1   # S6
bridge mdb add dev "$BRIDGE" port SW-3B-p10 grp 91:E0:F0:00:00:09 permanent vid 1   # S9
bridge mdb add dev "$BRIDGE" port SW-3B-p3 grp 91:E0:F0:00:00:0A permanent vid 1   # S10
bridge mdb add dev "$BRIDGE" port SW-3B-p6 grp 91:E0:F0:00:00:11 permanent vid 1   # S17
bridge mdb add dev "$BRIDGE" port SW-3B-p7 grp 91:E0:F0:00:00:25 permanent vid 1   # S37
bridge mdb add dev "$BRIDGE" port SW-3B-p3 grp 91:E0:F0:00:00:26 permanent vid 1   # S38
bridge mdb add dev "$BRIDGE" port SW-3B-p2 grp 91:E0:F0:00:00:27 permanent vid 1   # S39
bridge mdb add dev "$BRIDGE" port SW-3B-p3 grp 91:E0:F0:00:00:28 permanent vid 1   # S40
bridge mdb add dev "$BRIDGE" port SW-3B-p4 grp 91:E0:F0:00:00:2C permanent vid 1   # S44
