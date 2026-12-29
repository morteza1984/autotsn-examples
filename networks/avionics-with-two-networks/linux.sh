#!/bin/sh
# Avionics with two networks: IEEE 802.1Qbv gate control lists and forwarding entries

# All ports start their 2000000 ns cycle at base time 0 ns (PTP time); talkers send their frames at the offsets of their windows, counted from the same base time.
# Base time 0 lies in the past: every device starts at its next whole cycle counted from the PTP epoch, so all of them stay aligned.

# Destination MAC, VLAN and priority (PCP) each talker must use. The gate lists and forwarding entries only work with this tagging:
#   stream  talker  destination MAC    VLAN  PCP  class
#   S1      ADC-1   91:E0:F0:00:00:01  1     7    scheduled, own windows
#   S2      FCC-1   91:E0:F0:00:00:02  1     7    scheduled, own windows
#   S3      ACT-AL  91:E0:F0:00:00:03  1     7    scheduled, own windows
#   S4      FCC-1   91:E0:F0:00:00:04  1     7    scheduled, own windows
#   S5      ACT-AR  91:E0:F0:00:00:05  1     7    scheduled, own windows
#   S6      FCC-1   91:E0:F0:00:00:06  1     7    scheduled, own windows
#   S7      ACT-EL  91:E0:F0:00:00:07  1     7    scheduled, own windows
#   S8      FCC-1   91:E0:F0:00:00:08  1     7    scheduled, own windows
#   S9      ACT-RU  91:E0:F0:00:00:09  1     7    scheduled, own windows
#   S10     FCC-1   91:E0:F0:00:00:0A  1     7    scheduled, own windows
#   S11     EEC-1   91:E0:F0:00:00:0B  1     7    scheduled, own windows
#   S12     FCC-1   91:E0:F0:00:00:0C  1     7    scheduled, own windows
#   S13     ADC-1   91:E0:F0:00:00:0D  1     7    scheduled, own windows
#   S14     EEC-1   91:E0:F0:00:00:0E  1     7    scheduled, own windows
#   S15     DU-1    91:E0:F0:00:00:0F  1     7    scheduled, own windows
#   S16     FCC-1   91:E0:F0:00:00:10  1     7    scheduled, own windows
#   S17     COM-1   91:E0:F0:00:00:11  1     7    scheduled, own windows
#   S18     RDC-1   91:E0:F0:00:00:12  1     7    scheduled, own windows
#   S19     FCC-1   91:E0:F0:00:00:13  1     7    scheduled, own windows
#   S20     RDC-3   91:E0:F0:00:00:14  1     7    scheduled, own windows
#   S21     FCC-1   91:E0:F0:00:00:15  1     7    scheduled, own windows
#   S22     ADC-2   91:E0:F0:00:00:16  1     7    scheduled, own windows
#   S23     FCC-2   91:E0:F0:00:00:17  1     7    scheduled, own windows
#   S24     ACT-AL  91:E0:F0:00:00:18  1     7    scheduled, own windows
#   S25     FCC-2   91:E0:F0:00:00:19  1     7    scheduled, own windows
#   S26     ACT-AR  91:E0:F0:00:00:1A  1     7    scheduled, own windows
#   S27     FCC-2   91:E0:F0:00:00:1B  1     7    scheduled, own windows
#   S28     ACT-EL  91:E0:F0:00:00:1C  1     7    scheduled, own windows
#   S29     FCC-2   91:E0:F0:00:00:1D  1     7    scheduled, own windows
#   S30     ACT-RU  91:E0:F0:00:00:1E  1     7    scheduled, own windows
#   S31     FCC-2   91:E0:F0:00:00:1F  1     7    scheduled, own windows
#   S32     EEC-2   91:E0:F0:00:00:20  1     7    scheduled, own windows
#   S33     FCC-2   91:E0:F0:00:00:21  1     7    scheduled, own windows
#   S34     ADC-2   91:E0:F0:00:00:22  1     7    scheduled, own windows
#   S35     EEC-2   91:E0:F0:00:00:23  1     7    scheduled, own windows
#   S36     DU-2    91:E0:F0:00:00:24  1     7    scheduled, own windows
#   S37     FCC-2   91:E0:F0:00:00:25  1     7    scheduled, own windows
#   S38     COM-2   91:E0:F0:00:00:26  1     7    scheduled, own windows
#   S39     RDC-2   91:E0:F0:00:00:27  1     7    scheduled, own windows
#   S40     FCC-2   91:E0:F0:00:00:28  1     7    scheduled, own windows
#   S41     RDC-4   91:E0:F0:00:00:29  1     7    scheduled, own windows
#   S42     FCC-2   91:E0:F0:00:00:2A  1     7    scheduled, own windows
#   S43     FCC-1   91:E0:F0:00:00:2B  1     7    scheduled, own windows
#   S44     FCC-2   91:E0:F0:00:00:2C  1     7    scheduled, own windows
#   S45     PL-1    91:E0:F0:00:00:2D  1     7    scheduled, own windows
#   S46     PL-1    91:E0:F0:00:00:2E  1     7    scheduled, own windows
#   S47     SRV-1   91:E0:F0:00:00:2F  1     7    scheduled, own windows
#   S48     SRV-1   91:E0:F0:00:00:30  1     7    scheduled, own windows
# 
# When each talker sends: its frames start at these offsets after the start of every cycle (base time + whole cycles),
# within a window of the given length. Talkers that run the gate list of their own port above do this by themselves.
#   stream  talker port  window   sends at
#   S1      ADC-1-p0   11840 ns  1000 ns, then every 1000000 ns (2 per cycle)
#   S2      FCC-1-p0   1184 ns  3208 ns, then every 1000000 ns (2 per cycle)
#   S3      ACT-AL-p0  11840 ns  1556 ns, then every 1000000 ns (2 per cycle)
#   S4      FCC-1-p0   1184 ns  503208 ns, then every 1000000 ns (2 per cycle)
#   S5      ACT-AR-p0  11840 ns  6556 ns, then every 1000000 ns (2 per cycle)
#   S6      FCC-1-p0   1184 ns  13208 ns, then every 1000000 ns (2 per cycle)
#   S7      ACT-EL-p0  11840 ns  11556 ns, then every 1000000 ns (2 per cycle)
#   S8      FCC-1-p0   1184 ns  18208 ns, then every 1000000 ns (2 per cycle)
#   S9      ACT-RU-p0  11840 ns  16556 ns, then every 1000000 ns (2 per cycle)
#   S10     FCC-1-p0   1184 ns  23208 ns, then every 1000000 ns (2 per cycle)
#   S11     EEC-1-p0   22080 ns  11316 ns, then every 1000000 ns (2 per cycle)
#   S12     FCC-1-p0   8160 ns  31760 ns
#   S13     ADC-1-p0   22080 ns  12840 ns
#   S14     EEC-1-p0   42560 ns  33396 ns
#   S15     DU-1-p0    1184 ns  1000 ns
#   S16     FCC-1-p0   4256 ns  39920 ns
#   S17     COM-1-p1   4256 ns  2918 ns
#   S18     RDC-1-p2   42560 ns  1294 ns
#   S19     FCC-1-p0   2208 ns  4392 ns
#   S20     RDC-3-p2   42560 ns  1000 ns
#   S21     FCC-1-p0   2208 ns  29552 ns
#   S22     ADC-2-p1   11840 ns  1000 ns, then every 1000000 ns (2 per cycle)
#   S23     FCC-2-p2   1184 ns  3208 ns, then every 1000000 ns (2 per cycle)
#   S24     ACT-AL-p1  11840 ns  67725 ns, then every 1000000 ns (2 per cycle)
#   S25     FCC-2-p2   1184 ns  503208 ns, then every 1000000 ns (2 per cycle)
#   S26     ACT-AR-p1  11840 ns  317725 ns, then every 1000000 ns (2 per cycle)
#   S27     FCC-2-p2   1184 ns  13208 ns, then every 1000000 ns (2 per cycle)
#   S28     ACT-EL-p1  11840 ns  23405 ns, then every 1000000 ns (2 per cycle)
#   S29     FCC-2-p2   1184 ns  30576 ns, then every 1000000 ns (2 per cycle)
#   S30     ACT-RU-p1  11840 ns  28405 ns, then every 1000000 ns (2 per cycle)
#   S31     FCC-2-p2   1184 ns  23208 ns, then every 1000000 ns (2 per cycle)
#   S32     EEC-2-p1   22080 ns  23165 ns, then every 1000000 ns (2 per cycle)
#   S33     FCC-2-p2   8160 ns  31760 ns
#   S34     ADC-2-p1   22080 ns  12840 ns
#   S35     EEC-2-p1   42560 ns  45245 ns
#   S36     DU-2-p1    1184 ns  1000 ns
#   S37     FCC-2-p2   4256 ns  39920 ns
#   S38     COM-2-p0   4256 ns  2918 ns
#   S39     RDC-2-p0   42560 ns  20191 ns
#   S40     FCC-2-p2   2208 ns  4392 ns
#   S41     RDC-4-p0   42560 ns  7760 ns
#   S42     FCC-2-p2   2208 ns  44176 ns
#   S43     FCC-1-p0   2208 ns  1000 ns, then every 500000 ns (4 per cycle)
#   S44     FCC-2-p2   2208 ns  1000 ns, then every 500000 ns (4 per cycle)
#   S45     PL-1-p0    12160 ns  55320 ns, then every 250000 ns (8 per cycle)
#   S46     PL-1-p0    12160 ns  43160 ns, then every 1000000 ns (2 per cycle)
#   S47     SRV-1-p0   2208 ns  58495 ns
#   S48     SRV-1-p0   12160 ns  46335 ns, then every 1000000 ns (2 per cycle)
# On a Linux talker, set the socket priority (SO_PRIORITY) of each stream and map it to the PCP with
#   ip link set dev <vlan-interface> type vlan egress-qos-map <priority>:<pcp>

# ACT-AL → SW-A2  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev ACT-AL-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 1556 \
  sched-entry S 0x80 11840 \
  sched-entry S 0x7f 864800 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 11840 \
  sched-entry S 0x7f 864800 \
  sched-entry S 0x00 121804 \
  flags 0x2

# ACT-AL → SW-B2  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev ACT-AL-p1 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 67725 \
  sched-entry S 0x80 11840 \
  sched-entry S 0x7f 864800 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 11840 \
  sched-entry S 0x7f 864800 \
  sched-entry S 0x00 55635 \
  flags 0x2

# ACT-AR → SW-A2  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev ACT-AR-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 6556 \
  sched-entry S 0x80 11840 \
  sched-entry S 0x7f 864800 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 11840 \
  sched-entry S 0x7f 864800 \
  sched-entry S 0x00 116804 \
  flags 0x2

# ACT-AR → SW-B2  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev ACT-AR-p1 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 194365 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 11840 \
  sched-entry S 0x7f 864800 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 11840 \
  sched-entry S 0x7f 670435 \
  flags 0x2

# ACT-EL → SW-A2  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev ACT-EL-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 11556 \
  sched-entry S 0x80 11840 \
  sched-entry S 0x7f 864800 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 11840 \
  sched-entry S 0x7f 864800 \
  sched-entry S 0x00 111804 \
  flags 0x2

# ACT-EL → SW-B2  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev ACT-EL-p1 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 23405 \
  sched-entry S 0x80 11840 \
  sched-entry S 0x7f 864800 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 11840 \
  sched-entry S 0x7f 864800 \
  sched-entry S 0x00 99955 \
  flags 0x2

# ACT-RU → SW-A2  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev ACT-RU-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 16556 \
  sched-entry S 0x80 11840 \
  sched-entry S 0x7f 864800 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 11840 \
  sched-entry S 0x7f 864800 \
  sched-entry S 0x00 106804 \
  flags 0x2

# ACT-RU → SW-B2  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev ACT-RU-p1 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 28405 \
  sched-entry S 0x80 11840 \
  sched-entry S 0x7f 864800 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 11840 \
  sched-entry S 0x7f 864800 \
  sched-entry S 0x00 94955 \
  flags 0x2

# ADC-1 → SW-A1  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev ADC-1-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 1000 \
  sched-entry S 0x80 33920 \
  sched-entry S 0x7f 842720 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 11840 \
  sched-entry S 0x7f 864800 \
  sched-entry S 0x00 122360 \
  flags 0x2

# ADC-2 → SW-B1  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev ADC-2-p1 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 1000 \
  sched-entry S 0x80 33920 \
  sched-entry S 0x7f 842720 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 11840 \
  sched-entry S 0x7f 864800 \
  sched-entry S 0x00 122360 \
  flags 0x2

# COM-1 → SW-A1  ·  cycle 2000000 ns  ·  4 entries
tc qdisc replace dev COM-1-p1 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 2918 \
  sched-entry S 0x80 4256 \
  sched-entry S 0x7f 1983408 \
  sched-entry S 0x00 9418 \
  flags 0x2

# COM-2 → SW-B1  ·  cycle 2000000 ns  ·  4 entries
tc qdisc replace dev COM-2-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 2918 \
  sched-entry S 0x80 4256 \
  sched-entry S 0x7f 1983408 \
  sched-entry S 0x00 9418 \
  flags 0x2

# DU-1 → SW-A1  ·  cycle 2000000 ns  ·  4 entries
tc qdisc replace dev DU-1-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 1000 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x7f 1986480 \
  sched-entry S 0x00 11336 \
  flags 0x2

# DU-2 → SW-B1  ·  cycle 2000000 ns  ·  4 entries
tc qdisc replace dev DU-2-p1 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 1000 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x7f 1986480 \
  sched-entry S 0x00 11336 \
  flags 0x2

# EEC-1 → SW-A2  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev EEC-1-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 11316 \
  sched-entry S 0x80 64640 \
  sched-entry S 0x7f 812000 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 22080 \
  sched-entry S 0x7f 854560 \
  sched-entry S 0x00 112044 \
  flags 0x2

# EEC-2 → SW-B2  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev EEC-2-p1 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 23165 \
  sched-entry S 0x80 64640 \
  sched-entry S 0x7f 812000 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 22080 \
  sched-entry S 0x7f 854560 \
  sched-entry S 0x00 100195 \
  flags 0x2

# FCC-1 → SW-A1  ·  cycle 2000000 ns  ·  27 entries
tc qdisc replace dev FCC-1-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 1000 \
  sched-entry S 0x80 5600 \
  sched-entry S 0x00 6608 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 5160 \
  sched-entry S 0x80 14624 \
  sched-entry S 0x7f 444488 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 3392 \
  sched-entry S 0x7f 484272 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 3392 \
  sched-entry S 0x00 8816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x7f 464272 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 3392 \
  sched-entry S 0x7f 484272 \
  sched-entry S 0x00 11336 \
  flags 0x2

# FCC-2 → SW-B1  ·  cycle 2000000 ns  ·  25 entries
tc qdisc replace dev FCC-2-p2 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 1000 \
  sched-entry S 0x80 5600 \
  sched-entry S 0x00 6608 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 8816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 6184 \
  sched-entry S 0x80 15808 \
  sched-entry S 0x7f 442280 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 3392 \
  sched-entry S 0x7f 484272 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 3392 \
  sched-entry S 0x00 8816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 8816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 6184 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x7f 456904 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 3392 \
  sched-entry S 0x7f 484272 \
  sched-entry S 0x00 11336 \
  flags 0x2

# PL-1 → SW-B2  ·  cycle 2000000 ns  ·  25 entries
tc qdisc replace dev PL-1-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 30824 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 24320 \
  sched-entry S 0x7f 225504 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 12160 \
  sched-entry S 0x7f 225504 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 12160 \
  sched-entry S 0x7f 225504 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 12160 \
  sched-entry S 0x7f 213344 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 24320 \
  sched-entry S 0x7f 225504 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 12160 \
  sched-entry S 0x7f 225504 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 12160 \
  sched-entry S 0x7f 225504 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 12160 \
  sched-entry S 0x7f 182520 \
  flags 0x2

# RDC-1 → SW-A1  ·  cycle 2000000 ns  ·  4 entries
tc qdisc replace dev RDC-1-p2 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 1294 \
  sched-entry S 0x80 42560 \
  sched-entry S 0x7f 1834080 \
  sched-entry S 0x00 122066 \
  flags 0x2

# RDC-2 → SW-B1  ·  cycle 2000000 ns  ·  4 entries
tc qdisc replace dev RDC-2-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 20191 \
  sched-entry S 0x80 42560 \
  sched-entry S 0x7f 1834080 \
  sched-entry S 0x00 103169 \
  flags 0x2

# RDC-3 → SW-A2  ·  cycle 2000000 ns  ·  4 entries
tc qdisc replace dev RDC-3-p2 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 1000 \
  sched-entry S 0x80 42560 \
  sched-entry S 0x7f 1834080 \
  sched-entry S 0x00 122360 \
  flags 0x2

# RDC-4 → SW-B2  ·  cycle 2000000 ns  ·  4 entries
tc qdisc replace dev RDC-4-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 7760 \
  sched-entry S 0x80 42560 \
  sched-entry S 0x7f 1834080 \
  sched-entry S 0x00 115600 \
  flags 0x2

# SRV-1 → SW-B1  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev SRV-1-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 33999 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 14368 \
  sched-entry S 0x7f 973296 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 12160 \
  sched-entry S 0x7f 941505 \
  flags 0x2

# SW-A1 → COM-1  ·  cycle 2000000 ns  ·  4 entries
tc qdisc replace dev SW-A1-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 34880 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 4256 \
  sched-entry S 0x7f 1948528 \
  flags 0x2

# SW-A1 → DU-1  ·  cycle 2000000 ns  ·  9 entries
tc qdisc replace dev SW-A1-p9 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 25624 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 2792 \
  sched-entry S 0x80 8160 \
  sched-entry S 0x7f 23056 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 4256 \
  sched-entry S 0x7f 1909232 \
  flags 0x2

# SW-A1 → FCC-1  ·  cycle 2000000 ns  ·  35 entries
# WARNING: 35 entries, but the tc tool takes at most 30 in one command. It ends with an error, and this port gets no gate list.
tc qdisc replace dev SW-A1-p3 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 5224 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 4256 \
  sched-entry S 0x00 1400 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 4840 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 2792 \
  sched-entry S 0x80 4256 \
  sched-entry S 0x00 2881 \
  sched-entry S 0x80 4256 \
  sched-entry S 0x7f 945247 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 4840 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 948776 \
  sched-entry S 0x00 7112 \
  flags 0x2

# SW-A1 → FCC-2  ·  cycle 2000000 ns  ·  13 entries
tc qdisc replace dev SW-A1-p7 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 6248 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 485456 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 485456 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 485456 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 485456 \
  sched-entry S 0x00 6088 \
  flags 0x2

# SW-A1 → RDC-1  ·  cycle 2000000 ns  ·  4 entries
tc qdisc replace dev SW-A1-p4 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 9640 \
  sched-entry S 0x80 22080 \
  sched-entry S 0x7f 1854560 \
  sched-entry S 0x00 113720 \
  flags 0x2

# SW-A1 → SW-A2  ·  cycle 2000000 ns  ·  27 entries
tc qdisc replace dev SW-A1-p1 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 7432 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 8816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 6184 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 458088 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x7f 486480 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 8816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x7f 466480 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x7f 486480 \
  sched-entry S 0x00 4904 \
  flags 0x2

# SW-A2 → ACT-AL  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev SW-A2-p2 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 11791 \
  sched-entry S 0x80 11840 \
  sched-entry S 0x7f 864800 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 11840 \
  sched-entry S 0x7f 864800 \
  sched-entry S 0x00 111569 \
  flags 0x2

# SW-A2 → ACT-AR  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev SW-A2-p6 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 388431 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 11840 \
  sched-entry S 0x7f 864800 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 11840 \
  sched-entry S 0x7f 476369 \
  flags 0x2

# SW-A2 → ACT-EL  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev SW-A2-p5 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 21791 \
  sched-entry S 0x80 11840 \
  sched-entry S 0x7f 864800 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 11840 \
  sched-entry S 0x7f 864800 \
  sched-entry S 0x00 101569 \
  flags 0x2

# SW-A2 → ACT-RU  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev SW-A2-p1 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 26791 \
  sched-entry S 0x80 11840 \
  sched-entry S 0x7f 864800 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 11840 \
  sched-entry S 0x7f 864800 \
  sched-entry S 0x00 96569 \
  flags 0x2

# SW-A2 → EEC-1  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev SW-A2-p7 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 31791 \
  sched-entry S 0x80 11840 \
  sched-entry S 0x7f 864800 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 11840 \
  sched-entry S 0x7f 864800 \
  sched-entry S 0x00 91569 \
  flags 0x2

# SW-A2 → RDC-3  ·  cycle 2000000 ns  ·  4 entries
tc qdisc replace dev SW-A2-p4 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 40183 \
  sched-entry S 0x80 22080 \
  sched-entry S 0x7f 1854560 \
  sched-entry S 0x00 83177 \
  flags 0x2

# SW-A2 → SW-A1  ·  cycle 2000000 ns  ·  28 entries
tc qdisc replace dev SW-A2-p3 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 4185 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 7881 \
  sched-entry S 0x80 4256 \
  sched-entry S 0x7f 15879 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 4256 \
  sched-entry S 0x7f 920848 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 961271 \
  flags 0x2

# SW-B1 → COM-2  ·  cycle 2000000 ns  ·  9 entries
tc qdisc replace dev SW-B1-p2 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 34880 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 4256 \
  sched-entry S 0x00 10073 \
  sched-entry S 0x80 24320 \
  sched-entry S 0x7f 963344 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 24320 \
  sched-entry S 0x7f 914135 \
  flags 0x2

# SW-B1 → DU-2  ·  cycle 2000000 ns  ·  9 entries
tc qdisc replace dev SW-B1-p5 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 25624 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 2792 \
  sched-entry S 0x80 8160 \
  sched-entry S 0x7f 34905 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 4256 \
  sched-entry S 0x7f 1897383 \
  flags 0x2

# SW-B1 → FCC-1  ·  cycle 2000000 ns  ·  13 entries
tc qdisc replace dev SW-B1-p7 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 6248 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 485456 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 485456 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 485456 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 485456 \
  sched-entry S 0x00 6088 \
  flags 0x2

# SW-B1 → FCC-2  ·  cycle 2000000 ns  ·  41 entries
# WARNING: 41 entries, but the tc tool takes at most 30 in one command. It ends with an error, and this port gets no gate list.
tc qdisc replace dev SW-B1-p3 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 5224 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 4256 \
  sched-entry S 0x00 1400 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x7f 13329 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 4840 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 4840 \
  sched-entry S 0x80 4256 \
  sched-entry S 0x00 744 \
  sched-entry S 0x80 4256 \
  sched-entry S 0x7f 4656 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x7f 236480 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x7f 665311 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x7f 13329 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 4840 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 18752 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x7f 236480 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x7f 654655 \
  sched-entry S 0x00 7112 \
  flags 0x2

# SW-B1 → RDC-2  ·  cycle 2000000 ns  ·  4 entries
tc qdisc replace dev SW-B1-p6 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 9640 \
  sched-entry S 0x80 22080 \
  sched-entry S 0x7f 1854560 \
  sched-entry S 0x00 113720 \
  flags 0x2

# SW-B1 → SRV-1  ·  cycle 2000000 ns  ·  25 entries
tc qdisc replace dev SW-B1-p10 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 73529 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 12160 \
  sched-entry S 0x7f 225504 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 12160 \
  sched-entry S 0x7f 225504 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 12160 \
  sched-entry S 0x7f 225504 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 12160 \
  sched-entry S 0x7f 225504 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 12160 \
  sched-entry S 0x7f 225504 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 12160 \
  sched-entry S 0x7f 225504 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 12160 \
  sched-entry S 0x7f 225504 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 12160 \
  sched-entry S 0x7f 151975 \
  flags 0x2

# SW-B1 → SW-B2  ·  cycle 2000000 ns  ·  30 entries
tc qdisc replace dev SW-B1-p9 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 7432 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 8816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 8816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 6184 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x7f 1104 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 12121 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 429135 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x7f 486480 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 8816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 8816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 6184 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x7f 459112 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x7f 486480 \
  sched-entry S 0x00 4904 \
  flags 0x2

# SW-B2 → ACT-AL  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev SW-B2-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 11791 \
  sched-entry S 0x80 11840 \
  sched-entry S 0x7f 864800 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 11840 \
  sched-entry S 0x7f 864800 \
  sched-entry S 0x00 111569 \
  flags 0x2

# SW-B2 → ACT-AR  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev SW-B2-p4 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 388431 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 11840 \
  sched-entry S 0x7f 864800 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 11840 \
  sched-entry S 0x7f 476369 \
  flags 0x2

# SW-B2 → ACT-EL  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev SW-B2-p1 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 21791 \
  sched-entry S 0x80 11840 \
  sched-entry S 0x7f 864800 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 11840 \
  sched-entry S 0x7f 864800 \
  sched-entry S 0x00 101569 \
  flags 0x2

# SW-B2 → ACT-RU  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev SW-B2-p5 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 39159 \
  sched-entry S 0x80 11840 \
  sched-entry S 0x7f 864800 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 11840 \
  sched-entry S 0x7f 864800 \
  sched-entry S 0x00 84201 \
  flags 0x2

# SW-B2 → EEC-2  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev SW-B2-p3 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 31791 \
  sched-entry S 0x80 11840 \
  sched-entry S 0x7f 864800 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 11840 \
  sched-entry S 0x7f 864800 \
  sched-entry S 0x00 91569 \
  flags 0x2

# SW-B2 → PL-1  ·  cycle 2000000 ns  ·  4 entries
tc qdisc replace dev SW-B2-p2 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 56800 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 1928656 \
  flags 0x2

# SW-B2 → RDC-4  ·  cycle 2000000 ns  ·  4 entries
tc qdisc replace dev SW-B2-p6 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 54807 \
  sched-entry S 0x80 22080 \
  sched-entry S 0x7f 1854560 \
  sched-entry S 0x00 68553 \
  flags 0x2

# SW-B2 → SW-B1  ·  cycle 2000000 ns  ·  41 entries
# WARNING: 41 entries, but the tc tool takes at most 30 in one command. It ends with an error, and this port gets no gate list.
tc qdisc replace dev SW-B2-p11 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 26034 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 2792 \
  sched-entry S 0x80 4256 \
  sched-entry S 0x00 744 \
  sched-entry S 0x80 25504 \
  sched-entry S 0x00 7056 \
  sched-entry S 0x80 4256 \
  sched-entry S 0x7f 213008 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 13344 \
  sched-entry S 0x7f 224320 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 12160 \
  sched-entry S 0x7f 225504 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 12160 \
  sched-entry S 0x7f 193344 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 7792 \
  sched-entry S 0x80 25504 \
  sched-entry S 0x7f 224320 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 13344 \
  sched-entry S 0x7f 224320 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 12160 \
  sched-entry S 0x7f 225504 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 12160 \
  sched-entry S 0x7f 167310 \
  flags 0x2

# ---- Forwarding: static entries so every stream takes its scheduled route ----
# Needs VLAN filtering on the bridge:  ip link set dev <bridge> type bridge vlan_filtering 1
# Static entries take precedence over learned addresses.
# The network has loops. Take the stream VLANs out of spanning-tree control (e.g. map them to the traffic-engineering tree, MSTID 4094), otherwise spanning tree may block links these entries need.
# NOTE: Streams use VLAN 1, which is the default untagged VLAN (PVID 1) on many Linux bridges and managed switches: 'bridge vlan add … vid 1' can alter a port's default VLAN or mix scheduled streams with untagged traffic. Consider switching to a dedicated stream VLAN (e.g. 100) before deploying.
# Group addresses (bridge mdb) need Linux 5.11 or newer and multicast snooping on the bridge (mcast_snooping 1, the default).
# Name of the bridge interface on the switches; to use another one:  BRIDGE=<name> sh <this file>
BRIDGE="${BRIDGE:-br0}"

# SW-A1
bridge vlan add dev SW-A1-p0 vid 1
bridge vlan add dev SW-A1-p1 vid 1
bridge vlan add dev SW-A1-p2 vid 1
bridge vlan add dev SW-A1-p3 vid 1
bridge vlan add dev SW-A1-p4 vid 1
bridge vlan add dev SW-A1-p7 vid 1
bridge vlan add dev SW-A1-p9 vid 1
bridge mdb add dev "$BRIDGE" port SW-A1-p3 grp 91:E0:F0:00:00:01 permanent vid 1   # S1
bridge mdb add dev "$BRIDGE" port SW-A1-p1 grp 91:E0:F0:00:00:02 permanent vid 1   # S2
bridge mdb add dev "$BRIDGE" port SW-A1-p3 grp 91:E0:F0:00:00:03 permanent vid 1   # S3
bridge mdb add dev "$BRIDGE" port SW-A1-p1 grp 91:E0:F0:00:00:04 permanent vid 1   # S4
bridge mdb add dev "$BRIDGE" port SW-A1-p3 grp 91:E0:F0:00:00:05 permanent vid 1   # S5
bridge mdb add dev "$BRIDGE" port SW-A1-p1 grp 91:E0:F0:00:00:06 permanent vid 1   # S6
bridge mdb add dev "$BRIDGE" port SW-A1-p3 grp 91:E0:F0:00:00:07 permanent vid 1   # S7
bridge mdb add dev "$BRIDGE" port SW-A1-p1 grp 91:E0:F0:00:00:08 permanent vid 1   # S8
bridge mdb add dev "$BRIDGE" port SW-A1-p3 grp 91:E0:F0:00:00:09 permanent vid 1   # S9
bridge mdb add dev "$BRIDGE" port SW-A1-p1 grp 91:E0:F0:00:00:0A permanent vid 1   # S10
bridge mdb add dev "$BRIDGE" port SW-A1-p3 grp 91:E0:F0:00:00:0B permanent vid 1   # S11
bridge mdb add dev "$BRIDGE" port SW-A1-p9 grp 91:E0:F0:00:00:0C permanent vid 1   # S12
bridge mdb add dev "$BRIDGE" port SW-A1-p9 grp 91:E0:F0:00:00:0D permanent vid 1   # S13
bridge mdb add dev "$BRIDGE" port SW-A1-p9 grp 91:E0:F0:00:00:0E permanent vid 1   # S14
bridge mdb add dev "$BRIDGE" port SW-A1-p3 grp 91:E0:F0:00:00:0F permanent vid 1   # S15
bridge mdb add dev "$BRIDGE" port SW-A1-p0 grp 91:E0:F0:00:00:10 permanent vid 1   # S16
bridge mdb add dev "$BRIDGE" port SW-A1-p3 grp 91:E0:F0:00:00:11 permanent vid 1   # S17
bridge mdb add dev "$BRIDGE" port SW-A1-p3 grp 91:E0:F0:00:00:12 permanent vid 1   # S18
bridge mdb add dev "$BRIDGE" port SW-A1-p4 grp 91:E0:F0:00:00:13 permanent vid 1   # S19
bridge mdb add dev "$BRIDGE" port SW-A1-p3 grp 91:E0:F0:00:00:14 permanent vid 1   # S20
bridge mdb add dev "$BRIDGE" port SW-A1-p1 grp 91:E0:F0:00:00:15 permanent vid 1   # S21
bridge mdb add dev "$BRIDGE" port SW-A1-p7 grp 91:E0:F0:00:00:2B permanent vid 1   # S43

# SW-A2
bridge vlan add dev SW-A2-p1 vid 1
bridge vlan add dev SW-A2-p2 vid 1
bridge vlan add dev SW-A2-p3 vid 1
bridge vlan add dev SW-A2-p4 vid 1
bridge vlan add dev SW-A2-p5 vid 1
bridge vlan add dev SW-A2-p6 vid 1
bridge vlan add dev SW-A2-p7 vid 1
bridge mdb add dev "$BRIDGE" port SW-A2-p2 grp 91:E0:F0:00:00:02 permanent vid 1   # S2
bridge mdb add dev "$BRIDGE" port SW-A2-p3 grp 91:E0:F0:00:00:03 permanent vid 1   # S3
bridge mdb add dev "$BRIDGE" port SW-A2-p6 grp 91:E0:F0:00:00:04 permanent vid 1   # S4
bridge mdb add dev "$BRIDGE" port SW-A2-p3 grp 91:E0:F0:00:00:05 permanent vid 1   # S5
bridge mdb add dev "$BRIDGE" port SW-A2-p5 grp 91:E0:F0:00:00:06 permanent vid 1   # S6
bridge mdb add dev "$BRIDGE" port SW-A2-p3 grp 91:E0:F0:00:00:07 permanent vid 1   # S7
bridge mdb add dev "$BRIDGE" port SW-A2-p1 grp 91:E0:F0:00:00:08 permanent vid 1   # S8
bridge mdb add dev "$BRIDGE" port SW-A2-p3 grp 91:E0:F0:00:00:09 permanent vid 1   # S9
bridge mdb add dev "$BRIDGE" port SW-A2-p7 grp 91:E0:F0:00:00:0A permanent vid 1   # S10
bridge mdb add dev "$BRIDGE" port SW-A2-p3 grp 91:E0:F0:00:00:0B permanent vid 1   # S11
bridge mdb add dev "$BRIDGE" port SW-A2-p3 grp 91:E0:F0:00:00:0E permanent vid 1   # S14
bridge mdb add dev "$BRIDGE" port SW-A2-p3 grp 91:E0:F0:00:00:14 permanent vid 1   # S20
bridge mdb add dev "$BRIDGE" port SW-A2-p4 grp 91:E0:F0:00:00:15 permanent vid 1   # S21

# SW-B1
bridge vlan add dev SW-B1-p2 vid 1
bridge vlan add dev SW-B1-p3 vid 1
bridge vlan add dev SW-B1-p4 vid 1
bridge vlan add dev SW-B1-p5 vid 1
bridge vlan add dev SW-B1-p6 vid 1
bridge vlan add dev SW-B1-p7 vid 1
bridge vlan add dev SW-B1-p9 vid 1
bridge vlan add dev SW-B1-p10 vid 1
bridge mdb add dev "$BRIDGE" port SW-B1-p3 grp 91:E0:F0:00:00:16 permanent vid 1   # S22
bridge mdb add dev "$BRIDGE" port SW-B1-p9 grp 91:E0:F0:00:00:17 permanent vid 1   # S23
bridge mdb add dev "$BRIDGE" port SW-B1-p3 grp 91:E0:F0:00:00:18 permanent vid 1   # S24
bridge mdb add dev "$BRIDGE" port SW-B1-p9 grp 91:E0:F0:00:00:19 permanent vid 1   # S25
bridge mdb add dev "$BRIDGE" port SW-B1-p3 grp 91:E0:F0:00:00:1A permanent vid 1   # S26
bridge mdb add dev "$BRIDGE" port SW-B1-p9 grp 91:E0:F0:00:00:1B permanent vid 1   # S27
bridge mdb add dev "$BRIDGE" port SW-B1-p3 grp 91:E0:F0:00:00:1C permanent vid 1   # S28
bridge mdb add dev "$BRIDGE" port SW-B1-p9 grp 91:E0:F0:00:00:1D permanent vid 1   # S29
bridge mdb add dev "$BRIDGE" port SW-B1-p3 grp 91:E0:F0:00:00:1E permanent vid 1   # S30
bridge mdb add dev "$BRIDGE" port SW-B1-p9 grp 91:E0:F0:00:00:1F permanent vid 1   # S31
bridge mdb add dev "$BRIDGE" port SW-B1-p3 grp 91:E0:F0:00:00:20 permanent vid 1   # S32
bridge mdb add dev "$BRIDGE" port SW-B1-p5 grp 91:E0:F0:00:00:21 permanent vid 1   # S33
bridge mdb add dev "$BRIDGE" port SW-B1-p5 grp 91:E0:F0:00:00:22 permanent vid 1   # S34
bridge mdb add dev "$BRIDGE" port SW-B1-p5 grp 91:E0:F0:00:00:23 permanent vid 1   # S35
bridge mdb add dev "$BRIDGE" port SW-B1-p3 grp 91:E0:F0:00:00:24 permanent vid 1   # S36
bridge mdb add dev "$BRIDGE" port SW-B1-p2 grp 91:E0:F0:00:00:25 permanent vid 1   # S37
bridge mdb add dev "$BRIDGE" port SW-B1-p3 grp 91:E0:F0:00:00:26 permanent vid 1   # S38
bridge mdb add dev "$BRIDGE" port SW-B1-p3 grp 91:E0:F0:00:00:27 permanent vid 1   # S39
bridge mdb add dev "$BRIDGE" port SW-B1-p6 grp 91:E0:F0:00:00:28 permanent vid 1   # S40
bridge mdb add dev "$BRIDGE" port SW-B1-p3 grp 91:E0:F0:00:00:29 permanent vid 1   # S41
bridge mdb add dev "$BRIDGE" port SW-B1-p9 grp 91:E0:F0:00:00:2A permanent vid 1   # S42
bridge mdb add dev "$BRIDGE" port SW-B1-p7 grp 91:E0:F0:00:00:2C permanent vid 1   # S44
bridge mdb add dev "$BRIDGE" port SW-B1-p10 grp 91:E0:F0:00:00:2D permanent vid 1   # S45
bridge mdb add dev "$BRIDGE" port SW-B1-p2 grp 91:E0:F0:00:00:2E permanent vid 1   # S46
bridge mdb add dev "$BRIDGE" port SW-B1-p9 grp 91:E0:F0:00:00:2F permanent vid 1   # S47
bridge mdb add dev "$BRIDGE" port SW-B1-p2 grp 91:E0:F0:00:00:30 permanent vid 1   # S48

# SW-B2
bridge vlan add dev SW-B2-p0 vid 1
bridge vlan add dev SW-B2-p1 vid 1
bridge vlan add dev SW-B2-p2 vid 1
bridge vlan add dev SW-B2-p3 vid 1
bridge vlan add dev SW-B2-p4 vid 1
bridge vlan add dev SW-B2-p5 vid 1
bridge vlan add dev SW-B2-p6 vid 1
bridge vlan add dev SW-B2-p11 vid 1
bridge mdb add dev "$BRIDGE" port SW-B2-p0 grp 91:E0:F0:00:00:17 permanent vid 1   # S23
bridge mdb add dev "$BRIDGE" port SW-B2-p11 grp 91:E0:F0:00:00:18 permanent vid 1   # S24
bridge mdb add dev "$BRIDGE" port SW-B2-p4 grp 91:E0:F0:00:00:19 permanent vid 1   # S25
bridge mdb add dev "$BRIDGE" port SW-B2-p11 grp 91:E0:F0:00:00:1A permanent vid 1   # S26
bridge mdb add dev "$BRIDGE" port SW-B2-p1 grp 91:E0:F0:00:00:1B permanent vid 1   # S27
bridge mdb add dev "$BRIDGE" port SW-B2-p11 grp 91:E0:F0:00:00:1C permanent vid 1   # S28
bridge mdb add dev "$BRIDGE" port SW-B2-p5 grp 91:E0:F0:00:00:1D permanent vid 1   # S29
bridge mdb add dev "$BRIDGE" port SW-B2-p11 grp 91:E0:F0:00:00:1E permanent vid 1   # S30
bridge mdb add dev "$BRIDGE" port SW-B2-p3 grp 91:E0:F0:00:00:1F permanent vid 1   # S31
bridge mdb add dev "$BRIDGE" port SW-B2-p11 grp 91:E0:F0:00:00:20 permanent vid 1   # S32
bridge mdb add dev "$BRIDGE" port SW-B2-p11 grp 91:E0:F0:00:00:23 permanent vid 1   # S35
bridge mdb add dev "$BRIDGE" port SW-B2-p11 grp 91:E0:F0:00:00:29 permanent vid 1   # S41
bridge mdb add dev "$BRIDGE" port SW-B2-p6 grp 91:E0:F0:00:00:2A permanent vid 1   # S42
bridge mdb add dev "$BRIDGE" port SW-B2-p11 grp 91:E0:F0:00:00:2D permanent vid 1   # S45
bridge mdb add dev "$BRIDGE" port SW-B2-p11 grp 91:E0:F0:00:00:2E permanent vid 1   # S46
bridge mdb add dev "$BRIDGE" port SW-B2-p2 grp 91:E0:F0:00:00:2F permanent vid 1   # S47
