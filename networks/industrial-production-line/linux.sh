#!/bin/sh
# Industrial production line: IEEE 802.1Qbv gate control lists and forwarding entries

# All ports start their 2000000 ns cycle at base time 0 ns (PTP time); talkers send their frames at the offsets of their windows, counted from the same base time.
# Base time 0 lies in the past: every device starts at its next whole cycle counted from the PTP epoch, so all of them stay aligned.

# Destination MAC, VLAN and priority (PCP) each talker must use. The gate lists and forwarding entries only work with this tagging:
#   stream  talker  destination MAC    VLAN  PCP  class
#   S1      PLC-1   91:E0:F0:00:00:01  1     7    scheduled, own windows
#   S2      PLC-1   91:E0:F0:00:00:02  1     7    scheduled, own windows
#   S3      PLC-1   91:E0:F0:00:00:03  1     7    scheduled, own windows
#   S4      PLC-1   91:E0:F0:00:00:04  1     7    scheduled, own windows
#   S5      DRV-1A  91:E0:F0:00:00:05  1     7    scheduled, own windows
#   S6      DRV-1B  91:E0:F0:00:00:06  1     7    scheduled, own windows
#   S7      DRV-8A  91:E0:F0:00:00:07  1     7    scheduled, own windows
#   S8      DRV-8B  91:E0:F0:00:00:08  1     7    scheduled, own windows
#   S9      PLC-1   91:E0:F0:00:00:09  1     7    scheduled, own windows
#   S10     PLC-1   91:E0:F0:00:00:0A  1     7    scheduled, own windows
#   S11     DRV-5A  91:E0:F0:00:00:0B  1     7    scheduled, own windows
#   S12     DRV-5B  91:E0:F0:00:00:0C  1     7    scheduled, own windows
#   S13     PLC-4   91:E0:F0:00:00:0D  1     7    scheduled, own windows
#   S14     DRV-4   91:E0:F0:00:00:0E  1     7    scheduled, own windows
#   S15     PLC-1   91:E0:F0:00:00:0F  1     7    scheduled, own windows
#   S16     PLC-1   91:E0:F0:00:00:10  1     7    scheduled, own windows
#   S17     PLC-1   91:E0:F0:00:00:11  1     7    scheduled, own windows
#   S18     RC-2    91:E0:F0:00:00:12  1     7    scheduled, own windows
#   S19     RC-3    91:E0:F0:00:00:13  1     7    scheduled, own windows
#   S20     RC-7    91:E0:F0:00:00:14  1     7    scheduled, own windows
#   S21     CAM-2   91:E0:F0:00:00:15  1     7    scheduled, own windows
#   S22     CAM-7   91:E0:F0:00:00:16  1     7    scheduled, own windows
#   S23     RC-3    91:E0:F0:00:00:17  1     7    scheduled, own windows
#   S24     CAM-5   91:E0:F0:00:00:18  1     7    scheduled, own windows
#   S25     CAM-6   91:E0:F0:00:00:19  1     7    scheduled, own windows
#   S26     WC-3    91:E0:F0:00:00:1A  1     7    scheduled, own windows
#   S27     TST-6   91:E0:F0:00:00:1B  1     7    scheduled, own windows
#   S28     LC-2    91:E0:F0:00:00:1C  1     7    scheduled, own windows
#   S29     LC-7    91:E0:F0:00:00:1D  1     7    scheduled, own windows
#   S30     SIO-3   91:E0:F0:00:00:1E  1     7    scheduled, own windows
#   S31     SIO-4   91:E0:F0:00:00:1F  1     7    scheduled, own windows
#   S32     SPLC    91:E0:F0:00:00:20  1     7    scheduled, own windows
#   S33     SPLC    91:E0:F0:00:00:21  1     7    scheduled, own windows
#   S34     SPLC    91:E0:F0:00:00:22  1     7    scheduled, own windows
#   S35     IO-1    91:E0:F0:00:00:23  1     7    scheduled, own windows
#   S36     IO-2    91:E0:F0:00:00:24  1     7    scheduled, own windows
#   S37     IO-3    91:E0:F0:00:00:25  1     7    scheduled, own windows
#   S38     IO-5    91:E0:F0:00:00:26  1     7    scheduled, own windows
#   S39     IO-6    91:E0:F0:00:00:27  1     7    scheduled, own windows
#   S40     IO-7    91:E0:F0:00:00:28  1     7    scheduled, own windows
#   S41     IO-8    91:E0:F0:00:00:29  1     7    scheduled, own windows
#   S42     PLC-1   91:E0:F0:00:00:2A  1     7    scheduled, own windows
#   S43     PLC-4   91:E0:F0:00:00:2B  1     7    scheduled, own windows
#   S44     IO-4    91:E0:F0:00:00:2C  1     7    scheduled, own windows
#   S45     PLC-1   91:E0:F0:00:00:2D  1     7    scheduled, own windows
#   S46     PLC-4   91:E0:F0:00:00:2E  1     7    scheduled, own windows
#   S47     PLC-1   91:E0:F0:00:00:2F  1     7    scheduled, own windows
#   S48     HMI     91:E0:F0:00:00:30  1     7    scheduled, own windows
#   S49     PLC-1   91:E0:F0:00:00:31  1     7    scheduled, own windows
#   S50     PLC-4   91:E0:F0:00:00:32  1     7    scheduled, own windows
# 
# When each talker sends: its frames start at these offsets after the start of every cycle (base time + whole cycles),
# within a window of the given length. Talkers that run the gate list of their own port above do this by themselves.
#   stream  talker port  window   sends at
#   S1      PLC-1-p2   672 ns   1672 ns, then every 1000000 ns (2 per cycle)
#   S2      PLC-1-p2   672 ns   6672 ns, then every 1000000 ns (2 per cycle)
#   S3      PLC-1-p2   672 ns   11000 ns, then every 1000000 ns (2 per cycle)
#   S4      PLC-1-p2   672 ns   16000 ns, then every 1000000 ns (2 per cycle)
#   S5      DRV-1A-p1  6720 ns  1000 ns, then every 1000000 ns (2 per cycle)
#   S6      DRV-1B-p1  6720 ns  6000 ns, then every 1000000 ns (2 per cycle)
#   S7      DRV-8A-p0  6720 ns  22466 ns, then every 1000000 ns (2 per cycle)
#   S8      DRV-8B-p0  6720 ns  27466 ns, then every 1000000 ns (2 per cycle)
#   S9      PLC-1-p2   672 ns   1000 ns, then every 500000 ns (4 per cycle)
#   S10     PLC-1-p2   672 ns   6000 ns, then every 500000 ns (4 per cycle)
#   S11     DRV-5A-p0  6720 ns  1000 ns, then every 500000 ns (4 per cycle)
#   S12     DRV-5B-p0  6720 ns  6000 ns, then every 500000 ns (4 per cycle)
#   S13     PLC-4-p1   672 ns   1000 ns, then every 250000 ns (8 per cycle)
#   S14     DRV-4-p0   6720 ns  1000 ns, then every 250000 ns (8 per cycle)
#   S15     PLC-1-p2   2208 ns  16672 ns, then every 1000000 ns (2 per cycle)
#   S16     PLC-1-p2   2208 ns  11672 ns, then every 1000000 ns (2 per cycle)
#   S17     PLC-1-p2   2208 ns  19464 ns, then every 1000000 ns (2 per cycle)
#   S18     RC-2-p1    2208 ns  35099 ns, then every 1000000 ns (2 per cycle)
#   S19     RC-3-p1    2208 ns  24741 ns, then every 1000000 ns (2 per cycle)
#   S20     RC-7-p0    2208 ns  40099 ns, then every 1000000 ns (2 per cycle)
#   S21     CAM-2-p1   4256 ns  1000 ns, then every 1000000 ns (2 per cycle)
#   S22     CAM-7-p0   4256 ns  1000 ns, then every 1000000 ns (2 per cycle)
#   S23     RC-3-p1    1184 ns  26949 ns, then every 1000000 ns (2 per cycle)
#   S24     CAM-5-p0   12160 ns  5575 ns, then every 500000 ns (4 per cycle)
#   S25     CAM-6-p0   12160 ns  33045 ns, then every 500000 ns (4 per cycle)
#   S26     WC-3-p1    4256 ns  81821 ns
#   S27     TST-6-p0   2208 ns  95061 ns
#   S28     LC-2-p1    6720 ns  37108 ns, then every 1000000 ns (2 per cycle)
#   S29     LC-7-p0    6720 ns  30388 ns, then every 1000000 ns (2 per cycle)
#   S30     SIO-3-p1   6720 ns  11542 ns, then every 1000000 ns (2 per cycle)
#   S31     SIO-4-p1   6720 ns  1000 ns, then every 1000000 ns (2 per cycle)
#   S32     SPLC-p0    6720 ns  33696 ns, then every 1000000 ns (2 per cycle)
#   S33     SPLC-p0    6720 ns  25416 ns, then every 1000000 ns (2 per cycle)
#   S34     SPLC-p0    6720 ns  18696 ns, then every 1000000 ns (2 per cycle)
#   S35     IO-1-p1    11840 ns  59906 ns, then every 1000000 ns (2 per cycle)
#   S36     IO-2-p0    11840 ns  50572 ns, then every 1000000 ns (2 per cycle)
#   S37     IO-3-p0    11840 ns  33166 ns, then every 1000000 ns (2 per cycle)
#   S38     IO-5-p0    11840 ns  63128 ns, then every 1000000 ns (2 per cycle)
#   S39     IO-6-p0    11840 ns  72462 ns, then every 1000000 ns (2 per cycle)
#   S40     IO-7-p0    11840 ns  81796 ns, then every 1000000 ns (2 per cycle)
#   S41     IO-8-p0    11840 ns  91130 ns, then every 1000000 ns (2 per cycle)
#   S42     PLC-1-p2   1184 ns  34232 ns, then every 1000000 ns (2 per cycle)
#   S43     PLC-4-p1   1184 ns  1672 ns, then every 1000000 ns (2 per cycle)
#   S44     IO-4-p1    11840 ns  1000 ns, then every 1000000 ns (2 per cycle)
#   S45     PLC-1-p2   2208 ns  28208 ns, then every 1000000 ns (2 per cycle)
#   S46     PLC-4-p1   2208 ns  42455 ns, then every 1000000 ns (2 per cycle)
#   S47     PLC-1-p2   8160 ns  35416 ns
#   S48     HMI-p1     1184 ns  1000 ns
#   S49     PLC-1-p2   4256 ns  21672 ns
#   S50     PLC-4-p1   4256 ns  69415 ns
# On a Linux talker, set the socket priority (SO_PRIORITY) of each stream and map it to the PCP with
#   ip link set dev <vlan-interface> type vlan egress-qos-map <priority>:<pcp>

# CAM-2 → SW-2  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev CAM-2-p1 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 1000 \
  sched-entry S 0x80 4256 \
  sched-entry S 0x7f 983408 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 4256 \
  sched-entry S 0x7f 983408 \
  sched-entry S 0x00 11336 \
  flags 0x2

# CAM-5 → SW-5  ·  cycle 2000000 ns  ·  13 entries
tc qdisc replace dev CAM-5-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 5575 \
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
  sched-entry S 0x00 6761 \
  flags 0x2

# CAM-6 → SW-6  ·  cycle 2000000 ns  ·  13 entries
tc qdisc replace dev CAM-6-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 20709 \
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
  sched-entry S 0x7f 454795 \
  flags 0x2

# CAM-7 → SW-7  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev CAM-7-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 1000 \
  sched-entry S 0x80 4256 \
  sched-entry S 0x7f 983408 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 4256 \
  sched-entry S 0x7f 983408 \
  sched-entry S 0x00 11336 \
  flags 0x2

# DRV-1A → SW-1  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev DRV-1A-p1 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 1000 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x7f 869920 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x7f 869920 \
  sched-entry S 0x00 122360 \
  flags 0x2

# DRV-1B → SW-1  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev DRV-1B-p1 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 6000 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x7f 869920 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x7f 869920 \
  sched-entry S 0x00 117360 \
  flags 0x2

# DRV-4 → SW-4  ·  cycle 2000000 ns  ·  25 entries
tc qdisc replace dev DRV-4-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 1000 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x7f 119920 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x7f 119920 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x7f 119920 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x7f 119920 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x7f 119920 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x7f 119920 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x7f 119920 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x7f 119920 \
  sched-entry S 0x00 122360 \
  flags 0x2

# DRV-5A → SW-5  ·  cycle 2000000 ns  ·  13 entries
tc qdisc replace dev DRV-5A-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 1000 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x7f 369920 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x7f 369920 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x7f 369920 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x7f 369920 \
  sched-entry S 0x00 122360 \
  flags 0x2

# DRV-5B → SW-5  ·  cycle 2000000 ns  ·  13 entries
tc qdisc replace dev DRV-5B-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 6000 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x7f 369920 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x7f 369920 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x7f 369920 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x7f 369920 \
  sched-entry S 0x00 117360 \
  flags 0x2

# DRV-8A → SW-8  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev DRV-8A-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 22466 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x7f 869920 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x7f 869920 \
  sched-entry S 0x00 100894 \
  flags 0x2

# DRV-8B → SW-8  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev DRV-8B-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 27466 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x7f 869920 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x7f 869920 \
  sched-entry S 0x00 95894 \
  flags 0x2

# HMI → SW-0  ·  cycle 2000000 ns  ·  4 entries
tc qdisc replace dev HMI-p1 parent root handle 100 stab overhead 24 taprio \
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

# IO-1 → SW-1  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev IO-1-p1 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 59906 \
  sched-entry S 0x80 11840 \
  sched-entry S 0x7f 864800 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 11840 \
  sched-entry S 0x7f 864800 \
  sched-entry S 0x00 63454 \
  flags 0x2

# IO-2 → SW-2  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev IO-2-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 50572 \
  sched-entry S 0x80 11840 \
  sched-entry S 0x7f 864800 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 11840 \
  sched-entry S 0x7f 864800 \
  sched-entry S 0x00 72788 \
  flags 0x2

# IO-3 → SW-3  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev IO-3-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 33166 \
  sched-entry S 0x80 11840 \
  sched-entry S 0x7f 864800 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 11840 \
  sched-entry S 0x7f 864800 \
  sched-entry S 0x00 90194 \
  flags 0x2

# IO-4 → SW-4  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev IO-4-p1 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 1000 \
  sched-entry S 0x80 11840 \
  sched-entry S 0x7f 864800 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 11840 \
  sched-entry S 0x7f 864800 \
  sched-entry S 0x00 122360 \
  flags 0x2

# IO-5 → SW-5  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev IO-5-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 63128 \
  sched-entry S 0x80 11840 \
  sched-entry S 0x7f 864800 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 11840 \
  sched-entry S 0x7f 864800 \
  sched-entry S 0x00 60232 \
  flags 0x2

# IO-6 → SW-6  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev IO-6-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 72462 \
  sched-entry S 0x80 11840 \
  sched-entry S 0x7f 864800 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 11840 \
  sched-entry S 0x7f 864800 \
  sched-entry S 0x00 50898 \
  flags 0x2

# IO-7 → SW-7  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev IO-7-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 81796 \
  sched-entry S 0x80 11840 \
  sched-entry S 0x7f 864800 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 11840 \
  sched-entry S 0x7f 864800 \
  sched-entry S 0x00 41564 \
  flags 0x2

# IO-8 → SW-8  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev IO-8-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 91130 \
  sched-entry S 0x80 11840 \
  sched-entry S 0x7f 864800 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 11840 \
  sched-entry S 0x7f 864800 \
  sched-entry S 0x00 32230 \
  flags 0x2

# LC-2 → SW-2  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev LC-2-p1 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 37108 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x7f 869920 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x7f 869920 \
  sched-entry S 0x00 86252 \
  flags 0x2

# LC-7 → SW-7  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev LC-7-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 30388 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x7f 869920 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x7f 869920 \
  sched-entry S 0x00 92972 \
  flags 0x2

# PLC-1 → SW-0  ·  cycle 2000000 ns  ·  41 entries
# WARNING: 41 entries, but the tc tool takes at most 30 in one command. It ends with an error, and this port gets no gate list.
tc qdisc replace dev PLC-1-p2 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 1000 \
  sched-entry S 0x80 1344 \
  sched-entry S 0x00 3656 \
  sched-entry S 0x80 1344 \
  sched-entry S 0x00 3656 \
  sched-entry S 0x80 2880 \
  sched-entry S 0x00 2120 \
  sched-entry S 0x80 2880 \
  sched-entry S 0x00 584 \
  sched-entry S 0x80 6464 \
  sched-entry S 0x00 2280 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 9344 \
  sched-entry S 0x7f 445088 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 481992 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 1344 \
  sched-entry S 0x00 3656 \
  sched-entry S 0x80 1344 \
  sched-entry S 0x00 3656 \
  sched-entry S 0x80 2880 \
  sched-entry S 0x00 2120 \
  sched-entry S 0x80 2880 \
  sched-entry S 0x00 584 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 6536 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x7f 453248 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 481992 \
  sched-entry S 0x00 11336 \
  flags 0x2

# PLC-4 → SW-4  ·  cycle 2000000 ns  ·  34 entries
# WARNING: 34 entries, but the tc tool takes at most 30 in one command. It ends with an error, and this port gets no gate list.
tc qdisc replace dev PLC-4-p1 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 1000 \
  sched-entry S 0x80 1856 \
  sched-entry S 0x7f 27263 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 12416 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 4256 \
  sched-entry S 0x7f 164993 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 236992 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 236992 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 236992 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 1856 \
  sched-entry S 0x7f 27263 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 194001 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 236992 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 236992 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 236992 \
  sched-entry S 0x00 11336 \
  flags 0x2

# RC-2 → SW-2  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev RC-2-p1 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 22763 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 985456 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 962693 \
  flags 0x2

# RC-3 → SW-3  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev RC-3-p1 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 12405 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 3392 \
  sched-entry S 0x7f 984272 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 3392 \
  sched-entry S 0x7f 971867 \
  flags 0x2

# RC-7 → SW-7  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev RC-7-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 27763 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 985456 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 957693 \
  flags 0x2

# SIO-3 → SW-3  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev SIO-3-p1 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 11542 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x7f 869920 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x7f 869920 \
  sched-entry S 0x00 111818 \
  flags 0x2

# SIO-4 → SW-4  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev SIO-4-p1 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 1000 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x7f 869920 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x7f 869920 \
  sched-entry S 0x00 122360 \
  flags 0x2

# SPLC → SW-0  ·  cycle 2000000 ns  ·  11 entries
tc qdisc replace dev SPLC-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 18696 \
  sched-entry S 0x80 13440 \
  sched-entry S 0x00 1560 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x7f 854920 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 13440 \
  sched-entry S 0x00 1560 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x7f 854920 \
  sched-entry S 0x00 104664 \
  flags 0x2

# SW-0 → EDGE  ·  cycle 2000000 ns  ·  18 entries
tc qdisc replace dev SW-0-p6 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 16602 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 4256 \
  sched-entry S 0x7f 36470 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 28576 \
  sched-entry S 0x00 744 \
  sched-entry S 0x80 4256 \
  sched-entry S 0x7f 454088 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 24320 \
  sched-entry S 0x7f 463344 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 24320 \
  sched-entry S 0x7f 463344 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 24320 \
  sched-entry S 0x7f 393680 \
  flags 0x2

# SW-0 → HMI  ·  cycle 2000000 ns  ·  4 entries
tc qdisc replace dev SW-0-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 34250 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 8160 \
  sched-entry S 0x7f 1945254 \
  flags 0x2

# SW-0 → PLC-1  ·  cycle 2000000 ns  ·  87 entries
# WARNING: 87 entries, but the tc tool takes at most 30 in one command. It ends with an error, and this port gets no gate list.
tc qdisc replace dev SW-0-p3 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 5234 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 8164 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 5794 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 2792 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 2792 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 2792 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 6888 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 2792 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x7f 2704 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 4840 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 395136 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 470526 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 5794 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 2792 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 2792 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 2792 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 6888 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 2792 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x7f 2704 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x7f 402184 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 461178 \
  sched-entry S 0x00 7102 \
  flags 0x2

# SW-0 → SPLC  ·  cycle 2000000 ns  ·  11 entries
tc qdisc replace dev SW-0-p7 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 26048 \
  sched-entry S 0x80 13440 \
  sched-entry S 0x00 8304 \
  sched-entry S 0x80 13440 \
  sched-entry S 0x7f 841456 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 13440 \
  sched-entry S 0x00 8304 \
  sched-entry S 0x80 13440 \
  sched-entry S 0x7f 841456 \
  sched-entry S 0x00 97312 \
  flags 0x2

# SW-0 → SW-1  ·  cycle 2000000 ns  ·  35 entries
# WARNING: 35 entries, but the tc tool takes at most 30 in one command. It ends with an error, and this port gets no gate list.
tc qdisc replace dev SW-0-p1 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 5354 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 5864 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 2792 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 2792 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 948920 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 5864 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 2792 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 2792 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 948920 \
  sched-entry S 0x00 6982 \
  flags 0x2

# SW-0 → SW-8  ·  cycle 2000000 ns  ·  37 entries
# WARNING: 37 entries, but the tc tool takes at most 30 in one command. It ends with an error, and this port gets no gate list.
tc qdisc replace dev SW-0-p5 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 4682 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 8256 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 456528 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 481992 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 8256 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 456528 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 481992 \
  sched-entry S 0x00 7654 \
  flags 0x2

# SW-1 → DRV-1A  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev SW-1-p3 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 9176 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x7f 869920 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x7f 869920 \
  sched-entry S 0x00 114184 \
  flags 0x2

# SW-1 → DRV-1B  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev SW-1-p1 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 14176 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x7f 869920 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x7f 869920 \
  sched-entry S 0x00 109184 \
  flags 0x2

# SW-1 → IO-1  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev SW-1-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 42760 \
  sched-entry S 0x80 11840 \
  sched-entry S 0x7f 864800 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 11840 \
  sched-entry S 0x7f 864800 \
  sched-entry S 0x00 80600 \
  flags 0x2

# SW-1 → SW-0  ·  cycle 2000000 ns  ·  52 entries
# WARNING: 52 entries, but the tc tool takes at most 30 in one command. It ends with an error, and this port gets no gate list.
tc qdisc replace dev SW-1-p7 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 10760 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 5794 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 6048 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 11072 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 2792 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 2792 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 5352 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 5864 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x7f 10608 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 4256 \
  sched-entry S 0x00 744 \
  sched-entry S 0x80 4256 \
  sched-entry S 0x7f 890254 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 5794 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 6048 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 11072 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 2792 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 2792 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 5352 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 5864 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x7f 922454 \
  sched-entry S 0x00 1576 \
  flags 0x2

# SW-1 → SW-2  ·  cycle 2000000 ns  ·  23 entries
tc qdisc replace dev SW-1-p5 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 9912 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 2792 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 2792 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 5864 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 6256 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 961992 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 2792 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 2792 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 5864 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 6256 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 952080 \
  flags 0x2

# SW-2 → RC-2  ·  cycle 2000000 ns  ·  19 entries
tc qdisc replace dev SW-2-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 8281 \
  sched-entry S 0x80 4256 \
  sched-entry S 0x7f 7733 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 3920 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 944203 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 4256 \
  sched-entry S 0x7f 7733 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 3920 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 944203 \
  sched-entry S 0x00 4055 \
  flags 0x2

# SW-2 → SW-1  ·  cycle 2000000 ns  ·  40 entries
# WARNING: 40 entries, but the tc tool takes at most 30 in one command. It ends with an error, and this port gets no gate list.
tc qdisc replace dev SW-2-p7 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 6068 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 6048 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 9536 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 2792 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4840 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 4840 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 4840 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x7f 12536 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 4256 \
  sched-entry S 0x00 744 \
  sched-entry S 0x80 4256 \
  sched-entry S 0x7f 905304 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 6048 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 9536 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 2792 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4840 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 4840 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 4840 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x7f 933364 \
  flags 0x2

# SW-2 → SW-3  ·  cycle 2000000 ns  ·  15 entries
tc qdisc replace dev SW-2-p5 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 15270 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 6256 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 7400 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 968920 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 6256 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 7400 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 953650 \
  flags 0x2

# SW-3 → RC-3  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev SW-3-p3 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 20628 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 985456 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 964828 \
  flags 0x2

# SW-3 → SW-2  ·  cycle 2000000 ns  ·  30 entries
tc qdisc replace dev SW-3-p7 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 2246 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 6048 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 8000 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 3528 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 16512 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 4256 \
  sched-entry S 0x00 744 \
  sched-entry S 0x80 4256 \
  sched-entry S 0x7f 908888 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 6048 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 8000 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 3528 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 944746 \
  flags 0x2

# SW-3 → SW-4  ·  cycle 2000000 ns  ·  11 entries
tc qdisc replace dev SW-3-p5 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 27556 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 8936 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 975848 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 8936 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 948292 \
  flags 0x2

# SW-3 → WC-3  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev SW-3-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 18822 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x7f 986480 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x7f 967658 \
  flags 0x2

# SW-4 → DRV-4  ·  cycle 2000000 ns  ·  29 entries
tc qdisc replace dev SW-4-p4 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 4697 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x00 32297 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x7f 80903 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x7f 119920 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x7f 119920 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x7f 119920 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x00 32297 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x7f 80903 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x7f 119920 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x7f 119920 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x7f 119920 \
  sched-entry S 0x00 118663 \
  flags 0x2

# SW-4 → IO-4  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev SW-4-p5 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 5881 \
  sched-entry S 0x80 11840 \
  sched-entry S 0x7f 864800 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 11840 \
  sched-entry S 0x7f 864800 \
  sched-entry S 0x00 117479 \
  flags 0x2

# SW-4 → PLC-4  ·  cycle 2000000 ns  ·  35 entries
# WARNING: 35 entries, but the tc tool takes at most 30 in one command. It ends with an error, and this port gets no gate list.
tc qdisc replace dev SW-4-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 10760 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4448 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x7f 25458 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 191358 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 236992 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 236992 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 236992 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4448 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x7f 25458 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 191358 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 236992 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 236992 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 236992 \
  sched-entry S 0x00 1576 \
  flags 0x2

# SW-4 → SW-3  ·  cycle 2000000 ns  ·  16 entries
tc qdisc replace dev SW-4-p7 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 10760 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 23920 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 14464 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 4256 \
  sched-entry S 0x7f 917472 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 23920 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 948528 \
  sched-entry S 0x00 1576 \
  flags 0x2

# SW-5 → DRV-5A  ·  cycle 2000000 ns  ·  13 entries
tc qdisc replace dev SW-5-p3 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 19970 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x7f 369920 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x7f 369920 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x7f 369920 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x7f 369920 \
  sched-entry S 0x00 103390 \
  flags 0x2

# SW-5 → DRV-5B  ·  cycle 2000000 ns  ·  13 entries
tc qdisc replace dev SW-5-p1 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 24970 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x7f 369920 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x7f 369920 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x7f 369920 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x7f 369920 \
  sched-entry S 0x00 98390 \
  flags 0x2

# SW-5 → SW-6  ·  cycle 2000000 ns  ·  35 entries
# WARNING: 35 entries, but the tc tool takes at most 30 in one command. It ends with an error, and this port gets no gate list.
tc qdisc replace dev SW-5-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 10760 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 12160 \
  sched-entry S 0x7f 32752 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x7f 419232 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 12160 \
  sched-entry S 0x7f 465504 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 12160 \
  sched-entry S 0x7f 32752 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x7f 419232 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 12160 \
  sched-entry S 0x7f 465504 \
  sched-entry S 0x00 1576 \
  flags 0x2

# SW-6 → SW-5  ·  cycle 2000000 ns  ·  21 entries
tc qdisc replace dev SW-6-p4 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 3812 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 481992 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 481992 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 481992 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 478180 \
  flags 0x2

# SW-6 → SW-7  ·  cycle 2000000 ns  ·  45 entries
# WARNING: 45 entries, but the tc tool takes at most 30 in one command. It ends with an error, and this port gets no gate list.
tc qdisc replace dev SW-6-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 2246 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 3480 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 24320 \
  sched-entry S 0x7f 9616 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 11768 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 399744 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 3480 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 24320 \
  sched-entry S 0x7f 441856 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 3480 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 24320 \
  sched-entry S 0x7f 9616 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x7f 413720 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 3480 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 24320 \
  sched-entry S 0x7f 439610 \
  flags 0x2

# SW-7 → RC-7  ·  cycle 2000000 ns  ·  17 entries
tc qdisc replace dev SW-7-p3 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 8281 \
  sched-entry S 0x80 4256 \
  sched-entry S 0x7f 10525 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 5184 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 952483 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 4256 \
  sched-entry S 0x7f 10525 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 5184 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 952483 \
  sched-entry S 0x00 4055 \
  flags 0x2

# SW-7 → SW-6  ·  cycle 2000000 ns  ·  21 entries
tc qdisc replace dev SW-7-p4 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 12326 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 481992 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 481992 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 481992 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 481992 \
  sched-entry S 0x00 10 \
  flags 0x2

# SW-7 → SW-8  ·  cycle 2000000 ns  ·  55 entries
# WARNING: 55 entries, but the tc tool takes at most 30 in one command. It ends with an error, and this port gets no gate list.
tc qdisc replace dev SW-7-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 6068 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 3736 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4512 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 3840 \
  sched-entry S 0x80 24320 \
  sched-entry S 0x00 10976 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 7792 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 398208 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 14968 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 24320 \
  sched-entry S 0x7f 430368 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 3736 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4512 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 3840 \
  sched-entry S 0x80 24320 \
  sched-entry S 0x00 10976 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x7f 408208 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 14968 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 24320 \
  sched-entry S 0x7f 424300 \
  flags 0x2

# SW-8 → DRV-8A  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev SW-8-p3 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 18504 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x7f 869920 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x7f 869920 \
  sched-entry S 0x00 104856 \
  flags 0x2

# SW-8 → DRV-8B  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev SW-8-p1 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 23504 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x7f 869920 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x7f 869920 \
  sched-entry S 0x00 99856 \
  flags 0x2

# SW-8 → SW-0  ·  cycle 2000000 ns  ·  63 entries
# WARNING: 63 entries, but the tc tool takes at most 30 in one command. It ends with an error, and this port gets no gate list.
tc qdisc replace dev SW-8-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 9890 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 6072 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 6048 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 1456 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 25504 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 396672 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 26456 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 24320 \
  sched-entry S 0x7f 418880 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 6072 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 6048 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 1456 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 25504 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x7f 402696 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 26456 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 24320 \
  sched-entry S 0x7f 408990 \
  flags 0x2

# SW-8 → SW-7  ·  cycle 2000000 ns  ·  31 entries
# WARNING: 31 entries, but the tc tool takes at most 30 in one command. It ends with an error, and this port gets no gate list.
tc qdisc replace dev SW-8-p4 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 8504 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 3528 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 6720 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 456528 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 481992 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 3528 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 6720 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 456528 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 481992 \
  sched-entry S 0x00 3832 \
  flags 0x2

# TST-6 → SW-6  ·  cycle 2000000 ns  ·  4 entries
tc qdisc replace dev TST-6-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 82725 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 1902731 \
  flags 0x2

# WC-3 → SW-3  ·  cycle 2000000 ns  ·  4 entries
tc qdisc replace dev WC-3-p1 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 69485 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 4256 \
  sched-entry S 0x7f 1913923 \
  flags 0x2

# ---- Forwarding: static entries so every stream takes its scheduled route ----
# Needs VLAN filtering on the bridge:  ip link set dev <bridge> type bridge vlan_filtering 1
# Static entries take precedence over learned addresses.
# The network has loops. Take the stream VLANs out of spanning-tree control (e.g. map them to the traffic-engineering tree, MSTID 4094), otherwise spanning tree may block links these entries need.
# NOTE: Streams use VLAN 1, which is the default untagged VLAN (PVID 1) on many Linux bridges and managed switches: 'bridge vlan add … vid 1' can alter a port's default VLAN or mix scheduled streams with untagged traffic. Consider switching to a dedicated stream VLAN (e.g. 100) before deploying.
# Group addresses (bridge mdb) need Linux 5.11 or newer and multicast snooping on the bridge (mcast_snooping 1, the default).
# Name of the bridge interface on the switches; to use another one:  BRIDGE=<name> sh <this file>
BRIDGE="${BRIDGE:-br0}"

# SW-0
bridge vlan add dev SW-0-p0 vid 1
bridge vlan add dev SW-0-p1 vid 1
bridge vlan add dev SW-0-p3 vid 1
bridge vlan add dev SW-0-p5 vid 1
bridge vlan add dev SW-0-p6 vid 1
bridge vlan add dev SW-0-p7 vid 1
bridge mdb add dev "$BRIDGE" port SW-0-p1 grp 91:E0:F0:00:00:01 permanent vid 1   # S1
bridge mdb add dev "$BRIDGE" port SW-0-p1 grp 91:E0:F0:00:00:02 permanent vid 1   # S2
bridge mdb add dev "$BRIDGE" port SW-0-p5 grp 91:E0:F0:00:00:03 permanent vid 1   # S3
bridge mdb add dev "$BRIDGE" port SW-0-p5 grp 91:E0:F0:00:00:04 permanent vid 1   # S4
bridge mdb add dev "$BRIDGE" port SW-0-p3 grp 91:E0:F0:00:00:05 permanent vid 1   # S5
bridge mdb add dev "$BRIDGE" port SW-0-p3 grp 91:E0:F0:00:00:06 permanent vid 1   # S6
bridge mdb add dev "$BRIDGE" port SW-0-p3 grp 91:E0:F0:00:00:07 permanent vid 1   # S7
bridge mdb add dev "$BRIDGE" port SW-0-p3 grp 91:E0:F0:00:00:08 permanent vid 1   # S8
bridge mdb add dev "$BRIDGE" port SW-0-p5 grp 91:E0:F0:00:00:09 permanent vid 1   # S9
bridge mdb add dev "$BRIDGE" port SW-0-p5 grp 91:E0:F0:00:00:0A permanent vid 1   # S10
bridge mdb add dev "$BRIDGE" port SW-0-p3 grp 91:E0:F0:00:00:0B permanent vid 1   # S11
bridge mdb add dev "$BRIDGE" port SW-0-p3 grp 91:E0:F0:00:00:0C permanent vid 1   # S12
bridge mdb add dev "$BRIDGE" port SW-0-p1 grp 91:E0:F0:00:00:0F permanent vid 1   # S15
bridge mdb add dev "$BRIDGE" port SW-0-p1 grp 91:E0:F0:00:00:10 permanent vid 1   # S16
bridge mdb add dev "$BRIDGE" port SW-0-p5 grp 91:E0:F0:00:00:11 permanent vid 1   # S17
bridge mdb add dev "$BRIDGE" port SW-0-p3 grp 91:E0:F0:00:00:12 permanent vid 1   # S18
bridge mdb add dev "$BRIDGE" port SW-0-p3 grp 91:E0:F0:00:00:13 permanent vid 1   # S19
bridge mdb add dev "$BRIDGE" port SW-0-p3 grp 91:E0:F0:00:00:14 permanent vid 1   # S20
bridge mdb add dev "$BRIDGE" port SW-0-p6 grp 91:E0:F0:00:00:18 permanent vid 1   # S24
bridge mdb add dev "$BRIDGE" port SW-0-p6 grp 91:E0:F0:00:00:19 permanent vid 1   # S25
bridge mdb add dev "$BRIDGE" port SW-0-p6 grp 91:E0:F0:00:00:1A permanent vid 1   # S26
bridge mdb add dev "$BRIDGE" port SW-0-p3 grp 91:E0:F0:00:00:1B permanent vid 1   # S27
bridge mdb add dev "$BRIDGE" port SW-0-p7 grp 91:E0:F0:00:00:1C permanent vid 1   # S28
bridge mdb add dev "$BRIDGE" port SW-0-p7 grp 91:E0:F0:00:00:1D permanent vid 1   # S29
bridge mdb add dev "$BRIDGE" port SW-0-p7 grp 91:E0:F0:00:00:1E permanent vid 1   # S30
bridge mdb add dev "$BRIDGE" port SW-0-p7 grp 91:E0:F0:00:00:1F permanent vid 1   # S31
bridge mdb add dev "$BRIDGE" port SW-0-p1 grp 91:E0:F0:00:00:20 permanent vid 1   # S32
bridge mdb add dev "$BRIDGE" port SW-0-p5 grp 91:E0:F0:00:00:21 permanent vid 1   # S33
bridge mdb add dev "$BRIDGE" port SW-0-p1 grp 91:E0:F0:00:00:22 permanent vid 1   # S34
bridge mdb add dev "$BRIDGE" port SW-0-p3 grp 91:E0:F0:00:00:23 permanent vid 1   # S35
bridge mdb add dev "$BRIDGE" port SW-0-p3 grp 91:E0:F0:00:00:24 permanent vid 1   # S36
bridge mdb add dev "$BRIDGE" port SW-0-p3 grp 91:E0:F0:00:00:25 permanent vid 1   # S37
bridge mdb add dev "$BRIDGE" port SW-0-p3 grp 91:E0:F0:00:00:26 permanent vid 1   # S38
bridge mdb add dev "$BRIDGE" port SW-0-p3 grp 91:E0:F0:00:00:27 permanent vid 1   # S39
bridge mdb add dev "$BRIDGE" port SW-0-p3 grp 91:E0:F0:00:00:28 permanent vid 1   # S40
bridge mdb add dev "$BRIDGE" port SW-0-p3 grp 91:E0:F0:00:00:29 permanent vid 1   # S41
bridge mdb add dev "$BRIDGE" port SW-0-p1 grp 91:E0:F0:00:00:2A permanent vid 1   # S42
bridge mdb add dev "$BRIDGE" port SW-0-p1 grp 91:E0:F0:00:00:2D permanent vid 1   # S45
bridge mdb add dev "$BRIDGE" port SW-0-p3 grp 91:E0:F0:00:00:2E permanent vid 1   # S46
bridge mdb add dev "$BRIDGE" port SW-0-p0 grp 91:E0:F0:00:00:2F permanent vid 1   # S47
bridge mdb add dev "$BRIDGE" port SW-0-p3 grp 91:E0:F0:00:00:30 permanent vid 1   # S48
bridge mdb add dev "$BRIDGE" port SW-0-p6 grp 91:E0:F0:00:00:31 permanent vid 1   # S49
bridge mdb add dev "$BRIDGE" port SW-0-p6 grp 91:E0:F0:00:00:32 permanent vid 1   # S50

# SW-1
bridge vlan add dev SW-1-p0 vid 1
bridge vlan add dev SW-1-p1 vid 1
bridge vlan add dev SW-1-p3 vid 1
bridge vlan add dev SW-1-p5 vid 1
bridge vlan add dev SW-1-p7 vid 1
bridge mdb add dev "$BRIDGE" port SW-1-p3 grp 91:E0:F0:00:00:01 permanent vid 1   # S1
bridge mdb add dev "$BRIDGE" port SW-1-p1 grp 91:E0:F0:00:00:02 permanent vid 1   # S2
bridge mdb add dev "$BRIDGE" port SW-1-p7 grp 91:E0:F0:00:00:05 permanent vid 1   # S5
bridge mdb add dev "$BRIDGE" port SW-1-p7 grp 91:E0:F0:00:00:06 permanent vid 1   # S6
bridge mdb add dev "$BRIDGE" port SW-1-p5 grp 91:E0:F0:00:00:0F permanent vid 1   # S15
bridge mdb add dev "$BRIDGE" port SW-1-p5 grp 91:E0:F0:00:00:10 permanent vid 1   # S16
bridge mdb add dev "$BRIDGE" port SW-1-p7 grp 91:E0:F0:00:00:12 permanent vid 1   # S18
bridge mdb add dev "$BRIDGE" port SW-1-p7 grp 91:E0:F0:00:00:13 permanent vid 1   # S19
bridge mdb add dev "$BRIDGE" port SW-1-p7 grp 91:E0:F0:00:00:1A permanent vid 1   # S26
bridge mdb add dev "$BRIDGE" port SW-1-p7 grp 91:E0:F0:00:00:1C permanent vid 1   # S28
bridge mdb add dev "$BRIDGE" port SW-1-p7 grp 91:E0:F0:00:00:1E permanent vid 1   # S30
bridge mdb add dev "$BRIDGE" port SW-1-p7 grp 91:E0:F0:00:00:1F permanent vid 1   # S31
bridge mdb add dev "$BRIDGE" port SW-1-p5 grp 91:E0:F0:00:00:20 permanent vid 1   # S32
bridge mdb add dev "$BRIDGE" port SW-1-p5 grp 91:E0:F0:00:00:22 permanent vid 1   # S34
bridge mdb add dev "$BRIDGE" port SW-1-p7 grp 91:E0:F0:00:00:23 permanent vid 1   # S35
bridge mdb add dev "$BRIDGE" port SW-1-p7 grp 91:E0:F0:00:00:24 permanent vid 1   # S36
bridge mdb add dev "$BRIDGE" port SW-1-p7 grp 91:E0:F0:00:00:25 permanent vid 1   # S37
bridge mdb add dev "$BRIDGE" port SW-1-p0 grp 91:E0:F0:00:00:2A permanent vid 1   # S42
bridge mdb add dev "$BRIDGE" port SW-1-p5 grp 91:E0:F0:00:00:2D permanent vid 1   # S45
bridge mdb add dev "$BRIDGE" port SW-1-p7 grp 91:E0:F0:00:00:2E permanent vid 1   # S46
bridge mdb add dev "$BRIDGE" port SW-1-p7 grp 91:E0:F0:00:00:32 permanent vid 1   # S50

# SW-2
bridge vlan add dev SW-2-p0 vid 1
bridge vlan add dev SW-2-p1 vid 1
bridge vlan add dev SW-2-p3 vid 1
bridge vlan add dev SW-2-p4 vid 1
bridge vlan add dev SW-2-p5 vid 1
bridge vlan add dev SW-2-p7 vid 1
bridge mdb add dev "$BRIDGE" port SW-2-p0 grp 91:E0:F0:00:00:0F permanent vid 1   # S15
bridge mdb add dev "$BRIDGE" port SW-2-p5 grp 91:E0:F0:00:00:10 permanent vid 1   # S16
bridge mdb add dev "$BRIDGE" port SW-2-p7 grp 91:E0:F0:00:00:12 permanent vid 1   # S18
bridge mdb add dev "$BRIDGE" port SW-2-p7 grp 91:E0:F0:00:00:13 permanent vid 1   # S19
bridge mdb add dev "$BRIDGE" port SW-2-p0 grp 91:E0:F0:00:00:15 permanent vid 1   # S21
bridge mdb add dev "$BRIDGE" port SW-2-p7 grp 91:E0:F0:00:00:1A permanent vid 1   # S26
bridge mdb add dev "$BRIDGE" port SW-2-p7 grp 91:E0:F0:00:00:1C permanent vid 1   # S28
bridge mdb add dev "$BRIDGE" port SW-2-p7 grp 91:E0:F0:00:00:1E permanent vid 1   # S30
bridge mdb add dev "$BRIDGE" port SW-2-p7 grp 91:E0:F0:00:00:1F permanent vid 1   # S31
bridge mdb add dev "$BRIDGE" port SW-2-p0 grp 91:E0:F0:00:00:20 permanent vid 1   # S32
bridge mdb add dev "$BRIDGE" port SW-2-p5 grp 91:E0:F0:00:00:22 permanent vid 1   # S34
bridge mdb add dev "$BRIDGE" port SW-2-p7 grp 91:E0:F0:00:00:24 permanent vid 1   # S36
bridge mdb add dev "$BRIDGE" port SW-2-p7 grp 91:E0:F0:00:00:25 permanent vid 1   # S37
bridge mdb add dev "$BRIDGE" port SW-2-p5 grp 91:E0:F0:00:00:2D permanent vid 1   # S45
bridge mdb add dev "$BRIDGE" port SW-2-p7 grp 91:E0:F0:00:00:2E permanent vid 1   # S46
bridge mdb add dev "$BRIDGE" port SW-2-p7 grp 91:E0:F0:00:00:32 permanent vid 1   # S50

# SW-3
bridge vlan add dev SW-3-p0 vid 1
bridge vlan add dev SW-3-p1 vid 1
bridge vlan add dev SW-3-p3 vid 1
bridge vlan add dev SW-3-p4 vid 1
bridge vlan add dev SW-3-p5 vid 1
bridge vlan add dev SW-3-p7 vid 1
bridge mdb add dev "$BRIDGE" port SW-3-p3 grp 91:E0:F0:00:00:10 permanent vid 1   # S16
bridge mdb add dev "$BRIDGE" port SW-3-p7 grp 91:E0:F0:00:00:13 permanent vid 1   # S19
bridge mdb add dev "$BRIDGE" port SW-3-p0 grp 91:E0:F0:00:00:17 permanent vid 1   # S23
bridge mdb add dev "$BRIDGE" port SW-3-p7 grp 91:E0:F0:00:00:1A permanent vid 1   # S26
bridge mdb add dev "$BRIDGE" port SW-3-p7 grp 91:E0:F0:00:00:1E permanent vid 1   # S30
bridge mdb add dev "$BRIDGE" port SW-3-p7 grp 91:E0:F0:00:00:1F permanent vid 1   # S31
bridge mdb add dev "$BRIDGE" port SW-3-p5 grp 91:E0:F0:00:00:22 permanent vid 1   # S34
bridge mdb add dev "$BRIDGE" port SW-3-p7 grp 91:E0:F0:00:00:25 permanent vid 1   # S37
bridge mdb add dev "$BRIDGE" port SW-3-p5 grp 91:E0:F0:00:00:2D permanent vid 1   # S45
bridge mdb add dev "$BRIDGE" port SW-3-p7 grp 91:E0:F0:00:00:2E permanent vid 1   # S46
bridge mdb add dev "$BRIDGE" port SW-3-p7 grp 91:E0:F0:00:00:32 permanent vid 1   # S50

# SW-4
bridge vlan add dev SW-4-p0 vid 1
bridge vlan add dev SW-4-p1 vid 1
bridge vlan add dev SW-4-p4 vid 1
bridge vlan add dev SW-4-p5 vid 1
bridge vlan add dev SW-4-p7 vid 1
bridge mdb add dev "$BRIDGE" port SW-4-p4 grp 91:E0:F0:00:00:0D permanent vid 1   # S13
bridge mdb add dev "$BRIDGE" port SW-4-p0 grp 91:E0:F0:00:00:0E permanent vid 1   # S14
bridge mdb add dev "$BRIDGE" port SW-4-p7 grp 91:E0:F0:00:00:1F permanent vid 1   # S31
bridge mdb add dev "$BRIDGE" port SW-4-p4 grp 91:E0:F0:00:00:22 permanent vid 1   # S34
bridge mdb add dev "$BRIDGE" port SW-4-p5 grp 91:E0:F0:00:00:2B permanent vid 1   # S43
bridge mdb add dev "$BRIDGE" port SW-4-p0 grp 91:E0:F0:00:00:2C permanent vid 1   # S44
bridge mdb add dev "$BRIDGE" port SW-4-p0 grp 91:E0:F0:00:00:2D permanent vid 1   # S45
bridge mdb add dev "$BRIDGE" port SW-4-p7 grp 91:E0:F0:00:00:2E permanent vid 1   # S46
bridge mdb add dev "$BRIDGE" port SW-4-p7 grp 91:E0:F0:00:00:32 permanent vid 1   # S50

# SW-5
bridge vlan add dev SW-5-p0 vid 1
bridge vlan add dev SW-5-p1 vid 1
bridge vlan add dev SW-5-p3 vid 1
bridge vlan add dev SW-5-p6 vid 1
bridge vlan add dev SW-5-p7 vid 1
bridge mdb add dev "$BRIDGE" port SW-5-p3 grp 91:E0:F0:00:00:09 permanent vid 1   # S9
bridge mdb add dev "$BRIDGE" port SW-5-p1 grp 91:E0:F0:00:00:0A permanent vid 1   # S10
bridge mdb add dev "$BRIDGE" port SW-5-p0 grp 91:E0:F0:00:00:0B permanent vid 1   # S11
bridge mdb add dev "$BRIDGE" port SW-5-p0 grp 91:E0:F0:00:00:0C permanent vid 1   # S12
bridge mdb add dev "$BRIDGE" port SW-5-p0 grp 91:E0:F0:00:00:18 permanent vid 1   # S24
bridge mdb add dev "$BRIDGE" port SW-5-p0 grp 91:E0:F0:00:00:26 permanent vid 1   # S38

# SW-6
bridge vlan add dev SW-6-p0 vid 1
bridge vlan add dev SW-6-p1 vid 1
bridge vlan add dev SW-6-p2 vid 1
bridge vlan add dev SW-6-p3 vid 1
bridge vlan add dev SW-6-p4 vid 1
bridge mdb add dev "$BRIDGE" port SW-6-p4 grp 91:E0:F0:00:00:09 permanent vid 1   # S9
bridge mdb add dev "$BRIDGE" port SW-6-p4 grp 91:E0:F0:00:00:0A permanent vid 1   # S10
bridge mdb add dev "$BRIDGE" port SW-6-p0 grp 91:E0:F0:00:00:0B permanent vid 1   # S11
bridge mdb add dev "$BRIDGE" port SW-6-p0 grp 91:E0:F0:00:00:0C permanent vid 1   # S12
bridge mdb add dev "$BRIDGE" port SW-6-p0 grp 91:E0:F0:00:00:18 permanent vid 1   # S24
bridge mdb add dev "$BRIDGE" port SW-6-p0 grp 91:E0:F0:00:00:19 permanent vid 1   # S25
bridge mdb add dev "$BRIDGE" port SW-6-p0 grp 91:E0:F0:00:00:1B permanent vid 1   # S27
bridge mdb add dev "$BRIDGE" port SW-6-p0 grp 91:E0:F0:00:00:26 permanent vid 1   # S38
bridge mdb add dev "$BRIDGE" port SW-6-p0 grp 91:E0:F0:00:00:27 permanent vid 1   # S39

# SW-7
bridge vlan add dev SW-7-p0 vid 1
bridge vlan add dev SW-7-p1 vid 1
bridge vlan add dev SW-7-p3 vid 1
bridge vlan add dev SW-7-p4 vid 1
bridge vlan add dev SW-7-p6 vid 1
bridge vlan add dev SW-7-p7 vid 1
bridge mdb add dev "$BRIDGE" port SW-7-p4 grp 91:E0:F0:00:00:09 permanent vid 1   # S9
bridge mdb add dev "$BRIDGE" port SW-7-p4 grp 91:E0:F0:00:00:0A permanent vid 1   # S10
bridge mdb add dev "$BRIDGE" port SW-7-p0 grp 91:E0:F0:00:00:0B permanent vid 1   # S11
bridge mdb add dev "$BRIDGE" port SW-7-p0 grp 91:E0:F0:00:00:0C permanent vid 1   # S12
bridge mdb add dev "$BRIDGE" port SW-7-p3 grp 91:E0:F0:00:00:11 permanent vid 1   # S17
bridge mdb add dev "$BRIDGE" port SW-7-p0 grp 91:E0:F0:00:00:14 permanent vid 1   # S20
bridge mdb add dev "$BRIDGE" port SW-7-p3 grp 91:E0:F0:00:00:16 permanent vid 1   # S22
bridge mdb add dev "$BRIDGE" port SW-7-p0 grp 91:E0:F0:00:00:18 permanent vid 1   # S24
bridge mdb add dev "$BRIDGE" port SW-7-p0 grp 91:E0:F0:00:00:19 permanent vid 1   # S25
bridge mdb add dev "$BRIDGE" port SW-7-p0 grp 91:E0:F0:00:00:1B permanent vid 1   # S27
bridge mdb add dev "$BRIDGE" port SW-7-p0 grp 91:E0:F0:00:00:1D permanent vid 1   # S29
bridge mdb add dev "$BRIDGE" port SW-7-p3 grp 91:E0:F0:00:00:21 permanent vid 1   # S33
bridge mdb add dev "$BRIDGE" port SW-7-p0 grp 91:E0:F0:00:00:26 permanent vid 1   # S38
bridge mdb add dev "$BRIDGE" port SW-7-p0 grp 91:E0:F0:00:00:27 permanent vid 1   # S39
bridge mdb add dev "$BRIDGE" port SW-7-p0 grp 91:E0:F0:00:00:28 permanent vid 1   # S40

# SW-8
bridge vlan add dev SW-8-p0 vid 1
bridge vlan add dev SW-8-p1 vid 1
bridge vlan add dev SW-8-p2 vid 1
bridge vlan add dev SW-8-p3 vid 1
bridge vlan add dev SW-8-p4 vid 1
bridge mdb add dev "$BRIDGE" port SW-8-p3 grp 91:E0:F0:00:00:03 permanent vid 1   # S3
bridge mdb add dev "$BRIDGE" port SW-8-p1 grp 91:E0:F0:00:00:04 permanent vid 1   # S4
bridge mdb add dev "$BRIDGE" port SW-8-p0 grp 91:E0:F0:00:00:07 permanent vid 1   # S7
bridge mdb add dev "$BRIDGE" port SW-8-p0 grp 91:E0:F0:00:00:08 permanent vid 1   # S8
bridge mdb add dev "$BRIDGE" port SW-8-p4 grp 91:E0:F0:00:00:09 permanent vid 1   # S9
bridge mdb add dev "$BRIDGE" port SW-8-p4 grp 91:E0:F0:00:00:0A permanent vid 1   # S10
bridge mdb add dev "$BRIDGE" port SW-8-p0 grp 91:E0:F0:00:00:0B permanent vid 1   # S11
bridge mdb add dev "$BRIDGE" port SW-8-p0 grp 91:E0:F0:00:00:0C permanent vid 1   # S12
bridge mdb add dev "$BRIDGE" port SW-8-p4 grp 91:E0:F0:00:00:11 permanent vid 1   # S17
bridge mdb add dev "$BRIDGE" port SW-8-p0 grp 91:E0:F0:00:00:14 permanent vid 1   # S20
bridge mdb add dev "$BRIDGE" port SW-8-p0 grp 91:E0:F0:00:00:18 permanent vid 1   # S24
bridge mdb add dev "$BRIDGE" port SW-8-p0 grp 91:E0:F0:00:00:19 permanent vid 1   # S25
bridge mdb add dev "$BRIDGE" port SW-8-p0 grp 91:E0:F0:00:00:1B permanent vid 1   # S27
bridge mdb add dev "$BRIDGE" port SW-8-p0 grp 91:E0:F0:00:00:1D permanent vid 1   # S29
bridge mdb add dev "$BRIDGE" port SW-8-p4 grp 91:E0:F0:00:00:21 permanent vid 1   # S33
bridge mdb add dev "$BRIDGE" port SW-8-p0 grp 91:E0:F0:00:00:26 permanent vid 1   # S38
bridge mdb add dev "$BRIDGE" port SW-8-p0 grp 91:E0:F0:00:00:27 permanent vid 1   # S39
bridge mdb add dev "$BRIDGE" port SW-8-p0 grp 91:E0:F0:00:00:28 permanent vid 1   # S40
bridge mdb add dev "$BRIDGE" port SW-8-p0 grp 91:E0:F0:00:00:29 permanent vid 1   # S41
