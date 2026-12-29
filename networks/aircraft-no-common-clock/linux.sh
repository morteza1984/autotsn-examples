#!/bin/sh
# Aircraft, no common clock: IEEE 802.1Qav credit-based shaping and forwarding entries

# No gate lists and no common clock: every device runs on its own clock, and talkers may send at any time, one message per period.
# Remove gate lists that a device still has from an earlier configuration.

# Destination MAC, VLAN and priority (PCP) each talker must use. The shaping and forwarding entries only work with this tagging:
#   stream  talker  destination MAC    VLAN  PCP  class
#   S1      ADC-1   91:E0:F0:00:00:01  1     7    shaped class A (worst-case bounds)
#   S2      ADC-1   91:E0:F0:00:00:02  1     7    shaped class A (worst-case bounds)
#   S3      FCC-1   91:E0:F0:00:00:03  1     7    shaped class A (worst-case bounds)
#   S4      ACT-AL  91:E0:F0:00:00:04  1     7    shaped class A (worst-case bounds)
#   S5      FCC-1   91:E0:F0:00:00:05  1     7    shaped class A (worst-case bounds)
#   S6      ACT-AR  91:E0:F0:00:00:06  1     7    shaped class A (worst-case bounds)
#   S7      FCC-1   91:E0:F0:00:00:07  1     7    shaped class A (worst-case bounds)
#   S8      ACT-EL  91:E0:F0:00:00:08  1     7    shaped class A (worst-case bounds)
#   S9      FCC-1   91:E0:F0:00:00:09  1     7    shaped class A (worst-case bounds)
#   S10     ACT-RU  91:E0:F0:00:00:0A  1     7    shaped class A (worst-case bounds)
#   S11     FCC-1   91:E0:F0:00:00:0B  1     7    shaped class A (worst-case bounds)
#   S12     FCC-1   91:E0:F0:00:00:0C  1     7    shaped class A (worst-case bounds)
#   S13     EEC-1   91:E0:F0:00:00:0D  1     7    shaped class A (worst-case bounds)
#   S14     EEC-1   91:E0:F0:00:00:0E  1     7    shaped class A (worst-case bounds)
#   S15     FCC-1   91:E0:F0:00:00:0F  1     7    shaped class A (worst-case bounds), 4 frames per message
#   S16     DU-1    91:E0:F0:00:00:10  1     7    shaped class A (worst-case bounds)
#   S17     RDC-1   91:E0:F0:00:00:11  1     7    shaped class A (worst-case bounds)
#   S18     FCC-1   91:E0:F0:00:00:12  1     7    shaped class A (worst-case bounds)
#   S19     RDC-1   91:E0:F0:00:00:13  1     7    shaped class A (worst-case bounds)
#   S20     RDC-3   91:E0:F0:00:00:14  1     7    shaped class A (worst-case bounds)
#   S21     FCC-1   91:E0:F0:00:00:15  1     7    shaped class A (worst-case bounds)
#   S22     RDC-3   91:E0:F0:00:00:16  1     7    shaped class A (worst-case bounds)
#   S23     FCC-1   91:E0:F0:00:00:17  1     7    shaped class A (worst-case bounds)
#   S24     COM-1   91:E0:F0:00:00:18  1     7    shaped class A (worst-case bounds)
#   S25     ADC-2   91:E0:F0:00:00:19  1     7    shaped class A (worst-case bounds)
#   S26     ADC-2   91:E0:F0:00:00:1A  1     7    shaped class A (worst-case bounds)
#   S27     FCC-2   91:E0:F0:00:00:1B  1     7    shaped class A (worst-case bounds)
#   S28     ACT-AL  91:E0:F0:00:00:1C  1     7    shaped class A (worst-case bounds)
#   S29     FCC-2   91:E0:F0:00:00:1D  1     7    shaped class A (worst-case bounds)
#   S30     ACT-AR  91:E0:F0:00:00:1E  1     7    shaped class A (worst-case bounds)
#   S31     FCC-2   91:E0:F0:00:00:1F  1     7    shaped class A (worst-case bounds)
#   S32     ACT-EL  91:E0:F0:00:00:20  1     7    shaped class A (worst-case bounds)
#   S33     FCC-2   91:E0:F0:00:00:21  1     7    shaped class A (worst-case bounds)
#   S34     ACT-RU  91:E0:F0:00:00:22  1     7    shaped class A (worst-case bounds)
#   S35     FCC-2   91:E0:F0:00:00:23  1     7    shaped class A (worst-case bounds)
#   S36     FCC-2   91:E0:F0:00:00:24  1     7    shaped class A (worst-case bounds)
#   S37     EEC-2   91:E0:F0:00:00:25  1     7    shaped class A (worst-case bounds)
#   S38     EEC-2   91:E0:F0:00:00:26  1     7    shaped class A (worst-case bounds)
#   S39     FCC-2   91:E0:F0:00:00:27  1     7    shaped class A (worst-case bounds), 4 frames per message
#   S40     DU-2    91:E0:F0:00:00:28  1     7    shaped class A (worst-case bounds)
#   S41     RDC-2   91:E0:F0:00:00:29  1     7    shaped class A (worst-case bounds)
#   S42     FCC-2   91:E0:F0:00:00:2A  1     7    shaped class A (worst-case bounds)
#   S43     RDC-2   91:E0:F0:00:00:2B  1     7    shaped class A (worst-case bounds)
#   S44     RDC-4   91:E0:F0:00:00:2C  1     7    shaped class A (worst-case bounds)
#   S45     FCC-2   91:E0:F0:00:00:2D  1     7    shaped class A (worst-case bounds)
#   S46     RDC-4   91:E0:F0:00:00:2E  1     7    shaped class A (worst-case bounds)
#   S47     FCC-2   91:E0:F0:00:00:2F  1     7    shaped class A (worst-case bounds)
#   S48     COM-2   91:E0:F0:00:00:30  1     7    shaped class A (worst-case bounds)
#   S49     PL-1    91:E0:F0:00:00:31  1     7    shaped class A (worst-case bounds), 16 frames per message
#   S50     PL-1    91:E0:F0:00:00:32  1     7    shaped class A (worst-case bounds), 16 frames per message
#   S51     PL-1    91:E0:F0:00:00:33  1     7    shaped class A (worst-case bounds), 16 frames per message
#   S52     PL-1    91:E0:F0:00:00:34  1     7    shaped class A (worst-case bounds), 16 frames per message
#   S53     PL-1    91:E0:F0:00:00:35  1     7    shaped class A (worst-case bounds), 12 frames per message
#   S54     SRV-1   91:E0:F0:00:00:36  1     7    shaped class A (worst-case bounds), 12 frames per message
#   S55     SRV-1   91:E0:F0:00:00:37  1     7    shaped class A (worst-case bounds)
#   S56     SRV-1   91:E0:F0:00:00:38  1     7    shaped class A (worst-case bounds), 4 frames per message
# No other traffic may use PCP 7, unless it was declared in the studio's settings.
# On a Linux talker, set the socket priority (SO_PRIORITY) of each stream and map it to the PCP with
#   ip link set dev <vlan-interface> type vlan egress-qos-map <priority>:<pcp>

# Credit-based shaping (IEEE 802.1Qav) for all streams.

# The idle slope is the share of the whole link. No port has a gate list and the devices need no common clock; the worst-case values allow for clocks that run up to 100 ppm too fast or too slow. They have not been confirmed on hardware yet.

# ACT-AL → SW-A2
tc qdisc replace dev ACT-AL-p0 parent root handle 100 stab overhead 24 mqprio num_tc 8 map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 hw 0
tc qdisc replace dev ACT-AL-p0 parent 100:8 cbs idleslope 75000 sendslope -25000 hicredit 1157 locredit -38 offload 1

# ACT-AL → SW-B2
tc qdisc replace dev ACT-AL-p1 parent root handle 100 stab overhead 24 mqprio num_tc 8 map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 hw 0
tc qdisc replace dev ACT-AL-p1 parent 100:8 cbs idleslope 75000 sendslope -25000 hicredit 1157 locredit -38 offload 1

# ACT-AR → SW-A2
tc qdisc replace dev ACT-AR-p0 parent root handle 100 stab overhead 24 mqprio num_tc 8 map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 hw 0
tc qdisc replace dev ACT-AR-p0 parent 100:8 cbs idleslope 75000 sendslope -25000 hicredit 1157 locredit -38 offload 1

# ACT-AR → SW-B2
tc qdisc replace dev ACT-AR-p1 parent root handle 100 stab overhead 24 mqprio num_tc 8 map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 hw 0
tc qdisc replace dev ACT-AR-p1 parent 100:8 cbs idleslope 75000 sendslope -25000 hicredit 1157 locredit -38 offload 1

# ACT-EL → SW-A2
tc qdisc replace dev ACT-EL-p0 parent root handle 100 stab overhead 24 mqprio num_tc 8 map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 hw 0
tc qdisc replace dev ACT-EL-p0 parent 100:8 cbs idleslope 75000 sendslope -25000 hicredit 1157 locredit -38 offload 1

# ACT-EL → SW-B2
tc qdisc replace dev ACT-EL-p1 parent root handle 100 stab overhead 24 mqprio num_tc 8 map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 hw 0
tc qdisc replace dev ACT-EL-p1 parent 100:8 cbs idleslope 75000 sendslope -25000 hicredit 1157 locredit -38 offload 1

# ACT-RU → SW-A2
tc qdisc replace dev ACT-RU-p0 parent root handle 100 stab overhead 24 mqprio num_tc 8 map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 hw 0
tc qdisc replace dev ACT-RU-p0 parent 100:8 cbs idleslope 75000 sendslope -25000 hicredit 1157 locredit -38 offload 1

# ACT-RU → SW-B2
tc qdisc replace dev ACT-RU-p1 parent root handle 100 stab overhead 24 mqprio num_tc 8 map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 hw 0
tc qdisc replace dev ACT-RU-p1 parent 100:8 cbs idleslope 75000 sendslope -25000 hicredit 1157 locredit -38 offload 1

# ADC-1 → SW-A1
tc qdisc replace dev ADC-1-p0 parent root handle 100 stab overhead 24 mqprio num_tc 8 map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 hw 0
tc qdisc replace dev ADC-1-p0 parent 100:8 cbs idleslope 75000 sendslope -25000 hicredit 1157 locredit -70 offload 1

# ADC-2 → SW-B1
tc qdisc replace dev ADC-2-p1 parent root handle 100 stab overhead 24 mqprio num_tc 8 map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 hw 0
tc qdisc replace dev ADC-2-p1 parent 100:8 cbs idleslope 75000 sendslope -25000 hicredit 1157 locredit -70 offload 1

# COM-1 → SW-A1
tc qdisc replace dev COM-1-p1 parent root handle 100 stab overhead 24 mqprio num_tc 8 map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 hw 0
tc qdisc replace dev COM-1-p1 parent 100:8 cbs idleslope 750000 sendslope -250000 hicredit 1157 locredit -134 offload 1

# COM-2 → SW-B1
tc qdisc replace dev COM-2-p0 parent root handle 100 stab overhead 24 mqprio num_tc 8 map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 hw 0
tc qdisc replace dev COM-2-p0 parent 100:8 cbs idleslope 750000 sendslope -250000 hicredit 1157 locredit -134 offload 1

# DU-1 → SW-A1
tc qdisc replace dev DU-1-p0 parent root handle 100 stab overhead 24 mqprio num_tc 8 map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 hw 0
tc qdisc replace dev DU-1-p0 parent 100:8 cbs idleslope 750000 sendslope -250000 hicredit 1157 locredit -38 offload 1

# DU-2 → SW-B1
tc qdisc replace dev DU-2-p1 parent root handle 100 stab overhead 24 mqprio num_tc 8 map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 hw 0
tc qdisc replace dev DU-2-p1 parent 100:8 cbs idleslope 750000 sendslope -250000 hicredit 1157 locredit -38 offload 1

# EEC-1 → SW-A2
tc qdisc replace dev EEC-1-p0 parent root handle 100 stab overhead 24 mqprio num_tc 8 map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 hw 0
tc qdisc replace dev EEC-1-p0 parent 100:8 cbs idleslope 75000 sendslope -25000 hicredit 1157 locredit -134 offload 1

# EEC-2 → SW-B2
tc qdisc replace dev EEC-2-p1 parent root handle 100 stab overhead 24 mqprio num_tc 8 map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 hw 0
tc qdisc replace dev EEC-2-p1 parent 100:8 cbs idleslope 75000 sendslope -25000 hicredit 1157 locredit -134 offload 1

# FCC-1 → SW-A1
tc qdisc replace dev FCC-1-p0 parent root handle 100 stab overhead 24 mqprio num_tc 8 map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 hw 0
tc qdisc replace dev FCC-1-p0 parent 100:8 cbs idleslope 750000 sendslope -250000 hicredit 1157 locredit -356 offload 1

# FCC-2 → SW-B1
tc qdisc replace dev FCC-2-p2 parent root handle 100 stab overhead 24 mqprio num_tc 8 map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 hw 0
tc qdisc replace dev FCC-2-p2 parent 100:8 cbs idleslope 750000 sendslope -250000 hicredit 1157 locredit -356 offload 1

# PL-1 → SW-B2
tc qdisc replace dev PL-1-p0 parent root handle 100 stab overhead 24 mqprio num_tc 8 map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 hw 0
tc qdisc replace dev PL-1-p0 parent 100:8 cbs idleslope 750000 sendslope -250000 hicredit 1157 locredit -381 offload 1

# RDC-1 → SW-A1
tc qdisc replace dev RDC-1-p2 parent root handle 100 stab overhead 24 mqprio num_tc 8 map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 hw 0
tc qdisc replace dev RDC-1-p2 parent 100:8 cbs idleslope 75000 sendslope -25000 hicredit 1157 locredit -134 offload 1

# RDC-2 → SW-B1
tc qdisc replace dev RDC-2-p0 parent root handle 100 stab overhead 24 mqprio num_tc 8 map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 hw 0
tc qdisc replace dev RDC-2-p0 parent 100:8 cbs idleslope 75000 sendslope -25000 hicredit 1157 locredit -134 offload 1

# RDC-3 → SW-A2
tc qdisc replace dev RDC-3-p2 parent root handle 100 stab overhead 24 mqprio num_tc 8 map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 hw 0
tc qdisc replace dev RDC-3-p2 parent 100:8 cbs idleslope 75000 sendslope -25000 hicredit 1157 locredit -134 offload 1

# RDC-4 → SW-B2
tc qdisc replace dev RDC-4-p0 parent root handle 100 stab overhead 24 mqprio num_tc 8 map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 hw 0
tc qdisc replace dev RDC-4-p0 parent 100:8 cbs idleslope 75000 sendslope -25000 hicredit 1157 locredit -134 offload 1

# SRV-1 → SW-B1
tc qdisc replace dev SRV-1-p0 parent root handle 100 stab overhead 24 mqprio num_tc 8 map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 hw 0
tc qdisc replace dev SRV-1-p0 parent 100:8 cbs idleslope 750000 sendslope -250000 hicredit 1157 locredit -381 offload 1

# SW-A1 → COM-1
tc qdisc replace dev SW-A1-p0 parent root handle 100 stab overhead 24 mqprio num_tc 8 map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 hw 0
tc qdisc replace dev SW-A1-p0 parent 100:8 cbs idleslope 750000 sendslope -250000 hicredit 1157 locredit -134 offload 1

# SW-A1 → DU-1
tc qdisc replace dev SW-A1-p9 parent root handle 100 stab overhead 24 mqprio num_tc 8 map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 hw 0
tc qdisc replace dev SW-A1-p9 parent 100:8 cbs idleslope 750000 sendslope -250000 hicredit 1157 locredit -356 offload 1

# SW-A1 → FCC-1
tc qdisc replace dev SW-A1-p3 parent root handle 100 stab overhead 24 mqprio num_tc 8 map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 hw 0
tc qdisc replace dev SW-A1-p3 parent 100:8 cbs idleslope 750000 sendslope -250000 hicredit 1157 locredit -134 offload 1

# SW-A1 → FCC-2
tc qdisc replace dev SW-A1-p7 parent root handle 100 stab overhead 24 mqprio num_tc 8 map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 hw 0
tc qdisc replace dev SW-A1-p7 parent 100:8 cbs idleslope 750000 sendslope -250000 hicredit 1157 locredit -70 offload 1

# SW-A1 → RDC-1
tc qdisc replace dev SW-A1-p4 parent root handle 100 stab overhead 24 mqprio num_tc 8 map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 hw 0
tc qdisc replace dev SW-A1-p4 parent 100:8 cbs idleslope 75000 sendslope -25000 hicredit 1157 locredit -70 offload 1

# SW-A1 → SW-A2
tc qdisc replace dev SW-A1-p1 parent root handle 100 stab overhead 24 mqprio num_tc 8 map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 hw 0
tc qdisc replace dev SW-A1-p1 parent 100:8 cbs idleslope 750000 sendslope -250000 hicredit 1157 locredit -70 offload 1

# SW-A2 → ACT-AL
tc qdisc replace dev SW-A2-p2 parent root handle 100 stab overhead 24 mqprio num_tc 8 map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 hw 0
tc qdisc replace dev SW-A2-p2 parent 100:8 cbs idleslope 75000 sendslope -25000 hicredit 1157 locredit -38 offload 1

# SW-A2 → ACT-AR
tc qdisc replace dev SW-A2-p6 parent root handle 100 stab overhead 24 mqprio num_tc 8 map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 hw 0
tc qdisc replace dev SW-A2-p6 parent 100:8 cbs idleslope 75000 sendslope -25000 hicredit 1157 locredit -38 offload 1

# SW-A2 → ACT-EL
tc qdisc replace dev SW-A2-p5 parent root handle 100 stab overhead 24 mqprio num_tc 8 map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 hw 0
tc qdisc replace dev SW-A2-p5 parent 100:8 cbs idleslope 75000 sendslope -25000 hicredit 1157 locredit -38 offload 1

# SW-A2 → ACT-RU
tc qdisc replace dev SW-A2-p1 parent root handle 100 stab overhead 24 mqprio num_tc 8 map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 hw 0
tc qdisc replace dev SW-A2-p1 parent 100:8 cbs idleslope 75000 sendslope -25000 hicredit 1157 locredit -38 offload 1

# SW-A2 → EEC-1
tc qdisc replace dev SW-A2-p7 parent root handle 100 stab overhead 24 mqprio num_tc 8 map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 hw 0
tc qdisc replace dev SW-A2-p7 parent 100:8 cbs idleslope 75000 sendslope -25000 hicredit 1157 locredit -38 offload 1

# SW-A2 → RDC-3
tc qdisc replace dev SW-A2-p4 parent root handle 100 stab overhead 24 mqprio num_tc 8 map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 hw 0
tc qdisc replace dev SW-A2-p4 parent 100:8 cbs idleslope 75000 sendslope -25000 hicredit 1157 locredit -70 offload 1

# SW-A2 → SW-A1
tc qdisc replace dev SW-A2-p3 parent root handle 100 stab overhead 24 mqprio num_tc 8 map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 hw 0
tc qdisc replace dev SW-A2-p3 parent 100:8 cbs idleslope 750000 sendslope -250000 hicredit 1157 locredit -134 offload 1

# SW-B1 → COM-2
tc qdisc replace dev SW-B1-p2 parent root handle 100 stab overhead 24 mqprio num_tc 8 map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 hw 0
tc qdisc replace dev SW-B1-p2 parent 100:8 cbs idleslope 750000 sendslope -250000 hicredit 1157 locredit -381 offload 1

# SW-B1 → DU-2
tc qdisc replace dev SW-B1-p5 parent root handle 100 stab overhead 24 mqprio num_tc 8 map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 hw 0
tc qdisc replace dev SW-B1-p5 parent 100:8 cbs idleslope 750000 sendslope -250000 hicredit 1157 locredit -356 offload 1

# SW-B1 → FCC-1
tc qdisc replace dev SW-B1-p7 parent root handle 100 stab overhead 24 mqprio num_tc 8 map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 hw 0
tc qdisc replace dev SW-B1-p7 parent 100:8 cbs idleslope 750000 sendslope -250000 hicredit 1157 locredit -70 offload 1

# SW-B1 → FCC-2
tc qdisc replace dev SW-B1-p3 parent root handle 100 stab overhead 24 mqprio num_tc 8 map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 hw 0
tc qdisc replace dev SW-B1-p3 parent 100:8 cbs idleslope 750000 sendslope -250000 hicredit 1157 locredit -134 offload 1

# SW-B1 → RDC-2
tc qdisc replace dev SW-B1-p6 parent root handle 100 stab overhead 24 mqprio num_tc 8 map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 hw 0
tc qdisc replace dev SW-B1-p6 parent 100:8 cbs idleslope 75000 sendslope -25000 hicredit 1157 locredit -70 offload 1

# SW-B1 → SRV-1
tc qdisc replace dev SW-B1-p10 parent root handle 100 stab overhead 24 mqprio num_tc 8 map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 hw 0
tc qdisc replace dev SW-B1-p10 parent 100:8 cbs idleslope 750000 sendslope -250000 hicredit 1157 locredit -381 offload 1

# SW-B1 → SW-B2
tc qdisc replace dev SW-B1-p9 parent root handle 100 stab overhead 24 mqprio num_tc 8 map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 hw 0
tc qdisc replace dev SW-B1-p9 parent 100:8 cbs idleslope 750000 sendslope -250000 hicredit 1157 locredit -70 offload 1

# SW-B2 → ACT-AL
tc qdisc replace dev SW-B2-p0 parent root handle 100 stab overhead 24 mqprio num_tc 8 map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 hw 0
tc qdisc replace dev SW-B2-p0 parent 100:8 cbs idleslope 75000 sendslope -25000 hicredit 1157 locredit -38 offload 1

# SW-B2 → ACT-AR
tc qdisc replace dev SW-B2-p4 parent root handle 100 stab overhead 24 mqprio num_tc 8 map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 hw 0
tc qdisc replace dev SW-B2-p4 parent 100:8 cbs idleslope 75000 sendslope -25000 hicredit 1157 locredit -38 offload 1

# SW-B2 → ACT-EL
tc qdisc replace dev SW-B2-p1 parent root handle 100 stab overhead 24 mqprio num_tc 8 map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 hw 0
tc qdisc replace dev SW-B2-p1 parent 100:8 cbs idleslope 75000 sendslope -25000 hicredit 1157 locredit -38 offload 1

# SW-B2 → ACT-RU
tc qdisc replace dev SW-B2-p5 parent root handle 100 stab overhead 24 mqprio num_tc 8 map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 hw 0
tc qdisc replace dev SW-B2-p5 parent 100:8 cbs idleslope 75000 sendslope -25000 hicredit 1157 locredit -38 offload 1

# SW-B2 → EEC-2
tc qdisc replace dev SW-B2-p3 parent root handle 100 stab overhead 24 mqprio num_tc 8 map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 hw 0
tc qdisc replace dev SW-B2-p3 parent 100:8 cbs idleslope 75000 sendslope -25000 hicredit 1157 locredit -38 offload 1

# SW-B2 → PL-1
tc qdisc replace dev SW-B2-p2 parent root handle 100 stab overhead 24 mqprio num_tc 8 map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 hw 0
tc qdisc replace dev SW-B2-p2 parent 100:8 cbs idleslope 750000 sendslope -250000 hicredit 1157 locredit -70 offload 1

# SW-B2 → RDC-4
tc qdisc replace dev SW-B2-p6 parent root handle 100 stab overhead 24 mqprio num_tc 8 map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 hw 0
tc qdisc replace dev SW-B2-p6 parent 100:8 cbs idleslope 75000 sendslope -25000 hicredit 1157 locredit -70 offload 1

# SW-B2 → SW-B1
tc qdisc replace dev SW-B2-p11 parent root handle 100 stab overhead 24 mqprio num_tc 8 map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 hw 0
tc qdisc replace dev SW-B2-p11 parent 100:8 cbs idleslope 750000 sendslope -250000 hicredit 1157 locredit -381 offload 1

# Each of these streams sends messages of several frames. It needs a queue of its own in its talker that hands the frames over to the queue of its priority one by one, by the idle slope given here. Nothing else in this file sets that up: configure it in the device, or let the application send the frames this far apart. The worst-case values depend on it.
# talker queue: {"stream":"S15","port":"FCC-1-p0","framesPerMessage":4,"idleSlopeKbps":6816,"spacingNs":1666666}
# talker queue: {"stream":"S39","port":"FCC-2-p2","framesPerMessage":4,"idleSlopeKbps":6816,"spacingNs":1666666}
# talker queue: {"stream":"S49","port":"PL-1-p0","framesPerMessage":16,"idleSlopeKbps":18240,"spacingNs":666666}
# talker queue: {"stream":"S50","port":"PL-1-p0","framesPerMessage":16,"idleSlopeKbps":18240,"spacingNs":666666}
# talker queue: {"stream":"S51","port":"PL-1-p0","framesPerMessage":16,"idleSlopeKbps":18240,"spacingNs":666666}
# talker queue: {"stream":"S52","port":"PL-1-p0","framesPerMessage":16,"idleSlopeKbps":18240,"spacingNs":666666}
# talker queue: {"stream":"S53","port":"PL-1-p0","framesPerMessage":12,"idleSlopeKbps":13376,"spacingNs":909090}
# talker queue: {"stream":"S54","port":"SRV-1-p0","framesPerMessage":12,"idleSlopeKbps":13376,"spacingNs":909090}
# talker queue: {"stream":"S56","port":"SRV-1-p0","framesPerMessage":4,"idleSlopeKbps":6816,"spacingNs":1666666}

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
bridge mdb add dev "$BRIDGE" port SW-A1-p9 grp 91:E0:F0:00:00:02 permanent vid 1   # S2
bridge mdb add dev "$BRIDGE" port SW-A1-p1 grp 91:E0:F0:00:00:03 permanent vid 1   # S3
bridge mdb add dev "$BRIDGE" port SW-A1-p3 grp 91:E0:F0:00:00:04 permanent vid 1   # S4
bridge mdb add dev "$BRIDGE" port SW-A1-p1 grp 91:E0:F0:00:00:05 permanent vid 1   # S5
bridge mdb add dev "$BRIDGE" port SW-A1-p3 grp 91:E0:F0:00:00:06 permanent vid 1   # S6
bridge mdb add dev "$BRIDGE" port SW-A1-p1 grp 91:E0:F0:00:00:07 permanent vid 1   # S7
bridge mdb add dev "$BRIDGE" port SW-A1-p3 grp 91:E0:F0:00:00:08 permanent vid 1   # S8
bridge mdb add dev "$BRIDGE" port SW-A1-p1 grp 91:E0:F0:00:00:09 permanent vid 1   # S9
bridge mdb add dev "$BRIDGE" port SW-A1-p3 grp 91:E0:F0:00:00:0A permanent vid 1   # S10
bridge mdb add dev "$BRIDGE" port SW-A1-p7 grp 91:E0:F0:00:00:0B permanent vid 1   # S11
bridge mdb add dev "$BRIDGE" port SW-A1-p1 grp 91:E0:F0:00:00:0C permanent vid 1   # S12
bridge mdb add dev "$BRIDGE" port SW-A1-p3 grp 91:E0:F0:00:00:0D permanent vid 1   # S13
bridge mdb add dev "$BRIDGE" port SW-A1-p9 grp 91:E0:F0:00:00:0E permanent vid 1   # S14
bridge mdb add dev "$BRIDGE" port SW-A1-p9 grp 91:E0:F0:00:00:0F permanent vid 1   # S15
bridge mdb add dev "$BRIDGE" port SW-A1-p3 grp 91:E0:F0:00:00:10 permanent vid 1   # S16
bridge mdb add dev "$BRIDGE" port SW-A1-p3 grp 91:E0:F0:00:00:11 permanent vid 1   # S17
bridge mdb add dev "$BRIDGE" port SW-A1-p4 grp 91:E0:F0:00:00:12 permanent vid 1   # S18
bridge mdb add dev "$BRIDGE" port SW-A1-p9 grp 91:E0:F0:00:00:13 permanent vid 1   # S19
bridge mdb add dev "$BRIDGE" port SW-A1-p3 grp 91:E0:F0:00:00:14 permanent vid 1   # S20
bridge mdb add dev "$BRIDGE" port SW-A1-p1 grp 91:E0:F0:00:00:15 permanent vid 1   # S21
bridge mdb add dev "$BRIDGE" port SW-A1-p9 grp 91:E0:F0:00:00:16 permanent vid 1   # S22
bridge mdb add dev "$BRIDGE" port SW-A1-p0 grp 91:E0:F0:00:00:17 permanent vid 1   # S23
bridge mdb add dev "$BRIDGE" port SW-A1-p3 grp 91:E0:F0:00:00:18 permanent vid 1   # S24

# SW-A2
bridge vlan add dev SW-A2-p1 vid 1
bridge vlan add dev SW-A2-p2 vid 1
bridge vlan add dev SW-A2-p3 vid 1
bridge vlan add dev SW-A2-p4 vid 1
bridge vlan add dev SW-A2-p5 vid 1
bridge vlan add dev SW-A2-p6 vid 1
bridge vlan add dev SW-A2-p7 vid 1
bridge mdb add dev "$BRIDGE" port SW-A2-p2 grp 91:E0:F0:00:00:03 permanent vid 1   # S3
bridge mdb add dev "$BRIDGE" port SW-A2-p3 grp 91:E0:F0:00:00:04 permanent vid 1   # S4
bridge mdb add dev "$BRIDGE" port SW-A2-p6 grp 91:E0:F0:00:00:05 permanent vid 1   # S5
bridge mdb add dev "$BRIDGE" port SW-A2-p3 grp 91:E0:F0:00:00:06 permanent vid 1   # S6
bridge mdb add dev "$BRIDGE" port SW-A2-p5 grp 91:E0:F0:00:00:07 permanent vid 1   # S7
bridge mdb add dev "$BRIDGE" port SW-A2-p3 grp 91:E0:F0:00:00:08 permanent vid 1   # S8
bridge mdb add dev "$BRIDGE" port SW-A2-p1 grp 91:E0:F0:00:00:09 permanent vid 1   # S9
bridge mdb add dev "$BRIDGE" port SW-A2-p3 grp 91:E0:F0:00:00:0A permanent vid 1   # S10
bridge mdb add dev "$BRIDGE" port SW-A2-p7 grp 91:E0:F0:00:00:0C permanent vid 1   # S12
bridge mdb add dev "$BRIDGE" port SW-A2-p3 grp 91:E0:F0:00:00:0D permanent vid 1   # S13
bridge mdb add dev "$BRIDGE" port SW-A2-p3 grp 91:E0:F0:00:00:0E permanent vid 1   # S14
bridge mdb add dev "$BRIDGE" port SW-A2-p3 grp 91:E0:F0:00:00:14 permanent vid 1   # S20
bridge mdb add dev "$BRIDGE" port SW-A2-p4 grp 91:E0:F0:00:00:15 permanent vid 1   # S21
bridge mdb add dev "$BRIDGE" port SW-A2-p3 grp 91:E0:F0:00:00:16 permanent vid 1   # S22

# SW-B1
bridge vlan add dev SW-B1-p2 vid 1
bridge vlan add dev SW-B1-p3 vid 1
bridge vlan add dev SW-B1-p4 vid 1
bridge vlan add dev SW-B1-p5 vid 1
bridge vlan add dev SW-B1-p6 vid 1
bridge vlan add dev SW-B1-p7 vid 1
bridge vlan add dev SW-B1-p9 vid 1
bridge vlan add dev SW-B1-p10 vid 1
bridge mdb add dev "$BRIDGE" port SW-B1-p3 grp 91:E0:F0:00:00:19 permanent vid 1   # S25
bridge mdb add dev "$BRIDGE" port SW-B1-p5 grp 91:E0:F0:00:00:1A permanent vid 1   # S26
bridge mdb add dev "$BRIDGE" port SW-B1-p9 grp 91:E0:F0:00:00:1B permanent vid 1   # S27
bridge mdb add dev "$BRIDGE" port SW-B1-p3 grp 91:E0:F0:00:00:1C permanent vid 1   # S28
bridge mdb add dev "$BRIDGE" port SW-B1-p9 grp 91:E0:F0:00:00:1D permanent vid 1   # S29
bridge mdb add dev "$BRIDGE" port SW-B1-p3 grp 91:E0:F0:00:00:1E permanent vid 1   # S30
bridge mdb add dev "$BRIDGE" port SW-B1-p9 grp 91:E0:F0:00:00:1F permanent vid 1   # S31
bridge mdb add dev "$BRIDGE" port SW-B1-p3 grp 91:E0:F0:00:00:20 permanent vid 1   # S32
bridge mdb add dev "$BRIDGE" port SW-B1-p9 grp 91:E0:F0:00:00:21 permanent vid 1   # S33
bridge mdb add dev "$BRIDGE" port SW-B1-p3 grp 91:E0:F0:00:00:22 permanent vid 1   # S34
bridge mdb add dev "$BRIDGE" port SW-B1-p7 grp 91:E0:F0:00:00:23 permanent vid 1   # S35
bridge mdb add dev "$BRIDGE" port SW-B1-p9 grp 91:E0:F0:00:00:24 permanent vid 1   # S36
bridge mdb add dev "$BRIDGE" port SW-B1-p3 grp 91:E0:F0:00:00:25 permanent vid 1   # S37
bridge mdb add dev "$BRIDGE" port SW-B1-p5 grp 91:E0:F0:00:00:26 permanent vid 1   # S38
bridge mdb add dev "$BRIDGE" port SW-B1-p5 grp 91:E0:F0:00:00:27 permanent vid 1   # S39
bridge mdb add dev "$BRIDGE" port SW-B1-p3 grp 91:E0:F0:00:00:28 permanent vid 1   # S40
bridge mdb add dev "$BRIDGE" port SW-B1-p3 grp 91:E0:F0:00:00:29 permanent vid 1   # S41
bridge mdb add dev "$BRIDGE" port SW-B1-p6 grp 91:E0:F0:00:00:2A permanent vid 1   # S42
bridge mdb add dev "$BRIDGE" port SW-B1-p5 grp 91:E0:F0:00:00:2B permanent vid 1   # S43
bridge mdb add dev "$BRIDGE" port SW-B1-p3 grp 91:E0:F0:00:00:2C permanent vid 1   # S44
bridge mdb add dev "$BRIDGE" port SW-B1-p9 grp 91:E0:F0:00:00:2D permanent vid 1   # S45
bridge mdb add dev "$BRIDGE" port SW-B1-p5 grp 91:E0:F0:00:00:2E permanent vid 1   # S46
bridge mdb add dev "$BRIDGE" port SW-B1-p2 grp 91:E0:F0:00:00:2F permanent vid 1   # S47
bridge mdb add dev "$BRIDGE" port SW-B1-p3 grp 91:E0:F0:00:00:30 permanent vid 1   # S48
bridge mdb add dev "$BRIDGE" port SW-B1-p10 grp 91:E0:F0:00:00:31 permanent vid 1   # S49
bridge mdb add dev "$BRIDGE" port SW-B1-p10 grp 91:E0:F0:00:00:32 permanent vid 1   # S50
bridge mdb add dev "$BRIDGE" port SW-B1-p10 grp 91:E0:F0:00:00:33 permanent vid 1   # S51
bridge mdb add dev "$BRIDGE" port SW-B1-p10 grp 91:E0:F0:00:00:34 permanent vid 1   # S52
bridge mdb add dev "$BRIDGE" port SW-B1-p2 grp 91:E0:F0:00:00:35 permanent vid 1   # S53
bridge mdb add dev "$BRIDGE" port SW-B1-p2 grp 91:E0:F0:00:00:36 permanent vid 1   # S54
bridge mdb add dev "$BRIDGE" port SW-B1-p9 grp 91:E0:F0:00:00:37 permanent vid 1   # S55
bridge mdb add dev "$BRIDGE" port SW-B1-p5 grp 91:E0:F0:00:00:38 permanent vid 1   # S56

# SW-B2
bridge vlan add dev SW-B2-p0 vid 1
bridge vlan add dev SW-B2-p1 vid 1
bridge vlan add dev SW-B2-p2 vid 1
bridge vlan add dev SW-B2-p3 vid 1
bridge vlan add dev SW-B2-p4 vid 1
bridge vlan add dev SW-B2-p5 vid 1
bridge vlan add dev SW-B2-p6 vid 1
bridge vlan add dev SW-B2-p11 vid 1
bridge mdb add dev "$BRIDGE" port SW-B2-p0 grp 91:E0:F0:00:00:1B permanent vid 1   # S27
bridge mdb add dev "$BRIDGE" port SW-B2-p11 grp 91:E0:F0:00:00:1C permanent vid 1   # S28
bridge mdb add dev "$BRIDGE" port SW-B2-p4 grp 91:E0:F0:00:00:1D permanent vid 1   # S29
bridge mdb add dev "$BRIDGE" port SW-B2-p11 grp 91:E0:F0:00:00:1E permanent vid 1   # S30
bridge mdb add dev "$BRIDGE" port SW-B2-p1 grp 91:E0:F0:00:00:1F permanent vid 1   # S31
bridge mdb add dev "$BRIDGE" port SW-B2-p11 grp 91:E0:F0:00:00:20 permanent vid 1   # S32
bridge mdb add dev "$BRIDGE" port SW-B2-p5 grp 91:E0:F0:00:00:21 permanent vid 1   # S33
bridge mdb add dev "$BRIDGE" port SW-B2-p11 grp 91:E0:F0:00:00:22 permanent vid 1   # S34
bridge mdb add dev "$BRIDGE" port SW-B2-p3 grp 91:E0:F0:00:00:24 permanent vid 1   # S36
bridge mdb add dev "$BRIDGE" port SW-B2-p11 grp 91:E0:F0:00:00:25 permanent vid 1   # S37
bridge mdb add dev "$BRIDGE" port SW-B2-p11 grp 91:E0:F0:00:00:26 permanent vid 1   # S38
bridge mdb add dev "$BRIDGE" port SW-B2-p11 grp 91:E0:F0:00:00:2C permanent vid 1   # S44
bridge mdb add dev "$BRIDGE" port SW-B2-p6 grp 91:E0:F0:00:00:2D permanent vid 1   # S45
bridge mdb add dev "$BRIDGE" port SW-B2-p11 grp 91:E0:F0:00:00:2E permanent vid 1   # S46
bridge mdb add dev "$BRIDGE" port SW-B2-p11 grp 91:E0:F0:00:00:31 permanent vid 1   # S49
bridge mdb add dev "$BRIDGE" port SW-B2-p11 grp 91:E0:F0:00:00:32 permanent vid 1   # S50
bridge mdb add dev "$BRIDGE" port SW-B2-p11 grp 91:E0:F0:00:00:33 permanent vid 1   # S51
bridge mdb add dev "$BRIDGE" port SW-B2-p11 grp 91:E0:F0:00:00:34 permanent vid 1   # S52
bridge mdb add dev "$BRIDGE" port SW-B2-p11 grp 91:E0:F0:00:00:35 permanent vid 1   # S53
bridge mdb add dev "$BRIDGE" port SW-B2-p2 grp 91:E0:F0:00:00:37 permanent vid 1   # S55
