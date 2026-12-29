#!/bin/sh
# Zonal vehicle architecture: IEEE 802.1Qbv gate control lists and forwarding entries

# All ports start their 2000000 ns cycle at base time 0 ns (PTP time); talkers send their frames at the offsets of their windows, counted from the same base time.
# Base time 0 lies in the past: every device starts at its next whole cycle counted from the PTP epoch, so all of them stay aligned.

# Destination MAC, VLAN and priority (PCP) each talker must use. The gate lists and forwarding entries only work with this tagging:
#   stream  talker  destination MAC    VLAN  PCP  class
#   S1      CAM-FW  91:E0:F0:00:00:01  1     7    scheduled, own windows
#   S2      CAM-FT  91:E0:F0:00:00:02  1     7    scheduled, own windows
#   S3      LID-F   91:E0:F0:00:00:03  1     7    scheduled, own windows
#   S4      CAM-RV  91:E0:F0:00:00:04  1     7    scheduled, own windows
#   S5      CAM-SL  91:E0:F0:00:00:05  1     7    scheduled, own windows
#   S6      RAD-F   91:E0:F0:00:00:06  1     7    scheduled, own windows
#   S7      RAD-FL  91:E0:F0:00:00:07  1     7    scheduled, own windows
#   S8      RAD-FR  91:E0:F0:00:00:08  1     7    scheduled, own windows
#   S9      RAD-RL  91:E0:F0:00:00:09  1     7    scheduled, own windows
#   S10     RAD-RR  91:E0:F0:00:00:0A  1     7    scheduled, own windows
#   S11     CAM-FW  91:E0:F0:00:00:0B  1     7    scheduled, own windows
#   S12     RAD-F   91:E0:F0:00:00:0C  1     7    scheduled, own windows
#   S13     ADAS    91:E0:F0:00:00:0D  1     7    scheduled, own windows
#   S14     VC      91:E0:F0:00:00:0E  1     7    scheduled, own windows
#   S15     ADAS    91:E0:F0:00:00:0F  1     7    scheduled, own windows
#   S16     VC      91:E0:F0:00:00:10  1     7    scheduled, own windows
#   S17     VC      91:E0:F0:00:00:11  1     7    scheduled, own windows
#   S18     EPS     91:E0:F0:00:00:12  1     7    scheduled, own windows
#   S19     VC      91:E0:F0:00:00:13  1     7    scheduled, own windows
#   S20     IBC     91:E0:F0:00:00:14  1     7    scheduled, own windows
#   S21     VC      91:E0:F0:00:00:15  1     7    scheduled, own windows
#   S22     EDU     91:E0:F0:00:00:16  1     7    scheduled, own windows
#   S23     EPS     91:E0:F0:00:00:17  1     7    scheduled, own windows
#   S24     IBC     91:E0:F0:00:00:18  1     7    scheduled, own windows
#   S25     IBC     91:E0:F0:00:00:19  1     7    scheduled, own windows
#   S26     EPS     91:E0:F0:00:00:1A  1     7    scheduled, own windows
#   S27     BMS     91:E0:F0:00:00:1B  1     7    scheduled, own windows
#   S28     VC      91:E0:F0:00:00:1C  1     7    scheduled, own windows
#   S29     BMS     91:E0:F0:00:00:1D  1     7    scheduled, own windows
#   S30     BMS     91:E0:F0:00:00:1E  1     7    scheduled, own windows
#   S31     OBC     91:E0:F0:00:00:1F  1     7    scheduled, own windows
#   S32     VC      91:E0:F0:00:00:20  1     7    scheduled, own windows
#   S33     ADAS    91:E0:F0:00:00:21  1     7    scheduled, own windows
#   S34     ADAS    91:E0:F0:00:00:22  1     7    scheduled, own windows
#   S35     VC      91:E0:F0:00:00:23  1     7    scheduled, own windows
#   S36     DOOR-L  91:E0:F0:00:00:24  1     7    scheduled, own windows
#   S37     DOOR-R  91:E0:F0:00:00:25  1     7    scheduled, own windows
#   S38     VC      91:E0:F0:00:00:26  1     7    scheduled, own windows
#   S39     VC      91:E0:F0:00:00:27  1     7    scheduled, own windows
#   S40     CAM-RV  91:E0:F0:00:00:28  1     7    scheduled, own windows
#   S41     CAM-SL  91:E0:F0:00:00:29  1     7    scheduled, own windows
#   S42     ADAS    91:E0:F0:00:00:2A  1     7    scheduled, own windows
#   S43     VC      91:E0:F0:00:00:2B  1     7    scheduled, own windows
#   S44     IVI     91:E0:F0:00:00:2C  1     7    scheduled, own windows
#   S45     CKP     91:E0:F0:00:00:2D  1     7    scheduled, own windows
#   S46     CKP     91:E0:F0:00:00:2E  1     7    scheduled, own windows
#   S47     TCU     91:E0:F0:00:00:2F  1     7    scheduled, own windows
#   S48     TCU     91:E0:F0:00:00:30  1     7    scheduled, own windows
#   S49     VC      91:E0:F0:00:00:31  1     7    scheduled, own windows
#   S50     TCU     91:E0:F0:00:00:32  1     7    scheduled, own windows
# 
# When each talker sends: its frames start at these offsets after the start of every cycle (base time + whole cycles),
# within a window of the given length. Talkers that run the gate list of their own port above do this by themselves.
#   stream  talker port  window   sends at
#   S1      CAM-FW-p1  12160 ns  1000 ns, then every 125000 ns (16 per cycle)
#   S2      CAM-FT-p1  12160 ns  6000 ns, then every 125000 ns (16 per cycle)
#   S3      LID-F-p1   12160 ns  11000 ns, then every 125000 ns (16 per cycle)
#   S4      CAM-RV-p0  12160 ns  12352 ns, then every 250000 ns (8 per cycle)
#   S5      CAM-SL-p0  12160 ns  17352 ns, then every 250000 ns (8 per cycle)
#   S6      RAD-F-p1   8160 ns  41840 ns, then every 500000 ns (4 per cycle)
#   S7      RAD-FL-p1  6560 ns  1547 ns, then every 1000000 ns (2 per cycle)
#   S8      RAD-FR-p1  6560 ns  58600 ns, then every 1000000 ns (2 per cycle)
#   S9      RAD-RL-p0  6560 ns  46632 ns, then every 1000000 ns (2 per cycle)
#   S10     RAD-RR-p0  6560 ns  51632 ns, then every 1000000 ns (2 per cycle)
#   S11     CAM-FW-p1  12160 ns  113840 ns, then every 1000000 ns (2 per cycle)
#   S12     RAD-F-p1   8160 ns  550000 ns, then every 1000000 ns (2 per cycle)
#   S13     ADAS-p1    816 ns   5610 ns, then every 1000000 ns (2 per cycle)
#   S14     VC-p0      221 ns   6562 ns, then every 1000000 ns (2 per cycle)
#   S15     ADAS-p1    426 ns   1000 ns, then every 500000 ns (4 per cycle)
#   S16     VC-p0      426 ns   1357 ns, then every 500000 ns (4 per cycle)
#   S17     VC-p0      119 ns   1119 ns, then every 1000000 ns (2 per cycle)
#   S18     EPS-p1     11840 ns  16322 ns, then every 1000000 ns (2 per cycle)
#   S19     VC-p0      119 ns   1238 ns, then every 1000000 ns (2 per cycle)
#   S20     IBC-p0     11840 ns  11322 ns, then every 1000000 ns (2 per cycle)
#   S21     VC-p0      119 ns   1000 ns, then every 500000 ns (4 per cycle)
#   S22     EDU-p0     11840 ns  1000 ns, then every 500000 ns (4 per cycle)
#   S23     EPS-p1     11840 ns  28162 ns, then every 1000000 ns (2 per cycle)
#   S24     IBC-p0     11840 ns  33162 ns, then every 1000000 ns (2 per cycle)
#   S25     IBC-p0     6720 ns  23162 ns, then every 1000000 ns (2 per cycle)
#   S26     EPS-p1     6720 ns  6327 ns, then every 1000000 ns (2 per cycle)
#   S27     BMS-p0     22080 ns  15317 ns, then every 1000000 ns (2 per cycle)
#   S28     VC-p0      119 ns   1783 ns, then every 1000000 ns (2 per cycle)
#   S29     BMS-p0     6720 ns  37397 ns
#   S30     BMS-p0     6720 ns  6444 ns
#   S31     OBC-p0     11840 ns  46354 ns
#   S32     VC-p0      119 ns   6783 ns
#   S33     ADAS-p1    221 ns   6426 ns
#   S34     ADAS-p1    221 ns   6647 ns
#   S35     VC-p0      68 ns    6494 ns
#   S36     DOOR-L-p0  6720 ns  56679 ns
#   S37     DOOR-R-p1  6720 ns  61679 ns
#   S38     VC-p0      68 ns    1006851 ns
#   S39     VC-p0      68 ns    1006783 ns
#   S40     CAM-RV-p0  12160 ns  24512 ns, then every 250000 ns (8 per cycle)
#   S41     CAM-SL-p0  12160 ns  5192 ns, then every 1000000 ns (2 per cycle)
#   S42     ADAS-p1    816 ns   1426 ns
#   S43     VC-p0      426 ns   9976 ns
#   S44     IVI-p0     8160 ns  7240 ns
#   S45     CKP-p0     1184 ns  53050 ns, then every 1000000 ns (2 per cycle)
#   S46     CKP-p0     2208 ns  76626 ns
#   S47     TCU-p0     8160 ns  65674 ns, then every 1000000 ns (2 per cycle)
#   S48     TCU-p0     4256 ns  73834 ns
#   S49     VC-p0      426 ns   1902 ns
#   S50     TCU-p0     12160 ns  44554 ns, then every 1000000 ns (2 per cycle)
# On a Linux talker, set the socket priority (SO_PRIORITY) of each stream and map it to the PCP with
#   ip link set dev <vlan-interface> type vlan egress-qos-map <priority>:<pcp>

# ADAS → SW-C  ·  cycle 2000000 ns  ·  19 entries
tc qdisc replace dev ADAS-p1 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 1000 \
  sched-entry S 0x80 1242 \
  sched-entry S 0x7f 2134 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 1258 \
  sched-entry S 0x7f 492898 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 426 \
  sched-entry S 0x7f 498340 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 426 \
  sched-entry S 0x7f 2950 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 816 \
  sched-entry S 0x7f 493340 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 426 \
  sched-entry S 0x7f 498340 \
  sched-entry S 0x00 234 \
  flags 0x2

# BMS → ZC-RL  ·  cycle 2000000 ns  ·  9 entries
tc qdisc replace dev BMS-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 6444 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x00 2153 \
  sched-entry S 0x80 28800 \
  sched-entry S 0x7f 847840 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 22080 \
  sched-entry S 0x7f 845687 \
  sched-entry S 0x00 116916 \
  flags 0x2

# CAM-FT → ZC-FR  ·  cycle 2000000 ns  ·  49 entries
# WARNING: 49 entries, but the tc tool takes at most 30 in one command. It ends with an error, and this port gets no gate list.
tc qdisc replace dev CAM-FT-p1 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 6000 \
  sched-entry S 0x80 12160 \
  sched-entry S 0x7f 100504 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 12160 \
  sched-entry S 0x7f 100504 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 12160 \
  sched-entry S 0x7f 100504 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 12160 \
  sched-entry S 0x7f 100504 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 12160 \
  sched-entry S 0x7f 100504 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 12160 \
  sched-entry S 0x7f 100504 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 12160 \
  sched-entry S 0x7f 100504 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 12160 \
  sched-entry S 0x7f 100504 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 12160 \
  sched-entry S 0x7f 100504 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 12160 \
  sched-entry S 0x7f 100504 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 12160 \
  sched-entry S 0x7f 100504 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 12160 \
  sched-entry S 0x7f 100504 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 12160 \
  sched-entry S 0x7f 100504 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 12160 \
  sched-entry S 0x7f 100504 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 12160 \
  sched-entry S 0x7f 100504 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 12160 \
  sched-entry S 0x7f 100504 \
  sched-entry S 0x00 6336 \
  flags 0x2

# CAM-FW → ZC-FL  ·  cycle 2000000 ns  ·  49 entries
# WARNING: 49 entries, but the tc tool takes at most 30 in one command. It ends with an error, and this port gets no gate list.
tc qdisc replace dev CAM-FW-p1 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 1000 \
  sched-entry S 0x80 12160 \
  sched-entry S 0x7f 88344 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 24320 \
  sched-entry S 0x7f 100504 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 12160 \
  sched-entry S 0x7f 100504 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 12160 \
  sched-entry S 0x7f 100504 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 12160 \
  sched-entry S 0x7f 100504 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 12160 \
  sched-entry S 0x7f 100504 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 12160 \
  sched-entry S 0x7f 100504 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 12160 \
  sched-entry S 0x7f 100504 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 12160 \
  sched-entry S 0x7f 88344 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 24320 \
  sched-entry S 0x7f 100504 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 12160 \
  sched-entry S 0x7f 100504 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 12160 \
  sched-entry S 0x7f 100504 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 12160 \
  sched-entry S 0x7f 100504 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 12160 \
  sched-entry S 0x7f 100504 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 12160 \
  sched-entry S 0x7f 100504 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 12160 \
  sched-entry S 0x7f 100504 \
  sched-entry S 0x00 11336 \
  flags 0x2

# CAM-RV → ZC-RR  ·  cycle 2000000 ns  ·  25 entries
tc qdisc replace dev CAM-RV-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 16 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 24320 \
  sched-entry S 0x7f 213344 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 24320 \
  sched-entry S 0x7f 213344 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 24320 \
  sched-entry S 0x7f 213344 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 24320 \
  sched-entry S 0x7f 213344 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 24320 \
  sched-entry S 0x7f 213344 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 24320 \
  sched-entry S 0x7f 213344 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 24320 \
  sched-entry S 0x7f 213344 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 24320 \
  sched-entry S 0x7f 213328 \
  flags 0x2

# CAM-SL → ZC-RL  ·  cycle 2000000 ns  ·  25 entries
tc qdisc replace dev CAM-SL-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 5192 \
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
  sched-entry S 0x7f 213344 \
  sched-entry S 0x00 7144 \
  flags 0x2

# CKP → SW-C  ·  cycle 2000000 ns  ·  10 entries
tc qdisc replace dev CKP-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 40714 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x7f 10056 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 961880 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x7f 945766 \
  flags 0x2

# DOOR-L → ZC-RL  ·  cycle 2000000 ns  ·  4 entries
tc qdisc replace dev DOOR-L-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 56679 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x7f 1869920 \
  sched-entry S 0x00 66681 \
  flags 0x2

# DOOR-R → ZC-RR  ·  cycle 2000000 ns  ·  4 entries
tc qdisc replace dev DOOR-R-p1 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 61679 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x7f 1869920 \
  sched-entry S 0x00 61681 \
  flags 0x2

# EDU → ZC-RR  ·  cycle 2000000 ns  ·  13 entries
tc qdisc replace dev EDU-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 1000 \
  sched-entry S 0x80 11840 \
  sched-entry S 0x7f 364800 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 11840 \
  sched-entry S 0x7f 364800 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 11840 \
  sched-entry S 0x7f 364800 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 11840 \
  sched-entry S 0x7f 364800 \
  sched-entry S 0x00 122360 \
  flags 0x2

# EPS → ZC-FL  ·  cycle 2000000 ns  ·  11 entries
tc qdisc replace dev EPS-p1 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 6327 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x00 3275 \
  sched-entry S 0x80 23680 \
  sched-entry S 0x7f 842965 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x00 3275 \
  sched-entry S 0x80 23680 \
  sched-entry S 0x7f 842965 \
  sched-entry S 0x00 117033 \
  flags 0x2

# IBC → ZC-FR  ·  cycle 2000000 ns  ·  11 entries
tc qdisc replace dev IBC-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 11322 \
  sched-entry S 0x80 18560 \
  sched-entry S 0x00 3280 \
  sched-entry S 0x80 11840 \
  sched-entry S 0x7f 842960 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 18560 \
  sched-entry S 0x00 3280 \
  sched-entry S 0x80 11840 \
  sched-entry S 0x7f 842960 \
  sched-entry S 0x00 112038 \
  flags 0x2

# IVI → SW-C  ·  cycle 2000000 ns  ·  4 entries
tc qdisc replace dev IVI-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 7240 \
  sched-entry S 0x80 8160 \
  sched-entry S 0x7f 1979504 \
  sched-entry S 0x00 5096 \
  flags 0x2

# LID-F → ZC-FL  ·  cycle 2000000 ns  ·  49 entries
# WARNING: 49 entries, but the tc tool takes at most 30 in one command. It ends with an error, and this port gets no gate list.
tc qdisc replace dev LID-F-p1 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 11000 \
  sched-entry S 0x80 12160 \
  sched-entry S 0x7f 100504 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 12160 \
  sched-entry S 0x7f 100504 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 12160 \
  sched-entry S 0x7f 100504 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 12160 \
  sched-entry S 0x7f 100504 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 12160 \
  sched-entry S 0x7f 100504 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 12160 \
  sched-entry S 0x7f 100504 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 12160 \
  sched-entry S 0x7f 100504 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 12160 \
  sched-entry S 0x7f 100504 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 12160 \
  sched-entry S 0x7f 100504 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 12160 \
  sched-entry S 0x7f 100504 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 12160 \
  sched-entry S 0x7f 100504 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 12160 \
  sched-entry S 0x7f 100504 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 12160 \
  sched-entry S 0x7f 100504 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 12160 \
  sched-entry S 0x7f 100504 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 12160 \
  sched-entry S 0x7f 100504 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 12160 \
  sched-entry S 0x7f 100504 \
  sched-entry S 0x00 1336 \
  flags 0x2

# OBC → ZC-RL  ·  cycle 2000000 ns  ·  4 entries
tc qdisc replace dev OBC-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 46354 \
  sched-entry S 0x80 11840 \
  sched-entry S 0x7f 1864800 \
  sched-entry S 0x00 77006 \
  flags 0x2

# RAD-F → ZC-FR  ·  cycle 2000000 ns  ·  13 entries
tc qdisc replace dev RAD-F-p1 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 29504 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 8160 \
  sched-entry S 0x7f 479504 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 16320 \
  sched-entry S 0x7f 471344 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 8160 \
  sched-entry S 0x7f 479504 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 16320 \
  sched-entry S 0x7f 441840 \
  flags 0x2

# RAD-FL → ZC-FL  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev RAD-FL-p1 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 1547 \
  sched-entry S 0x80 6560 \
  sched-entry S 0x7f 981104 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 6560 \
  sched-entry S 0x7f 981104 \
  sched-entry S 0x00 10789 \
  flags 0x2

# RAD-FR → ZC-FR  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev RAD-FR-p1 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 46264 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 6560 \
  sched-entry S 0x7f 981104 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 6560 \
  sched-entry S 0x7f 934840 \
  flags 0x2

# RAD-RL → ZC-RL  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev RAD-RL-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 34296 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 6560 \
  sched-entry S 0x7f 981104 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 6560 \
  sched-entry S 0x7f 946808 \
  flags 0x2

# RAD-RR → ZC-RR  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev RAD-RR-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 39296 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 6560 \
  sched-entry S 0x7f 981104 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 6560 \
  sched-entry S 0x7f 941808 \
  flags 0x2

# SW-C → ADAS  ·  cycle 2000000 ns  ·  268 entries
# WARNING: 268 entries, but the tc tool takes at most 30 in one command. It ends with an error, and this port gets no gate list.
tc qdisc replace dev SW-C-p7 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 3552 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 426 \
  sched-entry S 0x7f 3340 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 221 \
  sched-entry S 0x7f 3545 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 656 \
  sched-entry S 0x7f 3723 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 1216 \
  sched-entry S 0x7f 2550 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 1216 \
  sched-entry S 0x7f 2550 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 1216 \
  sched-entry S 0x7f 2550 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 1216 \
  sched-entry S 0x7f 2550 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 1216 \
  sched-entry S 0x7f 3293 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 119 \
  sched-entry S 0x7f 3647 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 119 \
  sched-entry S 0x7f 4344 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 816 \
  sched-entry S 0x7f 2950 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 656 \
  sched-entry S 0x7f 3110 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 656 \
  sched-entry S 0x7f 3110 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 656 \
  sched-entry S 0x7f 3110 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 816 \
  sched-entry S 0x7f 2950 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 221 \
  sched-entry S 0x7f 62105 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 1216 \
  sched-entry S 0x7f 2550 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 1216 \
  sched-entry S 0x7f 2550 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 1216 \
  sched-entry S 0x7f 112550 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 1216 \
  sched-entry S 0x7f 2550 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 1216 \
  sched-entry S 0x7f 2550 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 1216 \
  sched-entry S 0x7f 2550 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 1216 \
  sched-entry S 0x7f 2550 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 1216 \
  sched-entry S 0x7f 102550 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 1216 \
  sched-entry S 0x7f 2550 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 1216 \
  sched-entry S 0x7f 2550 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 1216 \
  sched-entry S 0x7f 96937 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 426 \
  sched-entry S 0x7f 13953 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 1216 \
  sched-entry S 0x7f 2550 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 1216 \
  sched-entry S 0x7f 2550 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 1216 \
  sched-entry S 0x7f 2550 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 1216 \
  sched-entry S 0x7f 2550 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 1216 \
  sched-entry S 0x7f 13990 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 816 \
  sched-entry S 0x7f 86510 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 1216 \
  sched-entry S 0x7f 2550 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 1216 \
  sched-entry S 0x7f 2550 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 1216 \
  sched-entry S 0x7f 112550 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 1216 \
  sched-entry S 0x7f 2550 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 1216 \
  sched-entry S 0x7f 2550 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 1216 \
  sched-entry S 0x7f 2550 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 1216 \
  sched-entry S 0x7f 2550 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 1216 \
  sched-entry S 0x7f 102550 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 1216 \
  sched-entry S 0x7f 2550 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 1216 \
  sched-entry S 0x7f 2550 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 1216 \
  sched-entry S 0x7f 96937 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 426 \
  sched-entry S 0x7f 3340 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 221 \
  sched-entry S 0x7f 3545 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 656 \
  sched-entry S 0x7f 3723 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 1216 \
  sched-entry S 0x7f 2550 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 1216 \
  sched-entry S 0x7f 2550 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 1216 \
  sched-entry S 0x7f 2550 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 1216 \
  sched-entry S 0x7f 2550 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 1216 \
  sched-entry S 0x7f 3293 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 119 \
  sched-entry S 0x7f 3647 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 119 \
  sched-entry S 0x7f 4344 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 816 \
  sched-entry S 0x7f 2950 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 656 \
  sched-entry S 0x7f 3110 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 656 \
  sched-entry S 0x7f 3110 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 656 \
  sched-entry S 0x7f 3110 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 816 \
  sched-entry S 0x7f 66510 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 1216 \
  sched-entry S 0x7f 2550 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 1216 \
  sched-entry S 0x7f 2550 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 1216 \
  sched-entry S 0x7f 112550 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 1216 \
  sched-entry S 0x7f 2550 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 1216 \
  sched-entry S 0x7f 2550 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 1216 \
  sched-entry S 0x7f 2550 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 1216 \
  sched-entry S 0x7f 2550 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 1216 \
  sched-entry S 0x7f 102550 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 1216 \
  sched-entry S 0x7f 2550 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 1216 \
  sched-entry S 0x7f 2550 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 1216 \
  sched-entry S 0x7f 96937 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 426 \
  sched-entry S 0x7f 13953 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 1216 \
  sched-entry S 0x7f 2550 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 1216 \
  sched-entry S 0x7f 2550 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 1216 \
  sched-entry S 0x7f 2550 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 1216 \
  sched-entry S 0x7f 2550 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 1216 \
  sched-entry S 0x7f 13990 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 816 \
  sched-entry S 0x7f 86510 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 1216 \
  sched-entry S 0x7f 2550 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 1216 \
  sched-entry S 0x7f 2550 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 1216 \
  sched-entry S 0x7f 112550 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 1216 \
  sched-entry S 0x7f 2550 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 1216 \
  sched-entry S 0x7f 2550 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 1216 \
  sched-entry S 0x7f 2550 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 1216 \
  sched-entry S 0x7f 2550 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 1216 \
  sched-entry S 0x7f 102550 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 1216 \
  sched-entry S 0x7f 2550 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 1216 \
  sched-entry S 0x7f 2550 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 1216 \
  sched-entry S 0x7f 93385 \
  flags 0x2

# SW-C → CKP  ·  cycle 2000000 ns  ·  6 entries
tc qdisc replace dev SW-C-p9 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 5245 \
  sched-entry S 0x80 12416 \
  sched-entry S 0x00 744 \
  sched-entry S 0x80 8160 \
  sched-entry S 0x7f 1966344 \
  sched-entry S 0x00 7091 \
  flags 0x2

# SW-C → IVI  ·  cycle 2000000 ns  ·  29 entries
tc qdisc replace dev SW-C-p2 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 15903 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 12160 \
  sched-entry S 0x00 7160 \
  sched-entry S 0x80 24320 \
  sched-entry S 0x7f 213344 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 12160 \
  sched-entry S 0x7f 225504 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 12160 \
  sched-entry S 0x7f 225504 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 12160 \
  sched-entry S 0x7f 206184 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 12160 \
  sched-entry S 0x00 7160 \
  sched-entry S 0x80 24320 \
  sched-entry S 0x7f 213344 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 12160 \
  sched-entry S 0x7f 225504 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 12160 \
  sched-entry S 0x7f 225504 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 12160 \
  sched-entry S 0x7f 190281 \
  flags 0x2

# SW-C → TCU  ·  cycle 2000000 ns  ·  4 entries
tc qdisc replace dev SW-C-p3 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 5331 \
  sched-entry S 0x80 4256 \
  sched-entry S 0x7f 1983408 \
  sched-entry S 0x00 7005 \
  flags 0x2

# SW-C → VC  ·  cycle 2000000 ns  ·  79 entries
# WARNING: 79 entries, but the tc tool takes at most 30 in one command. It ends with an error, and this port gets no gate list.
tc qdisc replace dev SW-C-p5 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 3195 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 426 \
  sched-entry S 0x7f 3340 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 816 \
  sched-entry S 0x7f 7856 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 119 \
  sched-entry S 0x7f 8614 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 119 \
  sched-entry S 0x7f 3647 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 119 \
  sched-entry S 0x7f 8647 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 221 \
  sched-entry S 0x7f 11482 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 119 \
  sched-entry S 0x7f 6097 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 119 \
  sched-entry S 0x7f 3647 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 68 \
  sched-entry S 0x7f 3698 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 68 \
  sched-entry S 0x7f 5104 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 426 \
  sched-entry S 0x7f 50484 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 1216 \
  sched-entry S 0x7f 368740 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 426 \
  sched-entry S 0x7f 13246 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 119 \
  sched-entry S 0x7f 44311 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 816 \
  sched-entry S 0x7f 437380 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 426 \
  sched-entry S 0x7f 3340 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 816 \
  sched-entry S 0x7f 7856 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 119 \
  sched-entry S 0x7f 8614 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 119 \
  sched-entry S 0x7f 3647 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 119 \
  sched-entry S 0x7f 8647 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 221 \
  sched-entry S 0x7f 11482 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 119 \
  sched-entry S 0x7f 74647 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 1216 \
  sched-entry S 0x7f 368740 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 426 \
  sched-entry S 0x7f 13246 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 119 \
  sched-entry S 0x7f 44311 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 816 \
  sched-entry S 0x7f 434185 \
  flags 0x2

# SW-C → ZC-FL  ·  cycle 2000000 ns  ·  10 entries
tc qdisc replace dev SW-C-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 3007 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 119 \
  sched-entry S 0x7f 4056 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 221 \
  sched-entry S 0x7f 993136 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 119 \
  sched-entry S 0x7f 995640 \
  flags 0x2

# SW-C → ZC-FR  ·  cycle 2000000 ns  ·  10 entries
tc qdisc replace dev SW-C-p1 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 3126 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 119 \
  sched-entry S 0x7f 4158 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 221 \
  sched-entry S 0x7f 993034 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 119 \
  sched-entry S 0x7f 995521 \
  flags 0x2

# SW-C → ZC-RL  ·  cycle 2000000 ns  ·  11 entries
tc qdisc replace dev SW-C-p6 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 4905 \
  sched-entry S 0x80 474 \
  sched-entry S 0x00 4526 \
  sched-entry S 0x80 474 \
  sched-entry S 0x7f 989591 \
  sched-entry S 0x00 4935 \
  sched-entry S 0x80 474 \
  sched-entry S 0x00 4543 \
  sched-entry S 0x80 269 \
  sched-entry S 0x7f 989779 \
  sched-entry S 0x00 30 \
  flags 0x2

# SW-C → ZC-RR  ·  cycle 2000000 ns  ·  19 entries
tc qdisc replace dev SW-C-p10 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 4122 \
  sched-entry S 0x80 474 \
  sched-entry S 0x7f 34 \
  sched-entry S 0x00 4935 \
  sched-entry S 0x80 269 \
  sched-entry S 0x7f 489353 \
  sched-entry S 0x00 4935 \
  sched-entry S 0x80 474 \
  sched-entry S 0x7f 494591 \
  sched-entry S 0x00 4935 \
  sched-entry S 0x80 474 \
  sched-entry S 0x7f 323 \
  sched-entry S 0x00 4935 \
  sched-entry S 0x80 269 \
  sched-entry S 0x7f 489064 \
  sched-entry S 0x00 4935 \
  sched-entry S 0x80 474 \
  sched-entry S 0x7f 494591 \
  sched-entry S 0x00 813 \
  flags 0x2

# TCU → SW-C  ·  cycle 2000000 ns  ·  11 entries
tc qdisc replace dev TCU-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 32218 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 12160 \
  sched-entry S 0x00 8960 \
  sched-entry S 0x80 12416 \
  sched-entry S 0x7f 954128 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 12160 \
  sched-entry S 0x00 8960 \
  sched-entry S 0x80 8160 \
  sched-entry S 0x7f 926166 \
  flags 0x2

# VC → SW-C  ·  cycle 2000000 ns  ·  26 entries
tc qdisc replace dev VC-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 1000 \
  sched-entry S 0x80 1328 \
  sched-entry S 0x7f 2932 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 408 \
  sched-entry S 0x7f 1840 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 426 \
  sched-entry S 0x7f 489364 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 119 \
  sched-entry S 0x00 238 \
  sched-entry S 0x80 426 \
  sched-entry S 0x7f 497983 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 902 \
  sched-entry S 0x7f 3426 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 357 \
  sched-entry S 0x7f 492847 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 119 \
  sched-entry S 0x00 238 \
  sched-entry S 0x80 426 \
  sched-entry S 0x7f 497983 \
  sched-entry S 0x00 234 \
  flags 0x2

# ZC-FL → EPS  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev ZC-FL-p2 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 7373 \
  sched-entry S 0x80 11840 \
  sched-entry S 0x7f 864800 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 11840 \
  sched-entry S 0x7f 864800 \
  sched-entry S 0x00 115987 \
  flags 0x2

# ZC-FL → HL-L  ·  cycle 2000000 ns  ·  4 entries
tc qdisc replace dev ZC-FL-p6 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 12884 \
  sched-entry S 0x80 22080 \
  sched-entry S 0x7f 1854560 \
  sched-entry S 0x00 110476 \
  flags 0x2

# ZC-FL → SW-C  ·  cycle 2000000 ns  ·  121 entries
# WARNING: 121 entries, but the tc tool takes at most 30 in one command. It ends with an error, and this port gets no gate list.
tc qdisc replace dev ZC-FL-p9 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 9883 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 656 \
  sched-entry S 0x7f 3163 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 1216 \
  sched-entry S 0x7f 7550 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 1216 \
  sched-entry S 0x7f 2550 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 119 \
  sched-entry S 0x7f 10487 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 119 \
  sched-entry S 0x7f 84647 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 1216 \
  sched-entry S 0x7f 9710 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 1216 \
  sched-entry S 0x7f 7550 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 1216 \
  sched-entry S 0x7f 112550 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 1216 \
  sched-entry S 0x7f 7550 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 1216 \
  sched-entry S 0x7f 112550 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 1216 \
  sched-entry S 0x7f 7550 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 1216 \
  sched-entry S 0x7f 112550 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 1216 \
  sched-entry S 0x7f 7550 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 1216 \
  sched-entry S 0x7f 112550 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 1216 \
  sched-entry S 0x7f 7550 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 1216 \
  sched-entry S 0x7f 112550 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 1216 \
  sched-entry S 0x7f 7550 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 1216 \
  sched-entry S 0x7f 112550 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 1216 \
  sched-entry S 0x7f 7550 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 1216 \
  sched-entry S 0x7f 107497 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 656 \
  sched-entry S 0x7f 3163 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 1216 \
  sched-entry S 0x7f 7550 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 1216 \
  sched-entry S 0x7f 2550 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 119 \
  sched-entry S 0x7f 10487 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 119 \
  sched-entry S 0x7f 84647 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 1216 \
  sched-entry S 0x7f 9710 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 1216 \
  sched-entry S 0x7f 7550 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 1216 \
  sched-entry S 0x7f 112550 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 1216 \
  sched-entry S 0x7f 7550 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 1216 \
  sched-entry S 0x7f 112550 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 1216 \
  sched-entry S 0x7f 7550 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 1216 \
  sched-entry S 0x7f 112550 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 1216 \
  sched-entry S 0x7f 7550 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 1216 \
  sched-entry S 0x7f 112550 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 1216 \
  sched-entry S 0x7f 7550 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 1216 \
  sched-entry S 0x7f 112550 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 1216 \
  sched-entry S 0x7f 7550 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 1216 \
  sched-entry S 0x7f 112550 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 1216 \
  sched-entry S 0x7f 7550 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 1216 \
  sched-entry S 0x7f 97614 \
  flags 0x2

# ZC-FL → ZC-FR  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev ZC-FL-p5 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 11120 \
  sched-entry S 0x00 4935 \
  sched-entry S 0x80 269 \
  sched-entry S 0x7f 994796 \
  sched-entry S 0x00 4935 \
  sched-entry S 0x80 269 \
  sched-entry S 0x7f 983676 \
  flags 0x2

# ZC-FR → HL-R  ·  cycle 2000000 ns  ·  4 entries
tc qdisc replace dev ZC-FR-p9 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 13105 \
  sched-entry S 0x80 22080 \
  sched-entry S 0x7f 1854560 \
  sched-entry S 0x00 110255 \
  flags 0x2

# ZC-FR → IBC  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev ZC-FR-p5 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 7492 \
  sched-entry S 0x80 18560 \
  sched-entry S 0x7f 858080 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 18560 \
  sched-entry S 0x7f 858080 \
  sched-entry S 0x00 115868 \
  flags 0x2

# ZC-FR → SW-C  ·  cycle 2000000 ns  ·  85 entries
# WARNING: 85 entries, but the tc tool takes at most 30 in one command. It ends with an error, and this port gets no gate list.
tc qdisc replace dev ZC-FR-p2 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 19936 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 1216 \
  sched-entry S 0x7f 2550 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 119 \
  sched-entry S 0x7f 20487 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 119 \
  sched-entry S 0x7f 3647 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 816 \
  sched-entry S 0x7f 13110 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 656 \
  sched-entry S 0x7f 76110 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 1216 \
  sched-entry S 0x7f 122550 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 1216 \
  sched-entry S 0x7f 122550 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 1216 \
  sched-entry S 0x7f 122550 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 1216 \
  sched-entry S 0x7f 29390 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 816 \
  sched-entry S 0x7f 6110 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 816 \
  sched-entry S 0x7f 82950 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 1216 \
  sched-entry S 0x7f 122550 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 1216 \
  sched-entry S 0x7f 122550 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 1216 \
  sched-entry S 0x7f 122550 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 1216 \
  sched-entry S 0x7f 2550 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 119 \
  sched-entry S 0x7f 20487 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 119 \
  sched-entry S 0x7f 3647 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 816 \
  sched-entry S 0x7f 13110 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 656 \
  sched-entry S 0x7f 76110 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 1216 \
  sched-entry S 0x7f 122550 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 1216 \
  sched-entry S 0x7f 122550 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 1216 \
  sched-entry S 0x7f 122550 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 1216 \
  sched-entry S 0x7f 29390 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 816 \
  sched-entry S 0x7f 6110 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 816 \
  sched-entry S 0x7f 82950 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 1216 \
  sched-entry S 0x7f 122550 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 1216 \
  sched-entry S 0x7f 122550 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 1216 \
  sched-entry S 0x7f 102614 \
  flags 0x2

# ZC-FR → ZC-RR  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev ZC-FR-p6 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 27955 \
  sched-entry S 0x00 4935 \
  sched-entry S 0x80 269 \
  sched-entry S 0x7f 994796 \
  sched-entry S 0x00 4935 \
  sched-entry S 0x80 269 \
  sched-entry S 0x7f 966841 \
  flags 0x2

# ZC-RL → BMS  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev ZC-RL-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 8392 \
  sched-entry S 0x80 11840 \
  sched-entry S 0x7f 864800 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 11840 \
  sched-entry S 0x7f 864800 \
  sched-entry S 0x00 114968 \
  flags 0x2

# ZC-RL → DOOR-L  ·  cycle 2000000 ns  ·  4 entries
tc qdisc replace dev ZC-RL-p4 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 889844 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x7f 980076 \
  flags 0x2

# ZC-RL → OBC  ·  cycle 2000000 ns  ·  6 entries
tc qdisc replace dev ZC-RL-p10 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 13392 \
  sched-entry S 0x80 11840 \
  sched-entry S 0x00 21893 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x7f 1836187 \
  sched-entry S 0x00 109968 \
  flags 0x2

# ZC-RL → SW-C  ·  cycle 2000000 ns  ·  45 entries
# WARNING: 45 entries, but the tc tool takes at most 30 in one command. It ends with an error, and this port gets no gate list.
tc qdisc replace dev ZC-RL-p1 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 15427 \
  sched-entry S 0x00 4935 \
  sched-entry S 0x80 4864 \
  sched-entry S 0x7f 2361 \
  sched-entry S 0x00 4935 \
  sched-entry S 0x80 4864 \
  sched-entry S 0x00 3019 \
  sched-entry S 0x80 884 \
  sched-entry S 0x7f 9978 \
  sched-entry S 0x00 4935 \
  sched-entry S 0x80 2624 \
  sched-entry S 0x00 2376 \
  sched-entry S 0x80 474 \
  sched-entry S 0x00 4731 \
  sched-entry S 0x80 269 \
  sched-entry S 0x7f 210911 \
  sched-entry S 0x00 4935 \
  sched-entry S 0x80 4864 \
  sched-entry S 0x7f 240201 \
  sched-entry S 0x00 4935 \
  sched-entry S 0x80 4864 \
  sched-entry S 0x7f 240201 \
  sched-entry S 0x00 4935 \
  sched-entry S 0x80 4864 \
  sched-entry S 0x7f 228041 \
  sched-entry S 0x00 4935 \
  sched-entry S 0x80 4864 \
  sched-entry S 0x7f 2361 \
  sched-entry S 0x00 4935 \
  sched-entry S 0x80 4864 \
  sched-entry S 0x00 3019 \
  sched-entry S 0x80 884 \
  sched-entry S 0x7f 9978 \
  sched-entry S 0x00 4935 \
  sched-entry S 0x80 2624 \
  sched-entry S 0x7f 218761 \
  sched-entry S 0x00 4935 \
  sched-entry S 0x80 4864 \
  sched-entry S 0x7f 240201 \
  sched-entry S 0x00 4935 \
  sched-entry S 0x80 4864 \
  sched-entry S 0x7f 240201 \
  sched-entry S 0x00 4935 \
  sched-entry S 0x80 4864 \
  sched-entry S 0x7f 212614 \
  flags 0x2

# ZC-RL → ZC-RR  ·  cycle 2000000 ns  ·  4 entries
tc qdisc replace dev ZC-RL-p9 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 11237 \
  sched-entry S 0x00 4935 \
  sched-entry S 0x80 269 \
  sched-entry S 0x7f 1983559 \
  flags 0x2

# ZC-RR → DOOR-R  ·  cycle 2000000 ns  ·  4 entries
tc qdisc replace dev ZC-RR-p1 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 889776 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x7f 980144 \
  flags 0x2

# ZC-RR → EDU  ·  cycle 2000000 ns  ·  17 entries
tc qdisc replace dev ZC-RR-p2 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 7609 \
  sched-entry S 0x80 18560 \
  sched-entry S 0x00 10008 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x7f 341352 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 11840 \
  sched-entry S 0x7f 364800 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 11840 \
  sched-entry S 0x00 16728 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x7f 341352 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 11840 \
  sched-entry S 0x7f 364800 \
  sched-entry S 0x00 115751 \
  flags 0x2

# ZC-RR → SW-C  ·  cycle 2000000 ns  ·  70 entries
# WARNING: 70 entries, but the tc tool takes at most 30 in one command. It ends with an error, and this port gets no gate list.
tc qdisc replace dev ZC-RR-p7 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 10913 \
  sched-entry S 0x00 4935 \
  sched-entry S 0x80 474 \
  sched-entry S 0x7f 6265 \
  sched-entry S 0x00 4935 \
  sched-entry S 0x80 4864 \
  sched-entry S 0x7f 2361 \
  sched-entry S 0x00 4935 \
  sched-entry S 0x80 4864 \
  sched-entry S 0x7f 11721 \
  sched-entry S 0x00 4935 \
  sched-entry S 0x80 2624 \
  sched-entry S 0x7f 2646 \
  sched-entry S 0x00 4935 \
  sched-entry S 0x80 269 \
  sched-entry S 0x7f 200911 \
  sched-entry S 0x00 4935 \
  sched-entry S 0x80 4864 \
  sched-entry S 0x7f 2361 \
  sched-entry S 0x00 4935 \
  sched-entry S 0x80 4864 \
  sched-entry S 0x7f 216367 \
  sched-entry S 0x00 4935 \
  sched-entry S 0x80 474 \
  sched-entry S 0x7f 6265 \
  sched-entry S 0x00 4935 \
  sched-entry S 0x80 4864 \
  sched-entry S 0x7f 2361 \
  sched-entry S 0x00 4935 \
  sched-entry S 0x80 4864 \
  sched-entry S 0x7f 228041 \
  sched-entry S 0x00 4935 \
  sched-entry S 0x80 4864 \
  sched-entry S 0x7f 2361 \
  sched-entry S 0x00 4935 \
  sched-entry S 0x80 4864 \
  sched-entry S 0x7f 216367 \
  sched-entry S 0x00 4935 \
  sched-entry S 0x80 474 \
  sched-entry S 0x7f 6265 \
  sched-entry S 0x00 4935 \
  sched-entry S 0x80 4864 \
  sched-entry S 0x7f 2361 \
  sched-entry S 0x00 4935 \
  sched-entry S 0x80 4864 \
  sched-entry S 0x7f 11721 \
  sched-entry S 0x00 4935 \
  sched-entry S 0x80 2624 \
  sched-entry S 0x7f 208761 \
  sched-entry S 0x00 4935 \
  sched-entry S 0x80 4864 \
  sched-entry S 0x7f 2361 \
  sched-entry S 0x00 4935 \
  sched-entry S 0x80 4864 \
  sched-entry S 0x7f 216367 \
  sched-entry S 0x00 4935 \
  sched-entry S 0x80 474 \
  sched-entry S 0x7f 6265 \
  sched-entry S 0x00 4935 \
  sched-entry S 0x80 4864 \
  sched-entry S 0x7f 2361 \
  sched-entry S 0x00 4935 \
  sched-entry S 0x80 4864 \
  sched-entry S 0x7f 228041 \
  sched-entry S 0x00 4935 \
  sched-entry S 0x80 4864 \
  sched-entry S 0x7f 2361 \
  sched-entry S 0x00 4935 \
  sched-entry S 0x80 4864 \
  sched-entry S 0x7f 205454 \
  flags 0x2

# ZC-RR → TL  ·  cycle 2000000 ns  ·  4 entries
tc qdisc replace dev ZC-RR-p5 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 12847 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x7f 1869920 \
  sched-entry S 0x00 110513 \
  flags 0x2

# ---- Forwarding: static entries so every stream takes its scheduled route ----
# Needs VLAN filtering on the bridge:  ip link set dev <bridge> type bridge vlan_filtering 1
# Static entries take precedence over learned addresses.
# The network has loops. Take the stream VLANs out of spanning-tree control (e.g. map them to the traffic-engineering tree, MSTID 4094), otherwise spanning tree may block links these entries need.
# NOTE: Streams use VLAN 1, which is the default untagged VLAN (PVID 1) on many Linux bridges and managed switches: 'bridge vlan add … vid 1' can alter a port's default VLAN or mix scheduled streams with untagged traffic. Consider switching to a dedicated stream VLAN (e.g. 100) before deploying.
# Group addresses (bridge mdb) need Linux 5.11 or newer and multicast snooping on the bridge (mcast_snooping 1, the default).
# Name of the bridge interface on the switches; to use another one:  BRIDGE=<name> sh <this file>
BRIDGE="${BRIDGE:-br0}"

# SW-C
bridge vlan add dev SW-C-p0 vid 1
bridge vlan add dev SW-C-p1 vid 1
bridge vlan add dev SW-C-p2 vid 1
bridge vlan add dev SW-C-p3 vid 1
bridge vlan add dev SW-C-p5 vid 1
bridge vlan add dev SW-C-p6 vid 1
bridge vlan add dev SW-C-p7 vid 1
bridge vlan add dev SW-C-p9 vid 1
bridge vlan add dev SW-C-p10 vid 1
bridge mdb add dev "$BRIDGE" port SW-C-p7 grp 91:E0:F0:00:00:01 permanent vid 1   # S1
bridge mdb add dev "$BRIDGE" port SW-C-p7 grp 91:E0:F0:00:00:02 permanent vid 1   # S2
bridge mdb add dev "$BRIDGE" port SW-C-p7 grp 91:E0:F0:00:00:03 permanent vid 1   # S3
bridge mdb add dev "$BRIDGE" port SW-C-p7 grp 91:E0:F0:00:00:04 permanent vid 1   # S4
bridge mdb add dev "$BRIDGE" port SW-C-p7 grp 91:E0:F0:00:00:05 permanent vid 1   # S5
bridge mdb add dev "$BRIDGE" port SW-C-p7 grp 91:E0:F0:00:00:06 permanent vid 1   # S6
bridge mdb add dev "$BRIDGE" port SW-C-p7 grp 91:E0:F0:00:00:07 permanent vid 1   # S7
bridge mdb add dev "$BRIDGE" port SW-C-p7 grp 91:E0:F0:00:00:08 permanent vid 1   # S8
bridge mdb add dev "$BRIDGE" port SW-C-p7 grp 91:E0:F0:00:00:09 permanent vid 1   # S9
bridge mdb add dev "$BRIDGE" port SW-C-p7 grp 91:E0:F0:00:00:0A permanent vid 1   # S10
bridge mdb add dev "$BRIDGE" port SW-C-p5 grp 91:E0:F0:00:00:0B permanent vid 1   # S11
bridge mdb add dev "$BRIDGE" port SW-C-p5 grp 91:E0:F0:00:00:0C permanent vid 1   # S12
bridge mdb add dev "$BRIDGE" port SW-C-p5 grp 91:E0:F0:00:00:0D permanent vid 1   # S13
bridge mdb add dev "$BRIDGE" port SW-C-p7 grp 91:E0:F0:00:00:0E permanent vid 1   # S14
bridge mdb add dev "$BRIDGE" port SW-C-p5 grp 91:E0:F0:00:00:0F permanent vid 1   # S15
bridge mdb add dev "$BRIDGE" port SW-C-p7 grp 91:E0:F0:00:00:10 permanent vid 1   # S16
bridge mdb add dev "$BRIDGE" port SW-C-p0 grp 91:E0:F0:00:00:11 permanent vid 1   # S17
bridge mdb add dev "$BRIDGE" port SW-C-p5 grp 91:E0:F0:00:00:12 permanent vid 1   # S18
bridge mdb add dev "$BRIDGE" port SW-C-p1 grp 91:E0:F0:00:00:13 permanent vid 1   # S19
bridge mdb add dev "$BRIDGE" port SW-C-p5 grp 91:E0:F0:00:00:14 permanent vid 1   # S20
bridge mdb add dev "$BRIDGE" port SW-C-p10 grp 91:E0:F0:00:00:15 permanent vid 1   # S21
bridge mdb add dev "$BRIDGE" port SW-C-p5 grp 91:E0:F0:00:00:16 permanent vid 1   # S22
bridge mdb add dev "$BRIDGE" port SW-C-p7 grp 91:E0:F0:00:00:17 permanent vid 1   # S23
bridge mdb add dev "$BRIDGE" port SW-C-p7 grp 91:E0:F0:00:00:18 permanent vid 1   # S24
bridge mdb add dev "$BRIDGE" port SW-C-p5 grp 91:E0:F0:00:00:1B permanent vid 1   # S27
bridge mdb add dev "$BRIDGE" port SW-C-p6 grp 91:E0:F0:00:00:1C permanent vid 1   # S28
bridge mdb add dev "$BRIDGE" port SW-C-p5 grp 91:E0:F0:00:00:1F permanent vid 1   # S31
bridge mdb add dev "$BRIDGE" port SW-C-p6 grp 91:E0:F0:00:00:20 permanent vid 1   # S32
bridge mdb add dev "$BRIDGE" port SW-C-p0 grp 91:E0:F0:00:00:21 permanent vid 1   # S33
bridge mdb add dev "$BRIDGE" port SW-C-p1 grp 91:E0:F0:00:00:22 permanent vid 1   # S34
bridge mdb add dev "$BRIDGE" port SW-C-p10 grp 91:E0:F0:00:00:23 permanent vid 1   # S35
bridge mdb add dev "$BRIDGE" port SW-C-p5 grp 91:E0:F0:00:00:24 permanent vid 1   # S36
bridge mdb add dev "$BRIDGE" port SW-C-p5 grp 91:E0:F0:00:00:25 permanent vid 1   # S37
bridge mdb add dev "$BRIDGE" port SW-C-p6 grp 91:E0:F0:00:00:26 permanent vid 1   # S38
bridge mdb add dev "$BRIDGE" port SW-C-p10 grp 91:E0:F0:00:00:27 permanent vid 1   # S39
bridge mdb add dev "$BRIDGE" port SW-C-p2 grp 91:E0:F0:00:00:28 permanent vid 1   # S40
bridge mdb add dev "$BRIDGE" port SW-C-p2 grp 91:E0:F0:00:00:29 permanent vid 1   # S41
bridge mdb add dev "$BRIDGE" port SW-C-p9 grp 91:E0:F0:00:00:2A permanent vid 1   # S42
bridge mdb add dev "$BRIDGE" port SW-C-p9 grp 91:E0:F0:00:00:2B permanent vid 1   # S43
bridge mdb add dev "$BRIDGE" port SW-C-p9 grp 91:E0:F0:00:00:2C permanent vid 1   # S44
bridge mdb add dev "$BRIDGE" port SW-C-p5 grp 91:E0:F0:00:00:2D permanent vid 1   # S45
bridge mdb add dev "$BRIDGE" port SW-C-p7 grp 91:E0:F0:00:00:2E permanent vid 1   # S46
bridge mdb add dev "$BRIDGE" port SW-C-p7 grp 91:E0:F0:00:00:2F permanent vid 1   # S47
bridge mdb add dev "$BRIDGE" port SW-C-p5 grp 91:E0:F0:00:00:30 permanent vid 1   # S48
bridge mdb add dev "$BRIDGE" port SW-C-p3 grp 91:E0:F0:00:00:31 permanent vid 1   # S49
bridge mdb add dev "$BRIDGE" port SW-C-p2 grp 91:E0:F0:00:00:32 permanent vid 1   # S50

# ZC-FL
bridge vlan add dev ZC-FL-p1 vid 1
bridge vlan add dev ZC-FL-p2 vid 1
bridge vlan add dev ZC-FL-p3 vid 1
bridge vlan add dev ZC-FL-p5 vid 1
bridge vlan add dev ZC-FL-p6 vid 1
bridge vlan add dev ZC-FL-p7 vid 1
bridge vlan add dev ZC-FL-p9 vid 1
bridge mdb add dev "$BRIDGE" port ZC-FL-p9 grp 91:E0:F0:00:00:01 permanent vid 1   # S1
bridge mdb add dev "$BRIDGE" port ZC-FL-p9 grp 91:E0:F0:00:00:03 permanent vid 1   # S3
bridge mdb add dev "$BRIDGE" port ZC-FL-p9 grp 91:E0:F0:00:00:07 permanent vid 1   # S7
bridge mdb add dev "$BRIDGE" port ZC-FL-p9 grp 91:E0:F0:00:00:0B permanent vid 1   # S11
bridge mdb add dev "$BRIDGE" port ZC-FL-p2 grp 91:E0:F0:00:00:11 permanent vid 1   # S17
bridge mdb add dev "$BRIDGE" port ZC-FL-p9 grp 91:E0:F0:00:00:12 permanent vid 1   # S18
bridge mdb add dev "$BRIDGE" port ZC-FL-p9 grp 91:E0:F0:00:00:17 permanent vid 1   # S23
bridge mdb add dev "$BRIDGE" port ZC-FL-p5 grp 91:E0:F0:00:00:1A permanent vid 1   # S26
bridge mdb add dev "$BRIDGE" port ZC-FL-p6 grp 91:E0:F0:00:00:21 permanent vid 1   # S33

# ZC-FR
bridge vlan add dev ZC-FR-p1 vid 1
bridge vlan add dev ZC-FR-p2 vid 1
bridge vlan add dev ZC-FR-p3 vid 1
bridge vlan add dev ZC-FR-p5 vid 1
bridge vlan add dev ZC-FR-p6 vid 1
bridge vlan add dev ZC-FR-p7 vid 1
bridge vlan add dev ZC-FR-p9 vid 1
bridge vlan add dev ZC-FR-p11 vid 1
bridge mdb add dev "$BRIDGE" port ZC-FR-p2 grp 91:E0:F0:00:00:02 permanent vid 1   # S2
bridge mdb add dev "$BRIDGE" port ZC-FR-p2 grp 91:E0:F0:00:00:06 permanent vid 1   # S6
bridge mdb add dev "$BRIDGE" port ZC-FR-p2 grp 91:E0:F0:00:00:08 permanent vid 1   # S8
bridge mdb add dev "$BRIDGE" port ZC-FR-p2 grp 91:E0:F0:00:00:0C permanent vid 1   # S12
bridge mdb add dev "$BRIDGE" port ZC-FR-p5 grp 91:E0:F0:00:00:13 permanent vid 1   # S19
bridge mdb add dev "$BRIDGE" port ZC-FR-p2 grp 91:E0:F0:00:00:14 permanent vid 1   # S20
bridge mdb add dev "$BRIDGE" port ZC-FR-p2 grp 91:E0:F0:00:00:18 permanent vid 1   # S24
bridge mdb add dev "$BRIDGE" port ZC-FR-p6 grp 91:E0:F0:00:00:19 permanent vid 1   # S25
bridge mdb add dev "$BRIDGE" port ZC-FR-p5 grp 91:E0:F0:00:00:1A permanent vid 1   # S26
bridge mdb add dev "$BRIDGE" port ZC-FR-p9 grp 91:E0:F0:00:00:22 permanent vid 1   # S34

# ZC-RL
bridge vlan add dev ZC-RL-p0 vid 1
bridge vlan add dev ZC-RL-p1 vid 1
bridge vlan add dev ZC-RL-p4 vid 1
bridge vlan add dev ZC-RL-p6 vid 1
bridge vlan add dev ZC-RL-p9 vid 1
bridge vlan add dev ZC-RL-p10 vid 1
bridge vlan add dev ZC-RL-p11 vid 1
bridge mdb add dev "$BRIDGE" port ZC-RL-p1 grp 91:E0:F0:00:00:05 permanent vid 1   # S5
bridge mdb add dev "$BRIDGE" port ZC-RL-p1 grp 91:E0:F0:00:00:09 permanent vid 1   # S9
bridge mdb add dev "$BRIDGE" port ZC-RL-p1 grp 91:E0:F0:00:00:1B permanent vid 1   # S27
bridge mdb add dev "$BRIDGE" port ZC-RL-p0 grp 91:E0:F0:00:00:1C permanent vid 1   # S28
bridge mdb add dev "$BRIDGE" port ZC-RL-p10 grp 91:E0:F0:00:00:1D permanent vid 1   # S29
bridge mdb add dev "$BRIDGE" port ZC-RL-p9 grp 91:E0:F0:00:00:1E permanent vid 1   # S30
bridge mdb add dev "$BRIDGE" port ZC-RL-p1 grp 91:E0:F0:00:00:1F permanent vid 1   # S31
bridge mdb add dev "$BRIDGE" port ZC-RL-p10 grp 91:E0:F0:00:00:20 permanent vid 1   # S32
bridge mdb add dev "$BRIDGE" port ZC-RL-p1 grp 91:E0:F0:00:00:24 permanent vid 1   # S36
bridge mdb add dev "$BRIDGE" port ZC-RL-p4 grp 91:E0:F0:00:00:26 permanent vid 1   # S38
bridge mdb add dev "$BRIDGE" port ZC-RL-p1 grp 91:E0:F0:00:00:29 permanent vid 1   # S41

# ZC-RR
bridge vlan add dev ZC-RR-p1 vid 1
bridge vlan add dev ZC-RR-p2 vid 1
bridge vlan add dev ZC-RR-p4 vid 1
bridge vlan add dev ZC-RR-p5 vid 1
bridge vlan add dev ZC-RR-p6 vid 1
bridge vlan add dev ZC-RR-p7 vid 1
bridge vlan add dev ZC-RR-p9 vid 1
bridge vlan add dev ZC-RR-p11 vid 1
bridge mdb add dev "$BRIDGE" port ZC-RR-p7 grp 91:E0:F0:00:00:04 permanent vid 1   # S4
bridge mdb add dev "$BRIDGE" port ZC-RR-p7 grp 91:E0:F0:00:00:0A permanent vid 1   # S10
bridge mdb add dev "$BRIDGE" port ZC-RR-p2 grp 91:E0:F0:00:00:15 permanent vid 1   # S21
bridge mdb add dev "$BRIDGE" port ZC-RR-p7 grp 91:E0:F0:00:00:16 permanent vid 1   # S22
bridge mdb add dev "$BRIDGE" port ZC-RR-p2 grp 91:E0:F0:00:00:19 permanent vid 1   # S25
bridge mdb add dev "$BRIDGE" port ZC-RR-p2 grp 91:E0:F0:00:00:1E permanent vid 1   # S30
bridge mdb add dev "$BRIDGE" port ZC-RR-p5 grp 91:E0:F0:00:00:23 permanent vid 1   # S35
bridge mdb add dev "$BRIDGE" port ZC-RR-p7 grp 91:E0:F0:00:00:25 permanent vid 1   # S37
bridge mdb add dev "$BRIDGE" port ZC-RR-p1 grp 91:E0:F0:00:00:27 permanent vid 1   # S39
bridge mdb add dev "$BRIDGE" port ZC-RR-p7 grp 91:E0:F0:00:00:28 permanent vid 1   # S40
