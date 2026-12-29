#!/bin/sh
# Factory floor, eight lines: IEEE 802.1Qbv gate control lists and forwarding entries

# All ports start their 2000000 ns cycle at base time 0 ns (PTP time); talkers send their frames at the offsets of their windows, counted from the same base time.
# Base time 0 lies in the past: every device starts at its next whole cycle counted from the PTP epoch, so all of them stay aligned.

# Destination MAC, VLAN and priority (PCP) each talker must use. The gate lists and forwarding entries only work with this tagging:
#   stream  talker     destination MAC    VLAN  PCP  class
#   S1      L1-PLC     91:E0:F0:00:00:01  1     7    scheduled, own windows
#   S2      L1-PLC     91:E0:F0:00:00:02  1     7    scheduled, own windows
#   S3      L1-DRV-1A  91:E0:F0:00:00:03  1     7    scheduled, own windows
#   S4      L1-DRV-1B  91:E0:F0:00:00:04  1     7    scheduled, own windows
#   S5      L1-IO-1    91:E0:F0:00:00:05  1     7    scheduled, own windows
#   S6      L1-PLC-2   91:E0:F0:00:00:06  1     7    scheduled, own windows
#   S7      L1-DRV-2   91:E0:F0:00:00:07  1     7    scheduled, own windows
#   S8      L1-IO-2    91:E0:F0:00:00:08  1     7    scheduled, own windows
#   S9      L1-SIO-2   91:E0:F0:00:00:09  1     7    scheduled, own windows
#   S10     L1-SPLC    91:E0:F0:00:00:0A  1     7    scheduled, own windows
#   S11     L1-PLC     91:E0:F0:00:00:0B  1     7    scheduled, own windows
#   S12     L1-PLC-2   91:E0:F0:00:00:0C  1     7    scheduled, own windows
#   S13     L1-PLC-3   91:E0:F0:00:00:0D  1     7    scheduled, own windows
#   S14     L1-DRV-3   91:E0:F0:00:00:0E  1     7    scheduled, own windows
#   S15     L1-IO-3    91:E0:F0:00:00:0F  1     7    scheduled, own windows
#   S16     L1-SIO-3   91:E0:F0:00:00:10  1     7    scheduled, own windows
#   S17     L1-SPLC    91:E0:F0:00:00:11  1     7    scheduled, own windows
#   S18     L1-PLC     91:E0:F0:00:00:12  1     7    scheduled, own windows
#   S19     L1-PLC-3   91:E0:F0:00:00:13  1     7    scheduled, own windows
#   S20     L1-PLC     91:E0:F0:00:00:14  1     7    scheduled, own windows
#   S21     L1-RC-4    91:E0:F0:00:00:15  1     7    scheduled, own windows
#   S22     L1-CAM-4   91:E0:F0:00:00:16  1     7    scheduled, own windows
#   S23     L1-LC-4    91:E0:F0:00:00:17  1     7    scheduled, own windows
#   S24     L1-SPLC    91:E0:F0:00:00:18  1     7    scheduled, own windows
#   S25     L1-IO-4    91:E0:F0:00:00:19  1     7    scheduled, own windows
#   S26     L1-PLC-5   91:E0:F0:00:00:1A  1     7    scheduled, own windows
#   S27     L1-DRV-5   91:E0:F0:00:00:1B  1     7    scheduled, own windows
#   S28     L1-IO-5    91:E0:F0:00:00:1C  1     7    scheduled, own windows
#   S29     L1-SIO-5   91:E0:F0:00:00:1D  1     7    scheduled, own windows
#   S30     L1-SPLC    91:E0:F0:00:00:1E  1     7    scheduled, own windows
#   S31     L1-PLC     91:E0:F0:00:00:1F  1     7    scheduled, own windows
#   S32     L1-PLC-5   91:E0:F0:00:00:20  1     7    scheduled, own windows
#   S33     L1-PLC     91:E0:F0:00:00:21  1     7    scheduled, own windows
#   S34     L1-RC-6    91:E0:F0:00:00:22  1     7    scheduled, own windows
#   S35     L1-CAM-6   91:E0:F0:00:00:23  1     7    scheduled, own windows
#   S36     L1-LC-6    91:E0:F0:00:00:24  1     7    scheduled, own windows
#   S37     L1-SPLC    91:E0:F0:00:00:25  1     7    scheduled, own windows
#   S38     L1-IO-6    91:E0:F0:00:00:26  1     7    scheduled, own windows
#   S39     L1-TST-7   91:E0:F0:00:00:27  1     7    scheduled, own windows
#   S40     L1-CAM-7   91:E0:F0:00:00:28  1     7    scheduled, own windows
#   S41     L1-IO-7    91:E0:F0:00:00:29  1     7    scheduled, own windows
#   S42     L1-PLC     91:E0:F0:00:00:2A  1     7    scheduled, own windows
#   S43     L1-PLC     91:E0:F0:00:00:2B  1     7    scheduled, own windows
#   S44     L1-DRV-8A  91:E0:F0:00:00:2C  1     7    scheduled, own windows
#   S45     L1-DRV-8B  91:E0:F0:00:00:2D  1     7    scheduled, own windows
#   S46     L1-IO-8    91:E0:F0:00:00:2E  1     7    scheduled, own windows
#   S47     L1-PLC     91:E0:F0:00:00:2F  1     7    scheduled, own windows
#   S48     L1-HMI     91:E0:F0:00:00:30  1     7    scheduled, own windows
#   S49     L1-PLC     91:E0:F0:00:00:31  1     7    scheduled, own windows
#   S50     L1-EDGE    91:E0:F0:00:00:32  1     7    scheduled, own windows
#   S51     L2-PLC     91:E0:F0:00:00:33  1     7    scheduled, own windows
#   S52     L2-PLC     91:E0:F0:00:00:34  1     7    scheduled, own windows
#   S53     L2-DRV-1A  91:E0:F0:00:00:35  1     7    scheduled, own windows
#   S54     L2-DRV-1B  91:E0:F0:00:00:36  1     7    scheduled, own windows
#   S55     L2-IO-1    91:E0:F0:00:00:37  1     7    scheduled, own windows
#   S56     L2-PLC     91:E0:F0:00:00:38  1     7    scheduled, own windows
#   S57     L2-RC-2    91:E0:F0:00:00:39  1     7    scheduled, own windows
#   S58     L2-RC-2    91:E0:F0:00:00:3A  1     7    scheduled, own windows
#   S59     L2-WC-2    91:E0:F0:00:00:3B  1     7    scheduled, own windows
#   S60     L2-SIO-2   91:E0:F0:00:00:3C  1     7    scheduled, own windows
#   S61     L2-IO-2    91:E0:F0:00:00:3D  1     7    scheduled, own windows
#   S62     L2-PLC     91:E0:F0:00:00:3E  1     7    scheduled, own windows
#   S63     L2-RC-3    91:E0:F0:00:00:3F  1     7    scheduled, own windows
#   S64     L2-RC-3    91:E0:F0:00:00:40  1     7    scheduled, own windows
#   S65     L2-WC-3    91:E0:F0:00:00:41  1     7    scheduled, own windows
#   S66     L2-SIO-3   91:E0:F0:00:00:42  1     7    scheduled, own windows
#   S67     L2-IO-3    91:E0:F0:00:00:43  1     7    scheduled, own windows
#   S68     L2-PLC     91:E0:F0:00:00:44  1     7    scheduled, own windows
#   S69     L2-RC-4    91:E0:F0:00:00:45  1     7    scheduled, own windows
#   S70     L2-CAM-4   91:E0:F0:00:00:46  1     7    scheduled, own windows
#   S71     L2-LC-4    91:E0:F0:00:00:47  1     7    scheduled, own windows
#   S72     L2-SPLC    91:E0:F0:00:00:48  1     7    scheduled, own windows
#   S73     L2-IO-4    91:E0:F0:00:00:49  1     7    scheduled, own windows
#   S74     L2-PLC     91:E0:F0:00:00:4A  1     7    scheduled, own windows
#   S75     L2-RC-5    91:E0:F0:00:00:4B  1     7    scheduled, own windows
#   S76     L2-RC-5    91:E0:F0:00:00:4C  1     7    scheduled, own windows
#   S77     L2-WC-5    91:E0:F0:00:00:4D  1     7    scheduled, own windows
#   S78     L2-SIO-5   91:E0:F0:00:00:4E  1     7    scheduled, own windows
#   S79     L2-IO-5    91:E0:F0:00:00:4F  1     7    scheduled, own windows
#   S80     L2-PLC     91:E0:F0:00:00:50  1     7    scheduled, own windows
#   S81     L2-RC-6    91:E0:F0:00:00:51  1     7    scheduled, own windows
#   S82     L2-RC-6    91:E0:F0:00:00:52  1     7    scheduled, own windows
#   S83     L2-WC-6    91:E0:F0:00:00:53  1     7    scheduled, own windows
#   S84     L2-SIO-6   91:E0:F0:00:00:54  1     7    scheduled, own windows
#   S85     L2-IO-6    91:E0:F0:00:00:55  1     7    scheduled, own windows
#   S86     L2-TST-7   91:E0:F0:00:00:56  1     7    scheduled, own windows
#   S87     L2-CAM-7   91:E0:F0:00:00:57  1     7    scheduled, own windows
#   S88     L2-IO-7    91:E0:F0:00:00:58  1     7    scheduled, own windows
#   S89     L2-PLC     91:E0:F0:00:00:59  1     7    scheduled, own windows
#   S90     L2-PLC     91:E0:F0:00:00:5A  1     7    scheduled, own windows
#   S91     L2-DRV-8A  91:E0:F0:00:00:5B  1     7    scheduled, own windows
#   S92     L2-DRV-8B  91:E0:F0:00:00:5C  1     7    scheduled, own windows
#   S93     L2-IO-8    91:E0:F0:00:00:5D  1     7    scheduled, own windows
#   S94     L2-PLC     91:E0:F0:00:00:5E  1     7    scheduled, own windows
#   S95     L2-HMI     91:E0:F0:00:00:5F  1     7    scheduled, own windows
#   S96     L2-PLC     91:E0:F0:00:00:60  1     7    scheduled, own windows
#   S97     L2-EDGE    91:E0:F0:00:00:61  1     7    scheduled, own windows
#   S98     L3-PLC     91:E0:F0:00:00:62  1     7    scheduled, own windows
#   S99     L3-PLC     91:E0:F0:00:00:63  1     7    scheduled, own windows
#   S100    L3-DRV-1A  91:E0:F0:00:00:64  1     7    scheduled, own windows
#   S101    L3-DRV-1B  91:E0:F0:00:00:65  1     7    scheduled, own windows
#   S102    L3-IO-1    91:E0:F0:00:00:66  1     7    scheduled, own windows
#   S103    L3-PLC     91:E0:F0:00:00:67  1     7    scheduled, own windows
#   S104    L3-RC-2    91:E0:F0:00:00:68  1     7    scheduled, own windows
#   S105    L3-TMP-2   91:E0:F0:00:00:69  1     7    scheduled, own windows
#   S106    L3-IO-2    91:E0:F0:00:00:6A  1     7    scheduled, own windows
#   S107    L3-PLC     91:E0:F0:00:00:6B  1     7    scheduled, own windows
#   S108    L3-RC-3    91:E0:F0:00:00:6C  1     7    scheduled, own windows
#   S109    L3-TMP-3   91:E0:F0:00:00:6D  1     7    scheduled, own windows
#   S110    L3-IO-3    91:E0:F0:00:00:6E  1     7    scheduled, own windows
#   S111    L3-PLC     91:E0:F0:00:00:6F  1     7    scheduled, own windows
#   S112    L3-RC-4    91:E0:F0:00:00:70  1     7    scheduled, own windows
#   S113    L3-CAM-4   91:E0:F0:00:00:71  1     7    scheduled, own windows
#   S114    L3-LC-4    91:E0:F0:00:00:72  1     7    scheduled, own windows
#   S115    L3-SPLC    91:E0:F0:00:00:73  1     7    scheduled, own windows
#   S116    L3-IO-4    91:E0:F0:00:00:74  1     7    scheduled, own windows
#   S117    L3-PLC     91:E0:F0:00:00:75  1     7    scheduled, own windows
#   S118    L3-RC-5    91:E0:F0:00:00:76  1     7    scheduled, own windows
#   S119    L3-TMP-5   91:E0:F0:00:00:77  1     7    scheduled, own windows
#   S120    L3-IO-5    91:E0:F0:00:00:78  1     7    scheduled, own windows
#   S121    L3-TST-6   91:E0:F0:00:00:79  1     7    scheduled, own windows
#   S122    L3-CAM-6   91:E0:F0:00:00:7A  1     7    scheduled, own windows
#   S123    L3-IO-6    91:E0:F0:00:00:7B  1     7    scheduled, own windows
#   S124    L3-PLC     91:E0:F0:00:00:7C  1     7    scheduled, own windows
#   S125    L3-PLC     91:E0:F0:00:00:7D  1     7    scheduled, own windows
#   S126    L3-DRV-7A  91:E0:F0:00:00:7E  1     7    scheduled, own windows
#   S127    L3-DRV-7B  91:E0:F0:00:00:7F  1     7    scheduled, own windows
#   S128    L3-IO-7    91:E0:F0:00:00:80  1     7    scheduled, own windows
#   S129    L3-AGV-8   91:E0:F0:00:00:81  1     7    scheduled, own windows
#   S130    L3-PLC     91:E0:F0:00:00:82  1     7    scheduled, own windows
#   S131    L3-CAM-8   91:E0:F0:00:00:83  1     7    scheduled, own windows
#   S132    L3-IO-8    91:E0:F0:00:00:84  1     7    scheduled, own windows
#   S133    L3-PLC     91:E0:F0:00:00:85  1     7    scheduled, own windows
#   S134    L3-HMI     91:E0:F0:00:00:86  1     7    scheduled, own windows
#   S135    L3-PLC     91:E0:F0:00:00:87  1     7    scheduled, own windows
#   S136    L3-EDGE    91:E0:F0:00:00:88  1     7    scheduled, own windows
#   S137    L4-AGV-1   91:E0:F0:00:00:89  1     7    scheduled, own windows
#   S138    L4-PLC     91:E0:F0:00:00:8A  1     7    scheduled, own windows
#   S139    L4-CAM-1   91:E0:F0:00:00:8B  1     7    scheduled, own windows
#   S140    L4-IO-1    91:E0:F0:00:00:8C  1     7    scheduled, own windows
#   S141    L4-CNC-2   91:E0:F0:00:00:8D  1     7    scheduled, own windows
#   S142    L4-DRV-2   91:E0:F0:00:00:8E  1     7    scheduled, own windows
#   S143    L4-PLC     91:E0:F0:00:00:8F  1     7    scheduled, own windows
#   S144    L4-CNC-2   91:E0:F0:00:00:90  1     7    scheduled, own windows
#   S145    L4-IO-2    91:E0:F0:00:00:91  1     7    scheduled, own windows
#   S146    L4-CNC-3   91:E0:F0:00:00:92  1     7    scheduled, own windows
#   S147    L4-DRV-3   91:E0:F0:00:00:93  1     7    scheduled, own windows
#   S148    L4-PLC     91:E0:F0:00:00:94  1     7    scheduled, own windows
#   S149    L4-CNC-3   91:E0:F0:00:00:95  1     7    scheduled, own windows
#   S150    L4-IO-3    91:E0:F0:00:00:96  1     7    scheduled, own windows
#   S151    L4-PLC     91:E0:F0:00:00:97  1     7    scheduled, own windows
#   S152    L4-RC-4    91:E0:F0:00:00:98  1     7    scheduled, own windows
#   S153    L4-CAM-4   91:E0:F0:00:00:99  1     7    scheduled, own windows
#   S154    L4-LC-4    91:E0:F0:00:00:9A  1     7    scheduled, own windows
#   S155    L4-SPLC    91:E0:F0:00:00:9B  1     7    scheduled, own windows
#   S156    L4-IO-4    91:E0:F0:00:00:9C  1     7    scheduled, own windows
#   S157    L4-CNC-5   91:E0:F0:00:00:9D  1     7    scheduled, own windows
#   S158    L4-DRV-5   91:E0:F0:00:00:9E  1     7    scheduled, own windows
#   S159    L4-PLC     91:E0:F0:00:00:9F  1     7    scheduled, own windows
#   S160    L4-CNC-5   91:E0:F0:00:00:A0  1     7    scheduled, own windows
#   S161    L4-IO-5    91:E0:F0:00:00:A1  1     7    scheduled, own windows
#   S162    L4-PLC     91:E0:F0:00:00:A2  1     7    scheduled, own windows
#   S163    L4-PLC     91:E0:F0:00:00:A3  1     7    scheduled, own windows
#   S164    L4-DRV-6A  91:E0:F0:00:00:A4  1     7    scheduled, own windows
#   S165    L4-DRV-6B  91:E0:F0:00:00:A5  1     7    scheduled, own windows
#   S166    L4-CAM-6   91:E0:F0:00:00:A6  1     7    scheduled, own windows
#   S167    L4-IO-6    91:E0:F0:00:00:A7  1     7    scheduled, own windows
#   S168    L4-TST-7   91:E0:F0:00:00:A8  1     7    scheduled, own windows
#   S169    L4-CAM-7   91:E0:F0:00:00:A9  1     7    scheduled, own windows
#   S170    L4-IO-7    91:E0:F0:00:00:AA  1     7    scheduled, own windows
#   S171    L4-PLC     91:E0:F0:00:00:AB  1     7    scheduled, own windows
#   S172    L4-PLC     91:E0:F0:00:00:AC  1     7    scheduled, own windows
#   S173    L4-DRV-8A  91:E0:F0:00:00:AD  1     7    scheduled, own windows
#   S174    L4-DRV-8B  91:E0:F0:00:00:AE  1     7    scheduled, own windows
#   S175    L4-IO-8    91:E0:F0:00:00:AF  1     7    scheduled, own windows
#   S176    L4-PLC     91:E0:F0:00:00:B0  1     7    scheduled, own windows
#   S177    L4-HMI     91:E0:F0:00:00:B1  1     7    scheduled, own windows
#   S178    L4-PLC     91:E0:F0:00:00:B2  1     7    scheduled, own windows
#   S179    L4-EDGE    91:E0:F0:00:00:B3  1     7    scheduled, own windows
#   S180    L5-PLC     91:E0:F0:00:00:B4  1     7    scheduled, own windows
#   S181    L5-PLC     91:E0:F0:00:00:B5  1     7    scheduled, own windows
#   S182    L5-DRV-1A  91:E0:F0:00:00:B6  1     7    scheduled, own windows
#   S183    L5-DRV-1B  91:E0:F0:00:00:B7  1     7    scheduled, own windows
#   S184    L5-IO-1    91:E0:F0:00:00:B8  1     7    scheduled, own windows
#   S185    L5-PLC     91:E0:F0:00:00:B9  1     7    scheduled, own windows
#   S186    L5-RC-2    91:E0:F0:00:00:BA  1     7    scheduled, own windows
#   S187    L5-CAM-2   91:E0:F0:00:00:BB  1     7    scheduled, own windows
#   S188    L5-LC-2    91:E0:F0:00:00:BC  1     7    scheduled, own windows
#   S189    L5-SPLC    91:E0:F0:00:00:BD  1     7    scheduled, own windows
#   S190    L5-IO-2    91:E0:F0:00:00:BE  1     7    scheduled, own windows
#   S191    L5-PLC     91:E0:F0:00:00:BF  1     7    scheduled, own windows
#   S192    L5-PLC     91:E0:F0:00:00:C0  1     7    scheduled, own windows
#   S193    L5-DRV-3A  91:E0:F0:00:00:C1  1     7    scheduled, own windows
#   S194    L5-DRV-3B  91:E0:F0:00:00:C2  1     7    scheduled, own windows
#   S195    L5-CAM-3   91:E0:F0:00:00:C3  1     7    scheduled, own windows
#   S196    L5-IO-3    91:E0:F0:00:00:C4  1     7    scheduled, own windows
#   S197    L5-TST-4   91:E0:F0:00:00:C5  1     7    scheduled, own windows
#   S198    L5-CAM-4   91:E0:F0:00:00:C6  1     7    scheduled, own windows
#   S199    L5-IO-4    91:E0:F0:00:00:C7  1     7    scheduled, own windows
#   S200    L5-PLC     91:E0:F0:00:00:C8  1     7    scheduled, own windows
#   S201    L5-RC-5    91:E0:F0:00:00:C9  1     7    scheduled, own windows
#   S202    L5-CAM-5   91:E0:F0:00:00:CA  1     7    scheduled, own windows
#   S203    L5-LC-5    91:E0:F0:00:00:CB  1     7    scheduled, own windows
#   S204    L5-SPLC    91:E0:F0:00:00:CC  1     7    scheduled, own windows
#   S205    L5-IO-5    91:E0:F0:00:00:CD  1     7    scheduled, own windows
#   S206    L5-PLC     91:E0:F0:00:00:CE  1     7    scheduled, own windows
#   S207    L5-RC-6    91:E0:F0:00:00:CF  1     7    scheduled, own windows
#   S208    L5-RC-6    91:E0:F0:00:00:D0  1     7    scheduled, own windows
#   S209    L5-WC-6    91:E0:F0:00:00:D1  1     7    scheduled, own windows
#   S210    L5-SIO-6   91:E0:F0:00:00:D2  1     7    scheduled, own windows
#   S211    L5-IO-6    91:E0:F0:00:00:D3  1     7    scheduled, own windows
#   S212    L5-TST-7   91:E0:F0:00:00:D4  1     7    scheduled, own windows
#   S213    L5-CAM-7   91:E0:F0:00:00:D5  1     7    scheduled, own windows
#   S214    L5-IO-7    91:E0:F0:00:00:D6  1     7    scheduled, own windows
#   S215    L5-PLC     91:E0:F0:00:00:D7  1     7    scheduled, own windows
#   S216    L5-PLC     91:E0:F0:00:00:D8  1     7    scheduled, own windows
#   S217    L5-DRV-8A  91:E0:F0:00:00:D9  1     7    scheduled, own windows
#   S218    L5-DRV-8B  91:E0:F0:00:00:DA  1     7    scheduled, own windows
#   S219    L5-IO-8    91:E0:F0:00:00:DB  1     7    scheduled, own windows
#   S220    L5-PLC     91:E0:F0:00:00:DC  1     7    scheduled, own windows
#   S221    L5-HMI     91:E0:F0:00:00:DD  1     7    scheduled, own windows
#   S222    L5-PLC     91:E0:F0:00:00:DE  1     7    scheduled, own windows
#   S223    L5-EDGE    91:E0:F0:00:00:DF  1     7    scheduled, own windows
#   S224    L6-PLC     91:E0:F0:00:00:E0  1     7    scheduled, own windows
#   S225    L6-PLC     91:E0:F0:00:00:E1  1     7    scheduled, own windows
#   S226    L6-DRV-1A  91:E0:F0:00:00:E2  1     7    scheduled, own windows
#   S227    L6-DRV-1B  91:E0:F0:00:00:E3  1     7    scheduled, own windows
#   S228    L6-IO-1    91:E0:F0:00:00:E4  1     7    scheduled, own windows
#   S229    L6-PLC     91:E0:F0:00:00:E5  1     7    scheduled, own windows
#   S230    L6-PLC     91:E0:F0:00:00:E6  1     7    scheduled, own windows
#   S231    L6-DRV-2A  91:E0:F0:00:00:E7  1     7    scheduled, own windows
#   S232    L6-DRV-2B  91:E0:F0:00:00:E8  1     7    scheduled, own windows
#   S233    L6-CAM-2   91:E0:F0:00:00:E9  1     7    scheduled, own windows
#   S234    L6-IO-2    91:E0:F0:00:00:EA  1     7    scheduled, own windows
#   S235    L6-PLC     91:E0:F0:00:00:EB  1     7    scheduled, own windows
#   S236    L6-RC-3    91:E0:F0:00:00:EC  1     7    scheduled, own windows
#   S237    L6-CAM-3   91:E0:F0:00:00:ED  1     7    scheduled, own windows
#   S238    L6-LC-3    91:E0:F0:00:00:EE  1     7    scheduled, own windows
#   S239    L6-SPLC    91:E0:F0:00:00:EF  1     7    scheduled, own windows
#   S240    L6-IO-3    91:E0:F0:00:00:F0  1     7    scheduled, own windows
#   S241    L6-PLC     91:E0:F0:00:00:F1  1     7    scheduled, own windows
#   S242    L6-PLC     91:E0:F0:00:00:F2  1     7    scheduled, own windows
#   S243    L6-DRV-4A  91:E0:F0:00:00:F3  1     7    scheduled, own windows
#   S244    L6-DRV-4B  91:E0:F0:00:00:F4  1     7    scheduled, own windows
#   S245    L6-CAM-4   91:E0:F0:00:00:F5  1     7    scheduled, own windows
#   S246    L6-IO-4    91:E0:F0:00:00:F6  1     7    scheduled, own windows
#   S247    L6-PLC-5   91:E0:F0:00:00:F7  1     7    scheduled, own windows
#   S248    L6-DRV-5   91:E0:F0:00:00:F8  1     7    scheduled, own windows
#   S249    L6-IO-5    91:E0:F0:00:00:F9  1     7    scheduled, own windows
#   S250    L6-SIO-5   91:E0:F0:00:00:FA  1     7    scheduled, own windows
#   S251    L6-SPLC    91:E0:F0:00:00:FB  1     7    scheduled, own windows
#   S252    L6-PLC     91:E0:F0:00:00:FC  1     7    scheduled, own windows
#   S253    L6-PLC-5   91:E0:F0:00:00:FD  1     7    scheduled, own windows
#   S254    L6-TST-6   91:E0:F0:00:00:FE  1     7    scheduled, own windows
#   S255    L6-CAM-6   91:E0:F0:00:00:FF  1     7    scheduled, own windows
#   S256    L6-IO-6    91:E0:F0:00:01:00  1     7    scheduled, own windows
#   S257    L6-PLC     91:E0:F0:00:01:01  1     7    scheduled, own windows
#   S258    L6-RC-7    91:E0:F0:00:01:02  1     7    scheduled, own windows
#   S259    L6-CAM-7   91:E0:F0:00:01:03  1     7    scheduled, own windows
#   S260    L6-LC-7    91:E0:F0:00:01:04  1     7    scheduled, own windows
#   S261    L6-SPLC    91:E0:F0:00:01:05  1     7    scheduled, own windows
#   S262    L6-IO-7    91:E0:F0:00:01:06  1     7    scheduled, own windows
#   S263    L6-PLC     91:E0:F0:00:01:07  1     7    scheduled, own windows
#   S264    L6-PLC     91:E0:F0:00:01:08  1     7    scheduled, own windows
#   S265    L6-DRV-8A  91:E0:F0:00:01:09  1     7    scheduled, own windows
#   S266    L6-DRV-8B  91:E0:F0:00:01:0A  1     7    scheduled, own windows
#   S267    L6-IO-8    91:E0:F0:00:01:0B  1     7    scheduled, own windows
#   S268    L6-PLC     91:E0:F0:00:01:0C  1     7    scheduled, own windows
#   S269    L6-HMI     91:E0:F0:00:01:0D  1     7    scheduled, own windows
#   S270    L6-PLC     91:E0:F0:00:01:0E  1     7    scheduled, own windows
#   S271    L6-EDGE    91:E0:F0:00:01:0F  1     7    scheduled, own windows
#   S272    L7-AGV-1   91:E0:F0:00:01:10  1     7    scheduled, own windows
#   S273    L7-PLC     91:E0:F0:00:01:11  1     7    scheduled, own windows
#   S274    L7-CAM-1   91:E0:F0:00:01:12  1     7    scheduled, own windows
#   S275    L7-IO-1    91:E0:F0:00:01:13  1     7    scheduled, own windows
#   S276    L7-PLC     91:E0:F0:00:01:14  1     7    scheduled, own windows
#   S277    L7-RC-2    91:E0:F0:00:01:15  1     7    scheduled, own windows
#   S278    L7-CAM-2   91:E0:F0:00:01:16  1     7    scheduled, own windows
#   S279    L7-LC-2    91:E0:F0:00:01:17  1     7    scheduled, own windows
#   S280    L7-SPLC    91:E0:F0:00:01:18  1     7    scheduled, own windows
#   S281    L7-IO-2    91:E0:F0:00:01:19  1     7    scheduled, own windows
#   S282    L7-PLC     91:E0:F0:00:01:1A  1     7    scheduled, own windows
#   S283    L7-CAM-3   91:E0:F0:00:01:1B  1     7    scheduled, own windows
#   S284    L7-IO-3    91:E0:F0:00:01:1C  1     7    scheduled, own windows
#   S285    L7-PLC     91:E0:F0:00:01:1D  1     7    scheduled, own windows
#   S286    L7-PLC     91:E0:F0:00:01:1E  1     7    scheduled, own windows
#   S287    L7-DRV-4A  91:E0:F0:00:01:1F  1     7    scheduled, own windows
#   S288    L7-DRV-4B  91:E0:F0:00:01:20  1     7    scheduled, own windows
#   S289    L7-CAM-4   91:E0:F0:00:01:21  1     7    scheduled, own windows
#   S290    L7-IO-4    91:E0:F0:00:01:22  1     7    scheduled, own windows
#   S291    L7-TST-5   91:E0:F0:00:01:23  1     7    scheduled, own windows
#   S292    L7-CAM-5   91:E0:F0:00:01:24  1     7    scheduled, own windows
#   S293    L7-IO-5    91:E0:F0:00:01:25  1     7    scheduled, own windows
#   S294    L7-TST-6   91:E0:F0:00:01:26  1     7    scheduled, own windows
#   S295    L7-CAM-6   91:E0:F0:00:01:27  1     7    scheduled, own windows
#   S296    L7-IO-6    91:E0:F0:00:01:28  1     7    scheduled, own windows
#   S297    L7-PLC     91:E0:F0:00:01:29  1     7    scheduled, own windows
#   S298    L7-RC-7    91:E0:F0:00:01:2A  1     7    scheduled, own windows
#   S299    L7-CAM-7   91:E0:F0:00:01:2B  1     7    scheduled, own windows
#   S300    L7-LC-7    91:E0:F0:00:01:2C  1     7    scheduled, own windows
#   S301    L7-SPLC    91:E0:F0:00:01:2D  1     7    scheduled, own windows
#   S302    L7-IO-7    91:E0:F0:00:01:2E  1     7    scheduled, own windows
#   S303    L7-PLC     91:E0:F0:00:01:2F  1     7    scheduled, own windows
#   S304    L7-PLC     91:E0:F0:00:01:30  1     7    scheduled, own windows
#   S305    L7-DRV-8A  91:E0:F0:00:01:31  1     7    scheduled, own windows
#   S306    L7-DRV-8B  91:E0:F0:00:01:32  1     7    scheduled, own windows
#   S307    L7-IO-8    91:E0:F0:00:01:33  1     7    scheduled, own windows
#   S308    L7-PLC     91:E0:F0:00:01:34  1     7    scheduled, own windows
#   S309    L7-HMI     91:E0:F0:00:01:35  1     7    scheduled, own windows
#   S310    L7-PLC     91:E0:F0:00:01:36  1     7    scheduled, own windows
#   S311    L7-EDGE    91:E0:F0:00:01:37  1     7    scheduled, own windows
#   S312    L8-PLC     91:E0:F0:00:01:38  1     7    scheduled, own windows
#   S313    L8-PLC     91:E0:F0:00:01:39  1     7    scheduled, own windows
#   S314    L8-DRV-1A  91:E0:F0:00:01:3A  1     7    scheduled, own windows
#   S315    L8-DRV-1B  91:E0:F0:00:01:3B  1     7    scheduled, own windows
#   S316    L8-IO-1    91:E0:F0:00:01:3C  1     7    scheduled, own windows
#   S317    L8-PLC     91:E0:F0:00:01:3D  1     7    scheduled, own windows
#   S318    L8-RC-2    91:E0:F0:00:01:3E  1     7    scheduled, own windows
#   S319    L8-CAM-2   91:E0:F0:00:01:3F  1     7    scheduled, own windows
#   S320    L8-LC-2    91:E0:F0:00:01:40  1     7    scheduled, own windows
#   S321    L8-SPLC    91:E0:F0:00:01:41  1     7    scheduled, own windows
#   S322    L8-IO-2    91:E0:F0:00:01:42  1     7    scheduled, own windows
#   S323    L8-PLC     91:E0:F0:00:01:43  1     7    scheduled, own windows
#   S324    L8-CAM-3   91:E0:F0:00:01:44  1     7    scheduled, own windows
#   S325    L8-IO-3    91:E0:F0:00:01:45  1     7    scheduled, own windows
#   S326    L8-PLC     91:E0:F0:00:01:46  1     7    scheduled, own windows
#   S327    L8-PLC     91:E0:F0:00:01:47  1     7    scheduled, own windows
#   S328    L8-DRV-4A  91:E0:F0:00:01:48  1     7    scheduled, own windows
#   S329    L8-DRV-4B  91:E0:F0:00:01:49  1     7    scheduled, own windows
#   S330    L8-IO-4    91:E0:F0:00:01:4A  1     7    scheduled, own windows
#   S331    L8-PLC     91:E0:F0:00:01:4B  1     7    scheduled, own windows
#   S332    L8-RC-5    91:E0:F0:00:01:4C  1     7    scheduled, own windows
#   S333    L8-CAM-5   91:E0:F0:00:01:4D  1     7    scheduled, own windows
#   S334    L8-LC-5    91:E0:F0:00:01:4E  1     7    scheduled, own windows
#   S335    L8-SPLC    91:E0:F0:00:01:4F  1     7    scheduled, own windows
#   S336    L8-IO-5    91:E0:F0:00:01:50  1     7    scheduled, own windows
#   S337    L8-PLC     91:E0:F0:00:01:51  1     7    scheduled, own windows
#   S338    L8-CAM-6   91:E0:F0:00:01:52  1     7    scheduled, own windows
#   S339    L8-IO-6    91:E0:F0:00:01:53  1     7    scheduled, own windows
#   S340    L8-AGV-7   91:E0:F0:00:01:54  1     7    scheduled, own windows
#   S341    L8-PLC     91:E0:F0:00:01:55  1     7    scheduled, own windows
#   S342    L8-CAM-7   91:E0:F0:00:01:56  1     7    scheduled, own windows
#   S343    L8-IO-7    91:E0:F0:00:01:57  1     7    scheduled, own windows
#   S344    L8-PLC     91:E0:F0:00:01:58  1     7    scheduled, own windows
#   S345    L8-PLC     91:E0:F0:00:01:59  1     7    scheduled, own windows
#   S346    L8-DRV-8A  91:E0:F0:00:01:5A  1     7    scheduled, own windows
#   S347    L8-DRV-8B  91:E0:F0:00:01:5B  1     7    scheduled, own windows
#   S348    L8-IO-8    91:E0:F0:00:01:5C  1     7    scheduled, own windows
#   S349    L8-PLC     91:E0:F0:00:01:5D  1     7    scheduled, own windows
#   S350    L8-HMI     91:E0:F0:00:01:5E  1     7    scheduled, own windows
#   S351    L8-PLC     91:E0:F0:00:01:5F  1     7    scheduled, own windows
#   S352    L8-EDGE    91:E0:F0:00:01:60  1     7    scheduled, own windows
#   S353    L1-PLC     91:E0:F0:00:01:61  1     7    scheduled, own windows
#   S354    MES        91:E0:F0:00:01:62  1     7    scheduled, own windows
#   S355    L1-EDGE    91:E0:F0:00:01:63  1     7    scheduled, own windows
#   S356    L1-PLC     91:E0:F0:00:01:64  1     7    scheduled, own windows
#   S357    L2-PLC     91:E0:F0:00:01:65  1     7    scheduled, own windows
#   S358    MES        91:E0:F0:00:01:66  1     7    scheduled, own windows
#   S359    L2-EDGE    91:E0:F0:00:01:67  1     7    scheduled, own windows
#   S360    L2-PLC     91:E0:F0:00:01:68  1     7    scheduled, own windows
#   S361    L3-PLC     91:E0:F0:00:01:69  1     7    scheduled, own windows
#   S362    MES        91:E0:F0:00:01:6A  1     7    scheduled, own windows
#   S363    L3-EDGE    91:E0:F0:00:01:6B  1     7    scheduled, own windows
#   S364    L3-PLC     91:E0:F0:00:01:6C  1     7    scheduled, own windows
#   S365    L4-PLC     91:E0:F0:00:01:6D  1     7    scheduled, own windows
#   S366    MES        91:E0:F0:00:01:6E  1     7    scheduled, own windows
#   S367    L4-EDGE    91:E0:F0:00:01:6F  1     7    scheduled, own windows
#   S368    L4-PLC     91:E0:F0:00:01:70  1     7    scheduled, own windows
#   S369    L5-PLC     91:E0:F0:00:01:71  1     7    scheduled, own windows
#   S370    MES        91:E0:F0:00:01:72  1     7    scheduled, own windows
#   S371    L5-EDGE    91:E0:F0:00:01:73  1     7    scheduled, own windows
#   S372    L5-PLC     91:E0:F0:00:01:74  1     7    scheduled, own windows
#   S373    L6-PLC     91:E0:F0:00:01:75  1     7    scheduled, own windows
#   S374    MES        91:E0:F0:00:01:76  1     7    scheduled, own windows
#   S375    L6-EDGE    91:E0:F0:00:01:77  1     7    scheduled, own windows
#   S376    L6-PLC     91:E0:F0:00:01:78  1     7    scheduled, own windows
#   S377    L7-PLC     91:E0:F0:00:01:79  1     7    scheduled, own windows
#   S378    MES        91:E0:F0:00:01:7A  1     7    scheduled, own windows
#   S379    L7-EDGE    91:E0:F0:00:01:7B  1     7    scheduled, own windows
#   S380    L7-PLC     91:E0:F0:00:01:7C  1     7    scheduled, own windows
#   S381    L8-PLC     91:E0:F0:00:01:7D  1     7    scheduled, own windows
#   S382    MES        91:E0:F0:00:01:7E  1     7    scheduled, own windows
#   S383    L8-EDGE    91:E0:F0:00:01:7F  1     7    scheduled, own windows
#   S384    L8-PLC     91:E0:F0:00:01:80  1     7    scheduled, own windows
# 
# When each talker sends: its frames start at these offsets after the start of every cycle (base time + whole cycles),
# within a window of the given length. Talkers that run the gate list of their own port above do this by themselves.
#   stream  talker port   window   sends at
#   S1      L1-PLC-p2     672 ns   1000 ns, then every 1000000 ns (2 per cycle)
#   S2      L1-PLC-p2     672 ns   6000 ns, then every 1000000 ns (2 per cycle)
#   S3      L1-DRV-1A-p1  6720 ns  1000 ns, then every 1000000 ns (2 per cycle)
#   S4      L1-DRV-1B-p1  6720 ns  6000 ns, then every 1000000 ns (2 per cycle)
#   S5      L1-IO-1-p1    11840 ns  44464 ns, then every 1000000 ns (2 per cycle)
#   S6      L1-PLC-2-p3   672 ns   85513 ns, then every 250000 ns (8 per cycle)
#   S7      L1-DRV-2-p0   6720 ns  1000 ns, then every 250000 ns (8 per cycle)
#   S8      L1-IO-2-p1    11840 ns  1000 ns, then every 1000000 ns (2 per cycle)
#   S9      L1-SIO-2-p1   6720 ns  72546 ns, then every 1000000 ns (2 per cycle)
#   S10     L1-SPLC-p0    6720 ns  35392 ns, then every 1000000 ns (2 per cycle)
#   S11     L1-PLC-p2     2208 ns  19464 ns, then every 1000000 ns (2 per cycle)
#   S12     L1-PLC-2-p3   2208 ns  83305 ns, then every 1000000 ns (2 per cycle)
#   S13     L1-PLC-3-p3   672 ns   46176 ns, then every 250000 ns (8 per cycle)
#   S14     L1-DRV-3-p0   6720 ns  1000 ns, then every 250000 ns (8 per cycle)
#   S15     L1-IO-3-p1    11840 ns  1000 ns, then every 1000000 ns (2 per cycle)
#   S16     L1-SIO-3-p1   6720 ns  3356 ns, then every 1000000 ns (2 per cycle)
#   S17     L1-SPLC-p0    6720 ns  21952 ns, then every 1000000 ns (2 per cycle)
#   S18     L1-PLC-p2     2208 ns  47088 ns, then every 1000000 ns (2 per cycle)
#   S19     L1-PLC-3-p3   2208 ns  37371 ns, then every 1000000 ns (2 per cycle)
#   S20     L1-PLC-p2     2208 ns  13880 ns, then every 1000000 ns (2 per cycle)
#   S21     L1-RC-4-p0    2208 ns  7917 ns, then every 1000000 ns (2 per cycle)
#   S22     L1-CAM-4-p1   4256 ns  1000 ns, then every 1000000 ns (2 per cycle)
#   S23     L1-LC-4-p1    6720 ns  24022 ns, then every 1000000 ns (2 per cycle)
#   S24     L1-SPLC-p0    6720 ns  28672 ns, then every 1000000 ns (2 per cycle)
#   S25     L1-IO-4-p0    11840 ns  12366 ns, then every 1000000 ns (2 per cycle)
#   S26     L1-PLC-5-p3   672 ns   55309 ns, then every 250000 ns (8 per cycle)
#   S27     L1-DRV-5-p1   6720 ns  1000 ns, then every 250000 ns (8 per cycle)
#   S28     L1-IO-5-p0    11840 ns  1000 ns, then every 1000000 ns (2 per cycle)
#   S29     L1-SIO-5-p0   6720 ns  40110 ns, then every 1000000 ns (2 per cycle)
#   S30     L1-SPLC-p0    6720 ns  15232 ns, then every 1000000 ns (2 per cycle)
#   S31     L1-PLC-p2     2208 ns  24744 ns, then every 1000000 ns (2 per cycle)
#   S32     L1-PLC-5-p3   2208 ns  53101 ns, then every 1000000 ns (2 per cycle)
#   S33     L1-PLC-p2     2208 ns  35112 ns, then every 1000000 ns (2 per cycle)
#   S34     L1-RC-6-p0    2208 ns  18275 ns, then every 1000000 ns (2 per cycle)
#   S35     L1-CAM-6-p0   4256 ns  1000 ns, then every 1000000 ns (2 per cycle)
#   S36     L1-LC-6-p0    6720 ns  62004 ns, then every 1000000 ns (2 per cycle)
#   S37     L1-SPLC-p0    6720 ns  42112 ns, then every 1000000 ns (2 per cycle)
#   S38     L1-IO-6-p0    11840 ns  43812 ns, then every 1000000 ns (2 per cycle)
#   S39     L1-TST-7-p0   2208 ns  88305 ns
#   S40     L1-CAM-7-p0   12160 ns  18681 ns, then every 500000 ns (4 per cycle)
#   S41     L1-IO-7-p0    11840 ns  65706 ns, then every 1000000 ns (2 per cycle)
#   S42     L1-PLC-p2     672 ns   16088 ns, then every 1000000 ns (2 per cycle)
#   S43     L1-PLC-p2     672 ns   6672 ns, then every 1000000 ns (2 per cycle)
#   S44     L1-DRV-8A-p0  6720 ns  551576 ns, then every 1000000 ns (2 per cycle)
#   S45     L1-DRV-8B-p0  6720 ns  16000 ns, then every 1000000 ns (2 per cycle)
#   S46     L1-IO-8-p0    11840 ns  75040 ns, then every 1000000 ns (2 per cycle)
#   S47     L1-PLC-p2     8160 ns  26952 ns
#   S48     L1-HMI-p1     1184 ns  110020 ns
#   S49     L1-PLC-p2     4256 ns  42832 ns
#   S50     L1-EDGE-p0    2208 ns  104031 ns
#   S51     L2-PLC-p1     672 ns   1000 ns, then every 1000000 ns (2 per cycle)
#   S52     L2-PLC-p1     672 ns   6000 ns, then every 1000000 ns (2 per cycle)
#   S53     L2-DRV-1A-p1  6720 ns  1000 ns, then every 1000000 ns (2 per cycle)
#   S54     L2-DRV-1B-p1  6720 ns  6000 ns, then every 1000000 ns (2 per cycle)
#   S55     L2-IO-1-p1    11840 ns  72480 ns, then every 1000000 ns (2 per cycle)
#   S56     L2-PLC-p1     2208 ns  36504 ns, then every 1000000 ns (2 per cycle)
#   S57     L2-RC-2-p1    2208 ns  38633 ns, then every 1000000 ns (2 per cycle)
#   S58     L2-RC-2-p1    1184 ns  40841 ns, then every 1000000 ns (2 per cycle)
#   S59     L2-WC-2-p0    4256 ns  564553 ns
#   S60     L2-SIO-2-p1   6720 ns  80498 ns, then every 1000000 ns (2 per cycle)
#   S61     L2-IO-2-p0    11840 ns  57122 ns, then every 1000000 ns (2 per cycle)
#   S62     L2-PLC-p1     2208 ns  14464 ns, then every 1000000 ns (2 per cycle)
#   S63     L2-RC-3-p1    2208 ns  23275 ns, then every 1000000 ns (2 per cycle)
#   S64     L2-RC-3-p1    1184 ns  25483 ns, then every 1000000 ns (2 per cycle)
#   S65     L2-WC-3-p0    4256 ns  80571 ns
#   S66     L2-SIO-3-p1   6720 ns  3356 ns, then every 1000000 ns (2 per cycle)
#   S67     L2-IO-3-p0    11840 ns  42724 ns, then every 1000000 ns (2 per cycle)
#   S68     L2-PLC-p1     2208 ns  9464 ns, then every 1000000 ns (2 per cycle)
#   S69     L2-RC-4-p0    2208 ns  7917 ns, then every 1000000 ns (2 per cycle)
#   S70     L2-CAM-4-p1   4256 ns  1000 ns, then every 1000000 ns (2 per cycle)
#   S71     L2-LC-4-p1    6720 ns  39022 ns, then every 1000000 ns (2 per cycle)
#   S72     L2-SPLC-p0    6720 ns  21488 ns, then every 1000000 ns (2 per cycle)
#   S73     L2-IO-4-p0    11840 ns  27366 ns, then every 1000000 ns (2 per cycle)
#   S74     L2-PLC-p1     2208 ns  11672 ns, then every 1000000 ns (2 per cycle)
#   S75     L2-RC-5-p0    2208 ns  12917 ns, then every 1000000 ns (2 per cycle)
#   S76     L2-RC-5-p0    1184 ns  15125 ns, then every 1000000 ns (2 per cycle)
#   S77     L2-WC-5-p0    4256 ns  80421 ns
#   S78     L2-SIO-5-p0   6720 ns  55110 ns, then every 1000000 ns (2 per cycle)
#   S79     L2-IO-5-p0    11840 ns  43454 ns, then every 1000000 ns (2 per cycle)
#   S80     L2-PLC-p1     2208 ns  16672 ns, then every 1000000 ns (2 per cycle)
#   S81     L2-RC-6-p0    2208 ns  28275 ns, then every 1000000 ns (2 per cycle)
#   S82     L2-RC-6-p0    1184 ns  30483 ns, then every 1000000 ns (2 per cycle)
#   S83     L2-WC-6-p0    4256 ns  92827 ns
#   S84     L2-SIO-6-p0   6720 ns  69956 ns, then every 1000000 ns (2 per cycle)
#   S85     L2-IO-6-p0    11840 ns  58812 ns, then every 1000000 ns (2 per cycle)
#   S86     L2-TST-7-p0   2208 ns  92281 ns
#   S87     L2-CAM-7-p0   12160 ns  28681 ns, then every 500000 ns (4 per cycle)
#   S88     L2-IO-7-p0    11840 ns  73658 ns, then every 1000000 ns (2 per cycle)
#   S89     L2-PLC-p1     672 ns   1672 ns, then every 1000000 ns (2 per cycle)
#   S90     L2-PLC-p1     672 ns   6672 ns, then every 1000000 ns (2 per cycle)
#   S91     L2-DRV-8A-p0  6720 ns  561576 ns, then every 1000000 ns (2 per cycle)
#   S92     L2-DRV-8B-p0  6720 ns  16000 ns, then every 1000000 ns (2 per cycle)
#   S93     L2-IO-8-p0    11840 ns  82992 ns, then every 1000000 ns (2 per cycle)
#   S94     L2-PLC-p1     8160 ns  1018880 ns
#   S95     L2-HMI-p1     1184 ns  1000 ns
#   S96     L2-PLC-p1     4256 ns  996744 ns
#   S97     L2-EDGE-p0    2208 ns  117822 ns
#   S98     L3-PLC-p2     672 ns   1672 ns, then every 1000000 ns (2 per cycle)
#   S99     L3-PLC-p2     672 ns   6672 ns, then every 1000000 ns (2 per cycle)
#   S100    L3-DRV-1A-p1  6720 ns  14822 ns, then every 1000000 ns (2 per cycle)
#   S101    L3-DRV-1B-p1  6720 ns  19822 ns, then every 1000000 ns (2 per cycle)
#   S102    L3-IO-1-p1    11840 ns  76766 ns, then every 1000000 ns (2 per cycle)
#   S103    L3-PLC-p2     2208 ns  20136 ns, then every 1000000 ns (2 per cycle)
#   S104    L3-RC-2-p1    2208 ns  38991 ns, then every 1000000 ns (2 per cycle)
#   S105    L3-TMP-2-p1   6720 ns  108184 ns
#   S106    L3-IO-2-p1    11840 ns  52416 ns, then every 1000000 ns (2 per cycle)
#   S107    L3-PLC-p2     2208 ns  15136 ns, then every 1000000 ns (2 per cycle)
#   S108    L3-RC-3-p1    2208 ns  28633 ns, then every 1000000 ns (2 per cycle)
#   S109    L3-TMP-3-p1   6720 ns  99362 ns
#   S110    L3-IO-3-p1    11840 ns  43082 ns, then every 1000000 ns (2 per cycle)
#   S111    L3-PLC-p2     2208 ns  10136 ns, then every 1000000 ns (2 per cycle)
#   S112    L3-RC-4-p0    2208 ns  13275 ns, then every 1000000 ns (2 per cycle)
#   S113    L3-CAM-4-p1   4256 ns  1000 ns, then every 1000000 ns (2 per cycle)
#   S114    L3-LC-4-p1    6720 ns  39380 ns, then every 1000000 ns (2 per cycle)
#   S115    L3-SPLC-p0    6720 ns  22160 ns, then every 1000000 ns (2 per cycle)
#   S116    L3-IO-4-p0    11840 ns  27724 ns, then every 1000000 ns (2 per cycle)
#   S117    L3-PLC-p2     2208 ns  12344 ns, then every 1000000 ns (2 per cycle)
#   S118    L3-RC-5-p0    2208 ns  18275 ns, then every 1000000 ns (2 per cycle)
#   S119    L3-TMP-5-p0   6720 ns  80932 ns
#   S120    L3-IO-5-p0    11840 ns  48764 ns, then every 1000000 ns (2 per cycle)
#   S121    L3-TST-6-p0   2208 ns  94281 ns
#   S122    L3-CAM-6-p0   12160 ns  18681 ns, then every 500000 ns (4 per cycle)
#   S123    L3-IO-6-p0    11840 ns  58098 ns, then every 1000000 ns (2 per cycle)
#   S124    L3-PLC-p2     672 ns   1000 ns, then every 1000000 ns (2 per cycle)
#   S125    L3-PLC-p2     672 ns   6000 ns, then every 1000000 ns (2 per cycle)
#   S126    L3-DRV-7A-p0  6720 ns  563064 ns, then every 1000000 ns (2 per cycle)
#   S127    L3-DRV-7B-p0  6720 ns  6000 ns, then every 1000000 ns (2 per cycle)
#   S128    L3-IO-7-p0    11840 ns  67432 ns, then every 1000000 ns (2 per cycle)
#   S129    L3-AGV-8-p0   2208 ns  119997 ns
#   S130    L3-PLC-p2     2208 ns  17344 ns
#   S131    L3-CAM-8-p0   2208 ns  1000 ns, then every 1000000 ns (2 per cycle)
#   S132    L3-IO-8-p0    11840 ns  81766 ns, then every 1000000 ns (2 per cycle)
#   S133    L3-PLC-p2     8160 ns  22344 ns
#   S134    L3-HMI-p1     1184 ns  136354 ns
#   S135    L3-PLC-p2     4256 ns  95028 ns
#   S136    L3-EDGE-p0    2208 ns  1000 ns
#   S137    L4-AGV-1-p1   2208 ns  112515 ns
#   S138    L4-PLC-p1     2208 ns  6672 ns
#   S139    L4-CAM-1-p1   2208 ns  102515 ns, then every 1000000 ns (2 per cycle)
#   S140    L4-IO-1-p1    11840 ns  45060 ns, then every 1000000 ns (2 per cycle)
#   S141    L4-CNC-2-p1   672 ns   56557 ns, then every 250000 ns (8 per cycle)
#   S142    L4-DRV-2-p1   6720 ns  1000 ns, then every 250000 ns (8 per cycle)
#   S143    L4-PLC-p1     2208 ns  26672 ns, then every 1000000 ns (2 per cycle)
#   S144    L4-CNC-2-p1   2208 ns  54349 ns, then every 1000000 ns (2 per cycle)
#   S145    L4-IO-2-p1    11840 ns  28678 ns, then every 1000000 ns (2 per cycle)
#   S146    L4-CNC-3-p1   672 ns   40175 ns, then every 250000 ns (8 per cycle)
#   S147    L4-DRV-3-p1   6720 ns  1000 ns, then every 250000 ns (8 per cycle)
#   S148    L4-PLC-p1     2208 ns  21672 ns, then every 1000000 ns (2 per cycle)
#   S149    L4-CNC-3-p1   2208 ns  37967 ns, then every 1000000 ns (2 per cycle)
#   S150    L4-IO-3-p1    11840 ns  19344 ns, then every 1000000 ns (2 per cycle)
#   S151    L4-PLC-p1     2208 ns  1672 ns, then every 1000000 ns (2 per cycle)
#   S152    L4-RC-4-p0    2208 ns  10561 ns, then every 1000000 ns (2 per cycle)
#   S153    L4-CAM-4-p1   4256 ns  1000 ns, then every 1000000 ns (2 per cycle)
#   S154    L4-LC-4-p1    6720 ns  1000 ns, then every 1000000 ns (2 per cycle)
#   S155    L4-SPLC-p0    6720 ns  8304 ns, then every 1000000 ns (2 per cycle)
#   S156    L4-IO-4-p0    11840 ns  10010 ns, then every 1000000 ns (2 per cycle)
#   S157    L4-CNC-5-p1   672 ns   68649 ns, then every 250000 ns (8 per cycle)
#   S158    L4-DRV-5-p0   6720 ns  1000 ns, then every 250000 ns (8 per cycle)
#   S159    L4-PLC-p1     2208 ns  19464 ns, then every 1000000 ns (2 per cycle)
#   S160    L4-CNC-5-p1   2208 ns  66441 ns, then every 1000000 ns (2 per cycle)
#   S161    L4-IO-5-p0    11840 ns  47818 ns, then every 1000000 ns (2 per cycle)
#   S162    L4-PLC-p1     672 ns   1000 ns, then every 500000 ns (4 per cycle)
#   S163    L4-PLC-p1     672 ns   6000 ns, then every 500000 ns (4 per cycle)
#   S164    L4-DRV-6A-p0  6720 ns  1000 ns, then every 500000 ns (4 per cycle)
#   S165    L4-DRV-6B-p0  6720 ns  6000 ns, then every 500000 ns (4 per cycle)
#   S166    L4-CAM-6-p0   12160 ns  5575 ns, then every 500000 ns (4 per cycle)
#   S167    L4-IO-6-p0    11840 ns  57152 ns, then every 1000000 ns (2 per cycle)
#   S168    L4-TST-7-p0   2208 ns  102157 ns
#   S169    L4-CAM-7-p0   12160 ns  33045 ns, then every 500000 ns (4 per cycle)
#   S170    L4-IO-7-p0    11840 ns  74558 ns, then every 1000000 ns (2 per cycle)
#   S171    L4-PLC-p1     672 ns   26000 ns, then every 1000000 ns (2 per cycle)
#   S172    L4-PLC-p1     672 ns   15928 ns, then every 1000000 ns (2 per cycle)
#   S173    L4-DRV-8A-p0  6720 ns  565940 ns, then every 1000000 ns (2 per cycle)
#   S174    L4-DRV-8B-p0  6720 ns  18644 ns, then every 1000000 ns (2 per cycle)
#   S175    L4-IO-8-p0    11840 ns  83892 ns, then every 1000000 ns (2 per cycle)
#   S176    L4-PLC-p1     8160 ns  28880 ns
#   S177    L4-HMI-p1     1184 ns  128872 ns
#   S178    L4-PLC-p1     4256 ns  11672 ns
#   S179    L4-EDGE-p0    2208 ns  1000 ns
#   S180    L5-PLC-p2     672 ns   11000 ns, then every 1000000 ns (2 per cycle)
#   S181    L5-PLC-p2     672 ns   16000 ns, then every 1000000 ns (2 per cycle)
#   S182    L5-DRV-1A-p1  6720 ns  582916 ns, then every 1000000 ns (2 per cycle)
#   S183    L5-DRV-1B-p1  6720 ns  18644 ns, then every 1000000 ns (2 per cycle)
#   S184    L5-IO-1-p1    11840 ns  92796 ns, then every 1000000 ns (2 per cycle)
#   S185    L5-PLC-p2     2208 ns  19464 ns, then every 1000000 ns (2 per cycle)
#   S186    L5-RC-2-p0    2208 ns  42813 ns, then every 1000000 ns (2 per cycle)
#   S187    L5-CAM-2-p1   4256 ns  1000 ns, then every 1000000 ns (2 per cycle)
#   S188    L5-LC-2-p1    6720 ns  33102 ns, then every 1000000 ns (2 per cycle)
#   S189    L5-SPLC-p0    6720 ns  26952 ns, then every 1000000 ns (2 per cycle)
#   S190    L5-IO-2-p1    11840 ns  83462 ns, then every 1000000 ns (2 per cycle)
#   S191    L5-PLC-p2     672 ns   1000 ns, then every 500000 ns (4 per cycle)
#   S192    L5-PLC-p2     672 ns   6000 ns, then every 500000 ns (4 per cycle)
#   S193    L5-DRV-3A-p1  6720 ns  1000 ns, then every 500000 ns (4 per cycle)
#   S194    L5-DRV-3B-p1  6720 ns  6000 ns, then every 500000 ns (4 per cycle)
#   S195    L5-CAM-3-p0   12160 ns  34711 ns, then every 500000 ns (4 per cycle)
#   S196    L5-IO-3-p0    11840 ns  74128 ns, then every 1000000 ns (2 per cycle)
#   S197    L5-TST-4-p1   2208 ns  91369 ns
#   S198    L5-CAM-4-p1   12160 ns  7241 ns, then every 500000 ns (4 per cycle)
#   S199    L5-IO-4-p1    11840 ns  64794 ns, then every 1000000 ns (2 per cycle)
#   S200    L5-PLC-p2     2208 ns  11672 ns, then every 1000000 ns (2 per cycle)
#   S201    L5-RC-5-p0    2208 ns  22097 ns, then every 1000000 ns (2 per cycle)
#   S202    L5-CAM-5-p0   4256 ns  1000 ns, then every 1000000 ns (2 per cycle)
#   S203    L5-LC-5-p0    6720 ns  83610 ns, then every 1000000 ns (2 per cycle)
#   S204    L5-SPLC-p0    6720 ns  20232 ns, then every 1000000 ns (2 per cycle)
#   S205    L5-IO-5-p0    11840 ns  31546 ns, then every 1000000 ns (2 per cycle)
#   S206    L5-PLC-p2     2208 ns  16672 ns, then every 1000000 ns (2 per cycle)
#   S207    L5-RC-6-p0    2208 ns  32455 ns, then every 1000000 ns (2 per cycle)
#   S208    L5-RC-6-p0    1184 ns  34663 ns, then every 1000000 ns (2 per cycle)
#   S209    L5-WC-6-p0    4256 ns  102631 ns
#   S210    L5-SIO-6-p0   6720 ns  36000 ns, then every 1000000 ns (2 per cycle)
#   S211    L5-IO-6-p0    11840 ns  40880 ns, then every 1000000 ns (2 per cycle)
#   S212    L5-TST-7-p0   2208 ns  107085 ns
#   S213    L5-CAM-7-p0   12160 ns  62181 ns, then every 500000 ns (4 per cycle)
#   S214    L5-IO-7-p0    11840 ns  50214 ns, then every 1000000 ns (2 per cycle)
#   S215    L5-PLC-p2     672 ns   1672 ns, then every 1000000 ns (2 per cycle)
#   S216    L5-PLC-p2     672 ns   6672 ns, then every 1000000 ns (2 per cycle)
#   S217    L5-DRV-8A-p0  6720 ns  595076 ns, then every 1000000 ns (2 per cycle)
#   S218    L5-DRV-8B-p0  6720 ns  28644 ns, then every 1000000 ns (2 per cycle)
#   S219    L5-IO-8-p0    11840 ns  59548 ns, then every 1000000 ns (2 per cycle)
#   S220    L5-PLC-p2     8160 ns  21672 ns
#   S221    L5-HMI-p1     1184 ns  123800 ns
#   S222    L5-PLC-p2     4256 ns  66506 ns
#   S223    L5-EDGE-p0    2208 ns  1000 ns
#   S224    L6-PLC-p1     672 ns   70684 ns, then every 1000000 ns (2 per cycle)
#   S225    L6-PLC-p1     672 ns   25416 ns, then every 1000000 ns (2 per cycle)
#   S226    L6-DRV-1A-p1  6720 ns  27466 ns, then every 1000000 ns (2 per cycle)
#   S227    L6-DRV-1B-p1  6720 ns  32466 ns, then every 1000000 ns (2 per cycle)
#   S228    L6-IO-1-p1    11840 ns  77874 ns, then every 1000000 ns (2 per cycle)
#   S229    L6-PLC-p1     672 ns   11000 ns, then every 500000 ns (4 per cycle)
#   S230    L6-PLC-p1     672 ns   16000 ns, then every 500000 ns (4 per cycle)
#   S231    L6-DRV-2A-p1  6720 ns  1000 ns, then every 500000 ns (4 per cycle)
#   S232    L6-DRV-2B-p1  6720 ns  18644 ns, then every 500000 ns (4 per cycle)
#   S233    L6-CAM-2-p0   12160 ns  74419 ns, then every 500000 ns (4 per cycle)
#   S234    L6-IO-2-p0    11840 ns  107860 ns, then every 1000000 ns (2 per cycle)
#   S235    L6-PLC-p1     2208 ns  29464 ns, then every 1000000 ns (2 per cycle)
#   S236    L6-RC-3-p0    2208 ns  39741 ns, then every 1000000 ns (2 per cycle)
#   S237    L6-CAM-3-p1   4256 ns  1000 ns, then every 1000000 ns (2 per cycle)
#   S238    L6-LC-3-p1    6720 ns  29822 ns, then every 1000000 ns (2 per cycle)
#   S239    L6-SPLC-p0    6720 ns  34560 ns, then every 1000000 ns (2 per cycle)
#   S240    L6-IO-3-p0    11840 ns  98526 ns, then every 1000000 ns (2 per cycle)
#   S241    L6-PLC-p1     672 ns   1000 ns, then every 500000 ns (4 per cycle)
#   S242    L6-PLC-p1     672 ns   6000 ns, then every 500000 ns (4 per cycle)
#   S243    L6-DRV-4A-p1  6720 ns  1000 ns, then every 500000 ns (4 per cycle)
#   S244    L6-DRV-4B-p1  6720 ns  6000 ns, then every 500000 ns (4 per cycle)
#   S245    L6-CAM-4-p0   12160 ns  19479 ns, then every 500000 ns (4 per cycle)
#   S246    L6-IO-4-p0    11840 ns  89192 ns, then every 1000000 ns (2 per cycle)
#   S247    L6-PLC-5-p1   672 ns   46591 ns, then every 250000 ns (8 per cycle)
#   S248    L6-DRV-5-p0   6720 ns  1000 ns, then every 250000 ns (8 per cycle)
#   S249    L6-IO-5-p0    11840 ns  1000 ns, then every 1000000 ns (2 per cycle)
#   S250    L6-SIO-5-p0   6720 ns  583688 ns, then every 1000000 ns (2 per cycle)
#   S251    L6-SPLC-p0    6720 ns  13696 ns, then every 1000000 ns (2 per cycle)
#   S252    L6-PLC-p1     2208 ns  23208 ns, then every 1000000 ns (2 per cycle)
#   S253    L6-PLC-5-p1   2208 ns  44383 ns, then every 1000000 ns (2 per cycle)
#   S254    L6-TST-6-p0   2208 ns  115101 ns
#   S255    L6-CAM-6-p0   12160 ns  46949 ns, then every 500000 ns (4 per cycle)
#   S256    L6-IO-6-p0    11840 ns  81366 ns, then every 1000000 ns (2 per cycle)
#   S257    L6-PLC-p1     2208 ns  11672 ns, then every 1000000 ns (2 per cycle)
#   S258    L6-RC-7-p0    2208 ns  50099 ns, then every 1000000 ns (2 per cycle)
#   S259    L6-CAM-7-p0   4256 ns  1000 ns, then every 1000000 ns (2 per cycle)
#   S260    L6-LC-7-p0    6720 ns  598052 ns, then every 1000000 ns (2 per cycle)
#   S261    L6-SPLC-p0    6720 ns  27840 ns, then every 1000000 ns (2 per cycle)
#   S262    L6-IO-7-p0    11840 ns  52500 ns, then every 1000000 ns (2 per cycle)
#   S263    L6-PLC-p1     672 ns   1672 ns, then every 1000000 ns (2 per cycle)
#   S264    L6-PLC-p1     672 ns   6672 ns, then every 1000000 ns (2 per cycle)
#   S265    L6-DRV-8A-p0  6720 ns  37466 ns, then every 1000000 ns (2 per cycle)
#   S266    L6-DRV-8B-p0  6720 ns  42466 ns, then every 1000000 ns (2 per cycle)
#   S267    L6-IO-8-p0    11840 ns  61834 ns, then every 1000000 ns (2 per cycle)
#   S268    L6-PLC-p1     8160 ns  39200 ns
#   S269    L6-HMI-p1     1184 ns  1000 ns
#   S270    L6-PLC-p1     4256 ns  16672 ns
#   S271    L6-EDGE-p0    2208 ns  96865 ns
#   S272    L7-AGV-1-p1   2208 ns  114753 ns
#   S273    L7-PLC-p2     2208 ns  27536 ns
#   S274    L7-CAM-1-p1   2208 ns  53529 ns, then every 1000000 ns (2 per cycle)
#   S275    L7-IO-1-p1    11840 ns  34906 ns, then every 1000000 ns (2 per cycle)
#   S276    L7-PLC-p2     2208 ns  9464 ns, then every 1000000 ns (2 per cycle)
#   S277    L7-RC-2-p0    2208 ns  23171 ns, then every 1000000 ns (2 per cycle)
#   S278    L7-CAM-2-p1   4256 ns  1000 ns, then every 1000000 ns (2 per cycle)
#   S279    L7-LC-2-p1    6720 ns  1000 ns, then every 1000000 ns (2 per cycle)
#   S280    L7-SPLC-p0    6720 ns  13024 ns, then every 1000000 ns (2 per cycle)
#   S281    L7-IO-2-p1    11840 ns  25572 ns, then every 1000000 ns (2 per cycle)
#   S282    L7-PLC-p2     4256 ns  20488 ns
#   S283    L7-CAM-3-p1   2208 ns  89037 ns, then every 1000000 ns (2 per cycle)
#   S284    L7-IO-3-p1    11840 ns  555302 ns, then every 1000000 ns (2 per cycle)
#   S285    L7-PLC-p2     672 ns   1000 ns, then every 500000 ns (4 per cycle)
#   S286    L7-PLC-p2     672 ns   6000 ns, then every 500000 ns (4 per cycle)
#   S287    L7-DRV-4A-p1  6720 ns  1000 ns, then every 500000 ns (4 per cycle)
#   S288    L7-DRV-4B-p1  6720 ns  6000 ns, then every 500000 ns (4 per cycle)
#   S289    L7-CAM-4-p0   12160 ns  5575 ns, then every 500000 ns (4 per cycle)
#   S290    L7-IO-4-p0    11840 ns  50968 ns, then every 1000000 ns (2 per cycle)
#   S291    L7-TST-5-p0   2208 ns  88679 ns
#   S292    L7-CAM-5-p0   12160 ns  17735 ns, then every 500000 ns (4 per cycle)
#   S293    L7-IO-5-p0    11840 ns  63128 ns, then every 1000000 ns (2 per cycle)
#   S294    L7-TST-6-p0   2208 ns  99037 ns
#   S295    L7-CAM-6-p0   12160 ns  7909 ns, then every 500000 ns (4 per cycle)
#   S296    L7-IO-6-p0    11840 ns  72462 ns, then every 1000000 ns (2 per cycle)
#   S297    L7-PLC-p2     2208 ns  11672 ns, then every 1000000 ns (2 per cycle)
#   S298    L7-RC-7-p0    2208 ns  28171 ns, then every 1000000 ns (2 per cycle)
#   S299    L7-CAM-7-p0   4256 ns  1000 ns, then every 1000000 ns (2 per cycle)
#   S300    L7-LC-7-p0    6720 ns  7720 ns, then every 1000000 ns (2 per cycle)
#   S301    L7-SPLC-p0    6720 ns  19744 ns, then every 1000000 ns (2 per cycle)
#   S302    L7-IO-7-p0    11840 ns  81796 ns, then every 1000000 ns (2 per cycle)
#   S303    L7-PLC-p2     672 ns   1672 ns, then every 1000000 ns (2 per cycle)
#   S304    L7-PLC-p2     672 ns   6672 ns, then every 1000000 ns (2 per cycle)
#   S305    L7-DRV-8A-p0  6720 ns  556114 ns, then every 1000000 ns (2 per cycle)
#   S306    L7-DRV-8B-p0  6720 ns  581250 ns, then every 1000000 ns (2 per cycle)
#   S307    L7-IO-8-p0    11840 ns  50994 ns, then every 1000000 ns (2 per cycle)
#   S308    L7-PLC-p2     8160 ns  34000 ns
#   S309    L7-HMI-p1     1184 ns  1000 ns
#   S310    L7-PLC-p2     4256 ns  13880 ns
#   S311    L7-EDGE-p0    2208 ns  125121 ns
#   S312    L8-PLC-p1     672 ns   11000 ns, then every 1000000 ns (2 per cycle)
#   S313    L8-PLC-p1     672 ns   43208 ns, then every 1000000 ns (2 per cycle)
#   S314    L8-DRV-1A-p1  6720 ns  1000 ns, then every 1000000 ns (2 per cycle)
#   S315    L8-DRV-1B-p1  6720 ns  6000 ns, then every 1000000 ns (2 per cycle)
#   S316    L8-IO-1-p1    11840 ns  78370 ns, then every 1000000 ns (2 per cycle)
#   S317    L8-PLC-p1     2208 ns  19464 ns, then every 1000000 ns (2 per cycle)
#   S318    L8-RC-2-p0    2208 ns  36635 ns, then every 1000000 ns (2 per cycle)
#   S319    L8-CAM-2-p1   4256 ns  1000 ns, then every 1000000 ns (2 per cycle)
#   S320    L8-LC-2-p1    6720 ns  18644 ns, then every 1000000 ns (2 per cycle)
#   S321    L8-SPLC-p0    6720 ns  25024 ns, then every 1000000 ns (2 per cycle)
#   S322    L8-IO-2-p0    11840 ns  54036 ns, then every 1000000 ns (2 per cycle)
#   S323    L8-PLC-p1     4256 ns  32488 ns
#   S324    L8-CAM-3-p1   2208 ns  66277 ns, then every 1000000 ns (2 per cycle)
#   S325    L8-IO-3-p1    11840 ns  39702 ns, then every 1000000 ns (2 per cycle)
#   S326    L8-PLC-p1     672 ns   1000 ns, then every 1000000 ns (2 per cycle)
#   S327    L8-PLC-p1     672 ns   6000 ns, then every 1000000 ns (2 per cycle)
#   S328    L8-DRV-4A-p1  6720 ns  1000 ns, then every 1000000 ns (2 per cycle)
#   S329    L8-DRV-4B-p1  6720 ns  6000 ns, then every 1000000 ns (2 per cycle)
#   S330    L8-IO-4-p1    11840 ns  25368 ns, then every 1000000 ns (2 per cycle)
#   S331    L8-PLC-p1     2208 ns  11672 ns, then every 1000000 ns (2 per cycle)
#   S332    L8-RC-5-p0    2208 ns  20919 ns, then every 1000000 ns (2 per cycle)
#   S333    L8-CAM-5-p0   4256 ns  1000 ns, then every 1000000 ns (2 per cycle)
#   S334    L8-LC-5-p0    6720 ns  4280 ns, then every 1000000 ns (2 per cycle)
#   S335    L8-SPLC-p0    6720 ns  18304 ns, then every 1000000 ns (2 per cycle)
#   S336    L8-IO-5-p0    11840 ns  30368 ns, then every 1000000 ns (2 per cycle)
#   S337    L8-PLC-p1     4256 ns  25768 ns
#   S338    L8-CAM-6-p0   2208 ns  71277 ns, then every 1000000 ns (2 per cycle)
#   S339    L8-IO-6-p0    11840 ns  44702 ns, then every 1000000 ns (2 per cycle)
#   S340    L8-AGV-7-p0   2208 ns  102659 ns
#   S341    L8-PLC-p1     2208 ns  36744 ns
#   S342    L8-CAM-7-p0   2208 ns  92659 ns, then every 1000000 ns (2 per cycle)
#   S343    L8-IO-7-p0    11840 ns  59036 ns, then every 1000000 ns (2 per cycle)
#   S344    L8-PLC-p1     672 ns   1672 ns, then every 1000000 ns (2 per cycle)
#   S345    L8-PLC-p1     672 ns   6672 ns, then every 1000000 ns (2 per cycle)
#   S346    L8-DRV-8A-p0  6720 ns  22466 ns, then every 1000000 ns (2 per cycle)
#   S347    L8-DRV-8B-p0  6720 ns  27466 ns, then every 1000000 ns (2 per cycle)
#   S348    L8-IO-8-p0    11840 ns  83370 ns, then every 1000000 ns (2 per cycle)
#   S349    L8-PLC-p1     8160 ns  51042 ns
#   S350    L8-HMI-p1     1184 ns  124374 ns
#   S351    L8-PLC-p1     4256 ns  38952 ns
#   S352    L8-EDGE-p0    2208 ns  1000 ns
#   S353    L1-PLC-p2     4256 ns  996744 ns
#   S354    MES-p1        221 ns   1000 ns
#   S355    L1-EDGE-p0    8160 ns  33348 ns
#   S356    L1-PLC-p2     2208 ns  49296 ns, then every 1000000 ns (2 per cycle)
#   S357    L2-PLC-p1     4256 ns  18880 ns
#   S358    MES-p1        221 ns   108082 ns
#   S359    L2-EDGE-p0    8160 ns  120030 ns
#   S360    L2-PLC-p1     2208 ns  34296 ns, then every 1000000 ns (2 per cycle)
#   S361    L3-PLC-p2     4256 ns  1022344 ns
#   S362    MES-p1        221 ns   125425 ns
#   S363    L3-EDGE-p0    8160 ns  24232 ns
#   S364    L3-PLC-p2     2208 ns  92820 ns, then every 1000000 ns (2 per cycle)
#   S365    L4-PLC-p1     4256 ns  996744 ns
#   S366    MES-p1        221 ns   1442 ns
#   S367    L4-EDGE-p0    8160 ns  3208 ns
#   S368    L4-PLC-p1     2208 ns  501672 ns, then every 1000000 ns (2 per cycle)
#   S369    L5-PLC-p2     4256 ns  501672 ns
#   S370    MES-p1        221 ns   1221 ns
#   S371    L5-EDGE-p0    8160 ns  15116 ns
#   S372    L5-PLC-p2     2208 ns  70762 ns, then every 1000000 ns (2 per cycle)
#   S373    L6-PLC-p1     4256 ns  34944 ns
#   S374    MES-p1        221 ns   74857 ns
#   S375    L6-EDGE-p0    8160 ns  99073 ns
#   S376    L6-PLC-p1     2208 ns  68476 ns, then every 1000000 ns (2 per cycle)
#   S377    L7-PLC-p2     4256 ns  29744 ns
#   S378    MES-p1        221 ns   58003 ns
#   S379    L7-EDGE-p0    8160 ns  127329 ns
#   S380    L7-PLC-p2     2208 ns  501672 ns, then every 1000000 ns (2 per cycle)
#   S381    L8-PLC-p1     4256 ns  46786 ns
#   S382    MES-p1        221 ns   125646 ns
#   S383    L8-EDGE-p0    8160 ns  3208 ns
#   S384    L8-PLC-p1     2208 ns  2344 ns, then every 1000000 ns (2 per cycle)
# On a Linux talker, set the socket priority (SO_PRIORITY) of each stream and map it to the PCP with
#   ip link set dev <vlan-interface> type vlan egress-qos-map <priority>:<pcp>

# DS-1A → DS-1B  ·  cycle 2000000 ns  ·  31 entries
# WARNING: 31 entries, but the tc tool takes at most 30 in one command. It ends with an error, and this port gets no gate list.
tc qdisc replace dev DS-1A-p5 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 3479 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 221 \
  sched-entry S 0x7f 32321 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 816 \
  sched-entry S 0x7f 2950 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 816 \
  sched-entry S 0x7f 2950 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 816 \
  sched-entry S 0x7f 7351 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 221 \
  sched-entry S 0x7f 18783 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 221 \
  sched-entry S 0x7f 31770 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 221 \
  sched-entry S 0x7f 16109 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 221 \
  sched-entry S 0x7f 24446 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 816 \
  sched-entry S 0x7f 901022 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 221 \
  sched-entry S 0x7f 941889 \
  flags 0x2

# DS-1A → DS-2A  ·  cycle 2000000 ns  ·  10 entries
tc qdisc replace dev DS-1A-p2 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 3258 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 221 \
  sched-entry S 0x7f 55327 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 221 \
  sched-entry S 0x7f 65967 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 221 \
  sched-entry S 0x7f 1871083 \
  flags 0x2

# DS-1A → L1-SW-0  ·  cycle 2000000 ns  ·  10 entries
tc qdisc replace dev DS-1A-p3 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 3037 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 221 \
  sched-entry S 0x7f 40485 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 221 \
  sched-entry S 0x7f 998545 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 221 \
  sched-entry S 0x7f 953568 \
  flags 0x2

# DS-1A → MES  ·  cycle 2000000 ns  ·  25 entries
tc qdisc replace dev DS-1A-p1 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 32019 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 426 \
  sched-entry S 0x7f 16856 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 426 \
  sched-entry S 0x7f 3340 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 426 \
  sched-entry S 0x7f 13908 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 426 \
  sched-entry S 0x7f 445974 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 426 \
  sched-entry S 0x7f 485960 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 426 \
  sched-entry S 0x7f 5592 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 426 \
  sched-entry S 0x7f 20414 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 426 \
  sched-entry S 0x7f 962657 \
  flags 0x2

# DS-1B → DS-1A  ·  cycle 2000000 ns  ·  19 entries
tc qdisc replace dev DS-1B-p7 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 28493 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 426 \
  sched-entry S 0x7f 11503 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 221 \
  sched-entry S 0x7f 8898 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 426 \
  sched-entry S 0x7f 13908 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 426 \
  sched-entry S 0x7f 940846 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 426 \
  sched-entry S 0x7f 29913 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 221 \
  sched-entry S 0x7f 956889 \
  flags 0x2

# DS-1B → DS-2B  ·  cycle 2000000 ns  ·  10 entries
tc qdisc replace dev DS-1B-p2 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 6800 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 221 \
  sched-entry S 0x7f 71960 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 221 \
  sched-entry S 0x7f 49334 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 221 \
  sched-entry S 0x7f 1867541 \
  flags 0x2

# DS-1B → L2-SW-0  ·  cycle 2000000 ns  ·  10 entries
tc qdisc replace dev DS-1B-p5 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 59977 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 221 \
  sched-entry S 0x7f 52008 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 221 \
  sched-entry S 0x7f 945082 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 221 \
  sched-entry S 0x7f 938568 \
  flags 0x2

# DS-1B → SCADA  ·  cycle 2000000 ns  ·  25 entries
tc qdisc replace dev DS-1B-p1 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 21231 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 816 \
  sched-entry S 0x7f 6182 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 816 \
  sched-entry S 0x7f 9658 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 816 \
  sched-entry S 0x7f 2950 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 816 \
  sched-entry S 0x7f 2950 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 816 \
  sched-entry S 0x7f 67991 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 816 \
  sched-entry S 0x7f 10675 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 816 \
  sched-entry S 0x7f 21513 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 816 \
  sched-entry S 0x7f 1840450 \
  flags 0x2

# DS-2A → DS-1A  ·  cycle 2000000 ns  ·  19 entries
tc qdisc replace dev DS-2A-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 33139 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 816 \
  sched-entry S 0x7f 2950 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 816 \
  sched-entry S 0x7f 6620 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 426 \
  sched-entry S 0x7f 100999 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 816 \
  sched-entry S 0x7f 363493 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 426 \
  sched-entry S 0x7f 515286 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 426 \
  sched-entry S 0x7f 966383 \
  flags 0x2

# DS-2A → DS-2B  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev DS-2A-p1 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 100180 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 221 \
  sched-entry S 0x7f 998545 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 221 \
  sched-entry S 0x7f 898365 \
  flags 0x2

# DS-2A → DS-3A  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev DS-2A-p2 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 6779 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 221 \
  sched-entry S 0x7f 55327 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 221 \
  sched-entry S 0x7f 1934984 \
  flags 0x2

# DS-2A → L3-SW-0  ·  cycle 2000000 ns  ·  10 entries
tc qdisc replace dev DS-2A-p3 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 130983 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 221 \
  sched-entry S 0x7f 379915 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 221 \
  sched-entry S 0x7f 998545 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 221 \
  sched-entry S 0x7f 486192 \
  flags 0x2

# DS-2B → DS-1B  ·  cycle 2000000 ns  ·  19 entries
tc qdisc replace dev DS-2B-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 17115 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 816 \
  sched-entry S 0x7f 6182 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 816 \
  sched-entry S 0x7f 20886 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 426 \
  sched-entry S 0x7f 13908 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 426 \
  sched-entry S 0x7f 51585 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 816 \
  sched-entry S 0x7f 887211 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 426 \
  sched-entry S 0x7f 991983 \
  flags 0x2

# DS-2B → DS-2A  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev DS-2B-p3 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 509032 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 221 \
  sched-entry S 0x7f 998545 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 221 \
  sched-entry S 0x7f 489513 \
  flags 0x2

# DS-2B → DS-3B  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev DS-2B-p2 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 83736 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 221 \
  sched-entry S 0x7f 49334 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 221 \
  sched-entry S 0x7f 1864020 \
  flags 0x2

# DS-2B → L4-SW-0  ·  cycle 2000000 ns  ·  10 entries
tc qdisc replace dev DS-2B-p1 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 10321 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 221 \
  sched-entry S 0x7f 91725 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 221 \
  sched-entry S 0x7f 998545 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 221 \
  sched-entry S 0x7f 895044 \
  flags 0x2

# DS-3A → DS-2A  ·  cycle 2000000 ns  ·  13 entries
tc qdisc replace dev DS-3A-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 29023 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 816 \
  sched-entry S 0x7f 12010 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 426 \
  sched-entry S 0x7f 100609 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 816 \
  sched-entry S 0x7f 363883 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 426 \
  sched-entry S 0x7f 1487055 \
  flags 0x2

# DS-3A → DS-3B  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev DS-3A-p1 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 78122 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 221 \
  sched-entry S 0x7f 998545 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 221 \
  sched-entry S 0x7f 920423 \
  flags 0x2

# DS-3A → DS-4A  ·  cycle 2000000 ns  ·  4 entries
tc qdisc replace dev DS-3A-p2 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 67082 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 221 \
  sched-entry S 0x7f 1931463 \
  flags 0x2

# DS-3A → L5-SW-0  ·  cycle 2000000 ns  ·  10 entries
tc qdisc replace dev DS-3A-p3 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 10300 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 221 \
  sched-entry S 0x7f 67402 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 221 \
  sched-entry S 0x7f 998545 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 221 \
  sched-entry S 0x7f 919388 \
  flags 0x2

# DS-3B → DS-2B  ·  cycle 2000000 ns  ·  13 entries
tc qdisc replace dev DS-3B-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 21231 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 816 \
  sched-entry S 0x7f 21276 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 426 \
  sched-entry S 0x7f 13908 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 426 \
  sched-entry S 0x7f 51195 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 816 \
  sched-entry S 0x7f 1884970 \
  flags 0x2

# DS-3B → DS-3A  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev DS-3B-p3 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 75836 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 221 \
  sched-entry S 0x7f 998545 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 221 \
  sched-entry S 0x7f 922709 \
  flags 0x2

# DS-3B → DS-4B  ·  cycle 2000000 ns  ·  4 entries
tc qdisc replace dev DS-3B-p2 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 138046 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 221 \
  sched-entry S 0x7f 1860499 \
  flags 0x2

# DS-3B → L6-SW-0  ·  cycle 2000000 ns  ·  10 entries
tc qdisc replace dev DS-3B-p1 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 81443 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 221 \
  sched-entry S 0x7f 4359 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 221 \
  sched-entry S 0x7f 992731 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 221 \
  sched-entry S 0x7f 917102 \
  flags 0x2

# DS-4A → DS-3A  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev DS-4A-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 39357 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 426 \
  sched-entry S 0x7f 100219 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 816 \
  sched-entry S 0x7f 1856714 \
  flags 0x2

# DS-4A → DS-4B  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev DS-4A-p1 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 509032 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 221 \
  sched-entry S 0x7f 998545 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 221 \
  sched-entry S 0x7f 489513 \
  flags 0x2

# DS-4A → L7-SW-0  ·  cycle 2000000 ns  ·  10 entries
tc qdisc replace dev DS-4A-p3 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 13025 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 221 \
  sched-entry S 0x7f 56123 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 221 \
  sched-entry S 0x7f 940967 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 221 \
  sched-entry S 0x7f 985520 \
  flags 0x2

# DS-4B → DS-3B  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev DS-4B-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 17115 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 816 \
  sched-entry S 0x7f 37234 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 426 \
  sched-entry S 0x7f 1941941 \
  flags 0x2

# DS-4B → DS-4A  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev DS-4B-p3 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 9704 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 221 \
  sched-entry S 0x7f 998545 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 221 \
  sched-entry S 0x7f 988841 \
  flags 0x2

# DS-4B → L8-SW-0  ·  cycle 2000000 ns  ·  10 entries
tc qdisc replace dev DS-4B-p1 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 141567 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 221 \
  sched-entry S 0x7f 369331 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 221 \
  sched-entry S 0x7f 998545 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 221 \
  sched-entry S 0x7f 486192 \
  flags 0x2

# L1-CAM-4 → L1-SW-4  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev L1-CAM-4-p1 parent root handle 100 stab overhead 24 taprio \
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

# L1-CAM-6 → L1-SW-6  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev L1-CAM-6-p0 parent root handle 100 stab overhead 24 taprio \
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

# L1-CAM-7 → L1-SW-7  ·  cycle 2000000 ns  ·  13 entries
tc qdisc replace dev L1-CAM-7-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 6345 \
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
  sched-entry S 0x7f 469159 \
  flags 0x2

# L1-DRV-1A → L1-SW-1  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev L1-DRV-1A-p1 parent root handle 100 stab overhead 24 taprio \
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

# L1-DRV-1B → L1-SW-1  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev L1-DRV-1B-p1 parent root handle 100 stab overhead 24 taprio \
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

# L1-DRV-2 → L1-SW-2  ·  cycle 2000000 ns  ·  25 entries
tc qdisc replace dev L1-DRV-2-p0 parent root handle 100 stab overhead 24 taprio \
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

# L1-DRV-3 → L1-SW-3  ·  cycle 2000000 ns  ·  25 entries
tc qdisc replace dev L1-DRV-3-p0 parent root handle 100 stab overhead 24 taprio \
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

# L1-DRV-5 → L1-SW-5  ·  cycle 2000000 ns  ·  25 entries
tc qdisc replace dev L1-DRV-5-p1 parent root handle 100 stab overhead 24 taprio \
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

# L1-DRV-8A → L1-SW-8  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev L1-DRV-8A-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 428216 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x7f 869920 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x7f 441704 \
  flags 0x2

# L1-DRV-8B → L1-SW-8  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev L1-DRV-8B-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 16000 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x7f 869920 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x7f 869920 \
  sched-entry S 0x00 107360 \
  flags 0x2

# L1-EDGE → L1-SW-0  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev L1-EDGE-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 21012 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 8160 \
  sched-entry S 0x7f 50187 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 1893761 \
  flags 0x2

# L1-HMI → L1-SW-0  ·  cycle 2000000 ns  ·  4 entries
tc qdisc replace dev L1-HMI-p1 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 97684 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x7f 1888796 \
  flags 0x2

# L1-IO-1 → L1-SW-1  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev L1-IO-1-p1 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 44464 \
  sched-entry S 0x80 11840 \
  sched-entry S 0x7f 864800 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 11840 \
  sched-entry S 0x7f 864800 \
  sched-entry S 0x00 78896 \
  flags 0x2

# L1-IO-2 → L1-SW-2  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev L1-IO-2-p1 parent root handle 100 stab overhead 24 taprio \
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

# L1-IO-3 → L1-SW-3  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev L1-IO-3-p1 parent root handle 100 stab overhead 24 taprio \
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

# L1-IO-4 → L1-SW-4  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev L1-IO-4-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 12366 \
  sched-entry S 0x80 11840 \
  sched-entry S 0x7f 864800 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 11840 \
  sched-entry S 0x7f 864800 \
  sched-entry S 0x00 110994 \
  flags 0x2

# L1-IO-5 → L1-SW-5  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev L1-IO-5-p0 parent root handle 100 stab overhead 24 taprio \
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

# L1-IO-6 → L1-SW-6  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev L1-IO-6-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 43812 \
  sched-entry S 0x80 11840 \
  sched-entry S 0x7f 864800 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 11840 \
  sched-entry S 0x7f 864800 \
  sched-entry S 0x00 79548 \
  flags 0x2

# L1-IO-7 → L1-SW-7  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev L1-IO-7-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 65706 \
  sched-entry S 0x80 11840 \
  sched-entry S 0x7f 864800 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 11840 \
  sched-entry S 0x7f 864800 \
  sched-entry S 0x00 57654 \
  flags 0x2

# L1-IO-8 → L1-SW-8  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev L1-IO-8-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 75040 \
  sched-entry S 0x80 11840 \
  sched-entry S 0x7f 864800 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 11840 \
  sched-entry S 0x7f 864800 \
  sched-entry S 0x00 48320 \
  flags 0x2

# L1-LC-4 → L1-SW-4  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev L1-LC-4-p1 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 24022 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x7f 869920 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x7f 869920 \
  sched-entry S 0x00 99338 \
  flags 0x2

# L1-LC-6 → L1-SW-6  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev L1-LC-6-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 62004 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x7f 869920 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x7f 869920 \
  sched-entry S 0x00 61356 \
  flags 0x2

# L1-PLC → L1-SW-0  ·  cycle 2000000 ns  ·  29 entries
tc qdisc replace dev L1-PLC-p2 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 1000 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 1344 \
  sched-entry S 0x00 6536 \
  sched-entry S 0x80 2880 \
  sched-entry S 0x00 2704 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 3072 \
  sched-entry S 0x80 12576 \
  sched-entry S 0x00 5512 \
  sched-entry S 0x80 8672 \
  sched-entry S 0x7f 932904 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 4928 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 1344 \
  sched-entry S 0x00 6536 \
  sched-entry S 0x80 2880 \
  sched-entry S 0x00 2704 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 3072 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 8160 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 9768 \
  sched-entry S 0x80 4416 \
  sched-entry S 0x7f 937160 \
  sched-entry S 0x00 11336 \
  flags 0x2

# L1-PLC-2 → L1-SW-2  ·  cycle 2000000 ns  ·  25 entries
tc qdisc replace dev L1-PLC-2-p3 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 70969 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2880 \
  sched-entry S 0x7f 236992 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 236992 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 236992 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 234784 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2880 \
  sched-entry S 0x7f 236992 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 236992 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 236992 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 163815 \
  flags 0x2

# L1-PLC-3 → L1-SW-3  ·  cycle 2000000 ns  ·  29 entries
tc qdisc replace dev L1-PLC-3-p3 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 25035 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 6597 \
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
  sched-entry S 0x7f 228187 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 6597 \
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
  sched-entry S 0x7f 203152 \
  flags 0x2

# L1-PLC-5 → L1-SW-5  ·  cycle 2000000 ns  ·  25 entries
tc qdisc replace dev L1-PLC-5-p3 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 40765 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2880 \
  sched-entry S 0x7f 236992 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 236992 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 236992 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 234784 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2880 \
  sched-entry S 0x7f 236992 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 236992 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 236992 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 194019 \
  flags 0x2

# L1-RC-4 → L1-SW-4  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev L1-RC-4-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 7917 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 985456 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 985456 \
  sched-entry S 0x00 4419 \
  flags 0x2

# L1-RC-6 → L1-SW-6  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev L1-RC-6-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 5939 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 985456 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 979517 \
  flags 0x2

# L1-SIO-2 → L1-SW-2  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev L1-SIO-2-p1 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 72546 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x7f 869920 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x7f 869920 \
  sched-entry S 0x00 50814 \
  flags 0x2

# L1-SIO-3 → L1-SW-3  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev L1-SIO-3-p1 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 3356 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x7f 869920 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x7f 869920 \
  sched-entry S 0x00 120004 \
  flags 0x2

# L1-SIO-5 → L1-SW-5  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev L1-SIO-5-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 40110 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x7f 869920 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x7f 869920 \
  sched-entry S 0x00 83250 \
  flags 0x2

# L1-SPLC → L1-SW-0  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev L1-SPLC-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 15232 \
  sched-entry S 0x80 33600 \
  sched-entry S 0x7f 843040 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 33600 \
  sched-entry S 0x7f 843040 \
  sched-entry S 0x00 108128 \
  flags 0x2

# L1-SW-0 → DS-1A  ·  cycle 2000000 ns  ·  13 entries
tc qdisc replace dev L1-SW-0-p5 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 43289 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 816 \
  sched-entry S 0x7f 7946 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 221 \
  sched-entry S 0x7f 948041 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 426 \
  sched-entry S 0x7f 48844 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 221 \
  sched-entry S 0x7f 945260 \
  flags 0x2

# L1-SW-0 → L1-EDGE  ·  cycle 2000000 ns  ·  15 entries
tc qdisc replace dev L1-SW-0-p6 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 37767 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 4256 \
  sched-entry S 0x00 10127 \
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
  sched-entry S 0x7f 423354 \
  flags 0x2

# L1-SW-0 → L1-HMI  ·  cycle 2000000 ns  ·  4 entries
tc qdisc replace dev L1-SW-0-p4 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 25791 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 8160 \
  sched-entry S 0x7f 1953713 \
  flags 0x2

# L1-SW-0 → L1-PLC  ·  cycle 2000000 ns  ·  73 entries
# WARNING: 73 entries, but the tc tool takes at most 30 in one command. It ends with an error, and this port gets no gate list.
tc qdisc replace dev L1-SW-0-p1 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 7642 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 4732 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 9328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 2792 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 2792 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 6888 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 2792 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 6832 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 6888 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 7280 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 2792 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 2792 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 2792 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x7f 437384 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 436416 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 9328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 2792 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 2792 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 6888 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 2792 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 6832 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 6888 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 7280 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 451360 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 429476 \
  sched-entry S 0x00 4694 \
  flags 0x2

# L1-SW-0 → L1-SPLC  ·  cycle 2000000 ns  ·  19 entries
tc qdisc replace dev L1-SW-0-p9 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 24582 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x00 17768 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x00 9368 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x00 11352 \
  sched-entry S 0x80 13440 \
  sched-entry S 0x7f 804552 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x00 17768 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x00 9368 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x00 11352 \
  sched-entry S 0x80 13440 \
  sched-entry S 0x7f 804552 \
  sched-entry S 0x00 98778 \
  flags 0x2

# L1-SW-0 → L1-SW-1  ·  cycle 2000000 ns  ·  35 entries
# WARNING: 35 entries, but the tc tool takes at most 30 in one command. It ends with an error, and this port gets no gate list.
tc qdisc replace dev L1-SW-0-p3 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 4687 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 8744 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 3376 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 4792 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 6048 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 6048 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 6512 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 937832 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 8744 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 3376 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 4792 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 6048 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 6048 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 6512 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 937832 \
  sched-entry S 0x00 7649 \
  flags 0x2

# L1-SW-0 → L1-SW-8  ·  cycle 2000000 ns  ·  27 entries
tc qdisc replace dev L1-SW-0-p11 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 10359 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 8744 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4520 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 8160 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 9304 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 945504 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 8744 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4520 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 8160 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 9304 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 945504 \
  sched-entry S 0x00 1977 \
  flags 0x2

# L1-SW-1 → L1-DRV-1A  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev L1-SW-1-p1 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 8509 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x7f 869920 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x7f 869920 \
  sched-entry S 0x00 114851 \
  flags 0x2

# L1-SW-1 → L1-DRV-1B  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev L1-SW-1-p3 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 13509 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x7f 869920 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x7f 869920 \
  sched-entry S 0x00 109851 \
  flags 0x2

# L1-SW-1 → L1-SW-0  ·  cycle 2000000 ns  ·  45 entries
# WARNING: 45 entries, but the tc tool takes at most 30 in one command. It ends with an error, and this port gets no gate list.
tc qdisc replace dev L1-SW-1-p6 parent root handle 100 stab overhead 24 taprio \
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
  sched-entry S 0x80 672 \
  sched-entry S 0x00 7792 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 8816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 7400 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x7f 13264 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 7096 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 902320 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 7792 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 8816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 7400 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x7f 13264 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 7096 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 902320 \
  sched-entry S 0x00 1576 \
  flags 0x2

# L1-SW-1 → L1-SW-2  ·  cycle 2000000 ns  ·  27 entries
tc qdisc replace dev L1-SW-1-p7 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 12125 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 3376 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 3256 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 6048 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 6048 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 8048 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 952248 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 3376 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 3256 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 6048 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 6048 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 8048 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 940123 \
  flags 0x2

# L1-SW-2 → L1-DRV-2  ·  cycle 2000000 ns  ·  29 entries
tc qdisc replace dev L1-SW-2-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 52771 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x00 29719 \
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
  sched-entry S 0x7f 83481 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x00 29719 \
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
  sched-entry S 0x7f 83481 \
  sched-entry S 0x00 70589 \
  flags 0x2

# L1-SW-2 → L1-PLC-2  ·  cycle 2000000 ns  ·  35 entries
# WARNING: 35 entries, but the tc tool takes at most 30 in one command. It ends with an error, and this port gets no gate list.
tc qdisc replace dev L1-SW-2-p4 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 10760 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4448 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x7f 6003 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 210813 \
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
  sched-entry S 0x7f 6003 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 210813 \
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

# L1-SW-2 → L1-SW-1  ·  cycle 2000000 ns  ·  33 entries
# WARNING: 33 entries, but the tc tool takes at most 30 in one command. It ends with an error, and this port gets no gate list.
tc qdisc replace dev L1-SW-2-p5 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 4602 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 6256 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 9840 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 5864 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 19800 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 5560 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 913856 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 6256 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 9840 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 5864 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 19800 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 5560 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 909254 \
  flags 0x2

# L1-SW-2 → L1-SW-3  ·  cycle 2000000 ns  ·  21 entries
tc qdisc replace dev L1-SW-2-p2 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 17483 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 7304 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 6048 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 3968 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 952248 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 7304 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 6048 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 3968 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 934765 \
  flags 0x2

# L1-SW-3 → L1-DRV-3  ·  cycle 2000000 ns  ·  25 entries
tc qdisc replace dev L1-SW-3-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 43153 \
  sched-entry S 0x80 13440 \
  sched-entry S 0x7f 119920 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x7f 119920 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x7f 119920 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x7f 113200 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 13440 \
  sched-entry S 0x7f 119920 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x7f 119920 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x7f 119920 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x7f 113200 \
  sched-entry S 0x00 80207 \
  flags 0x2

# L1-SW-3 → L1-PLC-3  ·  cycle 2000000 ns  ·  35 entries
# WARNING: 35 entries, but the tc tool takes at most 30 in one command. It ends with an error, and this port gets no gate list.
tc qdisc replace dev L1-SW-3-p4 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 10760 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4448 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x7f 38985 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 177831 \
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
  sched-entry S 0x7f 38985 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 177831 \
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

# L1-SW-3 → L1-SW-2  ·  cycle 2000000 ns  ·  23 entries
tc qdisc replace dev L1-SW-3-p6 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 780 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4720 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 10864 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 4840 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 955968 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4720 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 10864 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 4840 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 955188 \
  flags 0x2

# L1-SW-3 → L1-SW-4  ·  cycle 2000000 ns  ·  13 entries
tc qdisc replace dev L1-SW-3-p2 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 22841 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 152 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 972296 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 152 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 949455 \
  flags 0x2

# L1-SW-4 → L1-RC-4  ·  cycle 2000000 ns  ·  17 entries
tc qdisc replace dev L1-SW-4-p4 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 8281 \
  sched-entry S 0x80 4256 \
  sched-entry S 0x7f 15662 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 10952 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 941578 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 4256 \
  sched-entry S 0x7f 15662 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 10952 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 941578 \
  sched-entry S 0x00 4055 \
  flags 0x2

# L1-SW-4 → L1-SW-3  ·  cycle 2000000 ns  ·  15 entries
tc qdisc replace dev L1-SW-4-p6 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 814 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 11888 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 5352 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 966360 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 11888 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 5352 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 965546 \
  flags 0x2

# L1-SW-5 → L1-DRV-5  ·  cycle 2000000 ns  ·  29 entries
tc qdisc replace dev L1-SW-5-p2 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 40255 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x00 12031 \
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
  sched-entry S 0x7f 101169 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x00 12031 \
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
  sched-entry S 0x7f 101169 \
  sched-entry S 0x00 83105 \
  flags 0x2

# L1-SW-5 → L1-PLC-5  ·  cycle 2000000 ns  ·  35 entries
# WARNING: 35 entries, but the tc tool takes at most 30 in one command. It ends with an error, and this port gets no gate list.
tc qdisc replace dev L1-SW-5-p6 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 10760 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4448 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x7f 21999 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 194817 \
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
  sched-entry S 0x7f 21999 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 194817 \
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

# L1-SW-5 → L1-SW-6  ·  cycle 2000000 ns  ·  11 entries
tc qdisc replace dev L1-SW-5-p4 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 37534 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 7792 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 976992 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 7792 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 939458 \
  flags 0x2

# L1-SW-6 → L1-RC-6  ·  cycle 2000000 ns  ·  17 entries
tc qdisc replace dev L1-SW-6-p6 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 8281 \
  sched-entry S 0x80 4256 \
  sched-entry S 0x7f 31536 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 4696 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 931960 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 4256 \
  sched-entry S 0x7f 31536 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 4696 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 931960 \
  sched-entry S 0x00 4055 \
  flags 0x2

# L1-SW-6 → L1-SW-5  ·  cycle 2000000 ns  ·  11 entries
tc qdisc replace dev L1-SW-6-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 24097 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 8936 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 975848 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 8936 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 951751 \
  flags 0x2

# L1-SW-6 → L1-SW-7  ·  cycle 2000000 ns  ·  25 entries
tc qdisc replace dev L1-SW-6-p4 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 11172 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 15640 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 5864 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 938736 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 15640 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 5864 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 927564 \
  flags 0x2

# L1-SW-7 → L1-SW-6  ·  cycle 2000000 ns  ·  19 entries
tc qdisc replace dev L1-SW-7-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 20275 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 7400 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 8160 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 6232 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 960112 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 7400 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 8160 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 6232 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 939837 \
  flags 0x2

# L1-SW-7 → L1-SW-8  ·  cycle 2000000 ns  ·  39 entries
# WARNING: 39 entries, but the tc tool takes at most 30 in one command. It ends with an error, and this port gets no gate list.
tc qdisc replace dev L1-SW-7-p4 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 16530 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 2792 \
  sched-entry S 0x80 12160 \
  sched-entry S 0x00 11488 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4840 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 4840 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 11768 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 425784 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 12160 \
  sched-entry S 0x7f 470504 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 2792 \
  sched-entry S 0x80 12160 \
  sched-entry S 0x00 11488 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4840 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 4840 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x7f 439760 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 12160 \
  sched-entry S 0x7f 453974 \
  flags 0x2

# L1-SW-8 → L1-DRV-8A  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev L1-SW-8-p1 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 23597 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x7f 869920 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x7f 869920 \
  sched-entry S 0x00 99763 \
  flags 0x2

# L1-SW-8 → L1-DRV-8B  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev L1-SW-8-p3 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 14181 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x7f 869920 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x7f 869920 \
  sched-entry S 0x00 109179 \
  flags 0x2

# L1-SW-8 → L1-SW-0  ·  cycle 2000000 ns  ·  45 entries
# WARNING: 45 entries, but the tc tool takes at most 30 in one command. It ends with an error, and this port gets no gate list.
tc qdisc replace dev L1-SW-8-p4 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 13424 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 7792 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 408 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 12832 \
  sched-entry S 0x00 5352 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 5864 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 2792 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4840 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 7792 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 435736 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 12832 \
  sched-entry S 0x7f 451416 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 7792 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 408 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 12832 \
  sched-entry S 0x00 5352 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 5864 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 2792 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4840 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x7f 445736 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 12832 \
  sched-entry S 0x7f 437992 \
  flags 0x2

# L1-SW-8 → L1-SW-7  ·  cycle 2000000 ns  ·  19 entries
tc qdisc replace dev L1-SW-8-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 16453 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 5864 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 8160 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 7768 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 960112 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 5864 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 8160 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 7768 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 943659 \
  flags 0x2

# L1-TST-7 → L1-SW-7  ·  cycle 2000000 ns  ·  4 entries
tc qdisc replace dev L1-TST-7-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 75969 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 1909487 \
  flags 0x2

# L2-CAM-4 → L2-SW-4  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev L2-CAM-4-p1 parent root handle 100 stab overhead 24 taprio \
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

# L2-CAM-7 → L2-SW-7  ·  cycle 2000000 ns  ·  13 entries
tc qdisc replace dev L2-CAM-7-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 16345 \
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
  sched-entry S 0x7f 459159 \
  flags 0x2

# L2-DRV-1A → L2-SW-1  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev L2-DRV-1A-p1 parent root handle 100 stab overhead 24 taprio \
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

# L2-DRV-1B → L2-SW-1  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev L2-DRV-1B-p1 parent root handle 100 stab overhead 24 taprio \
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

# L2-DRV-8A → L2-SW-8  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev L2-DRV-8A-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 438216 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x7f 869920 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x7f 431704 \
  flags 0x2

# L2-DRV-8B → L2-SW-8  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev L2-DRV-8B-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 16000 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x7f 869920 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x7f 869920 \
  sched-entry S 0x00 107360 \
  flags 0x2

# L2-EDGE → L2-SW-0  ·  cycle 2000000 ns  ·  4 entries
tc qdisc replace dev L2-EDGE-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 105486 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 10368 \
  sched-entry S 0x7f 1871810 \
  flags 0x2

# L2-HMI → L2-SW-0  ·  cycle 2000000 ns  ·  4 entries
tc qdisc replace dev L2-HMI-p1 parent root handle 100 stab overhead 24 taprio \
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

# L2-IO-1 → L2-SW-1  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev L2-IO-1-p1 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 72480 \
  sched-entry S 0x80 11840 \
  sched-entry S 0x7f 864800 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 11840 \
  sched-entry S 0x7f 864800 \
  sched-entry S 0x00 50880 \
  flags 0x2

# L2-IO-2 → L2-SW-2  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev L2-IO-2-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 57122 \
  sched-entry S 0x80 11840 \
  sched-entry S 0x7f 864800 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 11840 \
  sched-entry S 0x7f 864800 \
  sched-entry S 0x00 66238 \
  flags 0x2

# L2-IO-3 → L2-SW-3  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev L2-IO-3-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 42724 \
  sched-entry S 0x80 11840 \
  sched-entry S 0x7f 864800 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 11840 \
  sched-entry S 0x7f 864800 \
  sched-entry S 0x00 80636 \
  flags 0x2

# L2-IO-4 → L2-SW-4  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev L2-IO-4-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 27366 \
  sched-entry S 0x80 11840 \
  sched-entry S 0x7f 864800 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 11840 \
  sched-entry S 0x7f 864800 \
  sched-entry S 0x00 95994 \
  flags 0x2

# L2-IO-5 → L2-SW-5  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev L2-IO-5-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 43454 \
  sched-entry S 0x80 11840 \
  sched-entry S 0x7f 864800 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 11840 \
  sched-entry S 0x7f 864800 \
  sched-entry S 0x00 79906 \
  flags 0x2

# L2-IO-6 → L2-SW-6  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev L2-IO-6-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 58812 \
  sched-entry S 0x80 11840 \
  sched-entry S 0x7f 864800 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 11840 \
  sched-entry S 0x7f 864800 \
  sched-entry S 0x00 64548 \
  flags 0x2

# L2-IO-7 → L2-SW-7  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev L2-IO-7-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 73658 \
  sched-entry S 0x80 11840 \
  sched-entry S 0x7f 864800 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 11840 \
  sched-entry S 0x7f 864800 \
  sched-entry S 0x00 49702 \
  flags 0x2

# L2-IO-8 → L2-SW-8  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev L2-IO-8-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 82992 \
  sched-entry S 0x80 11840 \
  sched-entry S 0x7f 864800 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 11840 \
  sched-entry S 0x7f 864800 \
  sched-entry S 0x00 40368 \
  flags 0x2

# L2-LC-4 → L2-SW-4  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev L2-LC-4-p1 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 39022 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x7f 869920 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x7f 869920 \
  sched-entry S 0x00 84338 \
  flags 0x2

# L2-PLC → L2-SW-0  ·  cycle 2000000 ns  ·  23 entries
tc qdisc replace dev L2-PLC-p1 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 1000 \
  sched-entry S 0x80 1344 \
  sched-entry S 0x00 3656 \
  sched-entry S 0x80 1344 \
  sched-entry S 0x00 2120 \
  sched-entry S 0x80 4416 \
  sched-entry S 0x00 584 \
  sched-entry S 0x80 8672 \
  sched-entry S 0x00 11160 \
  sched-entry S 0x80 4416 \
  sched-entry S 0x7f 945696 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 5600 \
  sched-entry S 0x00 3656 \
  sched-entry S 0x80 1344 \
  sched-entry S 0x00 2120 \
  sched-entry S 0x80 4416 \
  sched-entry S 0x00 584 \
  sched-entry S 0x80 12576 \
  sched-entry S 0x00 7256 \
  sched-entry S 0x80 4416 \
  sched-entry S 0x7f 949952 \
  sched-entry S 0x00 11336 \
  flags 0x2

# L2-RC-2 → L2-SW-2  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev L2-RC-2-p1 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 26297 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 3392 \
  sched-entry S 0x7f 984272 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 3392 \
  sched-entry S 0x7f 957975 \
  flags 0x2

# L2-RC-3 → L2-SW-3  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev L2-RC-3-p1 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 10939 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 3392 \
  sched-entry S 0x7f 984272 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 3392 \
  sched-entry S 0x7f 973333 \
  flags 0x2

# L2-RC-4 → L2-SW-4  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev L2-RC-4-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 7917 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 985456 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 985456 \
  sched-entry S 0x00 4419 \
  flags 0x2

# L2-RC-5 → L2-SW-5  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev L2-RC-5-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 581 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 3392 \
  sched-entry S 0x7f 984272 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 3392 \
  sched-entry S 0x7f 983691 \
  flags 0x2

# L2-RC-6 → L2-SW-6  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev L2-RC-6-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 15939 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 3392 \
  sched-entry S 0x7f 984272 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 3392 \
  sched-entry S 0x7f 968333 \
  flags 0x2

# L2-SIO-2 → L2-SW-2  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev L2-SIO-2-p1 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 80498 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x7f 869920 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x7f 869920 \
  sched-entry S 0x00 42862 \
  flags 0x2

# L2-SIO-3 → L2-SW-3  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev L2-SIO-3-p1 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 3356 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x7f 869920 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x7f 869920 \
  sched-entry S 0x00 120004 \
  flags 0x2

# L2-SIO-5 → L2-SW-5  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev L2-SIO-5-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 55110 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x7f 869920 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x7f 869920 \
  sched-entry S 0x00 68250 \
  flags 0x2

# L2-SIO-6 → L2-SW-6  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev L2-SIO-6-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 69956 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x7f 869920 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x7f 869920 \
  sched-entry S 0x00 53404 \
  flags 0x2

# L2-SPLC → L2-SW-0  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev L2-SPLC-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 21488 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x7f 869920 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x7f 869920 \
  sched-entry S 0x00 101872 \
  flags 0x2

# L2-SW-0 → DS-1B  ·  cycle 2000000 ns  ·  13 entries
tc qdisc replace dev L2-SW-0-p7 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 24917 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 426 \
  sched-entry S 0x7f 11708 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 221 \
  sched-entry S 0x7f 90231 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 816 \
  sched-entry S 0x7f 906264 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 221 \
  sched-entry S 0x7f 960260 \
  flags 0x2

# L2-SW-0 → L2-EDGE  ·  cycle 2000000 ns  ·  23 entries
tc qdisc replace dev L2-SW-0-p6 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 62150 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 12160 \
  sched-entry S 0x7f 11088 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 4256 \
  sched-entry S 0x00 3000 \
  sched-entry S 0x80 4256 \
  sched-entry S 0x00 744 \
  sched-entry S 0x80 4256 \
  sched-entry S 0x7f 435568 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 16416 \
  sched-entry S 0x7f 400777 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 4256 \
  sched-entry S 0x7f 53879 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 12160 \
  sched-entry S 0x7f 475504 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 12160 \
  sched-entry S 0x7f 413354 \
  flags 0x2

# L2-SW-0 → L2-HMI  ·  cycle 2000000 ns  ·  4 entries
tc qdisc replace dev L2-SW-0-p4 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 1017719 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 8160 \
  sched-entry S 0x7f 961785 \
  flags 0x2

# L2-SW-0 → L2-PLC  ·  cycle 2000000 ns  ·  85 entries
# WARNING: 85 entries, but the tc tool takes at most 30 in one command. It ends with an error, and this port gets no gate list.
tc qdisc replace dev L2-SW-0-p0 parent root handle 100 stab overhead 24 taprio \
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
  sched-entry S 0x00 9328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 2792 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 2792 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 2792 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 2792 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 2792 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3880 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 4840 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 4840 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 7607 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 2792 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 437569 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 426416 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 9328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 2792 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 2792 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 2792 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 2792 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 2792 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3880 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 4840 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x7f 459432 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 417068 \
  sched-entry S 0x00 7102 \
  flags 0x2

# L2-SW-0 → L2-SPLC  ·  cycle 2000000 ns  ·  19 entries
tc qdisc replace dev L2-SW-0-p11 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 24582 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x00 32768 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x00 9368 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x00 4304 \
  sched-entry S 0x80 13440 \
  sched-entry S 0x7f 796600 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x00 32768 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x00 9368 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x00 4304 \
  sched-entry S 0x80 13440 \
  sched-entry S 0x7f 796600 \
  sched-entry S 0x00 98778 \
  flags 0x2

# L2-SW-0 → L2-SW-1  ·  cycle 2000000 ns  ·  27 entries
tc qdisc replace dev L2-SW-0-p1 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 4687 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 2792 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 9328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 9832 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 948416 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 2792 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 9328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 9832 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 948416 \
  sched-entry S 0x00 7649 \
  flags 0x2

# L2-SW-0 → L2-SW-8  ·  cycle 2000000 ns  ·  19 entries
tc qdisc replace dev L2-SW-0-p9 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 5359 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 5864 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 2792 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 968920 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 5864 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 2792 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 968920 \
  sched-entry S 0x00 6977 \
  flags 0x2

# L2-SW-1 → L2-DRV-1A  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev L2-SW-1-p3 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 8509 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x7f 869920 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x7f 869920 \
  sched-entry S 0x00 114851 \
  flags 0x2

# L2-SW-1 → L2-DRV-1B  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev L2-SW-1-p1 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 13509 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x7f 869920 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x7f 869920 \
  sched-entry S 0x00 109851 \
  flags 0x2

# L2-SW-1 → L2-SW-0  ·  cycle 2000000 ns  ·  56 entries
# WARNING: 56 entries, but the tc tool takes at most 30 in one command. It ends with an error, and this port gets no gate list.
tc qdisc replace dev L2-SW-1-p2 parent root handle 100 stab overhead 24 taprio \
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
  sched-entry S 0x80 672 \
  sched-entry S 0x00 7792 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 7792 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 7792 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 5352 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 8880 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 9840 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 5536 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 7912 \
  sched-entry S 0x80 4256 \
  sched-entry S 0x7f 459984 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 4256 \
  sched-entry S 0x7f 414928 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 7792 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 7792 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 7792 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 5352 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 8880 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 9840 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 5536 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 903672 \
  sched-entry S 0x00 1576 \
  flags 0x2

# L2-SW-1 → L2-SW-2  ·  cycle 2000000 ns  ·  19 entries
tc qdisc replace dev L2-SW-1-p5 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 7709 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 2792 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 7792 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 11368 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 958416 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 2792 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 7792 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 11368 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 950707 \
  flags 0x2

# L2-SW-2 → L2-RC-2  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev L2-SW-2-p3 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 40107 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 985456 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 945349 \
  flags 0x2

# L2-SW-2 → L2-SW-1  ·  cycle 2000000 ns  ·  46 entries
# WARNING: 46 entries, but the tc tool takes at most 30 in one command. It ends with an error, and this port gets no gate list.
tc qdisc replace dev L2-SW-2-p7 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 4602 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 6256 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 7792 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 7792 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 4840 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4840 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 8880 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x7f 4736 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 4256 \
  sched-entry S 0x7f 459984 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 4256 \
  sched-entry S 0x7f 428512 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 6256 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 7792 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 7792 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 4840 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4840 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 8880 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x7f 4736 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 909070 \
  flags 0x2

# L2-SW-2 → L2-SW-3  ·  cycle 2000000 ns  ·  15 entries
tc qdisc replace dev L2-SW-2-p5 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 13067 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 2792 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 6256 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 973528 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 2792 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 6256 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 960461 \
  flags 0x2

# L2-SW-2 → L2-WC-2  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev L2-SW-2-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 32714 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x7f 986480 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x7f 953766 \
  flags 0x2

# L2-SW-3 → L2-RC-3  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev L2-SW-3-p3 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 23425 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 985456 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 962031 \
  flags 0x2

# L2-SW-3 → L2-SW-2  ·  cycle 2000000 ns  ·  32 entries
# WARNING: 32 entries, but the tc tool takes at most 30 in one command. It ends with an error, and this port gets no gate list.
tc qdisc replace dev L2-SW-3-p7 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 780 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4720 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 7792 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 3528 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 4840 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x7f 16728 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 4256 \
  sched-entry S 0x7f 908672 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4720 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 7792 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 3528 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 4840 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x7f 941212 \
  flags 0x2

# L2-SW-3 → L2-SW-4  ·  cycle 2000000 ns  ·  11 entries
tc qdisc replace dev L2-SW-3-p5 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 18425 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 9720 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 975064 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 9720 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 956639 \
  flags 0x2

# L2-SW-3 → L2-WC-3  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev L2-SW-3-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 17356 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x7f 986480 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x7f 969124 \
  flags 0x2

# L2-SW-4 → L2-RC-4  ·  cycle 2000000 ns  ·  17 entries
tc qdisc replace dev L2-SW-4-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 8281 \
  sched-entry S 0x80 4256 \
  sched-entry S 0x7f 11246 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 8184 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 948762 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 4256 \
  sched-entry S 0x7f 11246 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 8184 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 948762 \
  sched-entry S 0x00 4055 \
  flags 0x2

# L2-SW-4 → L2-SW-3  ·  cycle 2000000 ns  ·  17 entries
tc qdisc replace dev L2-SW-4-p7 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 814 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 14552 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 5352 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 951360 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 14552 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 5352 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 950546 \
  flags 0x2

# L2-SW-5 → L2-RC-5  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev L2-SW-5-p3 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 25991 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 985456 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 959465 \
  flags 0x2

# L2-SW-5 → L2-SW-6  ·  cycle 2000000 ns  ·  20 entries
tc qdisc replace dev L2-SW-5-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 5814 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 25640 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 5352 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 9824 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 4256 \
  sched-entry S 0x7f 913856 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 25640 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 5352 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 934458 \
  flags 0x2

# L2-SW-5 → L2-WC-5  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev L2-SW-5-p7 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 6998 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x7f 986480 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x7f 979482 \
  flags 0x2

# L2-SW-6 → L2-RC-6  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev L2-SW-6-p3 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 25633 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 985456 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 959823 \
  flags 0x2

# L2-SW-6 → L2-SW-5  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev L2-SW-6-p4 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 20633 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 985456 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 964823 \
  flags 0x2

# L2-SW-6 → L2-SW-7  ·  cycle 2000000 ns  ·  34 entries
# WARNING: 34 entries, but the tc tool takes at most 30 in one command. It ends with an error, and this port gets no gate list.
tc qdisc replace dev L2-SW-6-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 11172 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 7792 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 14616 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 4840 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 4840 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 2384 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 4256 \
  sched-entry S 0x00 744 \
  sched-entry S 0x80 4256 \
  sched-entry S 0x7f 906808 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 7792 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 14616 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 4840 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 4840 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 919612 \
  flags 0x2

# L2-SW-6 → L2-WC-6  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev L2-SW-6-p7 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 22356 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x7f 986480 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x7f 964124 \
  flags 0x2

# L2-SW-7 → L2-SW-6  ·  cycle 2000000 ns  ·  11 entries
tc qdisc replace dev L2-SW-7-p4 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 15275 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 2792 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 980456 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 2792 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 965181 \
  flags 0x2

# L2-SW-7 → L2-SW-8  ·  cycle 2000000 ns  ·  47 entries
# WARNING: 47 entries, but the tc tool takes at most 30 in one command. It ends with an error, and this port gets no gate list.
tc qdisc replace dev L2-SW-7-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 16530 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 7792 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 2792 \
  sched-entry S 0x80 12160 \
  sched-entry S 0x00 10976 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4840 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 7792 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 2792 \
  sched-entry S 0x80 4256 \
  sched-entry S 0x00 744 \
  sched-entry S 0x80 4256 \
  sched-entry S 0x7f 419760 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 12160 \
  sched-entry S 0x7f 460504 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 7792 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 2792 \
  sched-entry S 0x80 12160 \
  sched-entry S 0x00 10976 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4840 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x7f 441808 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 12160 \
  sched-entry S 0x7f 443974 \
  flags 0x2

# L2-SW-8 → L2-DRV-8A  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev L2-SW-8-p3 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 9181 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x7f 869920 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x7f 869920 \
  sched-entry S 0x00 114179 \
  flags 0x2

# L2-SW-8 → L2-DRV-8B  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev L2-SW-8-p1 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 14181 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x7f 869920 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x7f 869920 \
  sched-entry S 0x00 109179 \
  flags 0x2

# L2-SW-8 → L2-SW-0  ·  cycle 2000000 ns  ·  53 entries
# WARNING: 53 entries, but the tc tool takes at most 30 in one command. It ends with an error, and this port gets no gate list.
tc qdisc replace dev L2-SW-8-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 13424 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 7792 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 7792 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 408 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 13344 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 5352 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4840 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 4840 \
  sched-entry S 0x80 4256 \
  sched-entry S 0x00 744 \
  sched-entry S 0x80 4256 \
  sched-entry S 0x7f 427664 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 12832 \
  sched-entry S 0x7f 441416 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 7792 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 7792 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 408 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 13344 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 5352 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4840 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x7f 447784 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 12832 \
  sched-entry S 0x7f 427992 \
  flags 0x2

# L2-SW-8 → L2-SW-7  ·  cycle 2000000 ns  ·  11 entries
tc qdisc replace dev L2-SW-8-p4 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 9917 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 2792 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 980456 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 2792 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 970539 \
  flags 0x2

# L2-TST-7 → L2-SW-7  ·  cycle 2000000 ns  ·  4 entries
tc qdisc replace dev L2-TST-7-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 79945 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 1905511 \
  flags 0x2

# L2-WC-2 → L2-SW-2  ·  cycle 2000000 ns  ·  4 entries
tc qdisc replace dev L2-WC-2-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 552217 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 4256 \
  sched-entry S 0x7f 1431191 \
  flags 0x2

# L2-WC-3 → L2-SW-3  ·  cycle 2000000 ns  ·  4 entries
tc qdisc replace dev L2-WC-3-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 68235 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 4256 \
  sched-entry S 0x7f 1915173 \
  flags 0x2

# L2-WC-5 → L2-SW-5  ·  cycle 2000000 ns  ·  4 entries
tc qdisc replace dev L2-WC-5-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 68085 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 4256 \
  sched-entry S 0x7f 1915323 \
  flags 0x2

# L2-WC-6 → L2-SW-6  ·  cycle 2000000 ns  ·  4 entries
tc qdisc replace dev L2-WC-6-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 80491 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 4256 \
  sched-entry S 0x7f 1902917 \
  flags 0x2

# L3-AGV-8 → L3-SW-8  ·  cycle 2000000 ns  ·  4 entries
tc qdisc replace dev L3-AGV-8-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 107661 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 1877795 \
  flags 0x2

# L3-CAM-4 → L3-SW-4  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev L3-CAM-4-p1 parent root handle 100 stab overhead 24 taprio \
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

# L3-CAM-6 → L3-SW-6  ·  cycle 2000000 ns  ·  13 entries
tc qdisc replace dev L3-CAM-6-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 6345 \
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
  sched-entry S 0x7f 469159 \
  flags 0x2

# L3-CAM-8 → L3-SW-8  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev L3-CAM-8-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 1000 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 985456 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 985456 \
  sched-entry S 0x00 11336 \
  flags 0x2

# L3-DRV-1A → L3-SW-1  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev L3-DRV-1A-p1 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 14822 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x7f 869920 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x7f 869920 \
  sched-entry S 0x00 108538 \
  flags 0x2

# L3-DRV-1B → L3-SW-1  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev L3-DRV-1B-p1 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 19822 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x7f 869920 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x7f 869920 \
  sched-entry S 0x00 103538 \
  flags 0x2

# L3-DRV-7A → L3-SW-7  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev L3-DRV-7A-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 439704 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x7f 869920 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x7f 430216 \
  flags 0x2

# L3-DRV-7B → L3-SW-7  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev L3-DRV-7B-p0 parent root handle 100 stab overhead 24 taprio \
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

# L3-EDGE → L3-SW-0  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev L3-EDGE-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 1000 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 8688 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 8160 \
  sched-entry S 0x7f 1956272 \
  sched-entry S 0x00 11336 \
  flags 0x2

# L3-HMI → L3-SW-0  ·  cycle 2000000 ns  ·  4 entries
tc qdisc replace dev L3-HMI-p1 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 124018 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x7f 1862462 \
  flags 0x2

# L3-IO-1 → L3-SW-1  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev L3-IO-1-p1 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 76766 \
  sched-entry S 0x80 11840 \
  sched-entry S 0x7f 864800 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 11840 \
  sched-entry S 0x7f 864800 \
  sched-entry S 0x00 46594 \
  flags 0x2

# L3-IO-2 → L3-SW-2  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev L3-IO-2-p1 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 52416 \
  sched-entry S 0x80 11840 \
  sched-entry S 0x7f 864800 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 11840 \
  sched-entry S 0x7f 864800 \
  sched-entry S 0x00 70944 \
  flags 0x2

# L3-IO-3 → L3-SW-3  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev L3-IO-3-p1 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 43082 \
  sched-entry S 0x80 11840 \
  sched-entry S 0x7f 864800 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 11840 \
  sched-entry S 0x7f 864800 \
  sched-entry S 0x00 80278 \
  flags 0x2

# L3-IO-4 → L3-SW-4  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev L3-IO-4-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 27724 \
  sched-entry S 0x80 11840 \
  sched-entry S 0x7f 864800 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 11840 \
  sched-entry S 0x7f 864800 \
  sched-entry S 0x00 95636 \
  flags 0x2

# L3-IO-5 → L3-SW-5  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev L3-IO-5-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 48764 \
  sched-entry S 0x80 11840 \
  sched-entry S 0x7f 864800 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 11840 \
  sched-entry S 0x7f 864800 \
  sched-entry S 0x00 74596 \
  flags 0x2

# L3-IO-6 → L3-SW-6  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev L3-IO-6-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 58098 \
  sched-entry S 0x80 11840 \
  sched-entry S 0x7f 864800 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 11840 \
  sched-entry S 0x7f 864800 \
  sched-entry S 0x00 65262 \
  flags 0x2

# L3-IO-7 → L3-SW-7  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev L3-IO-7-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 67432 \
  sched-entry S 0x80 11840 \
  sched-entry S 0x7f 864800 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 11840 \
  sched-entry S 0x7f 864800 \
  sched-entry S 0x00 55928 \
  flags 0x2

# L3-IO-8 → L3-SW-8  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev L3-IO-8-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 81766 \
  sched-entry S 0x80 11840 \
  sched-entry S 0x7f 864800 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 11840 \
  sched-entry S 0x7f 864800 \
  sched-entry S 0x00 41594 \
  flags 0x2

# L3-LC-4 → L3-SW-4  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev L3-LC-4-p1 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 39380 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x7f 869920 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x7f 869920 \
  sched-entry S 0x00 83980 \
  flags 0x2

# L3-PLC → L3-SW-0  ·  cycle 2000000 ns  ·  29 entries
tc qdisc replace dev L3-PLC-p2 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 1000 \
  sched-entry S 0x80 1344 \
  sched-entry S 0x00 3656 \
  sched-entry S 0x80 1344 \
  sched-entry S 0x00 2792 \
  sched-entry S 0x80 4416 \
  sched-entry S 0x00 584 \
  sched-entry S 0x80 4416 \
  sched-entry S 0x00 584 \
  sched-entry S 0x80 10368 \
  sched-entry S 0x7f 49980 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 6464 \
  sched-entry S 0x7f 889380 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 1344 \
  sched-entry S 0x00 3656 \
  sched-entry S 0x80 1344 \
  sched-entry S 0x00 2792 \
  sched-entry S 0x80 4416 \
  sched-entry S 0x00 584 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 2792 \
  sched-entry S 0x80 6464 \
  sched-entry S 0x7f 53884 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 893636 \
  sched-entry S 0x00 11336 \
  flags 0x2

# L3-RC-2 → L3-SW-2  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev L3-RC-2-p1 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 26655 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 985456 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 958801 \
  flags 0x2

# L3-RC-3 → L3-SW-3  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev L3-RC-3-p1 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 16297 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 985456 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 969159 \
  flags 0x2

# L3-RC-4 → L3-SW-4  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev L3-RC-4-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 939 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 985456 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 984517 \
  flags 0x2

# L3-RC-5 → L3-SW-5  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev L3-RC-5-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 5939 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 985456 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 979517 \
  flags 0x2

# L3-SPLC → L3-SW-0  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev L3-SPLC-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 22160 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x7f 869920 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x7f 869920 \
  sched-entry S 0x00 101200 \
  flags 0x2

# L3-SW-0 → DS-2A  ·  cycle 2000000 ns  ·  13 entries
tc qdisc replace dev L3-SW-0-p5 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 34173 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 816 \
  sched-entry S 0x7f 60586 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 221 \
  sched-entry S 0x7f 930117 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 426 \
  sched-entry S 0x7f 66768 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 221 \
  sched-entry S 0x7f 901736 \
  flags 0x2

# L3-SW-0 → L3-EDGE  ·  cycle 2000000 ns  ·  15 entries
tc qdisc replace dev L3-SW-0-p6 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 67460 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 12160 \
  sched-entry S 0x00 10343 \
  sched-entry S 0x80 4256 \
  sched-entry S 0x7f 460905 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 12160 \
  sched-entry S 0x7f 475504 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 12160 \
  sched-entry S 0x7f 475504 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 12160 \
  sched-entry S 0x7f 408044 \
  flags 0x2

# L3-SW-0 → L3-HMI  ·  cycle 2000000 ns  ·  4 entries
tc qdisc replace dev L3-SW-0-p4 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 21183 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 8160 \
  sched-entry S 0x7f 1958321 \
  flags 0x2

# L3-SW-0 → L3-PLC  ·  cycle 2000000 ns  ·  95 entries
# WARNING: 95 entries, but the tc tool takes at most 30 in one command. It ends with an error, and this port gets no gate list.
tc qdisc replace dev L3-SW-0-p1 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 6223 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 3160 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 9605 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 5864 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 2792 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 2792 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 2792 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 2792 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 9840 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3832 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 8936 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 2792 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 2792 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 2792 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x7f 362850 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 48966 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 418115 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 9605 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 5864 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 2792 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 2792 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 2792 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 2792 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 9840 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3832 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x7f 402458 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 48966 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 412747 \
  sched-entry S 0x00 6113 \
  flags 0x2

# L3-SW-0 → L3-SPLC  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev L3-SW-0-p9 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 64428 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x7f 869920 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x7f 869920 \
  sched-entry S 0x00 58932 \
  flags 0x2

# L3-SW-0 → L3-SW-1  ·  cycle 2000000 ns  ·  27 entries
tc qdisc replace dev L3-SW-0-p3 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 5359 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 2792 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 2792 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 960456 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 2792 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 2792 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 960456 \
  sched-entry S 0x00 6977 \
  flags 0x2

# L3-SW-0 → L3-SW-8  ·  cycle 2000000 ns  ·  17 entries
tc qdisc replace dev L3-SW-0-p11 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 4687 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 7208 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 2792 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 967576 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 7208 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 972576 \
  sched-entry S 0x00 7649 \
  flags 0x2

# L3-SW-1 → L3-DRV-1A  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev L3-SW-1-p1 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 9181 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x7f 869920 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x7f 869920 \
  sched-entry S 0x00 114179 \
  flags 0x2

# L3-SW-1 → L3-DRV-1B  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev L3-SW-1-p3 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 14181 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x7f 869920 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x7f 869920 \
  sched-entry S 0x00 109179 \
  flags 0x2

# L3-SW-1 → L3-SW-0  ·  cycle 2000000 ns  ·  50 entries
# WARNING: 50 entries, but the tc tool takes at most 30 in one command. It ends with an error, and this port gets no gate list.
tc qdisc replace dev L3-SW-1-p6 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 12246 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 7792 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 2792 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 5352 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x7f 6496 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x7f 11600 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 889808 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 7792 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 2792 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 5352 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x7f 6496 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x7f 907170 \
  flags 0x2

# L3-SW-1 → L3-SW-2  ·  cycle 2000000 ns  ·  19 entries
tc qdisc replace dev L3-SW-1-p7 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 8381 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 2792 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 2792 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 2792 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 971992 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 2792 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 2792 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 2792 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 963611 \
  flags 0x2

# L3-SW-2 → L3-RC-2  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev L3-SW-2-p1 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 23739 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 985456 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 961717 \
  flags 0x2

# L3-SW-2 → L3-SW-1  ·  cycle 2000000 ns  ·  36 entries
# WARNING: 36 entries, but the tc tool takes at most 30 in one command. It ends with an error, and this port gets no gate list.
tc qdisc replace dev L3-SW-2-p5 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 16888 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 7792 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 2792 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 4840 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4840 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x7f 32128 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 898272 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 7792 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 2792 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 4840 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4840 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x7f 931520 \
  flags 0x2

# L3-SW-2 → L3-SW-3  ·  cycle 2000000 ns  ·  15 entries
tc qdisc replace dev L3-SW-2-p7 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 13739 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 2792 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 6256 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 973528 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 2792 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 6256 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 959789 \
  flags 0x2

# L3-SW-3 → L3-RC-3  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev L3-SW-3-p1 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 24097 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 985456 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 961359 \
  flags 0x2

# L3-SW-3 → L3-SW-2  ·  cycle 2000000 ns  ·  26 entries
tc qdisc replace dev L3-SW-3-p5 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 11530 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 7792 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 10864 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 4840 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x7f 37640 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 901736 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 7792 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 10864 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 4840 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x7f 940854 \
  flags 0x2

# L3-SW-3 → L3-SW-4  ·  cycle 2000000 ns  ·  11 entries
tc qdisc replace dev L3-SW-3-p7 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 19097 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 9720 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 975064 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 9720 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 955967 \
  flags 0x2

# L3-SW-4 → L3-RC-4  ·  cycle 2000000 ns  ·  17 entries
tc qdisc replace dev L3-SW-4-p4 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 8281 \
  sched-entry S 0x80 4256 \
  sched-entry S 0x7f 11918 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 8184 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 948090 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 4256 \
  sched-entry S 0x7f 11918 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 8184 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 948090 \
  sched-entry S 0x00 4055 \
  flags 0x2

# L3-SW-4 → L3-SW-3  ·  cycle 2000000 ns  ·  17 entries
tc qdisc replace dev L3-SW-4-p5 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 6172 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 9552 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 5352 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 956360 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 9552 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 5352 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 950188 \
  flags 0x2

# L3-SW-5 → L3-RC-5  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev L3-SW-5-p1 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 26663 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 985456 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 958793 \
  flags 0x2

# L3-SW-5 → L3-SW-6  ·  cycle 2000000 ns  ·  16 entries
tc qdisc replace dev L3-SW-5-p4 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 11172 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 25592 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x7f 13528 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 919808 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 25592 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x7f 935172 \
  flags 0x2

# L3-SW-6 → L3-SW-5  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev L3-SW-6-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 21305 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 985456 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 964151 \
  flags 0x2

# L3-SW-6 → L3-SW-7  ·  cycle 2000000 ns  ·  32 entries
# WARNING: 32 entries, but the tc tool takes at most 30 in one command. It ends with an error, and this port gets no gate list.
tc qdisc replace dev L3-SW-6-p4 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 16530 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 2792 \
  sched-entry S 0x80 12160 \
  sched-entry S 0x7f 9616 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x7f 8016 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 419808 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 12160 \
  sched-entry S 0x7f 470504 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 2792 \
  sched-entry S 0x80 12160 \
  sched-entry S 0x7f 9616 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x7f 447368 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 12160 \
  sched-entry S 0x7f 453974 \
  flags 0x2

# L3-SW-7 → L3-DRV-7A  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev L3-SW-7-p1 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 12331 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x7f 869920 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x7f 869920 \
  sched-entry S 0x00 111029 \
  flags 0x2

# L3-SW-7 → L3-DRV-7B  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev L3-SW-7-p3 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 17331 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x7f 869920 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x7f 869920 \
  sched-entry S 0x00 106029 \
  flags 0x2

# L3-SW-7 → L3-SW-6  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev L3-SW-7-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 15947 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 985456 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 969509 \
  flags 0x2

# L3-SW-7 → L3-SW-8  ·  cycle 2000000 ns  ·  46 entries
# WARNING: 46 entries, but the tc tool takes at most 30 in one command. It ends with an error, and this port gets no gate list.
tc qdisc replace dev L3-SW-7-p4 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 3424 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 5456 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 408 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 12160 \
  sched-entry S 0x00 10976 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x7f 2504 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 5864 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 429760 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 12160 \
  sched-entry S 0x00 11488 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 429928 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 5456 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 408 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 12160 \
  sched-entry S 0x00 10976 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x7f 453344 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 12160 \
  sched-entry S 0x00 11488 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 426504 \
  flags 0x2

# L3-SW-8 → L3-AGV-8  ·  cycle 2000000 ns  ·  4 entries
tc qdisc replace dev L3-SW-8-p1 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 15589 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 1969867 \
  flags 0x2

# L3-SW-8 → L3-SW-0  ·  cycle 2000000 ns  ·  48 entries
# WARNING: 48 entries, but the tc tool takes at most 30 in one command. It ends with an error, and this port gets no gate list.
tc qdisc replace dev L3-SW-8-p4 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 6233 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 11141 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 6992 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 10360 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 13344 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 8816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 7400 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 456 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 424712 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 12832 \
  sched-entry S 0x7f 416579 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 11141 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 6992 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 10360 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 13344 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 8816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x7f 454320 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 12832 \
  sched-entry S 0x7f 416579 \
  sched-entry S 0x00 6103 \
  flags 0x2

# L3-SW-8 → L3-SW-7  ·  cycle 2000000 ns  ·  15 entries
tc qdisc replace dev L3-SW-8-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 8509 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 8744 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 971040 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 8744 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 971040 \
  sched-entry S 0x00 3827 \
  flags 0x2

# L3-TMP-2 → L3-SW-2  ·  cycle 2000000 ns  ·  4 entries
tc qdisc replace dev L3-TMP-2-p1 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 108184 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x7f 1869920 \
  sched-entry S 0x00 15176 \
  flags 0x2

# L3-TMP-3 → L3-SW-3  ·  cycle 2000000 ns  ·  4 entries
tc qdisc replace dev L3-TMP-3-p1 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 99362 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x7f 1869920 \
  sched-entry S 0x00 23998 \
  flags 0x2

# L3-TMP-5 → L3-SW-5  ·  cycle 2000000 ns  ·  4 entries
tc qdisc replace dev L3-TMP-5-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 80932 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x7f 1869920 \
  sched-entry S 0x00 42428 \
  flags 0x2

# L3-TST-6 → L3-SW-6  ·  cycle 2000000 ns  ·  4 entries
tc qdisc replace dev L3-TST-6-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 81945 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 1903511 \
  flags 0x2

# L4-AGV-1 → L4-SW-1  ·  cycle 2000000 ns  ·  4 entries
tc qdisc replace dev L4-AGV-1-p1 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 100179 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 1885277 \
  flags 0x2

# L4-CAM-1 → L4-SW-1  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev L4-CAM-1-p1 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 90179 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 985456 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 895277 \
  flags 0x2

# L4-CAM-4 → L4-SW-4  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev L4-CAM-4-p1 parent root handle 100 stab overhead 24 taprio \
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

# L4-CAM-6 → L4-SW-6  ·  cycle 2000000 ns  ·  13 entries
tc qdisc replace dev L4-CAM-6-p0 parent root handle 100 stab overhead 24 taprio \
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

# L4-CAM-7 → L4-SW-7  ·  cycle 2000000 ns  ·  13 entries
tc qdisc replace dev L4-CAM-7-p0 parent root handle 100 stab overhead 24 taprio \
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

# L4-CNC-2 → L4-SW-2  ·  cycle 2000000 ns  ·  25 entries
tc qdisc replace dev L4-CNC-2-p1 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 42013 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2880 \
  sched-entry S 0x7f 236992 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 236992 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 236992 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 234784 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2880 \
  sched-entry S 0x7f 236992 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 236992 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 236992 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 192771 \
  flags 0x2

# L4-CNC-3 → L4-SW-3  ·  cycle 2000000 ns  ·  25 entries
tc qdisc replace dev L4-CNC-3-p1 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 25631 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2880 \
  sched-entry S 0x7f 236992 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 236992 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 236992 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 234784 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2880 \
  sched-entry S 0x7f 236992 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 236992 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 236992 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 209153 \
  flags 0x2

# L4-CNC-5 → L4-SW-5  ·  cycle 2000000 ns  ·  25 entries
tc qdisc replace dev L4-CNC-5-p1 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 54105 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2880 \
  sched-entry S 0x7f 236992 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 236992 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 236992 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 234784 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2880 \
  sched-entry S 0x7f 236992 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 236992 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 236992 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 180679 \
  flags 0x2

# L4-DRV-2 → L4-SW-2  ·  cycle 2000000 ns  ·  25 entries
tc qdisc replace dev L4-DRV-2-p1 parent root handle 100 stab overhead 24 taprio \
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

# L4-DRV-3 → L4-SW-3  ·  cycle 2000000 ns  ·  25 entries
tc qdisc replace dev L4-DRV-3-p1 parent root handle 100 stab overhead 24 taprio \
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

# L4-DRV-5 → L4-SW-5  ·  cycle 2000000 ns  ·  25 entries
tc qdisc replace dev L4-DRV-5-p0 parent root handle 100 stab overhead 24 taprio \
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

# L4-DRV-6A → L4-SW-6  ·  cycle 2000000 ns  ·  13 entries
tc qdisc replace dev L4-DRV-6A-p0 parent root handle 100 stab overhead 24 taprio \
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

# L4-DRV-6B → L4-SW-6  ·  cycle 2000000 ns  ·  13 entries
tc qdisc replace dev L4-DRV-6B-p0 parent root handle 100 stab overhead 24 taprio \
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

# L4-DRV-8A → L4-SW-8  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev L4-DRV-8A-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 442580 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x7f 869920 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x7f 427340 \
  flags 0x2

# L4-DRV-8B → L4-SW-8  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev L4-DRV-8B-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 18644 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x7f 869920 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x7f 869920 \
  sched-entry S 0x00 104716 \
  flags 0x2

# L4-EDGE → L4-SW-0  ·  cycle 2000000 ns  ·  4 entries
tc qdisc replace dev L4-EDGE-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 1000 \
  sched-entry S 0x80 10368 \
  sched-entry S 0x7f 1977296 \
  sched-entry S 0x00 11336 \
  flags 0x2

# L4-HMI → L4-SW-0  ·  cycle 2000000 ns  ·  4 entries
tc qdisc replace dev L4-HMI-p1 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 116536 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x7f 1869944 \
  flags 0x2

# L4-IO-1 → L4-SW-1  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev L4-IO-1-p1 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 45060 \
  sched-entry S 0x80 11840 \
  sched-entry S 0x7f 864800 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 11840 \
  sched-entry S 0x7f 864800 \
  sched-entry S 0x00 78300 \
  flags 0x2

# L4-IO-2 → L4-SW-2  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev L4-IO-2-p1 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 28678 \
  sched-entry S 0x80 11840 \
  sched-entry S 0x7f 864800 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 11840 \
  sched-entry S 0x7f 864800 \
  sched-entry S 0x00 94682 \
  flags 0x2

# L4-IO-3 → L4-SW-3  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev L4-IO-3-p1 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 19344 \
  sched-entry S 0x80 11840 \
  sched-entry S 0x7f 864800 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 11840 \
  sched-entry S 0x7f 864800 \
  sched-entry S 0x00 104016 \
  flags 0x2

# L4-IO-4 → L4-SW-4  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev L4-IO-4-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 10010 \
  sched-entry S 0x80 11840 \
  sched-entry S 0x7f 864800 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 11840 \
  sched-entry S 0x7f 864800 \
  sched-entry S 0x00 113350 \
  flags 0x2

# L4-IO-5 → L4-SW-5  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev L4-IO-5-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 47818 \
  sched-entry S 0x80 11840 \
  sched-entry S 0x7f 864800 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 11840 \
  sched-entry S 0x7f 864800 \
  sched-entry S 0x00 75542 \
  flags 0x2

# L4-IO-6 → L4-SW-6  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev L4-IO-6-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 57152 \
  sched-entry S 0x80 11840 \
  sched-entry S 0x7f 864800 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 11840 \
  sched-entry S 0x7f 864800 \
  sched-entry S 0x00 66208 \
  flags 0x2

# L4-IO-7 → L4-SW-7  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev L4-IO-7-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 74558 \
  sched-entry S 0x80 11840 \
  sched-entry S 0x7f 864800 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 11840 \
  sched-entry S 0x7f 864800 \
  sched-entry S 0x00 48802 \
  flags 0x2

# L4-IO-8 → L4-SW-8  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev L4-IO-8-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 83892 \
  sched-entry S 0x80 11840 \
  sched-entry S 0x7f 864800 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 11840 \
  sched-entry S 0x7f 864800 \
  sched-entry S 0x00 39468 \
  flags 0x2

# L4-LC-4 → L4-SW-4  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev L4-LC-4-p1 parent root handle 100 stab overhead 24 taprio \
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

# L4-PLC → L4-SW-0  ·  cycle 2000000 ns  ·  33 entries
# WARNING: 33 entries, but the tc tool takes at most 30 in one command. It ends with an error, and this port gets no gate list.
tc qdisc replace dev L4-PLC-p1 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 1000 \
  sched-entry S 0x80 2880 \
  sched-entry S 0x00 2120 \
  sched-entry S 0x80 2880 \
  sched-entry S 0x00 2792 \
  sched-entry S 0x80 4928 \
  sched-entry S 0x00 2864 \
  sched-entry S 0x80 4416 \
  sched-entry S 0x00 2120 \
  sched-entry S 0x80 11040 \
  sched-entry S 0x7f 451624 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2880 \
  sched-entry S 0x00 2120 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 477736 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 7136 \
  sched-entry S 0x00 2120 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 9256 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 2864 \
  sched-entry S 0x80 4416 \
  sched-entry S 0x00 2120 \
  sched-entry S 0x80 2880 \
  sched-entry S 0x7f 459784 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2880 \
  sched-entry S 0x00 2120 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 481992 \
  sched-entry S 0x00 11336 \
  flags 0x2

# L4-RC-4 → L4-SW-4  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev L4-RC-4-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 10561 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 985456 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 985456 \
  sched-entry S 0x00 1775 \
  flags 0x2

# L4-SPLC → L4-SW-0  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev L4-SPLC-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 8304 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x7f 869920 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x7f 869920 \
  sched-entry S 0x00 115056 \
  flags 0x2

# L4-SW-0 → DS-2B  ·  cycle 2000000 ns  ·  13 entries
tc qdisc replace dev L4-SW-0-p3 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 13149 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 816 \
  sched-entry S 0x7f 490462 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 221 \
  sched-entry S 0x7f 495665 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 426 \
  sched-entry S 0x7f 501220 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 221 \
  sched-entry S 0x7f 492884 \
  flags 0x2

# L4-SW-0 → L4-EDGE  ·  cycle 2000000 ns  ·  16 entries
tc qdisc replace dev L4-SW-0-p6 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 6607 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 4256 \
  sched-entry S 0x7f 31155 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 24320 \
  sched-entry S 0x7f 463344 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 24320 \
  sched-entry S 0x7f 463344 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 24320 \
  sched-entry S 0x7f 463344 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 24320 \
  sched-entry S 0x7f 408990 \
  flags 0x2

# L4-SW-0 → L4-HMI  ·  cycle 2000000 ns  ·  4 entries
tc qdisc replace dev L4-SW-0-p4 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 27719 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 8160 \
  sched-entry S 0x7f 1951785 \
  flags 0x2

# L4-SW-0 → L4-PLC  ·  cycle 2000000 ns  ·  97 entries
# WARNING: 97 entries, but the tc tool takes at most 30 in one command. It ends with an error, and this port gets no gate list.
tc qdisc replace dev L4-SW-0-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 6223 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 6495 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 5092 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 2792 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 5864 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 2792 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 4840 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 7528 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 6888 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 2792 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 2792 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 2792 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 2792 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 7792 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x7f 375600 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 39288 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 429696 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 2792 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 5864 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 2792 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 4840 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 7528 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 6888 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 2792 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 2792 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 394576 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 39288 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 413693 \
  sched-entry S 0x00 6113 \
  flags 0x2

# L4-SW-0 → L4-SPLC  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev L4-SW-0-p11 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 26048 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x7f 869920 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x7f 869920 \
  sched-entry S 0x00 97312 \
  flags 0x2

# L4-SW-0 → L4-SW-1  ·  cycle 2000000 ns  ·  21 entries
tc qdisc replace dev L4-SW-0-p1 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 6895 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 2792 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 3936 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 8184 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 2792 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 960456 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 8936 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 8184 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 2792 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 960456 \
  sched-entry S 0x00 5441 \
  flags 0x2

# L4-SW-0 → L4-SW-8  ·  cycle 2000000 ns  ·  33 entries
# WARNING: 33 entries, but the tc tool takes at most 30 in one command. It ends with an error, and this port gets no gate list.
tc qdisc replace dev L4-SW-0-p9 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 4687 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 9256 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4400 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 2792 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 461992 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 481992 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 9256 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4400 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 2792 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 461992 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 481992 \
  sched-entry S 0x00 7649 \
  flags 0x2

# L4-SW-1 → L4-AGV-1  ·  cycle 2000000 ns  ·  4 entries
tc qdisc replace dev L4-SW-1-p3 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 4917 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 1980539 \
  flags 0x2

# L4-SW-1 → L4-SW-0  ·  cycle 2000000 ns  ·  43 entries
# WARNING: 43 entries, but the tc tool takes at most 30 in one command. It ends with an error, and this port gets no gate list.
tc qdisc replace dev L4-SW-1-p2 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 9890 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 8970 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 4840 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 28264 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 7792 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 889934 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 8970 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 4840 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 28264 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 890044 \
  flags 0x2

# L4-SW-1 → L4-SW-2  ·  cycle 2000000 ns  ·  19 entries
tc qdisc replace dev L4-SW-1-p5 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 12253 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 7400 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 9720 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 2792 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 960456 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 7400 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 9720 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 2792 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 960456 \
  sched-entry S 0x00 83 \
  flags 0x2

# L4-SW-2 → L4-CNC-2  ·  cycle 2000000 ns  ·  31 entries
# WARNING: 31 entries, but the tc tool takes at most 30 in one command. It ends with an error, and this port gets no gate list.
tc qdisc replace dev L4-SW-2-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 10760 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 18843 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 203605 \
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
  sched-entry S 0x7f 18843 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 203605 \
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

# L4-SW-2 → L4-DRV-2  ·  cycle 2000000 ns  ·  25 entries
tc qdisc replace dev L4-SW-2-p4 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 60254 \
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
  sched-entry S 0x00 63106 \
  flags 0x2

# L4-SW-2 → L4-SW-1  ·  cycle 2000000 ns  ·  31 entries
# WARNING: 31 entries, but the tc tool takes at most 30 in one command. It ends with an error, and this port gets no gate list.
tc qdisc replace dev L4-SW-2-p7 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 6068 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 7434 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 4840 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 8816 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 944278 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 7434 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 4840 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 8816 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 938210 \
  flags 0x2

# L4-SW-2 → L4-SW-3  ·  cycle 2000000 ns  ·  15 entries
tc qdisc replace dev L4-SW-2-p5 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 5275 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 5864 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 11256 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 965456 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 5864 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 11256 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 960181 \
  flags 0x2

# L4-SW-3 → L4-CNC-3  ·  cycle 2000000 ns  ·  31 entries
# WARNING: 31 entries, but the tc tool takes at most 30 in one command. It ends with an error, and this port gets no gate list.
tc qdisc replace dev L4-SW-3-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 10760 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 19201 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 203247 \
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
  sched-entry S 0x7f 19201 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 203247 \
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

# L4-SW-3 → L4-DRV-3  ·  cycle 2000000 ns  ·  25 entries
tc qdisc replace dev L4-SW-3-p4 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 43872 \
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
  sched-entry S 0x00 79488 \
  flags 0x2

# L4-SW-3 → L4-SW-2  ·  cycle 2000000 ns  ·  23 entries
tc qdisc replace dev L4-SW-3-p7 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 2246 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 5898 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 5864 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 7792 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 956838 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 5898 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 5864 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 7792 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 954592 \
  flags 0x2

# L4-SW-3 → L4-SW-4  ·  cycle 2000000 ns  ·  11 entries
tc qdisc replace dev L4-SW-3-p5 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 10633 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 980456 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 969823 \
  flags 0x2

# L4-SW-4 → L4-RC-4  ·  cycle 2000000 ns  ·  17 entries
tc qdisc replace dev L4-SW-4-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 8281 \
  sched-entry S 0x80 4256 \
  sched-entry S 0x7f 3454 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 2792 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 961946 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 4256 \
  sched-entry S 0x7f 3454 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 2792 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 961946 \
  sched-entry S 0x00 4055 \
  flags 0x2

# L4-SW-4 → L4-SW-3  ·  cycle 2000000 ns  ·  15 entries
tc qdisc replace dev L4-SW-4-p7 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 10760 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4362 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 6888 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x7f 972350 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4362 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 6888 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x7f 972350 \
  sched-entry S 0x00 1576 \
  flags 0x2

# L4-SW-5 → L4-CNC-5  ·  cycle 2000000 ns  ·  31 entries
# WARNING: 31 entries, but the tc tool takes at most 30 in one command. It ends with an error, and this port gets no gate list.
tc qdisc replace dev L4-SW-5-p2 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 10760 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 22351 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 200097 \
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
  sched-entry S 0x7f 22351 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 200097 \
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

# L4-SW-5 → L4-DRV-5  ·  cycle 2000000 ns  ·  25 entries
tc qdisc replace dev L4-SW-5-p6 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 72346 \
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
  sched-entry S 0x00 51014 \
  flags 0x2

# L4-SW-5 → L4-SW-6  ·  cycle 2000000 ns  ·  11 entries
tc qdisc replace dev L4-SW-5-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 50362 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 7792 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 976480 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 7792 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 926118 \
  flags 0x2

# L4-SW-6 → L4-DRV-6A  ·  cycle 2000000 ns  ·  13 entries
tc qdisc replace dev L4-SW-6-p3 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 16153 \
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
  sched-entry S 0x00 107207 \
  flags 0x2

# L4-SW-6 → L4-DRV-6B  ·  cycle 2000000 ns  ·  13 entries
tc qdisc replace dev L4-SW-6-p1 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 21153 \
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
  sched-entry S 0x00 102207 \
  flags 0x2

# L4-SW-6 → L4-SW-5  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev L4-SW-6-p4 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 28425 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 985456 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 957031 \
  flags 0x2

# L4-SW-6 → L4-SW-7  ·  cycle 2000000 ns  ·  43 entries
# WARNING: 43 entries, but the tc tool takes at most 30 in one command. It ends with an error, and this port gets no gate list.
tc qdisc replace dev L4-SW-6-p0 parent root handle 100 stab overhead 24 taprio \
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
  sched-entry S 0x7f 21776 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 419184 \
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
  sched-entry S 0x7f 21776 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 419184 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 12160 \
  sched-entry S 0x7f 465504 \
  sched-entry S 0x00 1576 \
  flags 0x2

# L4-SW-7 → L4-SW-6  ·  cycle 2000000 ns  ·  27 entries
tc qdisc replace dev L4-SW-7-p4 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 12331 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 5064 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 462384 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 481992 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 5064 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 462384 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 481992 \
  sched-entry S 0x00 5 \
  flags 0x2

# L4-SW-7 → L4-SW-8  ·  cycle 2000000 ns  ·  52 entries
# WARNING: 52 entries, but the tc tool takes at most 30 in one command. It ends with an error, and this port gets no gate list.
tc qdisc replace dev L4-SW-7-p0 parent root handle 100 stab overhead 24 taprio \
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
  sched-entry S 0x00 10976 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 4840 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 4840 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x7f 4432 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 392648 \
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
  sched-entry S 0x00 10976 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 4840 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 4840 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x7f 411624 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 3480 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 24320 \
  sched-entry S 0x7f 439610 \
  flags 0x2

# L4-SW-8 → L4-DRV-8A  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev L4-SW-8-p3 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 33509 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x7f 869920 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x7f 869920 \
  sched-entry S 0x00 89851 \
  flags 0x2

# L4-SW-8 → L4-DRV-8B  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev L4-SW-8-p1 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 23437 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x7f 869920 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x7f 869920 \
  sched-entry S 0x00 99923 \
  flags 0x2

# L4-SW-8 → L4-SW-0  ·  cycle 2000000 ns  ·  56 entries
# WARNING: 56 entries, but the tc tool takes at most 30 in one command. It ends with an error, and this port gets no gate list.
tc qdisc replace dev L4-SW-8-p0 parent root handle 100 stab overhead 24 taprio \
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
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 9968 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 25504 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 5864 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x7f 456 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 391112 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 14968 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 24992 \
  sched-entry S 0x7f 429696 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 9968 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 25504 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 5864 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x7f 406112 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 14968 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 24992 \
  sched-entry S 0x7f 423628 \
  flags 0x2

# L4-SW-8 → L4-SW-7  ·  cycle 2000000 ns  ·  27 entries
tc qdisc replace dev L4-SW-8-p4 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 8509 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 3528 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 463920 \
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
  sched-entry S 0x7f 463920 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 481992 \
  sched-entry S 0x00 3827 \
  flags 0x2

# L4-TST-7 → L4-SW-7  ·  cycle 2000000 ns  ·  4 entries
tc qdisc replace dev L4-TST-7-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 89821 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 1895635 \
  flags 0x2

# L5-CAM-2 → L5-SW-2  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev L5-CAM-2-p1 parent root handle 100 stab overhead 24 taprio \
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

# L5-CAM-3 → L5-SW-3  ·  cycle 2000000 ns  ·  13 entries
tc qdisc replace dev L5-CAM-3-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 22375 \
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
  sched-entry S 0x7f 453129 \
  flags 0x2

# L5-CAM-4 → L5-SW-4  ·  cycle 2000000 ns  ·  13 entries
tc qdisc replace dev L5-CAM-4-p1 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 7241 \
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
  sched-entry S 0x00 5095 \
  flags 0x2

# L5-CAM-5 → L5-SW-5  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev L5-CAM-5-p0 parent root handle 100 stab overhead 24 taprio \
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

# L5-CAM-7 → L5-SW-7  ·  cycle 2000000 ns  ·  13 entries
tc qdisc replace dev L5-CAM-7-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 49845 \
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
  sched-entry S 0x7f 425659 \
  flags 0x2

# L5-DRV-1A → L5-SW-1  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev L5-DRV-1A-p1 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 459556 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x7f 869920 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x7f 410364 \
  flags 0x2

# L5-DRV-1B → L5-SW-1  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev L5-DRV-1B-p1 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 18644 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x7f 869920 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x7f 869920 \
  sched-entry S 0x00 104716 \
  flags 0x2

# L5-DRV-3A → L5-SW-3  ·  cycle 2000000 ns  ·  13 entries
tc qdisc replace dev L5-DRV-3A-p1 parent root handle 100 stab overhead 24 taprio \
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

# L5-DRV-3B → L5-SW-3  ·  cycle 2000000 ns  ·  13 entries
tc qdisc replace dev L5-DRV-3B-p1 parent root handle 100 stab overhead 24 taprio \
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

# L5-DRV-8A → L5-SW-8  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev L5-DRV-8A-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 471716 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x7f 869920 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x7f 398204 \
  flags 0x2

# L5-DRV-8B → L5-SW-8  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev L5-DRV-8B-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 28644 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x7f 869920 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x7f 869920 \
  sched-entry S 0x00 94716 \
  flags 0x2

# L5-EDGE → L5-SW-0  ·  cycle 2000000 ns  ·  6 entries
tc qdisc replace dev L5-EDGE-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 1000 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 11908 \
  sched-entry S 0x80 8160 \
  sched-entry S 0x7f 1965388 \
  sched-entry S 0x00 11336 \
  flags 0x2

# L5-HMI → L5-SW-0  ·  cycle 2000000 ns  ·  4 entries
tc qdisc replace dev L5-HMI-p1 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 111464 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x7f 1875016 \
  flags 0x2

# L5-IO-1 → L5-SW-1  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev L5-IO-1-p1 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 92796 \
  sched-entry S 0x80 11840 \
  sched-entry S 0x7f 864800 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 11840 \
  sched-entry S 0x7f 864800 \
  sched-entry S 0x00 30564 \
  flags 0x2

# L5-IO-2 → L5-SW-2  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev L5-IO-2-p1 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 83462 \
  sched-entry S 0x80 11840 \
  sched-entry S 0x7f 864800 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 11840 \
  sched-entry S 0x7f 864800 \
  sched-entry S 0x00 39898 \
  flags 0x2

# L5-IO-3 → L5-SW-3  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev L5-IO-3-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 74128 \
  sched-entry S 0x80 11840 \
  sched-entry S 0x7f 864800 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 11840 \
  sched-entry S 0x7f 864800 \
  sched-entry S 0x00 49232 \
  flags 0x2

# L5-IO-4 → L5-SW-4  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev L5-IO-4-p1 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 64794 \
  sched-entry S 0x80 11840 \
  sched-entry S 0x7f 864800 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 11840 \
  sched-entry S 0x7f 864800 \
  sched-entry S 0x00 58566 \
  flags 0x2

# L5-IO-5 → L5-SW-5  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev L5-IO-5-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 31546 \
  sched-entry S 0x80 11840 \
  sched-entry S 0x7f 864800 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 11840 \
  sched-entry S 0x7f 864800 \
  sched-entry S 0x00 91814 \
  flags 0x2

# L5-IO-6 → L5-SW-6  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev L5-IO-6-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 40880 \
  sched-entry S 0x80 11840 \
  sched-entry S 0x7f 864800 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 11840 \
  sched-entry S 0x7f 864800 \
  sched-entry S 0x00 82480 \
  flags 0x2

# L5-IO-7 → L5-SW-7  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev L5-IO-7-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 50214 \
  sched-entry S 0x80 11840 \
  sched-entry S 0x7f 864800 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 11840 \
  sched-entry S 0x7f 864800 \
  sched-entry S 0x00 73146 \
  flags 0x2

# L5-IO-8 → L5-SW-8  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev L5-IO-8-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 59548 \
  sched-entry S 0x80 11840 \
  sched-entry S 0x7f 864800 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 11840 \
  sched-entry S 0x7f 864800 \
  sched-entry S 0x00 63812 \
  flags 0x2

# L5-LC-2 → L5-SW-2  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev L5-LC-2-p1 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 33102 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x7f 869920 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x7f 869920 \
  sched-entry S 0x00 90258 \
  flags 0x2

# L5-LC-5 → L5-SW-5  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev L5-LC-5-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 83610 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x7f 869920 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x7f 869920 \
  sched-entry S 0x00 39750 \
  flags 0x2

# L5-PLC → L5-SW-0  ·  cycle 2000000 ns  ·  39 entries
# WARNING: 39 entries, but the tc tool takes at most 30 in one command. It ends with an error, and this port gets no gate list.
tc qdisc replace dev L5-PLC-p2 parent root handle 100 stab overhead 24 taprio \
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
  sched-entry S 0x80 10368 \
  sched-entry S 0x7f 24338 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 6464 \
  sched-entry S 0x7f 415694 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 4928 \
  sched-entry S 0x00 72 \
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
  sched-entry S 0x7f 36754 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 415694 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 481992 \
  sched-entry S 0x00 11336 \
  flags 0x2

# L5-RC-2 → L5-SW-2  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev L5-RC-2-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 30477 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 985456 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 954979 \
  flags 0x2

# L5-RC-5 → L5-SW-5  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev L5-RC-5-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 9761 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 985456 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 975695 \
  flags 0x2

# L5-RC-6 → L5-SW-6  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev L5-RC-6-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 20119 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 3392 \
  sched-entry S 0x7f 984272 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 3392 \
  sched-entry S 0x7f 964153 \
  flags 0x2

# L5-SIO-6 → L5-SW-6  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev L5-SIO-6-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 36000 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x7f 869920 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x7f 869920 \
  sched-entry S 0x00 87360 \
  flags 0x2

# L5-SPLC → L5-SW-0  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev L5-SPLC-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 20232 \
  sched-entry S 0x80 13440 \
  sched-entry S 0x7f 863200 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 13440 \
  sched-entry S 0x7f 863200 \
  sched-entry S 0x00 103128 \
  flags 0x2

# L5-SW-0 → DS-3A  ·  cycle 2000000 ns  ·  13 entries
tc qdisc replace dev L5-SW-0-p5 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 25057 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 816 \
  sched-entry S 0x7f 47644 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 221 \
  sched-entry S 0x7f 431503 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 426 \
  sched-entry S 0x7f 565382 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 221 \
  sched-entry S 0x7f 923794 \
  flags 0x2

# L5-SW-0 → L5-EDGE  ·  cycle 2000000 ns  ·  17 entries
tc qdisc replace dev L5-SW-0-p6 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 61441 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 4256 \
  sched-entry S 0x00 5633 \
  sched-entry S 0x80 36480 \
  sched-entry S 0x00 11984 \
  sched-entry S 0x80 4256 \
  sched-entry S 0x7f 434944 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 36480 \
  sched-entry S 0x7f 451184 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 36480 \
  sched-entry S 0x7f 451184 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 36480 \
  sched-entry S 0x7f 379854 \
  flags 0x2

# L5-SW-0 → L5-HMI  ·  cycle 2000000 ns  ·  4 entries
tc qdisc replace dev L5-SW-0-p4 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 20511 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 8160 \
  sched-entry S 0x7f 1958993 \
  flags 0x2

# L5-SW-0 → L5-PLC  ·  cycle 2000000 ns  ·  97 entries
# WARNING: 97 entries, but the tc tool takes at most 30 in one command. It ends with an error, and this port gets no gate list.
tc qdisc replace dev L5-SW-0-p1 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 6223 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 6474 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 5113 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 9328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 5864 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 2792 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 2792 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 2792 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 11040 \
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
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 2792 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x7f 380672 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 56264 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 11488 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 400560 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 9328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 5864 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 2792 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 2792 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 2792 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 11040 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x7f 396696 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 56264 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 11488 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 384557 \
  sched-entry S 0x00 6113 \
  flags 0x2

# L5-SW-0 → L5-SPLC  ·  cycle 2000000 ns  ·  11 entries
tc qdisc replace dev L5-SW-0-p9 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 50506 \
  sched-entry S 0x80 13440 \
  sched-entry S 0x00 44712 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x7f 811768 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 13440 \
  sched-entry S 0x00 44712 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x7f 811768 \
  sched-entry S 0x00 72854 \
  flags 0x2

# L5-SW-0 → L5-SW-1  ·  cycle 2000000 ns  ·  37 entries
# WARNING: 37 entries, but the tc tool takes at most 30 in one command. It ends with an error, and this port gets no gate list.
tc qdisc replace dev L5-SW-0-p3 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 4687 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 9792 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 454992 \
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
  sched-entry S 0x00 9792 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 454992 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 481992 \
  sched-entry S 0x00 7649 \
  flags 0x2

# L5-SW-0 → L5-SW-8  ·  cycle 2000000 ns  ·  23 entries
tc qdisc replace dev L5-SW-0-p11 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 5359 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 5864 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 2792 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 5864 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 962384 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 5864 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 2792 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 5864 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 962384 \
  sched-entry S 0x00 6977 \
  flags 0x2

# L5-SW-1 → L5-DRV-1A  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev L5-SW-1-p1 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 18509 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x7f 869920 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x7f 869920 \
  sched-entry S 0x00 104851 \
  flags 0x2

# L5-SW-1 → L5-DRV-1B  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev L5-SW-1-p3 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 23509 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x7f 869920 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x7f 869920 \
  sched-entry S 0x00 99851 \
  flags 0x2

# L5-SW-1 → L5-SW-0  ·  cycle 2000000 ns  ·  61 entries
# WARNING: 61 entries, but the tc tool takes at most 30 in one command. It ends with an error, and this port gets no gate list.
tc qdisc replace dev L5-SW-1-p6 parent root handle 100 stab overhead 24 taprio \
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
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 5272 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 6048 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 408 \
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
  sched-entry S 0x7f 391184 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 31944 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 24992 \
  sched-entry S 0x7f 412720 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 5272 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 6048 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 408 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 25504 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x7f 397208 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 31944 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 24992 \
  sched-entry S 0x7f 406652 \
  flags 0x2

# L5-SW-1 → L5-SW-2  ·  cycle 2000000 ns  ·  31 entries
# WARNING: 31 entries, but the tc tool takes at most 30 in one command. It ends with an error, and this port gets no gate list.
tc qdisc replace dev L5-SW-1-p7 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 8509 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 3528 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 8256 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 454992 \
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
  sched-entry S 0x00 8256 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 454992 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 481992 \
  sched-entry S 0x00 3827 \
  flags 0x2

# L5-SW-2 → L5-RC-2  ·  cycle 2000000 ns  ·  17 entries
tc qdisc replace dev L5-SW-2-p4 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 8281 \
  sched-entry S 0x80 4256 \
  sched-entry S 0x7f 10530 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 6720 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 950942 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 4256 \
  sched-entry S 0x7f 10530 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 6720 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 950942 \
  sched-entry S 0x00 4055 \
  flags 0x2

# L5-SW-2 → L5-SW-1  ·  cycle 2000000 ns  ·  55 entries
# WARNING: 55 entries, but the tc tool takes at most 30 in one command. It ends with an error, and this port gets no gate list.
tc qdisc replace dev L5-SW-2-p5 parent root handle 100 stab overhead 24 taprio \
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
  sched-entry S 0x7f 10272 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4512 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 2792 \
  sched-entry S 0x80 24320 \
  sched-entry S 0x00 10976 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 7792 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 392720 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 20456 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 24320 \
  sched-entry S 0x7f 424880 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 10272 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4512 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 2792 \
  sched-entry S 0x80 24320 \
  sched-entry S 0x00 10976 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x7f 402720 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 20456 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 24320 \
  sched-entry S 0x7f 422634 \
  flags 0x2

# L5-SW-2 → L5-SW-3  ·  cycle 2000000 ns  ·  21 entries
tc qdisc replace dev L5-SW-2-p7 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 12331 \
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
  sched-entry S 0x00 5 \
  flags 0x2

# L5-SW-3 → L5-DRV-3A  ·  cycle 2000000 ns  ·  13 entries
tc qdisc replace dev L5-SW-3-p1 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 16153 \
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
  sched-entry S 0x00 107207 \
  flags 0x2

# L5-SW-3 → L5-DRV-3B  ·  cycle 2000000 ns  ·  13 entries
tc qdisc replace dev L5-SW-3-p3 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 21153 \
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
  sched-entry S 0x00 102207 \
  flags 0x2

# L5-SW-3 → L5-SW-2  ·  cycle 2000000 ns  ·  45 entries
# WARNING: 45 entries, but the tc tool takes at most 30 in one command. It ends with an error, and this port gets no gate list.
tc qdisc replace dev L5-SW-3-p5 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 10760 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 8968 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 24320 \
  sched-entry S 0x7f 9616 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 11768 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 394256 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 8968 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 24320 \
  sched-entry S 0x7f 436368 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 8968 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 24320 \
  sched-entry S 0x7f 9616 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x7f 408232 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 8968 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 24320 \
  sched-entry S 0x7f 436368 \
  sched-entry S 0x00 1576 \
  flags 0x2

# L5-SW-4 → L5-SW-3  ·  cycle 2000000 ns  ·  22 entries
tc qdisc replace dev L5-SW-4-p5 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 10090 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 12160 \
  sched-entry S 0x7f 32752 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x7f 3408 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 411280 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 12160 \
  sched-entry S 0x7f 475504 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 12160 \
  sched-entry S 0x7f 32752 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x7f 429232 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 12160 \
  sched-entry S 0x7f 465414 \
  flags 0x2

# L5-SW-5 → L5-RC-5  ·  cycle 2000000 ns  ·  17 entries
tc qdisc replace dev L5-SW-5-p6 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 8281 \
  sched-entry S 0x80 4256 \
  sched-entry S 0x7f 13454 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 4720 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 950018 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 4256 \
  sched-entry S 0x7f 13454 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 4720 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 950018 \
  sched-entry S 0x00 4055 \
  flags 0x2

# L5-SW-5 → L5-SW-6  ·  cycle 2000000 ns  ·  19 entries
tc qdisc replace dev L5-SW-5-p4 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 14994 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 4552 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x7f 33424 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 920952 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 4552 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x7f 33424 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 905958 \
  flags 0x2

# L5-SW-6 → L5-RC-6  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev L5-SW-6-p1 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 25633 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 985456 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 959823 \
  flags 0x2

# L5-SW-6 → L5-SW-5  ·  cycle 2000000 ns  ·  11 entries
tc qdisc replace dev L5-SW-6-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 20633 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 6256 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 978528 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 6256 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 957895 \
  flags 0x2

# L5-SW-6 → L5-SW-7  ·  cycle 2000000 ns  ·  31 entries
# WARNING: 31 entries, but the tc tool takes at most 30 in one command. It ends with an error, and this port gets no gate list.
tc qdisc replace dev L5-SW-6-p4 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 20352 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 2792 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 5864 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x7f 27912 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 12048 \
  sched-entry S 0x80 4256 \
  sched-entry S 0x7f 906184 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 2792 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 5864 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x7f 27912 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 902136 \
  flags 0x2

# L5-SW-6 → L5-WC-6  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev L5-SW-6-p6 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 26536 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x7f 986480 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x7f 959944 \
  flags 0x2

# L5-SW-7 → L5-SW-6  ·  cycle 2000000 ns  ·  15 entries
tc qdisc replace dev L5-SW-7-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 15275 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 2792 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 2792 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 976992 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 2792 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 2792 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 961717 \
  flags 0x2

# L5-SW-7 → L5-SW-8  ·  cycle 2000000 ns  ·  45 entries
# WARNING: 45 entries, but the tc tool takes at most 30 in one command. It ends with an error, and this port gets no gate list.
tc qdisc replace dev L5-SW-7-p4 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 25710 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 2792 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4840 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 11088 \
  sched-entry S 0x80 12160 \
  sched-entry S 0x00 11488 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 10632 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 2792 \
  sched-entry S 0x80 4256 \
  sched-entry S 0x7f 443456 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 12160 \
  sched-entry S 0x7f 436184 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 2792 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4840 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 11088 \
  sched-entry S 0x80 12160 \
  sched-entry S 0x00 11488 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 463344 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 12160 \
  sched-entry S 0x7f 410474 \
  flags 0x2

# L5-SW-8 → L5-DRV-8A  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev L5-SW-8-p1 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 9181 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x7f 869920 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x7f 869920 \
  sched-entry S 0x00 114179 \
  flags 0x2

# L5-SW-8 → L5-DRV-8B  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev L5-SW-8-p3 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 14181 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x7f 869920 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x7f 869920 \
  sched-entry S 0x00 109179 \
  flags 0x2

# L5-SW-8 → L5-SW-0  ·  cycle 2000000 ns  ·  51 entries
# WARNING: 51 entries, but the tc tool takes at most 30 in one command. It ends with an error, and this port gets no gate list.
tc qdisc replace dev L5-SW-8-p4 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 26068 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 2792 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 2792 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 5352 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x7f 4728 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 12832 \
  sched-entry S 0x00 12168 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 4840 \
  sched-entry S 0x80 4256 \
  sched-entry S 0x7f 451360 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 12832 \
  sched-entry S 0x7f 420560 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 2792 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 2792 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 5352 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x7f 4728 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 12832 \
  sched-entry S 0x7f 474832 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 12832 \
  sched-entry S 0x7f 394492 \
  flags 0x2

# L5-SW-8 → L5-SW-7  ·  cycle 2000000 ns  ·  15 entries
tc qdisc replace dev L5-SW-8-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 9917 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 2792 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 975456 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 2792 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 965539 \
  flags 0x2

# L5-TST-4 → L5-SW-4  ·  cycle 2000000 ns  ·  4 entries
tc qdisc replace dev L5-TST-4-p1 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 79033 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 1906423 \
  flags 0x2

# L5-TST-7 → L5-SW-7  ·  cycle 2000000 ns  ·  4 entries
tc qdisc replace dev L5-TST-7-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 94749 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 1890707 \
  flags 0x2

# L5-WC-6 → L5-SW-6  ·  cycle 2000000 ns  ·  4 entries
tc qdisc replace dev L5-WC-6-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 90295 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 4256 \
  sched-entry S 0x7f 1893113 \
  flags 0x2

# L6-CAM-2 → L6-SW-2  ·  cycle 2000000 ns  ·  13 entries
tc qdisc replace dev L6-CAM-2-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 62083 \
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
  sched-entry S 0x7f 413421 \
  flags 0x2

# L6-CAM-3 → L6-SW-3  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev L6-CAM-3-p1 parent root handle 100 stab overhead 24 taprio \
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

# L6-CAM-4 → L6-SW-4  ·  cycle 2000000 ns  ·  13 entries
tc qdisc replace dev L6-CAM-4-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 7143 \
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
  sched-entry S 0x7f 468361 \
  flags 0x2

# L6-CAM-6 → L6-SW-6  ·  cycle 2000000 ns  ·  13 entries
tc qdisc replace dev L6-CAM-6-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 34613 \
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
  sched-entry S 0x7f 440891 \
  flags 0x2

# L6-CAM-7 → L6-SW-7  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev L6-CAM-7-p0 parent root handle 100 stab overhead 24 taprio \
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

# L6-DRV-1A → L6-SW-1  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev L6-DRV-1A-p1 parent root handle 100 stab overhead 24 taprio \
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

# L6-DRV-1B → L6-SW-1  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev L6-DRV-1B-p1 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 32466 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x7f 869920 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x7f 869920 \
  sched-entry S 0x00 90894 \
  flags 0x2

# L6-DRV-2A → L6-SW-2  ·  cycle 2000000 ns  ·  13 entries
tc qdisc replace dev L6-DRV-2A-p1 parent root handle 100 stab overhead 24 taprio \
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

# L6-DRV-2B → L6-SW-2  ·  cycle 2000000 ns  ·  13 entries
tc qdisc replace dev L6-DRV-2B-p1 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 18644 \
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
  sched-entry S 0x00 104716 \
  flags 0x2

# L6-DRV-4A → L6-SW-4  ·  cycle 2000000 ns  ·  13 entries
tc qdisc replace dev L6-DRV-4A-p1 parent root handle 100 stab overhead 24 taprio \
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

# L6-DRV-4B → L6-SW-4  ·  cycle 2000000 ns  ·  13 entries
tc qdisc replace dev L6-DRV-4B-p1 parent root handle 100 stab overhead 24 taprio \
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

# L6-DRV-5 → L6-SW-5  ·  cycle 2000000 ns  ·  25 entries
tc qdisc replace dev L6-DRV-5-p0 parent root handle 100 stab overhead 24 taprio \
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

# L6-DRV-8A → L6-SW-8  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev L6-DRV-8A-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 37466 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x7f 869920 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x7f 869920 \
  sched-entry S 0x00 85894 \
  flags 0x2

# L6-DRV-8B → L6-SW-8  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev L6-DRV-8B-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 42466 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x7f 869920 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x7f 869920 \
  sched-entry S 0x00 80894 \
  flags 0x2

# L6-EDGE → L6-SW-0  ·  cycle 2000000 ns  ·  4 entries
tc qdisc replace dev L6-EDGE-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 84529 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 10368 \
  sched-entry S 0x7f 1892767 \
  flags 0x2

# L6-HMI → L6-SW-0  ·  cycle 2000000 ns  ·  4 entries
tc qdisc replace dev L6-HMI-p1 parent root handle 100 stab overhead 24 taprio \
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

# L6-IO-1 → L6-SW-1  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev L6-IO-1-p1 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 77874 \
  sched-entry S 0x80 11840 \
  sched-entry S 0x7f 864800 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 11840 \
  sched-entry S 0x7f 864800 \
  sched-entry S 0x00 45486 \
  flags 0x2

# L6-IO-2 → L6-SW-2  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev L6-IO-2-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 107860 \
  sched-entry S 0x80 11840 \
  sched-entry S 0x7f 864800 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 11840 \
  sched-entry S 0x7f 864800 \
  sched-entry S 0x00 15500 \
  flags 0x2

# L6-IO-3 → L6-SW-3  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev L6-IO-3-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 98526 \
  sched-entry S 0x80 11840 \
  sched-entry S 0x7f 864800 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 11840 \
  sched-entry S 0x7f 864800 \
  sched-entry S 0x00 24834 \
  flags 0x2

# L6-IO-4 → L6-SW-4  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev L6-IO-4-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 89192 \
  sched-entry S 0x80 11840 \
  sched-entry S 0x7f 864800 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 11840 \
  sched-entry S 0x7f 864800 \
  sched-entry S 0x00 34168 \
  flags 0x2

# L6-IO-5 → L6-SW-5  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev L6-IO-5-p0 parent root handle 100 stab overhead 24 taprio \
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

# L6-IO-6 → L6-SW-6  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev L6-IO-6-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 81366 \
  sched-entry S 0x80 11840 \
  sched-entry S 0x7f 864800 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 11840 \
  sched-entry S 0x7f 864800 \
  sched-entry S 0x00 41994 \
  flags 0x2

# L6-IO-7 → L6-SW-7  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev L6-IO-7-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 52500 \
  sched-entry S 0x80 11840 \
  sched-entry S 0x7f 864800 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 11840 \
  sched-entry S 0x7f 864800 \
  sched-entry S 0x00 70860 \
  flags 0x2

# L6-IO-8 → L6-SW-8  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev L6-IO-8-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 61834 \
  sched-entry S 0x80 11840 \
  sched-entry S 0x7f 864800 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 11840 \
  sched-entry S 0x7f 864800 \
  sched-entry S 0x00 61526 \
  flags 0x2

# L6-LC-3 → L6-SW-3  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev L6-LC-3-p1 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 29822 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x7f 869920 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x7f 869920 \
  sched-entry S 0x00 93538 \
  flags 0x2

# L6-LC-7 → L6-SW-7  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev L6-LC-7-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 474692 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x7f 869920 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x7f 395228 \
  flags 0x2

# L6-PLC → L6-SW-0  ·  cycle 2000000 ns  ·  53 entries
# WARNING: 53 entries, but the tc tool takes at most 30 in one command. It ends with an error, and this port gets no gate list.
tc qdisc replace dev L6-PLC-p1 parent root handle 100 stab overhead 24 taprio \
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
  sched-entry S 0x80 4928 \
  sched-entry S 0x00 2280 \
  sched-entry S 0x80 2880 \
  sched-entry S 0x00 3376 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 3272 \
  sched-entry S 0x80 12416 \
  sched-entry S 0x7f 8780 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2880 \
  sched-entry S 0x7f 417308 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 471992 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 1344 \
  sched-entry S 0x00 3656 \
  sched-entry S 0x80 1344 \
  sched-entry S 0x00 3656 \
  sched-entry S 0x80 2880 \
  sched-entry S 0x00 2120 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 6536 \
  sched-entry S 0x80 2880 \
  sched-entry S 0x00 3376 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 24468 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2880 \
  sched-entry S 0x7f 417308 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 471992 \
  sched-entry S 0x00 11336 \
  flags 0x2

# L6-PLC-5 → L6-SW-5  ·  cycle 2000000 ns  ·  25 entries
tc qdisc replace dev L6-PLC-5-p1 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 32047 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2880 \
  sched-entry S 0x7f 236992 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 236992 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 236992 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 234784 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2880 \
  sched-entry S 0x7f 236992 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 236992 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 236992 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 202737 \
  flags 0x2

# L6-RC-3 → L6-SW-3  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev L6-RC-3-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 27405 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 985456 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 958051 \
  flags 0x2

# L6-RC-7 → L6-SW-7  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev L6-RC-7-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 37763 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 985456 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 947693 \
  flags 0x2

# L6-SIO-5 → L6-SW-5  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev L6-SIO-5-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 460328 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x7f 869920 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x7f 409592 \
  flags 0x2

# L6-SPLC → L6-SW-0  ·  cycle 2000000 ns  ·  11 entries
tc qdisc replace dev L6-SPLC-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 13696 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x00 7424 \
  sched-entry S 0x80 13440 \
  sched-entry S 0x7f 849056 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x00 7424 \
  sched-entry S 0x80 13440 \
  sched-entry S 0x7f 849056 \
  sched-entry S 0x00 109664 \
  flags 0x2

# L6-SW-0 → DS-3B  ·  cycle 2000000 ns  ·  13 entries
tc qdisc replace dev L6-SW-0-p3 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 40981 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 426 \
  sched-entry S 0x7f 29824 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 221 \
  sched-entry S 0x7f 35094 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 816 \
  sched-entry S 0x7f 961401 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 221 \
  sched-entry S 0x7f 926080 \
  flags 0x2

# L6-SW-0 → L6-EDGE  ·  cycle 2000000 ns  ·  16 entries
tc qdisc replace dev L6-SW-0-p6 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 11607 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 4256 \
  sched-entry S 0x7f 55369 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 36480 \
  sched-entry S 0x7f 451184 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 36480 \
  sched-entry S 0x7f 451184 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 36480 \
  sched-entry S 0x7f 451184 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 36480 \
  sched-entry S 0x7f 367616 \
  flags 0x2

# L6-SW-0 → L6-HMI  ·  cycle 2000000 ns  ·  4 entries
tc qdisc replace dev L6-SW-0-p4 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 38039 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 8160 \
  sched-entry S 0x7f 1941465 \
  flags 0x2

# L6-SW-0 → L6-PLC  ·  cycle 2000000 ns  ·  105 entries
# WARNING: 105 entries, but the tc tool takes at most 30 in one command. It ends with an error, and this port gets no gate list.
tc qdisc replace dev L6-SW-0-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 5234 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 11986 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 6972 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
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
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 3606 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 3018 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 4952 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 10976 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 367452 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 6972 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 469348 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 6972 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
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
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 8832 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 10976 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 10976 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x7f 373476 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 6972 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 456178 \
  sched-entry S 0x00 7102 \
  flags 0x2

# L6-SW-0 → L6-SPLC  ·  cycle 2000000 ns  ·  13 entries
tc qdisc replace dev L6-SW-0-p11 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 51048 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x7f 427608 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 13440 \
  sched-entry S 0x7f 305512 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x7f 427608 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 13440 \
  sched-entry S 0x7f 305512 \
  sched-entry S 0x00 72312 \
  flags 0x2

# L6-SW-0 → L6-SW-1  ·  cycle 2000000 ns  ·  55 entries
# WARNING: 55 entries, but the tc tool takes at most 30 in one command. It ends with an error, and this port gets no gate list.
tc qdisc replace dev L6-SW-0-p1 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 4687 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 8744 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4912 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 7400 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 17068 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 417308 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 471992 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 8744 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4912 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 7400 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 17068 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 417308 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 471992 \
  sched-entry S 0x00 7649 \
  flags 0x2

# L6-SW-0 → L6-SW-8  ·  cycle 2000000 ns  ·  27 entries
tc qdisc replace dev L6-SW-0-p9 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 5359 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 5864 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 6936 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 954776 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 5864 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 6936 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 954776 \
  sched-entry S 0x00 6977 \
  flags 0x2

# L6-SW-1 → L6-DRV-1A  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev L6-SW-1-p3 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 78193 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x7f 869920 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x7f 869920 \
  sched-entry S 0x00 45167 \
  flags 0x2

# L6-SW-1 → L6-DRV-1B  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev L6-SW-1-p1 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 32925 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x7f 869920 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x7f 869920 \
  sched-entry S 0x00 90435 \
  flags 0x2

# L6-SW-1 → L6-SW-0  ·  cycle 2000000 ns  ·  81 entries
# WARNING: 81 entries, but the tc tool takes at most 30 in one command. It ends with an error, and this port gets no gate list.
tc qdisc replace dev L6-SW-1-p2 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 2246 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 6972 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 7792 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 10360 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 13344 \
  sched-entry S 0x00 10976 \
  sched-entry S 0x80 13344 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x7f 373988 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 6972 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 35360 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 12160 \
  sched-entry S 0x00 12160 \
  sched-entry S 0x80 12160 \
  sched-entry S 0x7f 385172 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 6972 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 7792 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 10360 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 13344 \
  sched-entry S 0x00 10976 \
  sched-entry S 0x80 13344 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x7f 373988 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 6972 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 35360 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 12160 \
  sched-entry S 0x00 12160 \
  sched-entry S 0x80 12160 \
  sched-entry S 0x7f 382926 \
  flags 0x2

# L6-SW-1 → L6-SW-2  ·  cycle 2000000 ns  ·  47 entries
# WARNING: 47 entries, but the tc tool takes at most 30 in one command. It ends with an error, and this port gets no gate list.
tc qdisc replace dev L6-SW-1-p5 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 8509 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 3528 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 5864 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 447384 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 471992 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 3528 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 5864 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 447384 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 471992 \
  sched-entry S 0x00 3827 \
  flags 0x2

# L6-SW-2 → L6-DRV-2A  ·  cycle 2000000 ns  ·  13 entries
tc qdisc replace dev L6-SW-2-p3 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 22331 \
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
  sched-entry S 0x00 101029 \
  flags 0x2

# L6-SW-2 → L6-DRV-2B  ·  cycle 2000000 ns  ·  13 entries
tc qdisc replace dev L6-SW-2-p1 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 27331 \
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
  sched-entry S 0x00 96029 \
  flags 0x2

# L6-SW-2 → L6-SW-1  ·  cycle 2000000 ns  ·  79 entries
# WARNING: 79 entries, but the tc tool takes at most 30 in one command. It ends with an error, and this port gets no gate list.
tc qdisc replace dev L6-SW-2-p7 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 10760 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 6972 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 1992 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 6256 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 408 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 12160 \
  sched-entry S 0x00 12160 \
  sched-entry S 0x80 12160 \
  sched-entry S 0x00 10976 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x7f 374500 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 6972 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 23872 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 12160 \
  sched-entry S 0x00 12160 \
  sched-entry S 0x80 12160 \
  sched-entry S 0x7f 396660 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 6972 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 1992 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 6256 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 408 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 12160 \
  sched-entry S 0x00 12160 \
  sched-entry S 0x80 12160 \
  sched-entry S 0x00 10976 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x7f 374500 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 6972 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 23872 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 12160 \
  sched-entry S 0x00 12160 \
  sched-entry S 0x80 12160 \
  sched-entry S 0x7f 396660 \
  sched-entry S 0x00 1576 \
  flags 0x2

# L6-SW-2 → L6-SW-3  ·  cycle 2000000 ns  ·  31 entries
# WARNING: 31 entries, but the tc tool takes at most 30 in one command. It ends with an error, and this port gets no gate list.
tc qdisc replace dev L6-SW-2-p5 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 12331 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 15064 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 447384 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 481992 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 15064 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 447384 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 481992 \
  sched-entry S 0x00 5 \
  flags 0x2

# L6-SW-3 → L6-RC-3  ·  cycle 2000000 ns  ·  17 entries
tc qdisc replace dev L6-SW-3-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 8281 \
  sched-entry S 0x80 4256 \
  sched-entry S 0x7f 25888 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 2792 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 939512 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 4256 \
  sched-entry S 0x7f 25888 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 2792 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 939512 \
  sched-entry S 0x00 4055 \
  flags 0x2

# L6-SW-3 → L6-SW-2  ·  cycle 2000000 ns  ·  51 entries
# WARNING: 51 entries, but the tc tool takes at most 30 in one command. It ends with an error, and this port gets no gate list.
tc qdisc replace dev L6-SW-3-p7 parent root handle 100 stab overhead 24 taprio \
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
  sched-entry S 0x7f 6992 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4720 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 2792 \
  sched-entry S 0x80 12160 \
  sched-entry S 0x7f 33936 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x7f 387656 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 17384 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 12160 \
  sched-entry S 0x7f 440112 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 6992 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4720 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 2792 \
  sched-entry S 0x80 12160 \
  sched-entry S 0x7f 33936 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x7f 387656 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 17384 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 12160 \
  sched-entry S 0x7f 437866 \
  flags 0x2

# L6-SW-3 → L6-SW-4  ·  cycle 2000000 ns  ·  21 entries
tc qdisc replace dev L6-SW-3-p5 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 3817 \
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
  sched-entry S 0x7f 478175 \
  flags 0x2

# L6-SW-4 → L6-DRV-4A  ·  cycle 2000000 ns  ·  13 entries
tc qdisc replace dev L6-SW-4-p3 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 19975 \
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
  sched-entry S 0x00 103385 \
  flags 0x2

# L6-SW-4 → L6-DRV-4B  ·  cycle 2000000 ns  ·  13 entries
tc qdisc replace dev L6-SW-4-p1 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 24975 \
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
  sched-entry S 0x00 98385 \
  flags 0x2

# L6-SW-4 → L6-SW-3  ·  cycle 2000000 ns  ·  39 entries
# WARNING: 39 entries, but the tc tool takes at most 30 in one command. It ends with an error, and this port gets no gate list.
tc qdisc replace dev L6-SW-4-p7 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 10760 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 5896 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 12160 \
  sched-entry S 0x7f 44912 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x7f 393168 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 5896 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 12160 \
  sched-entry S 0x7f 451600 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 5896 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 12160 \
  sched-entry S 0x7f 44912 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x7f 393168 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 5896 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 12160 \
  sched-entry S 0x7f 451600 \
  sched-entry S 0x00 1576 \
  flags 0x2

# L6-SW-5 → L6-DRV-5  ·  cycle 2000000 ns  ·  29 entries
tc qdisc replace dev L6-SW-5-p6 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 38719 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x00 4849 \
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
  sched-entry S 0x7f 108351 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x00 4849 \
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
  sched-entry S 0x7f 108351 \
  sched-entry S 0x00 84641 \
  flags 0x2

# L6-SW-5 → L6-PLC-5  ·  cycle 2000000 ns  ·  35 entries
# WARNING: 35 entries, but the tc tool takes at most 30 in one command. It ends with an error, and this port gets no gate list.
tc qdisc replace dev L6-SW-5-p2 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 10760 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4448 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x7f 20463 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 196353 \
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
  sched-entry S 0x7f 20463 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 196353 \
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

# L6-SW-5 → L6-SW-6  ·  cycle 2000000 ns  ·  13 entries
tc qdisc replace dev L6-SW-5-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 37280 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 529288 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 443160 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 529288 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 405880 \
  flags 0x2

# L6-SW-6 → L6-SW-5  ·  cycle 2000000 ns  ·  11 entries
tc qdisc replace dev L6-SW-6-p4 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 22561 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 8936 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 975848 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 8936 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 953287 \
  flags 0x2

# L6-SW-6 → L6-SW-7  ·  cycle 2000000 ns  ·  32 entries
# WARNING: 32 entries, but the tc tool takes at most 30 in one command. It ends with an error, and this port gets no gate list.
tc qdisc replace dev L6-SW-6-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 42638 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 4952 \
  sched-entry S 0x80 12160 \
  sched-entry S 0x7f 9616 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x7f 10568 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 427256 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 12160 \
  sched-entry S 0x7f 10640 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 444696 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 4952 \
  sched-entry S 0x80 12160 \
  sched-entry S 0x7f 9616 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x7f 452368 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 12160 \
  sched-entry S 0x7f 10640 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 402058 \
  flags 0x2

# L6-SW-7 → L6-RC-7  ·  cycle 2000000 ns  ·  19 entries
tc qdisc replace dev L6-SW-7-p7 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 8281 \
  sched-entry S 0x80 4256 \
  sched-entry S 0x7f 2738 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 3064 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 950054 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 4256 \
  sched-entry S 0x7f 2738 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 3064 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 950054 \
  sched-entry S 0x00 4055 \
  flags 0x2

# L6-SW-7 → L6-SW-6  ·  cycle 2000000 ns  ·  11 entries
tc qdisc replace dev L6-SW-7-p4 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 18739 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 7400 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 977384 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 7400 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 958645 \
  flags 0x2

# L6-SW-7 → L6-SW-8  ·  cycle 2000000 ns  ·  40 entries
# WARNING: 40 entries, but the tc tool takes at most 30 in one command. It ends with an error, and this port gets no gate list.
tc qdisc replace dev L6-SW-7-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 42996 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 2792 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 4840 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 8880 \
  sched-entry S 0x80 12160 \
  sched-entry S 0x00 10976 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x7f 11592 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 437208 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 12160 \
  sched-entry S 0x00 11488 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 6048 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 434512 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 2792 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 4840 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 8880 \
  sched-entry S 0x80 12160 \
  sched-entry S 0x00 10976 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x7f 463344 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 12160 \
  sched-entry S 0x00 11488 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 6048 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 391516 \
  flags 0x2

# L6-SW-8 → L6-DRV-8A  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev L6-SW-8-p3 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 9181 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x7f 869920 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x7f 869920 \
  sched-entry S 0x00 114179 \
  flags 0x2

# L6-SW-8 → L6-DRV-8B  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev L6-SW-8-p1 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 14181 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x7f 869920 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x7f 869920 \
  sched-entry S 0x00 109179 \
  flags 0x2

# L6-SW-8 → L6-SW-0  ·  cycle 2000000 ns  ·  46 entries
# WARNING: 46 entries, but the tc tool takes at most 30 in one command. It ends with an error, and this port gets no gate list.
tc qdisc replace dev L6-SW-8-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 34890 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 7792 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 2792 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x7f 2520 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 13344 \
  sched-entry S 0x7f 12616 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 447160 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 12832 \
  sched-entry S 0x00 6048 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 422584 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 7792 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 2792 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x7f 2520 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 13344 \
  sched-entry S 0x7f 474320 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 12832 \
  sched-entry S 0x00 6048 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 387694 \
  flags 0x2

# L6-SW-8 → L6-SW-7  ·  cycle 2000000 ns  ·  19 entries
tc qdisc replace dev L6-SW-8-p4 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 9917 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 2792 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 5864 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 5400 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 967848 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 2792 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 5864 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 5400 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 957931 \
  flags 0x2

# L6-TST-6 → L6-SW-6  ·  cycle 2000000 ns  ·  4 entries
tc qdisc replace dev L6-TST-6-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 102765 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 1882691 \
  flags 0x2

# L7-AGV-1 → L7-SW-1  ·  cycle 2000000 ns  ·  4 entries
tc qdisc replace dev L7-AGV-1-p1 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 102417 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 1883039 \
  flags 0x2

# L7-CAM-1 → L7-SW-1  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev L7-CAM-1-p1 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 41193 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 985456 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 944263 \
  flags 0x2

# L7-CAM-2 → L7-SW-2  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev L7-CAM-2-p1 parent root handle 100 stab overhead 24 taprio \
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

# L7-CAM-3 → L7-SW-3  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev L7-CAM-3-p1 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 76701 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 985456 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 908755 \
  flags 0x2

# L7-CAM-4 → L7-SW-4  ·  cycle 2000000 ns  ·  13 entries
tc qdisc replace dev L7-CAM-4-p0 parent root handle 100 stab overhead 24 taprio \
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

# L7-CAM-5 → L7-SW-5  ·  cycle 2000000 ns  ·  13 entries
tc qdisc replace dev L7-CAM-5-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 5399 \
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
  sched-entry S 0x7f 470105 \
  flags 0x2

# L7-CAM-6 → L7-SW-6  ·  cycle 2000000 ns  ·  13 entries
tc qdisc replace dev L7-CAM-6-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 7909 \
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
  sched-entry S 0x00 4427 \
  flags 0x2

# L7-CAM-7 → L7-SW-7  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev L7-CAM-7-p0 parent root handle 100 stab overhead 24 taprio \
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

# L7-DRV-4A → L7-SW-4  ·  cycle 2000000 ns  ·  13 entries
tc qdisc replace dev L7-DRV-4A-p1 parent root handle 100 stab overhead 24 taprio \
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

# L7-DRV-4B → L7-SW-4  ·  cycle 2000000 ns  ·  13 entries
tc qdisc replace dev L7-DRV-4B-p1 parent root handle 100 stab overhead 24 taprio \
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

# L7-DRV-8A → L7-SW-8  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev L7-DRV-8A-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 432754 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x7f 869920 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x7f 437166 \
  flags 0x2

# L7-DRV-8B → L7-SW-8  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev L7-DRV-8B-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 457890 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x7f 869920 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x7f 412030 \
  flags 0x2

# L7-EDGE → L7-SW-0  ·  cycle 2000000 ns  ·  4 entries
tc qdisc replace dev L7-EDGE-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 112785 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 10368 \
  sched-entry S 0x7f 1864511 \
  flags 0x2

# L7-HMI → L7-SW-0  ·  cycle 2000000 ns  ·  4 entries
tc qdisc replace dev L7-HMI-p1 parent root handle 100 stab overhead 24 taprio \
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

# L7-IO-1 → L7-SW-1  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev L7-IO-1-p1 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 34906 \
  sched-entry S 0x80 11840 \
  sched-entry S 0x7f 864800 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 11840 \
  sched-entry S 0x7f 864800 \
  sched-entry S 0x00 88454 \
  flags 0x2

# L7-IO-2 → L7-SW-2  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev L7-IO-2-p1 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 25572 \
  sched-entry S 0x80 11840 \
  sched-entry S 0x7f 864800 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 11840 \
  sched-entry S 0x7f 864800 \
  sched-entry S 0x00 97788 \
  flags 0x2

# L7-IO-3 → L7-SW-3  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev L7-IO-3-p1 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 431942 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 11840 \
  sched-entry S 0x7f 864800 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 11840 \
  sched-entry S 0x7f 432858 \
  flags 0x2

# L7-IO-4 → L7-SW-4  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev L7-IO-4-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 50968 \
  sched-entry S 0x80 11840 \
  sched-entry S 0x7f 864800 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 11840 \
  sched-entry S 0x7f 864800 \
  sched-entry S 0x00 72392 \
  flags 0x2

# L7-IO-5 → L7-SW-5  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev L7-IO-5-p0 parent root handle 100 stab overhead 24 taprio \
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

# L7-IO-6 → L7-SW-6  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev L7-IO-6-p0 parent root handle 100 stab overhead 24 taprio \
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

# L7-IO-7 → L7-SW-7  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev L7-IO-7-p0 parent root handle 100 stab overhead 24 taprio \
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

# L7-IO-8 → L7-SW-8  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev L7-IO-8-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 50994 \
  sched-entry S 0x80 11840 \
  sched-entry S 0x7f 864800 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 11840 \
  sched-entry S 0x7f 864800 \
  sched-entry S 0x00 72366 \
  flags 0x2

# L7-LC-2 → L7-SW-2  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev L7-LC-2-p1 parent root handle 100 stab overhead 24 taprio \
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

# L7-LC-7 → L7-SW-7  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev L7-LC-7-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 7720 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x7f 869920 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x7f 869920 \
  sched-entry S 0x00 115640 \
  flags 0x2

# L7-PLC → L7-SW-0  ·  cycle 2000000 ns  ·  29 entries
tc qdisc replace dev L7-PLC-p2 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 1000 \
  sched-entry S 0x80 1344 \
  sched-entry S 0x00 3656 \
  sched-entry S 0x80 1344 \
  sched-entry S 0x00 2120 \
  sched-entry S 0x80 8672 \
  sched-entry S 0x00 2352 \
  sched-entry S 0x80 4256 \
  sched-entry S 0x00 2792 \
  sched-entry S 0x80 14624 \
  sched-entry S 0x7f 446504 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2880 \
  sched-entry S 0x00 2120 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 481992 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 1344 \
  sched-entry S 0x00 3656 \
  sched-entry S 0x80 1344 \
  sched-entry S 0x00 2120 \
  sched-entry S 0x80 4416 \
  sched-entry S 0x7f 474784 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2880 \
  sched-entry S 0x00 2120 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 481992 \
  sched-entry S 0x00 11336 \
  flags 0x2

# L7-RC-2 → L7-SW-2  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev L7-RC-2-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 10835 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 985456 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 974621 \
  flags 0x2

# L7-RC-7 → L7-SW-7  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev L7-RC-7-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 15835 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 985456 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 969621 \
  flags 0x2

# L7-SPLC → L7-SW-0  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev L7-SPLC-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 13024 \
  sched-entry S 0x80 13440 \
  sched-entry S 0x7f 863200 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 13440 \
  sched-entry S 0x7f 863200 \
  sched-entry S 0x00 110336 \
  flags 0x2

# L7-SW-0 → DS-4A  ·  cycle 2000000 ns  ·  13 entries
tc qdisc replace dev L7-SW-0-p5 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 35781 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 426 \
  sched-entry S 0x7f 99829 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 816 \
  sched-entry S 0x7f 366341 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 221 \
  sched-entry S 0x7f 998545 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 221 \
  sched-entry S 0x7f 492884 \
  flags 0x2

# L7-SW-0 → L7-EDGE  ·  cycle 2000000 ns  ·  24 entries
tc qdisc replace dev L7-SW-0-p6 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 8815 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 4256 \
  sched-entry S 0x7f 31281 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 12160 \
  sched-entry S 0x00 816 \
  sched-entry S 0x80 24320 \
  sched-entry S 0x7f 450368 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 12160 \
  sched-entry S 0x00 816 \
  sched-entry S 0x80 24320 \
  sched-entry S 0x7f 450368 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 12160 \
  sched-entry S 0x00 816 \
  sched-entry S 0x80 24320 \
  sched-entry S 0x7f 450368 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 12160 \
  sched-entry S 0x00 816 \
  sched-entry S 0x80 24320 \
  sched-entry S 0x7f 393680 \
  flags 0x2

# L7-SW-0 → L7-HMI  ·  cycle 2000000 ns  ·  4 entries
tc qdisc replace dev L7-SW-0-p4 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 32839 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 8160 \
  sched-entry S 0x7f 1946665 \
  flags 0x2

# L7-SW-0 → L7-PLC  ·  cycle 2000000 ns  ·  97 entries
# WARNING: 97 entries, but the tc tool takes at most 30 in one command. It ends with an error, and this port gets no gate list.
tc qdisc replace dev L7-SW-0-p1 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 5234 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 11212 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 6210 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 7400 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 2792 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 2792 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 8816 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 3880 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 5768 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 10976 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 2792 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 2792 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 2792 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 2792 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 381160 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 25640 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 480 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 10464 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 409790 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 6210 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 7400 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 2792 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 2792 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 8816 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 3880 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 11792 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 10976 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 401160 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 25640 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 480 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 10464 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 397394 \
  sched-entry S 0x00 7102 \
  flags 0x2

# L7-SW-0 → L7-SPLC  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev L7-SW-0-p9 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 18404 \
  sched-entry S 0x80 13440 \
  sched-entry S 0x7f 863200 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 13440 \
  sched-entry S 0x7f 863200 \
  sched-entry S 0x00 104956 \
  flags 0x2

# L7-SW-0 → L7-SW-1  ·  cycle 2000000 ns  ·  33 entries
# WARNING: 33 entries, but the tc tool takes at most 30 in one command. It ends with an error, and this port gets no gate list.
tc qdisc replace dev L7-SW-0-p3 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 4687 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 5864 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 4256 \
  sched-entry S 0x00 744 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 457384 \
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
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 5864 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 468920 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 481992 \
  sched-entry S 0x00 7649 \
  flags 0x2

# L7-SW-0 → L7-SW-8  ·  cycle 2000000 ns  ·  19 entries
tc qdisc replace dev L7-SW-0-p11 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 5359 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 5864 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 10376 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 962872 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 5864 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 10376 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 962872 \
  sched-entry S 0x00 6977 \
  flags 0x2

# L7-SW-1 → L7-AGV-1  ·  cycle 2000000 ns  ·  4 entries
tc qdisc replace dev L7-SW-1-p1 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 25781 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 1959675 \
  flags 0x2

# L7-SW-1 → L7-SW-0  ·  cycle 2000000 ns  ·  60 entries
# WARNING: 60 entries, but the tc tool takes at most 30 in one command. It ends with an error, and this port gets no gate list.
tc qdisc replace dev L7-SW-1-p6 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 2246 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 6972 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 5864 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 8816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 7792 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 5720 \
  sched-entry S 0x80 13344 \
  sched-entry S 0x7f 12616 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 456 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 387696 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 26456 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 13344 \
  sched-entry S 0x7f 422212 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 6972 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 5864 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 8816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 7792 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 5720 \
  sched-entry S 0x80 13344 \
  sched-entry S 0x7f 12616 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 402696 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 26456 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 13344 \
  sched-entry S 0x7f 419966 \
  flags 0x2

# L7-SW-1 → L7-SW-2  ·  cycle 2000000 ns  ·  31 entries
# WARNING: 31 entries, but the tc tool takes at most 30 in one command. It ends with an error, and this port gets no gate list.
tc qdisc replace dev L7-SW-1-p7 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 8509 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 5864 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 7912 \
  sched-entry S 0x80 4256 \
  sched-entry S 0x7f 456752 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 481992 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 5864 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 468920 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 481992 \
  sched-entry S 0x00 3827 \
  flags 0x2

# L7-SW-2 → L7-RC-2  ·  cycle 2000000 ns  ·  17 entries
tc qdisc replace dev L7-SW-2-p4 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 8281 \
  sched-entry S 0x80 4256 \
  sched-entry S 0x7f 530 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 2792 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 964870 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 4256 \
  sched-entry S 0x7f 530 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 2792 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 964870 \
  sched-entry S 0x00 4055 \
  flags 0x2

# L7-SW-2 → L7-SW-1  ·  cycle 2000000 ns  ·  57 entries
# WARNING: 57 entries, but the tc tool takes at most 30 in one command. It ends with an error, and this port gets no gate list.
tc qdisc replace dev L7-SW-2-p5 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 10760 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 6972 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 9840 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 9744 \
  sched-entry S 0x80 12160 \
  sched-entry S 0x00 10976 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x7f 11592 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 404232 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 14968 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 12160 \
  sched-entry S 0x00 10976 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x7f 422724 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 6972 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 9840 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 9744 \
  sched-entry S 0x80 12160 \
  sched-entry S 0x00 10976 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x7f 11592 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 404232 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 14968 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 12160 \
  sched-entry S 0x00 10976 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x7f 422724 \
  sched-entry S 0x00 1576 \
  flags 0x2

# L7-SW-2 → L7-SW-3  ·  cycle 2000000 ns  ·  24 entries
tc qdisc replace dev L7-SW-2-p7 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 12331 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 12232 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 4256 \
  sched-entry S 0x7f 453168 \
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
  sched-entry S 0x00 5 \
  flags 0x2

# L7-SW-3 → L7-LBL-3  ·  cycle 2000000 ns  ·  4 entries
tc qdisc replace dev L7-SW-3-p1 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 37641 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 4256 \
  sched-entry S 0x7f 1945767 \
  flags 0x2

# L7-SW-3 → L7-SW-2  ·  cycle 2000000 ns  ·  51 entries
# WARNING: 51 entries, but the tc tool takes at most 30 in one command. It ends with an error, and this port gets no gate list.
tc qdisc replace dev L7-SW-3-p5 parent root handle 100 stab overhead 24 taprio \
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
  sched-entry S 0x80 12160 \
  sched-entry S 0x7f 9616 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x7f 10568 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 405768 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 3480 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 12160 \
  sched-entry S 0x7f 9616 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x7f 430880 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 3480 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 12160 \
  sched-entry S 0x7f 9616 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x7f 10568 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 405768 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 3480 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 12160 \
  sched-entry S 0x7f 9616 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x7f 428634 \
  flags 0x2

# L7-SW-3 → L7-SW-4  ·  cycle 2000000 ns  ·  21 entries
tc qdisc replace dev L7-SW-3-p7 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 3817 \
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
  sched-entry S 0x7f 478175 \
  flags 0x2

# L7-SW-4 → L7-DRV-4A  ·  cycle 2000000 ns  ·  13 entries
tc qdisc replace dev L7-SW-4-p1 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 19975 \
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
  sched-entry S 0x00 103385 \
  flags 0x2

# L7-SW-4 → L7-DRV-4B  ·  cycle 2000000 ns  ·  13 entries
tc qdisc replace dev L7-SW-4-p3 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 24975 \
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
  sched-entry S 0x00 98385 \
  flags 0x2

# L7-SW-4 → L7-SW-3  ·  cycle 2000000 ns  ·  35 entries
# WARNING: 35 entries, but the tc tool takes at most 30 in one command. It ends with an error, and this port gets no gate list.
tc qdisc replace dev L7-SW-4-p5 parent root handle 100 stab overhead 24 taprio \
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
  sched-entry S 0x7f 20592 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x7f 431392 \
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
  sched-entry S 0x7f 20592 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x7f 431392 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 12160 \
  sched-entry S 0x7f 465504 \
  sched-entry S 0x00 1576 \
  flags 0x2

# L7-SW-5 → L7-SW-6  ·  cycle 2000000 ns  ·  22 entries
tc qdisc replace dev L7-SW-5-p4 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 20584 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 12160 \
  sched-entry S 0x7f 20592 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x7f 2384 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 424464 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 12160 \
  sched-entry S 0x7f 475504 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 12160 \
  sched-entry S 0x7f 20592 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x7f 441392 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 12160 \
  sched-entry S 0x7f 454920 \
  flags 0x2

# L7-SW-6 → L7-SW-7  ·  cycle 2000000 ns  ·  39 entries
# WARNING: 39 entries, but the tc tool takes at most 30 in one command. It ends with an error, and this port gets no gate list.
tc qdisc replace dev L7-SW-6-p4 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 10758 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 12160 \
  sched-entry S 0x7f 640 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 12160 \
  sched-entry S 0x7f 9616 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 10744 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 2792 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 404280 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 12160 \
  sched-entry S 0x7f 640 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 12160 \
  sched-entry S 0x7f 450368 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 12160 \
  sched-entry S 0x7f 640 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 12160 \
  sched-entry S 0x7f 9616 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x7f 422232 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 12160 \
  sched-entry S 0x7f 640 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 12160 \
  sched-entry S 0x7f 439610 \
  flags 0x2

# L7-SW-7 → L7-RC-7  ·  cycle 2000000 ns  ·  17 entries
tc qdisc replace dev L7-SW-7-p6 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 8281 \
  sched-entry S 0x80 4256 \
  sched-entry S 0x7f 2738 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 7304 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 958150 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 4256 \
  sched-entry S 0x7f 2738 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 7304 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 958150 \
  sched-entry S 0x00 4055 \
  flags 0x2

# L7-SW-7 → L7-SW-8  ·  cycle 2000000 ns  ·  51 entries
# WARNING: 51 entries, but the tc tool takes at most 30 in one command. It ends with an error, and this port gets no gate list.
tc qdisc replace dev L7-SW-7-p4 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 5144 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 2916 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 2792 \
  sched-entry S 0x80 12160 \
  sched-entry S 0x7f 640 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 12160 \
  sched-entry S 0x00 10976 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 6768 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 2792 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 414232 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 12160 \
  sched-entry S 0x7f 640 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 12160 \
  sched-entry S 0x7f 429444 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 2916 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 2792 \
  sched-entry S 0x80 12160 \
  sched-entry S 0x7f 640 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 12160 \
  sched-entry S 0x00 10976 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x7f 428208 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 12160 \
  sched-entry S 0x7f 640 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 12160 \
  sched-entry S 0x7f 424300 \
  flags 0x2

# L7-SW-8 → L7-DRV-8A  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev L7-SW-8-p1 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 9181 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x7f 869920 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x7f 869920 \
  sched-entry S 0x00 114179 \
  flags 0x2

# L7-SW-8 → L7-DRV-8B  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev L7-SW-8-p3 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 14181 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x7f 869920 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x7f 869920 \
  sched-entry S 0x00 109179 \
  flags 0x2

# L7-SW-8 → L7-SW-0  ·  cycle 2000000 ns  ·  45 entries
# WARNING: 45 entries, but the tc tool takes at most 30 in one command. It ends with an error, and this port gets no gate list.
tc qdisc replace dev L7-SW-8-p4 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 8966 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 4452 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 408 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 13344 \
  sched-entry S 0x00 11792 \
  sched-entry S 0x80 13344 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 7792 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 2792 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 424184 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 12832 \
  sched-entry S 0x00 12304 \
  sched-entry S 0x80 12832 \
  sched-entry S 0x7f 417284 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 4452 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 408 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 13344 \
  sched-entry S 0x00 11792 \
  sched-entry S 0x80 13344 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x7f 439184 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 12832 \
  sched-entry S 0x00 12304 \
  sched-entry S 0x80 12832 \
  sched-entry S 0x7f 408318 \
  flags 0x2

# L7-SW-8 → L7-SW-7  ·  cycle 2000000 ns  ·  11 entries
tc qdisc replace dev L7-SW-8-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 9917 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 8840 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 975944 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 8840 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 966027 \
  flags 0x2

# L7-TST-5 → L7-SW-5  ·  cycle 2000000 ns  ·  4 entries
tc qdisc replace dev L7-TST-5-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 76343 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 1909113 \
  flags 0x2

# L7-TST-6 → L7-SW-6  ·  cycle 2000000 ns  ·  4 entries
tc qdisc replace dev L7-TST-6-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 86701 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 1898755 \
  flags 0x2

# L8-AGV-7 → L8-SW-7  ·  cycle 2000000 ns  ·  4 entries
tc qdisc replace dev L8-AGV-7-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 90323 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 1895133 \
  flags 0x2

# L8-CAM-2 → L8-SW-2  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev L8-CAM-2-p1 parent root handle 100 stab overhead 24 taprio \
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

# L8-CAM-3 → L8-SW-3  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev L8-CAM-3-p1 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 53941 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 985456 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 931515 \
  flags 0x2

# L8-CAM-5 → L8-SW-5  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev L8-CAM-5-p0 parent root handle 100 stab overhead 24 taprio \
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

# L8-CAM-6 → L8-SW-6  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev L8-CAM-6-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 58941 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 985456 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 926515 \
  flags 0x2

# L8-CAM-7 → L8-SW-7  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev L8-CAM-7-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 80323 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 985456 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 905133 \
  flags 0x2

# L8-DRV-1A → L8-SW-1  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev L8-DRV-1A-p1 parent root handle 100 stab overhead 24 taprio \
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

# L8-DRV-1B → L8-SW-1  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev L8-DRV-1B-p1 parent root handle 100 stab overhead 24 taprio \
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

# L8-DRV-4A → L8-SW-4  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev L8-DRV-4A-p1 parent root handle 100 stab overhead 24 taprio \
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

# L8-DRV-4B → L8-SW-4  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev L8-DRV-4B-p1 parent root handle 100 stab overhead 24 taprio \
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

# L8-DRV-8A → L8-SW-8  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev L8-DRV-8A-p0 parent root handle 100 stab overhead 24 taprio \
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

# L8-DRV-8B → L8-SW-8  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev L8-DRV-8B-p0 parent root handle 100 stab overhead 24 taprio \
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

# L8-EDGE → L8-SW-0  ·  cycle 2000000 ns  ·  4 entries
tc qdisc replace dev L8-EDGE-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 1000 \
  sched-entry S 0x80 10368 \
  sched-entry S 0x7f 1977296 \
  sched-entry S 0x00 11336 \
  flags 0x2

# L8-HMI → L8-SW-0  ·  cycle 2000000 ns  ·  4 entries
tc qdisc replace dev L8-HMI-p1 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 112038 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x7f 1874442 \
  flags 0x2

# L8-IO-1 → L8-SW-1  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev L8-IO-1-p1 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 78370 \
  sched-entry S 0x80 11840 \
  sched-entry S 0x7f 864800 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 11840 \
  sched-entry S 0x7f 864800 \
  sched-entry S 0x00 44990 \
  flags 0x2

# L8-IO-2 → L8-SW-2  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev L8-IO-2-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 54036 \
  sched-entry S 0x80 11840 \
  sched-entry S 0x7f 864800 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 11840 \
  sched-entry S 0x7f 864800 \
  sched-entry S 0x00 69324 \
  flags 0x2

# L8-IO-3 → L8-SW-3  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev L8-IO-3-p1 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 39702 \
  sched-entry S 0x80 11840 \
  sched-entry S 0x7f 864800 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 11840 \
  sched-entry S 0x7f 864800 \
  sched-entry S 0x00 83658 \
  flags 0x2

# L8-IO-4 → L8-SW-4  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev L8-IO-4-p1 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 25368 \
  sched-entry S 0x80 11840 \
  sched-entry S 0x7f 864800 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 11840 \
  sched-entry S 0x7f 864800 \
  sched-entry S 0x00 97992 \
  flags 0x2

# L8-IO-5 → L8-SW-5  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev L8-IO-5-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 30368 \
  sched-entry S 0x80 11840 \
  sched-entry S 0x7f 864800 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 11840 \
  sched-entry S 0x7f 864800 \
  sched-entry S 0x00 92992 \
  flags 0x2

# L8-IO-6 → L8-SW-6  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev L8-IO-6-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 44702 \
  sched-entry S 0x80 11840 \
  sched-entry S 0x7f 864800 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 11840 \
  sched-entry S 0x7f 864800 \
  sched-entry S 0x00 78658 \
  flags 0x2

# L8-IO-7 → L8-SW-7  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev L8-IO-7-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 59036 \
  sched-entry S 0x80 11840 \
  sched-entry S 0x7f 864800 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 11840 \
  sched-entry S 0x7f 864800 \
  sched-entry S 0x00 64324 \
  flags 0x2

# L8-IO-8 → L8-SW-8  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev L8-IO-8-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 83370 \
  sched-entry S 0x80 11840 \
  sched-entry S 0x7f 864800 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 11840 \
  sched-entry S 0x7f 864800 \
  sched-entry S 0x00 39990 \
  flags 0x2

# L8-LC-2 → L8-SW-2  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev L8-LC-2-p1 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 18644 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x7f 869920 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x7f 869920 \
  sched-entry S 0x00 104716 \
  flags 0x2

# L8-LC-5 → L8-SW-5  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev L8-LC-5-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 4280 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x7f 869920 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x7f 869920 \
  sched-entry S 0x00 119080 \
  flags 0x2

# L8-PLC → L8-SW-0  ·  cycle 2000000 ns  ·  28 entries
tc qdisc replace dev L8-PLC-p1 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 1000 \
  sched-entry S 0x80 3552 \
  sched-entry S 0x00 1448 \
  sched-entry S 0x80 1344 \
  sched-entry S 0x00 3656 \
  sched-entry S 0x80 2880 \
  sched-entry S 0x00 5584 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 4096 \
  sched-entry S 0x80 4256 \
  sched-entry S 0x00 2464 \
  sched-entry S 0x80 11392 \
  sched-entry S 0x00 2906 \
  sched-entry S 0x80 12416 \
  sched-entry S 0x7f 929462 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 3552 \
  sched-entry S 0x00 1448 \
  sched-entry S 0x80 1344 \
  sched-entry S 0x00 3656 \
  sched-entry S 0x80 2880 \
  sched-entry S 0x00 5584 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 9200 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 944784 \
  sched-entry S 0x00 11336 \
  flags 0x2

# L8-RC-2 → L8-SW-2  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev L8-RC-2-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 24299 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 985456 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 961157 \
  flags 0x2

# L8-RC-5 → L8-SW-5  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev L8-RC-5-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 8583 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 985456 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 976873 \
  flags 0x2

# L8-SPLC → L8-SW-0  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev L8-SPLC-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 18304 \
  sched-entry S 0x80 13440 \
  sched-entry S 0x7f 863200 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 13440 \
  sched-entry S 0x7f 863200 \
  sched-entry S 0x00 105056 \
  flags 0x2

# L8-SW-0 → DS-4B  ·  cycle 2000000 ns  ·  13 entries
tc qdisc replace dev L8-SW-0-p3 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 6333 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 221 \
  sched-entry S 0x7f 5361 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 816 \
  sched-entry S 0x7f 37624 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 426 \
  sched-entry S 0x7f 951850 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 221 \
  sched-entry S 0x7f 992212 \
  flags 0x2

# L8-SW-0 → L8-EDGE  ·  cycle 2000000 ns  ·  4 entries
tc qdisc replace dev L8-SW-0-p6 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 33887 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 4256 \
  sched-entry S 0x7f 1949521 \
  flags 0x2

# L8-SW-0 → L8-HMI  ·  cycle 2000000 ns  ·  4 entries
tc qdisc replace dev L8-SW-0-p4 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 49881 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 8160 \
  sched-entry S 0x7f 1929623 \
  flags 0x2

# L8-SW-0 → L8-PLC  ·  cycle 2000000 ns  ·  94 entries
# WARNING: 94 entries, but the tc tool takes at most 30 in one command. It ends with an error, and this port gets no gate list.
tc qdisc replace dev L8-SW-0-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 6223 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 6151 \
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
  sched-entry S 0x00 5864 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 2792 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 2792 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 2792 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 2792 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 4840 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 7792 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 7792 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x7f 4044 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 356242 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 483080 \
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
  sched-entry S 0x00 5864 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 2792 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 2792 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 2792 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 2792 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 4840 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 393806 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 474721 \
  sched-entry S 0x00 6113 \
  flags 0x2

# L8-SW-0 → L8-SPLC  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev L8-SW-0-p11 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 29328 \
  sched-entry S 0x80 13440 \
  sched-entry S 0x7f 863200 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 13440 \
  sched-entry S 0x7f 863200 \
  sched-entry S 0x00 94032 \
  flags 0x2

# L8-SW-0 → L8-SW-1  ·  cycle 2000000 ns  ·  29 entries
tc qdisc replace dev L8-SW-0-p1 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 4687 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 9328 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 7864 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 4256 \
  sched-entry S 0x00 2880 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 944784 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 9328 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 7864 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 11464 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 944784 \
  sched-entry S 0x00 7649 \
  flags 0x2

# L8-SW-0 → L8-SW-8  ·  cycle 2000000 ns  ·  23 entries
tc qdisc replace dev L8-SW-0-p9 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 5359 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 5864 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 8936 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 4256 \
  sched-entry S 0x00 4672 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 948848 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 5864 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 8936 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 964312 \
  sched-entry S 0x00 6977 \
  flags 0x2

# L8-SW-1 → L8-DRV-1A  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev L8-SW-1-p3 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 18509 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x7f 869920 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x7f 869920 \
  sched-entry S 0x00 104851 \
  flags 0x2

# L8-SW-1 → L8-DRV-1B  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev L8-SW-1-p1 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 50717 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x7f 869920 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x7f 869920 \
  sched-entry S 0x00 72643 \
  flags 0x2

# L8-SW-1 → L8-SW-0  ·  cycle 2000000 ns  ·  49 entries
# WARNING: 49 entries, but the tc tool takes at most 30 in one command. It ends with an error, and this port gets no gate list.
tc qdisc replace dev L8-SW-1-p2 parent root handle 100 stab overhead 24 taprio \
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
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 1992 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 8816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 8816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 7792 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 8816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x7f 903990 \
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
  sched-entry S 0x7f 1992 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 8816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 8816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 7792 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 8816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x7f 903990 \
  sched-entry S 0x00 1576 \
  flags 0x2

# L8-SW-1 → L8-SW-2  ·  cycle 2000000 ns  ·  23 entries
tc qdisc replace dev L8-SW-1-p5 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 8509 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 3528 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 6328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 7912 \
  sched-entry S 0x80 4256 \
  sched-entry S 0x7f 944752 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 3528 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 6328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 956920 \
  sched-entry S 0x00 3827 \
  flags 0x2

# L8-SW-2 → L8-RC-2  ·  cycle 2000000 ns  ·  17 entries
tc qdisc replace dev L8-SW-2-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 8281 \
  sched-entry S 0x80 4256 \
  sched-entry S 0x7f 10530 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 4792 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 952870 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 4256 \
  sched-entry S 0x7f 10530 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 4792 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 952870 \
  sched-entry S 0x00 4055 \
  flags 0x2

# L8-SW-2 → L8-SW-1  ·  cycle 2000000 ns  ·  37 entries
# WARNING: 37 entries, but the tc tool takes at most 30 in one command. It ends with an error, and this port gets no gate list.
tc qdisc replace dev L8-SW-2-p7 parent root handle 100 stab overhead 24 taprio \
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
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 456 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 4840 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 8816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 8816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 6768 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 926992 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 456 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 4840 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 8816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 8816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 6768 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 920924 \
  flags 0x2

# L8-SW-2 → L8-SW-3  ·  cycle 2000000 ns  ·  14 entries
tc qdisc replace dev L8-SW-2-p5 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 12331 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 24232 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 4256 \
  sched-entry S 0x7f 941168 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 981992 \
  sched-entry S 0x00 5 \
  flags 0x2

# L8-SW-3 → L8-LBL-3  ·  cycle 2000000 ns  ·  4 entries
tc qdisc replace dev L8-SW-3-p3 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 49641 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 4256 \
  sched-entry S 0x7f 1933767 \
  flags 0x2

# L8-SW-3 → L8-SW-2  ·  cycle 2000000 ns  ·  27 entries
tc qdisc replace dev L8-SW-3-p7 parent root handle 100 stab overhead 24 taprio \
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
  sched-entry S 0x7f 11992 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 8816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x7f 3408 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 928528 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 11992 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 8816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x7f 3408 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 926282 \
  flags 0x2

# L8-SW-3 → L8-SW-4  ·  cycle 2000000 ns  ·  11 entries
tc qdisc replace dev L8-SW-3-p5 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 3817 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 981992 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 978175 \
  flags 0x2

# L8-SW-4 → L8-DRV-4A  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev L8-SW-4-p3 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 19975 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x7f 869920 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x7f 869920 \
  sched-entry S 0x00 103385 \
  flags 0x2

# L8-SW-4 → L8-DRV-4B  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev L8-SW-4-p1 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 24975 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x7f 869920 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x7f 869920 \
  sched-entry S 0x00 98385 \
  flags 0x2

# L8-SW-4 → L8-SW-3  ·  cycle 2000000 ns  ·  17 entries
tc qdisc replace dev L8-SW-4-p7 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 10760 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 11480 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x7f 956992 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 11480 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x7f 956992 \
  sched-entry S 0x00 1576 \
  flags 0x2

# L8-SW-5 → L8-RC-5  ·  cycle 2000000 ns  ·  17 entries
tc qdisc replace dev L8-SW-5-p7 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 8281 \
  sched-entry S 0x80 4256 \
  sched-entry S 0x7f 13454 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 2792 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 951946 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 4256 \
  sched-entry S 0x7f 13454 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 2792 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 951946 \
  sched-entry S 0x00 4055 \
  flags 0x2

# L8-SW-5 → L8-SW-6  ·  cycle 2000000 ns  ·  17 entries
tc qdisc replace dev L8-SW-5-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 1704 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 11440 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 4552 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x7f 955272 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 11440 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 4552 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x7f 953568 \
  flags 0x2

# L8-SW-6 → L8-LBL-6  ·  cycle 2000000 ns  ·  4 entries
tc qdisc replace dev L8-SW-6-p3 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 42921 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 4256 \
  sched-entry S 0x7f 1940487 \
  flags 0x2

# L8-SW-6 → L8-SW-5  ·  cycle 2000000 ns  ·  11 entries
tc qdisc replace dev L8-SW-6-p4 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 20633 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 980456 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 959823 \
  flags 0x2

# L8-SW-6 → L8-SW-7  ·  cycle 2000000 ns  ·  29 entries
tc qdisc replace dev L8-SW-6-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 5526 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 640 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 3528 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 8816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x7f 3408 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 926808 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 640 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 3528 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 8816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x7f 3408 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 921282 \
  flags 0x2

# L8-SW-7 → L8-AGV-7  ·  cycle 2000000 ns  ·  4 entries
tc qdisc replace dev L8-SW-7-p3 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 40347 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 1945109 \
  flags 0x2

# L8-SW-7 → L8-SW-6  ·  cycle 2000000 ns  ·  13 entries
tc qdisc replace dev L8-SW-7-p4 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 15275 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 5864 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 11496 \
  sched-entry S 0x80 4256 \
  sched-entry S 0x7f 963168 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 5864 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 963645 \
  flags 0x2

# L8-SW-7 → L8-SW-8  ·  cycle 2000000 ns  ·  39 entries
# WARNING: 39 entries, but the tc tool takes at most 30 in one command. It ends with an error, and this port gets no gate list.
tc qdisc replace dev L8-SW-7-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 9348 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 2176 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 2504 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 8816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 8816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 6768 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 1480 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 7792 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 899248 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 2176 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 2504 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 8816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 8816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 6768 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 1480 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 899900 \
  flags 0x2

# L8-SW-8 → L8-DRV-8A  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev L8-SW-8-p3 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 9181 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x7f 869920 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x7f 869920 \
  sched-entry S 0x00 114179 \
  flags 0x2

# L8-SW-8 → L8-DRV-8B  ·  cycle 2000000 ns  ·  7 entries
tc qdisc replace dev L8-SW-8-p1 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 14181 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x7f 869920 \
  sched-entry S 0x00 123360 \
  sched-entry S 0x80 6720 \
  sched-entry S 0x7f 869920 \
  sched-entry S 0x00 109179 \
  flags 0x2

# L8-SW-8 → L8-SW-0  ·  cycle 2000000 ns  ·  47 entries
# WARNING: 47 entries, but the tc tool takes at most 30 in one command. It ends with an error, and this port gets no gate list.
tc qdisc replace dev L8-SW-8-p0 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 13170 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 6048 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 1480 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 8816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 8816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 7792 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 8816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 7792 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 897712 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 6048 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 4328 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 1480 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 8816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 8816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 7792 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 8816 \
  sched-entry S 0x80 1184 \
  sched-entry S 0x00 3816 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 894542 \
  flags 0x2

# L8-SW-8 → L8-SW-7  ·  cycle 2000000 ns  ·  15 entries
tc qdisc replace dev L8-SW-8-p4 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x7f 9917 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 7400 \
  sched-entry S 0x80 672 \
  sched-entry S 0x00 7912 \
  sched-entry S 0x80 4256 \
  sched-entry S 0x00 2624 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x7f 960384 \
  sched-entry S 0x00 12336 \
  sched-entry S 0x80 2208 \
  sched-entry S 0x00 7400 \
  sched-entry S 0x80 672 \
  sched-entry S 0x7f 967467 \
  flags 0x2

# MES → DS-1A  ·  cycle 2000000 ns  ·  16 entries
tc qdisc replace dev MES-p1 parent root handle 100 stab overhead 24 taprio \
  num_tc 8 \
  map 0 1 2 3 4 5 6 7 0 0 0 0 0 0 0 0 \
  queues 1@0 1@1 1@2 1@3 1@4 1@5 1@6 1@7 \
  base-time 0 \
  cycle-time 2000000 \
  sched-entry S 0x00 1000 \
  sched-entry S 0x80 663 \
  sched-entry S 0x7f 55106 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 221 \
  sched-entry S 0x7f 15399 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 221 \
  sched-entry S 0x7f 31770 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 221 \
  sched-entry S 0x7f 15888 \
  sched-entry S 0x00 1234 \
  sched-entry S 0x80 442 \
  sched-entry S 0x7f 1873899 \
  sched-entry S 0x00 234 \
  flags 0x2

# ---- Forwarding: static entries so every stream takes its scheduled route ----
# Needs VLAN filtering on the bridge:  ip link set dev <bridge> type bridge vlan_filtering 1
# Static entries take precedence over learned addresses.
# The network has loops. Take the stream VLANs out of spanning-tree control (e.g. map them to the traffic-engineering tree, MSTID 4094), otherwise spanning tree may block links these entries need.
# NOTE: Streams use VLAN 1, which is the default untagged VLAN (PVID 1) on many Linux bridges and managed switches: 'bridge vlan add … vid 1' can alter a port's default VLAN or mix scheduled streams with untagged traffic. Consider switching to a dedicated stream VLAN (e.g. 100) before deploying.
# Group addresses (bridge mdb) need Linux 5.11 or newer and multicast snooping on the bridge (mcast_snooping 1, the default).
# Name of the bridge interface on the switches; to use another one:  BRIDGE=<name> sh <this file>
BRIDGE="${BRIDGE:-br0}"

# DS-1A
bridge vlan add dev DS-1A-p1 vid 1
bridge vlan add dev DS-1A-p2 vid 1
bridge vlan add dev DS-1A-p3 vid 1
bridge vlan add dev DS-1A-p5 vid 1
bridge mdb add dev "$BRIDGE" port DS-1A-p1 grp 91:E0:F0:00:01:61 permanent vid 1   # S353
bridge mdb add dev "$BRIDGE" port DS-1A-p3 grp 91:E0:F0:00:01:62 permanent vid 1   # S354
bridge mdb add dev "$BRIDGE" port DS-1A-p5 grp 91:E0:F0:00:01:63 permanent vid 1   # S355
bridge mdb add dev "$BRIDGE" port DS-1A-p5 grp 91:E0:F0:00:01:64 permanent vid 1   # S356
bridge mdb add dev "$BRIDGE" port DS-1A-p1 grp 91:E0:F0:00:01:65 permanent vid 1   # S357
bridge mdb add dev "$BRIDGE" port DS-1A-p5 grp 91:E0:F0:00:01:66 permanent vid 1   # S358
bridge mdb add dev "$BRIDGE" port DS-1A-p3 grp 91:E0:F0:00:01:68 permanent vid 1   # S360
bridge mdb add dev "$BRIDGE" port DS-1A-p1 grp 91:E0:F0:00:01:69 permanent vid 1   # S361
bridge mdb add dev "$BRIDGE" port DS-1A-p2 grp 91:E0:F0:00:01:6A permanent vid 1   # S362
bridge mdb add dev "$BRIDGE" port DS-1A-p5 grp 91:E0:F0:00:01:6B permanent vid 1   # S363
bridge mdb add dev "$BRIDGE" port DS-1A-p1 grp 91:E0:F0:00:01:6D permanent vid 1   # S365
bridge mdb add dev "$BRIDGE" port DS-1A-p5 grp 91:E0:F0:00:01:6E permanent vid 1   # S366
bridge mdb add dev "$BRIDGE" port DS-1A-p1 grp 91:E0:F0:00:01:71 permanent vid 1   # S369
bridge mdb add dev "$BRIDGE" port DS-1A-p2 grp 91:E0:F0:00:01:72 permanent vid 1   # S370
bridge mdb add dev "$BRIDGE" port DS-1A-p5 grp 91:E0:F0:00:01:73 permanent vid 1   # S371
bridge mdb add dev "$BRIDGE" port DS-1A-p1 grp 91:E0:F0:00:01:75 permanent vid 1   # S373
bridge mdb add dev "$BRIDGE" port DS-1A-p5 grp 91:E0:F0:00:01:76 permanent vid 1   # S374
bridge mdb add dev "$BRIDGE" port DS-1A-p1 grp 91:E0:F0:00:01:79 permanent vid 1   # S377
bridge mdb add dev "$BRIDGE" port DS-1A-p2 grp 91:E0:F0:00:01:7A permanent vid 1   # S378
bridge mdb add dev "$BRIDGE" port DS-1A-p5 grp 91:E0:F0:00:01:7B permanent vid 1   # S379
bridge mdb add dev "$BRIDGE" port DS-1A-p1 grp 91:E0:F0:00:01:7D permanent vid 1   # S381
bridge mdb add dev "$BRIDGE" port DS-1A-p5 grp 91:E0:F0:00:01:7E permanent vid 1   # S382

# DS-1B
bridge vlan add dev DS-1B-p1 vid 1
bridge vlan add dev DS-1B-p2 vid 1
bridge vlan add dev DS-1B-p5 vid 1
bridge vlan add dev DS-1B-p7 vid 1
bridge mdb add dev "$BRIDGE" port DS-1B-p1 grp 91:E0:F0:00:01:63 permanent vid 1   # S355
bridge mdb add dev "$BRIDGE" port DS-1B-p5 grp 91:E0:F0:00:01:64 permanent vid 1   # S356
bridge mdb add dev "$BRIDGE" port DS-1B-p7 grp 91:E0:F0:00:01:65 permanent vid 1   # S357
bridge mdb add dev "$BRIDGE" port DS-1B-p5 grp 91:E0:F0:00:01:66 permanent vid 1   # S358
bridge mdb add dev "$BRIDGE" port DS-1B-p1 grp 91:E0:F0:00:01:67 permanent vid 1   # S359
bridge mdb add dev "$BRIDGE" port DS-1B-p7 grp 91:E0:F0:00:01:68 permanent vid 1   # S360
bridge mdb add dev "$BRIDGE" port DS-1B-p1 grp 91:E0:F0:00:01:6B permanent vid 1   # S363
bridge mdb add dev "$BRIDGE" port DS-1B-p7 grp 91:E0:F0:00:01:6D permanent vid 1   # S365
bridge mdb add dev "$BRIDGE" port DS-1B-p2 grp 91:E0:F0:00:01:6E permanent vid 1   # S366
bridge mdb add dev "$BRIDGE" port DS-1B-p1 grp 91:E0:F0:00:01:6F permanent vid 1   # S367
bridge mdb add dev "$BRIDGE" port DS-1B-p1 grp 91:E0:F0:00:01:73 permanent vid 1   # S371
bridge mdb add dev "$BRIDGE" port DS-1B-p7 grp 91:E0:F0:00:01:75 permanent vid 1   # S373
bridge mdb add dev "$BRIDGE" port DS-1B-p2 grp 91:E0:F0:00:01:76 permanent vid 1   # S374
bridge mdb add dev "$BRIDGE" port DS-1B-p1 grp 91:E0:F0:00:01:77 permanent vid 1   # S375
bridge mdb add dev "$BRIDGE" port DS-1B-p1 grp 91:E0:F0:00:01:7B permanent vid 1   # S379
bridge mdb add dev "$BRIDGE" port DS-1B-p7 grp 91:E0:F0:00:01:7D permanent vid 1   # S381
bridge mdb add dev "$BRIDGE" port DS-1B-p2 grp 91:E0:F0:00:01:7E permanent vid 1   # S382
bridge mdb add dev "$BRIDGE" port DS-1B-p1 grp 91:E0:F0:00:01:7F permanent vid 1   # S383

# DS-2A
bridge vlan add dev DS-2A-p0 vid 1
bridge vlan add dev DS-2A-p1 vid 1
bridge vlan add dev DS-2A-p2 vid 1
bridge vlan add dev DS-2A-p3 vid 1
bridge mdb add dev "$BRIDGE" port DS-2A-p0 grp 91:E0:F0:00:01:69 permanent vid 1   # S361
bridge mdb add dev "$BRIDGE" port DS-2A-p3 grp 91:E0:F0:00:01:6A permanent vid 1   # S362
bridge mdb add dev "$BRIDGE" port DS-2A-p0 grp 91:E0:F0:00:01:6B permanent vid 1   # S363
bridge mdb add dev "$BRIDGE" port DS-2A-p1 grp 91:E0:F0:00:01:6C permanent vid 1   # S364
bridge mdb add dev "$BRIDGE" port DS-2A-p3 grp 91:E0:F0:00:01:70 permanent vid 1   # S368
bridge mdb add dev "$BRIDGE" port DS-2A-p0 grp 91:E0:F0:00:01:71 permanent vid 1   # S369
bridge mdb add dev "$BRIDGE" port DS-2A-p2 grp 91:E0:F0:00:01:72 permanent vid 1   # S370
bridge mdb add dev "$BRIDGE" port DS-2A-p0 grp 91:E0:F0:00:01:73 permanent vid 1   # S371
bridge mdb add dev "$BRIDGE" port DS-2A-p0 grp 91:E0:F0:00:01:79 permanent vid 1   # S377
bridge mdb add dev "$BRIDGE" port DS-2A-p2 grp 91:E0:F0:00:01:7A permanent vid 1   # S378
bridge mdb add dev "$BRIDGE" port DS-2A-p0 grp 91:E0:F0:00:01:7B permanent vid 1   # S379

# DS-2B
bridge vlan add dev DS-2B-p0 vid 1
bridge vlan add dev DS-2B-p1 vid 1
bridge vlan add dev DS-2B-p2 vid 1
bridge vlan add dev DS-2B-p3 vid 1
bridge mdb add dev "$BRIDGE" port DS-2B-p1 grp 91:E0:F0:00:01:6C permanent vid 1   # S364
bridge mdb add dev "$BRIDGE" port DS-2B-p0 grp 91:E0:F0:00:01:6D permanent vid 1   # S365
bridge mdb add dev "$BRIDGE" port DS-2B-p1 grp 91:E0:F0:00:01:6E permanent vid 1   # S366
bridge mdb add dev "$BRIDGE" port DS-2B-p0 grp 91:E0:F0:00:01:6F permanent vid 1   # S367
bridge mdb add dev "$BRIDGE" port DS-2B-p3 grp 91:E0:F0:00:01:70 permanent vid 1   # S368
bridge mdb add dev "$BRIDGE" port DS-2B-p0 grp 91:E0:F0:00:01:75 permanent vid 1   # S373
bridge mdb add dev "$BRIDGE" port DS-2B-p2 grp 91:E0:F0:00:01:76 permanent vid 1   # S374
bridge mdb add dev "$BRIDGE" port DS-2B-p0 grp 91:E0:F0:00:01:77 permanent vid 1   # S375
bridge mdb add dev "$BRIDGE" port DS-2B-p0 grp 91:E0:F0:00:01:7D permanent vid 1   # S381
bridge mdb add dev "$BRIDGE" port DS-2B-p2 grp 91:E0:F0:00:01:7E permanent vid 1   # S382
bridge mdb add dev "$BRIDGE" port DS-2B-p0 grp 91:E0:F0:00:01:7F permanent vid 1   # S383

# DS-3A
bridge vlan add dev DS-3A-p0 vid 1
bridge vlan add dev DS-3A-p1 vid 1
bridge vlan add dev DS-3A-p2 vid 1
bridge vlan add dev DS-3A-p3 vid 1
bridge mdb add dev "$BRIDGE" port DS-3A-p0 grp 91:E0:F0:00:01:71 permanent vid 1   # S369
bridge mdb add dev "$BRIDGE" port DS-3A-p3 grp 91:E0:F0:00:01:72 permanent vid 1   # S370
bridge mdb add dev "$BRIDGE" port DS-3A-p0 grp 91:E0:F0:00:01:73 permanent vid 1   # S371
bridge mdb add dev "$BRIDGE" port DS-3A-p1 grp 91:E0:F0:00:01:74 permanent vid 1   # S372
bridge mdb add dev "$BRIDGE" port DS-3A-p3 grp 91:E0:F0:00:01:78 permanent vid 1   # S376
bridge mdb add dev "$BRIDGE" port DS-3A-p0 grp 91:E0:F0:00:01:79 permanent vid 1   # S377
bridge mdb add dev "$BRIDGE" port DS-3A-p2 grp 91:E0:F0:00:01:7A permanent vid 1   # S378
bridge mdb add dev "$BRIDGE" port DS-3A-p0 grp 91:E0:F0:00:01:7B permanent vid 1   # S379

# DS-3B
bridge vlan add dev DS-3B-p0 vid 1
bridge vlan add dev DS-3B-p1 vid 1
bridge vlan add dev DS-3B-p2 vid 1
bridge vlan add dev DS-3B-p3 vid 1
bridge mdb add dev "$BRIDGE" port DS-3B-p1 grp 91:E0:F0:00:01:74 permanent vid 1   # S372
bridge mdb add dev "$BRIDGE" port DS-3B-p0 grp 91:E0:F0:00:01:75 permanent vid 1   # S373
bridge mdb add dev "$BRIDGE" port DS-3B-p1 grp 91:E0:F0:00:01:76 permanent vid 1   # S374
bridge mdb add dev "$BRIDGE" port DS-3B-p0 grp 91:E0:F0:00:01:77 permanent vid 1   # S375
bridge mdb add dev "$BRIDGE" port DS-3B-p3 grp 91:E0:F0:00:01:78 permanent vid 1   # S376
bridge mdb add dev "$BRIDGE" port DS-3B-p0 grp 91:E0:F0:00:01:7D permanent vid 1   # S381
bridge mdb add dev "$BRIDGE" port DS-3B-p2 grp 91:E0:F0:00:01:7E permanent vid 1   # S382
bridge mdb add dev "$BRIDGE" port DS-3B-p0 grp 91:E0:F0:00:01:7F permanent vid 1   # S383

# DS-4A
bridge vlan add dev DS-4A-p0 vid 1
bridge vlan add dev DS-4A-p1 vid 1
bridge vlan add dev DS-4A-p3 vid 1
bridge mdb add dev "$BRIDGE" port DS-4A-p0 grp 91:E0:F0:00:01:79 permanent vid 1   # S377
bridge mdb add dev "$BRIDGE" port DS-4A-p3 grp 91:E0:F0:00:01:7A permanent vid 1   # S378
bridge mdb add dev "$BRIDGE" port DS-4A-p0 grp 91:E0:F0:00:01:7B permanent vid 1   # S379
bridge mdb add dev "$BRIDGE" port DS-4A-p1 grp 91:E0:F0:00:01:7C permanent vid 1   # S380
bridge mdb add dev "$BRIDGE" port DS-4A-p3 grp 91:E0:F0:00:01:80 permanent vid 1   # S384

# DS-4B
bridge vlan add dev DS-4B-p0 vid 1
bridge vlan add dev DS-4B-p1 vid 1
bridge vlan add dev DS-4B-p3 vid 1
bridge mdb add dev "$BRIDGE" port DS-4B-p1 grp 91:E0:F0:00:01:7C permanent vid 1   # S380
bridge mdb add dev "$BRIDGE" port DS-4B-p0 grp 91:E0:F0:00:01:7D permanent vid 1   # S381
bridge mdb add dev "$BRIDGE" port DS-4B-p1 grp 91:E0:F0:00:01:7E permanent vid 1   # S382
bridge mdb add dev "$BRIDGE" port DS-4B-p0 grp 91:E0:F0:00:01:7F permanent vid 1   # S383
bridge mdb add dev "$BRIDGE" port DS-4B-p3 grp 91:E0:F0:00:01:80 permanent vid 1   # S384

# L1-SW-0
bridge vlan add dev L1-SW-0-p1 vid 1
bridge vlan add dev L1-SW-0-p3 vid 1
bridge vlan add dev L1-SW-0-p4 vid 1
bridge vlan add dev L1-SW-0-p5 vid 1
bridge vlan add dev L1-SW-0-p6 vid 1
bridge vlan add dev L1-SW-0-p9 vid 1
bridge vlan add dev L1-SW-0-p11 vid 1
bridge mdb add dev "$BRIDGE" port L1-SW-0-p3 grp 91:E0:F0:00:00:01 permanent vid 1   # S1
bridge mdb add dev "$BRIDGE" port L1-SW-0-p3 grp 91:E0:F0:00:00:02 permanent vid 1   # S2
bridge mdb add dev "$BRIDGE" port L1-SW-0-p1 grp 91:E0:F0:00:00:03 permanent vid 1   # S3
bridge mdb add dev "$BRIDGE" port L1-SW-0-p1 grp 91:E0:F0:00:00:04 permanent vid 1   # S4
bridge mdb add dev "$BRIDGE" port L1-SW-0-p1 grp 91:E0:F0:00:00:05 permanent vid 1   # S5
bridge mdb add dev "$BRIDGE" port L1-SW-0-p9 grp 91:E0:F0:00:00:09 permanent vid 1   # S9
bridge mdb add dev "$BRIDGE" port L1-SW-0-p3 grp 91:E0:F0:00:00:0A permanent vid 1   # S10
bridge mdb add dev "$BRIDGE" port L1-SW-0-p3 grp 91:E0:F0:00:00:0B permanent vid 1   # S11
bridge mdb add dev "$BRIDGE" port L1-SW-0-p1 grp 91:E0:F0:00:00:0C permanent vid 1   # S12
bridge mdb add dev "$BRIDGE" port L1-SW-0-p9 grp 91:E0:F0:00:00:10 permanent vid 1   # S16
bridge mdb add dev "$BRIDGE" port L1-SW-0-p3 grp 91:E0:F0:00:00:11 permanent vid 1   # S17
bridge mdb add dev "$BRIDGE" port L1-SW-0-p3 grp 91:E0:F0:00:00:12 permanent vid 1   # S18
bridge mdb add dev "$BRIDGE" port L1-SW-0-p1 grp 91:E0:F0:00:00:13 permanent vid 1   # S19
bridge mdb add dev "$BRIDGE" port L1-SW-0-p3 grp 91:E0:F0:00:00:14 permanent vid 1   # S20
bridge mdb add dev "$BRIDGE" port L1-SW-0-p1 grp 91:E0:F0:00:00:15 permanent vid 1   # S21
bridge mdb add dev "$BRIDGE" port L1-SW-0-p9 grp 91:E0:F0:00:00:17 permanent vid 1   # S23
bridge mdb add dev "$BRIDGE" port L1-SW-0-p3 grp 91:E0:F0:00:00:18 permanent vid 1   # S24
bridge mdb add dev "$BRIDGE" port L1-SW-0-p1 grp 91:E0:F0:00:00:19 permanent vid 1   # S25
bridge mdb add dev "$BRIDGE" port L1-SW-0-p9 grp 91:E0:F0:00:00:1D permanent vid 1   # S29
bridge mdb add dev "$BRIDGE" port L1-SW-0-p11 grp 91:E0:F0:00:00:1E permanent vid 1   # S30
bridge mdb add dev "$BRIDGE" port L1-SW-0-p11 grp 91:E0:F0:00:00:1F permanent vid 1   # S31
bridge mdb add dev "$BRIDGE" port L1-SW-0-p1 grp 91:E0:F0:00:00:20 permanent vid 1   # S32
bridge mdb add dev "$BRIDGE" port L1-SW-0-p11 grp 91:E0:F0:00:00:21 permanent vid 1   # S33
bridge mdb add dev "$BRIDGE" port L1-SW-0-p1 grp 91:E0:F0:00:00:22 permanent vid 1   # S34
bridge mdb add dev "$BRIDGE" port L1-SW-0-p9 grp 91:E0:F0:00:00:24 permanent vid 1   # S36
bridge mdb add dev "$BRIDGE" port L1-SW-0-p11 grp 91:E0:F0:00:00:25 permanent vid 1   # S37
bridge mdb add dev "$BRIDGE" port L1-SW-0-p1 grp 91:E0:F0:00:00:26 permanent vid 1   # S38
bridge mdb add dev "$BRIDGE" port L1-SW-0-p1 grp 91:E0:F0:00:00:27 permanent vid 1   # S39
bridge mdb add dev "$BRIDGE" port L1-SW-0-p6 grp 91:E0:F0:00:00:28 permanent vid 1   # S40
bridge mdb add dev "$BRIDGE" port L1-SW-0-p1 grp 91:E0:F0:00:00:29 permanent vid 1   # S41
bridge mdb add dev "$BRIDGE" port L1-SW-0-p11 grp 91:E0:F0:00:00:2A permanent vid 1   # S42
bridge mdb add dev "$BRIDGE" port L1-SW-0-p11 grp 91:E0:F0:00:00:2B permanent vid 1   # S43
bridge mdb add dev "$BRIDGE" port L1-SW-0-p1 grp 91:E0:F0:00:00:2C permanent vid 1   # S44
bridge mdb add dev "$BRIDGE" port L1-SW-0-p1 grp 91:E0:F0:00:00:2D permanent vid 1   # S45
bridge mdb add dev "$BRIDGE" port L1-SW-0-p1 grp 91:E0:F0:00:00:2E permanent vid 1   # S46
bridge mdb add dev "$BRIDGE" port L1-SW-0-p4 grp 91:E0:F0:00:00:2F permanent vid 1   # S47
bridge mdb add dev "$BRIDGE" port L1-SW-0-p1 grp 91:E0:F0:00:00:30 permanent vid 1   # S48
bridge mdb add dev "$BRIDGE" port L1-SW-0-p6 grp 91:E0:F0:00:00:31 permanent vid 1   # S49
bridge mdb add dev "$BRIDGE" port L1-SW-0-p1 grp 91:E0:F0:00:00:32 permanent vid 1   # S50
bridge mdb add dev "$BRIDGE" port L1-SW-0-p5 grp 91:E0:F0:00:01:61 permanent vid 1   # S353
bridge mdb add dev "$BRIDGE" port L1-SW-0-p1 grp 91:E0:F0:00:01:62 permanent vid 1   # S354
bridge mdb add dev "$BRIDGE" port L1-SW-0-p5 grp 91:E0:F0:00:01:63 permanent vid 1   # S355
bridge mdb add dev "$BRIDGE" port L1-SW-0-p5 grp 91:E0:F0:00:01:64 permanent vid 1   # S356
bridge mdb add dev "$BRIDGE" port L1-SW-0-p1 grp 91:E0:F0:00:01:68 permanent vid 1   # S360

# L1-SW-1
bridge vlan add dev L1-SW-1-p0 vid 1
bridge vlan add dev L1-SW-1-p1 vid 1
bridge vlan add dev L1-SW-1-p3 vid 1
bridge vlan add dev L1-SW-1-p6 vid 1
bridge vlan add dev L1-SW-1-p7 vid 1
bridge mdb add dev "$BRIDGE" port L1-SW-1-p1 grp 91:E0:F0:00:00:01 permanent vid 1   # S1
bridge mdb add dev "$BRIDGE" port L1-SW-1-p3 grp 91:E0:F0:00:00:02 permanent vid 1   # S2
bridge mdb add dev "$BRIDGE" port L1-SW-1-p6 grp 91:E0:F0:00:00:03 permanent vid 1   # S3
bridge mdb add dev "$BRIDGE" port L1-SW-1-p6 grp 91:E0:F0:00:00:04 permanent vid 1   # S4
bridge mdb add dev "$BRIDGE" port L1-SW-1-p6 grp 91:E0:F0:00:00:05 permanent vid 1   # S5
bridge mdb add dev "$BRIDGE" port L1-SW-1-p6 grp 91:E0:F0:00:00:09 permanent vid 1   # S9
bridge mdb add dev "$BRIDGE" port L1-SW-1-p7 grp 91:E0:F0:00:00:0A permanent vid 1   # S10
bridge mdb add dev "$BRIDGE" port L1-SW-1-p7 grp 91:E0:F0:00:00:0B permanent vid 1   # S11
bridge mdb add dev "$BRIDGE" port L1-SW-1-p6 grp 91:E0:F0:00:00:0C permanent vid 1   # S12
bridge mdb add dev "$BRIDGE" port L1-SW-1-p6 grp 91:E0:F0:00:00:10 permanent vid 1   # S16
bridge mdb add dev "$BRIDGE" port L1-SW-1-p7 grp 91:E0:F0:00:00:11 permanent vid 1   # S17
bridge mdb add dev "$BRIDGE" port L1-SW-1-p7 grp 91:E0:F0:00:00:12 permanent vid 1   # S18
bridge mdb add dev "$BRIDGE" port L1-SW-1-p6 grp 91:E0:F0:00:00:13 permanent vid 1   # S19
bridge mdb add dev "$BRIDGE" port L1-SW-1-p7 grp 91:E0:F0:00:00:14 permanent vid 1   # S20
bridge mdb add dev "$BRIDGE" port L1-SW-1-p6 grp 91:E0:F0:00:00:15 permanent vid 1   # S21
bridge mdb add dev "$BRIDGE" port L1-SW-1-p6 grp 91:E0:F0:00:00:17 permanent vid 1   # S23
bridge mdb add dev "$BRIDGE" port L1-SW-1-p7 grp 91:E0:F0:00:00:18 permanent vid 1   # S24
bridge mdb add dev "$BRIDGE" port L1-SW-1-p6 grp 91:E0:F0:00:00:19 permanent vid 1   # S25

# L1-SW-2
bridge vlan add dev L1-SW-2-p0 vid 1
bridge vlan add dev L1-SW-2-p2 vid 1
bridge vlan add dev L1-SW-2-p3 vid 1
bridge vlan add dev L1-SW-2-p4 vid 1
bridge vlan add dev L1-SW-2-p5 vid 1
bridge vlan add dev L1-SW-2-p7 vid 1
bridge mdb add dev "$BRIDGE" port L1-SW-2-p0 grp 91:E0:F0:00:00:06 permanent vid 1   # S6
bridge mdb add dev "$BRIDGE" port L1-SW-2-p4 grp 91:E0:F0:00:00:07 permanent vid 1   # S7
bridge mdb add dev "$BRIDGE" port L1-SW-2-p4 grp 91:E0:F0:00:00:08 permanent vid 1   # S8
bridge mdb add dev "$BRIDGE" port L1-SW-2-p5 grp 91:E0:F0:00:00:09 permanent vid 1   # S9
bridge mdb add dev "$BRIDGE" port L1-SW-2-p0 grp 91:E0:F0:00:00:0A permanent vid 1   # S10
bridge mdb add dev "$BRIDGE" port L1-SW-2-p4 grp 91:E0:F0:00:00:0B permanent vid 1   # S11
bridge mdb add dev "$BRIDGE" port L1-SW-2-p5 grp 91:E0:F0:00:00:0C permanent vid 1   # S12
bridge mdb add dev "$BRIDGE" port L1-SW-2-p5 grp 91:E0:F0:00:00:10 permanent vid 1   # S16
bridge mdb add dev "$BRIDGE" port L1-SW-2-p2 grp 91:E0:F0:00:00:11 permanent vid 1   # S17
bridge mdb add dev "$BRIDGE" port L1-SW-2-p2 grp 91:E0:F0:00:00:12 permanent vid 1   # S18
bridge mdb add dev "$BRIDGE" port L1-SW-2-p5 grp 91:E0:F0:00:00:13 permanent vid 1   # S19
bridge mdb add dev "$BRIDGE" port L1-SW-2-p2 grp 91:E0:F0:00:00:14 permanent vid 1   # S20
bridge mdb add dev "$BRIDGE" port L1-SW-2-p5 grp 91:E0:F0:00:00:15 permanent vid 1   # S21
bridge mdb add dev "$BRIDGE" port L1-SW-2-p5 grp 91:E0:F0:00:00:17 permanent vid 1   # S23
bridge mdb add dev "$BRIDGE" port L1-SW-2-p2 grp 91:E0:F0:00:00:18 permanent vid 1   # S24
bridge mdb add dev "$BRIDGE" port L1-SW-2-p5 grp 91:E0:F0:00:00:19 permanent vid 1   # S25

# L1-SW-3
bridge vlan add dev L1-SW-3-p0 vid 1
bridge vlan add dev L1-SW-3-p2 vid 1
bridge vlan add dev L1-SW-3-p3 vid 1
bridge vlan add dev L1-SW-3-p4 vid 1
bridge vlan add dev L1-SW-3-p6 vid 1
bridge vlan add dev L1-SW-3-p7 vid 1
bridge mdb add dev "$BRIDGE" port L1-SW-3-p0 grp 91:E0:F0:00:00:0D permanent vid 1   # S13
bridge mdb add dev "$BRIDGE" port L1-SW-3-p4 grp 91:E0:F0:00:00:0E permanent vid 1   # S14
bridge mdb add dev "$BRIDGE" port L1-SW-3-p4 grp 91:E0:F0:00:00:0F permanent vid 1   # S15
bridge mdb add dev "$BRIDGE" port L1-SW-3-p6 grp 91:E0:F0:00:00:10 permanent vid 1   # S16
bridge mdb add dev "$BRIDGE" port L1-SW-3-p0 grp 91:E0:F0:00:00:11 permanent vid 1   # S17
bridge mdb add dev "$BRIDGE" port L1-SW-3-p4 grp 91:E0:F0:00:00:12 permanent vid 1   # S18
bridge mdb add dev "$BRIDGE" port L1-SW-3-p6 grp 91:E0:F0:00:00:13 permanent vid 1   # S19
bridge mdb add dev "$BRIDGE" port L1-SW-3-p2 grp 91:E0:F0:00:00:14 permanent vid 1   # S20
bridge mdb add dev "$BRIDGE" port L1-SW-3-p6 grp 91:E0:F0:00:00:15 permanent vid 1   # S21
bridge mdb add dev "$BRIDGE" port L1-SW-3-p6 grp 91:E0:F0:00:00:17 permanent vid 1   # S23
bridge mdb add dev "$BRIDGE" port L1-SW-3-p2 grp 91:E0:F0:00:00:18 permanent vid 1   # S24
bridge mdb add dev "$BRIDGE" port L1-SW-3-p6 grp 91:E0:F0:00:00:19 permanent vid 1   # S25

# L1-SW-4
bridge vlan add dev L1-SW-4-p0 vid 1
bridge vlan add dev L1-SW-4-p1 vid 1
bridge vlan add dev L1-SW-4-p3 vid 1
bridge vlan add dev L1-SW-4-p4 vid 1
bridge vlan add dev L1-SW-4-p6 vid 1
bridge mdb add dev "$BRIDGE" port L1-SW-4-p4 grp 91:E0:F0:00:00:14 permanent vid 1   # S20
bridge mdb add dev "$BRIDGE" port L1-SW-4-p6 grp 91:E0:F0:00:00:15 permanent vid 1   # S21
bridge mdb add dev "$BRIDGE" port L1-SW-4-p4 grp 91:E0:F0:00:00:16 permanent vid 1   # S22
bridge mdb add dev "$BRIDGE" port L1-SW-4-p6 grp 91:E0:F0:00:00:17 permanent vid 1   # S23
bridge mdb add dev "$BRIDGE" port L1-SW-4-p4 grp 91:E0:F0:00:00:18 permanent vid 1   # S24
bridge mdb add dev "$BRIDGE" port L1-SW-4-p6 grp 91:E0:F0:00:00:19 permanent vid 1   # S25

# L1-SW-5
bridge vlan add dev L1-SW-5-p2 vid 1
bridge vlan add dev L1-SW-5-p3 vid 1
bridge vlan add dev L1-SW-5-p4 vid 1
bridge vlan add dev L1-SW-5-p6 vid 1
bridge vlan add dev L1-SW-5-p7 vid 1
bridge mdb add dev "$BRIDGE" port L1-SW-5-p2 grp 91:E0:F0:00:00:1A permanent vid 1   # S26
bridge mdb add dev "$BRIDGE" port L1-SW-5-p6 grp 91:E0:F0:00:00:1B permanent vid 1   # S27
bridge mdb add dev "$BRIDGE" port L1-SW-5-p6 grp 91:E0:F0:00:00:1C permanent vid 1   # S28
bridge mdb add dev "$BRIDGE" port L1-SW-5-p4 grp 91:E0:F0:00:00:1D permanent vid 1   # S29
bridge mdb add dev "$BRIDGE" port L1-SW-5-p2 grp 91:E0:F0:00:00:1E permanent vid 1   # S30
bridge mdb add dev "$BRIDGE" port L1-SW-5-p6 grp 91:E0:F0:00:00:1F permanent vid 1   # S31
bridge mdb add dev "$BRIDGE" port L1-SW-5-p4 grp 91:E0:F0:00:00:20 permanent vid 1   # S32

# L1-SW-6
bridge vlan add dev L1-SW-6-p0 vid 1
bridge vlan add dev L1-SW-6-p1 vid 1
bridge vlan add dev L1-SW-6-p3 vid 1
bridge vlan add dev L1-SW-6-p4 vid 1
bridge vlan add dev L1-SW-6-p6 vid 1
bridge vlan add dev L1-SW-6-p7 vid 1
bridge mdb add dev "$BRIDGE" port L1-SW-6-p4 grp 91:E0:F0:00:00:1D permanent vid 1   # S29
bridge mdb add dev "$BRIDGE" port L1-SW-6-p0 grp 91:E0:F0:00:00:1E permanent vid 1   # S30
bridge mdb add dev "$BRIDGE" port L1-SW-6-p0 grp 91:E0:F0:00:00:1F permanent vid 1   # S31
bridge mdb add dev "$BRIDGE" port L1-SW-6-p4 grp 91:E0:F0:00:00:20 permanent vid 1   # S32
bridge mdb add dev "$BRIDGE" port L1-SW-6-p6 grp 91:E0:F0:00:00:21 permanent vid 1   # S33
bridge mdb add dev "$BRIDGE" port L1-SW-6-p4 grp 91:E0:F0:00:00:22 permanent vid 1   # S34
bridge mdb add dev "$BRIDGE" port L1-SW-6-p6 grp 91:E0:F0:00:00:23 permanent vid 1   # S35
bridge mdb add dev "$BRIDGE" port L1-SW-6-p4 grp 91:E0:F0:00:00:24 permanent vid 1   # S36
bridge mdb add dev "$BRIDGE" port L1-SW-6-p6 grp 91:E0:F0:00:00:25 permanent vid 1   # S37
bridge mdb add dev "$BRIDGE" port L1-SW-6-p4 grp 91:E0:F0:00:00:26 permanent vid 1   # S38

# L1-SW-7
bridge vlan add dev L1-SW-7-p0 vid 1
bridge vlan add dev L1-SW-7-p1 vid 1
bridge vlan add dev L1-SW-7-p2 vid 1
bridge vlan add dev L1-SW-7-p3 vid 1
bridge vlan add dev L1-SW-7-p4 vid 1
bridge mdb add dev "$BRIDGE" port L1-SW-7-p4 grp 91:E0:F0:00:00:1D permanent vid 1   # S29
bridge mdb add dev "$BRIDGE" port L1-SW-7-p0 grp 91:E0:F0:00:00:1E permanent vid 1   # S30
bridge mdb add dev "$BRIDGE" port L1-SW-7-p0 grp 91:E0:F0:00:00:1F permanent vid 1   # S31
bridge mdb add dev "$BRIDGE" port L1-SW-7-p4 grp 91:E0:F0:00:00:20 permanent vid 1   # S32
bridge mdb add dev "$BRIDGE" port L1-SW-7-p0 grp 91:E0:F0:00:00:21 permanent vid 1   # S33
bridge mdb add dev "$BRIDGE" port L1-SW-7-p4 grp 91:E0:F0:00:00:22 permanent vid 1   # S34
bridge mdb add dev "$BRIDGE" port L1-SW-7-p4 grp 91:E0:F0:00:00:24 permanent vid 1   # S36
bridge mdb add dev "$BRIDGE" port L1-SW-7-p0 grp 91:E0:F0:00:00:25 permanent vid 1   # S37
bridge mdb add dev "$BRIDGE" port L1-SW-7-p4 grp 91:E0:F0:00:00:26 permanent vid 1   # S38
bridge mdb add dev "$BRIDGE" port L1-SW-7-p4 grp 91:E0:F0:00:00:27 permanent vid 1   # S39
bridge mdb add dev "$BRIDGE" port L1-SW-7-p4 grp 91:E0:F0:00:00:28 permanent vid 1   # S40
bridge mdb add dev "$BRIDGE" port L1-SW-7-p4 grp 91:E0:F0:00:00:29 permanent vid 1   # S41

# L1-SW-8
bridge vlan add dev L1-SW-8-p0 vid 1
bridge vlan add dev L1-SW-8-p1 vid 1
bridge vlan add dev L1-SW-8-p2 vid 1
bridge vlan add dev L1-SW-8-p3 vid 1
bridge vlan add dev L1-SW-8-p4 vid 1
bridge mdb add dev "$BRIDGE" port L1-SW-8-p4 grp 91:E0:F0:00:00:1D permanent vid 1   # S29
bridge mdb add dev "$BRIDGE" port L1-SW-8-p0 grp 91:E0:F0:00:00:1E permanent vid 1   # S30
bridge mdb add dev "$BRIDGE" port L1-SW-8-p0 grp 91:E0:F0:00:00:1F permanent vid 1   # S31
bridge mdb add dev "$BRIDGE" port L1-SW-8-p4 grp 91:E0:F0:00:00:20 permanent vid 1   # S32
bridge mdb add dev "$BRIDGE" port L1-SW-8-p0 grp 91:E0:F0:00:00:21 permanent vid 1   # S33
bridge mdb add dev "$BRIDGE" port L1-SW-8-p4 grp 91:E0:F0:00:00:22 permanent vid 1   # S34
bridge mdb add dev "$BRIDGE" port L1-SW-8-p4 grp 91:E0:F0:00:00:24 permanent vid 1   # S36
bridge mdb add dev "$BRIDGE" port L1-SW-8-p0 grp 91:E0:F0:00:00:25 permanent vid 1   # S37
bridge mdb add dev "$BRIDGE" port L1-SW-8-p4 grp 91:E0:F0:00:00:26 permanent vid 1   # S38
bridge mdb add dev "$BRIDGE" port L1-SW-8-p4 grp 91:E0:F0:00:00:27 permanent vid 1   # S39
bridge mdb add dev "$BRIDGE" port L1-SW-8-p4 grp 91:E0:F0:00:00:28 permanent vid 1   # S40
bridge mdb add dev "$BRIDGE" port L1-SW-8-p4 grp 91:E0:F0:00:00:29 permanent vid 1   # S41
bridge mdb add dev "$BRIDGE" port L1-SW-8-p1 grp 91:E0:F0:00:00:2A permanent vid 1   # S42
bridge mdb add dev "$BRIDGE" port L1-SW-8-p3 grp 91:E0:F0:00:00:2B permanent vid 1   # S43
bridge mdb add dev "$BRIDGE" port L1-SW-8-p4 grp 91:E0:F0:00:00:2C permanent vid 1   # S44
bridge mdb add dev "$BRIDGE" port L1-SW-8-p4 grp 91:E0:F0:00:00:2D permanent vid 1   # S45
bridge mdb add dev "$BRIDGE" port L1-SW-8-p4 grp 91:E0:F0:00:00:2E permanent vid 1   # S46

# L2-SW-0
bridge vlan add dev L2-SW-0-p0 vid 1
bridge vlan add dev L2-SW-0-p1 vid 1
bridge vlan add dev L2-SW-0-p4 vid 1
bridge vlan add dev L2-SW-0-p6 vid 1
bridge vlan add dev L2-SW-0-p7 vid 1
bridge vlan add dev L2-SW-0-p9 vid 1
bridge vlan add dev L2-SW-0-p11 vid 1
bridge mdb add dev "$BRIDGE" port L2-SW-0-p1 grp 91:E0:F0:00:00:33 permanent vid 1   # S51
bridge mdb add dev "$BRIDGE" port L2-SW-0-p1 grp 91:E0:F0:00:00:34 permanent vid 1   # S52
bridge mdb add dev "$BRIDGE" port L2-SW-0-p0 grp 91:E0:F0:00:00:35 permanent vid 1   # S53
bridge mdb add dev "$BRIDGE" port L2-SW-0-p0 grp 91:E0:F0:00:00:36 permanent vid 1   # S54
bridge mdb add dev "$BRIDGE" port L2-SW-0-p0 grp 91:E0:F0:00:00:37 permanent vid 1   # S55
bridge mdb add dev "$BRIDGE" port L2-SW-0-p1 grp 91:E0:F0:00:00:38 permanent vid 1   # S56
bridge mdb add dev "$BRIDGE" port L2-SW-0-p0 grp 91:E0:F0:00:00:39 permanent vid 1   # S57
bridge mdb add dev "$BRIDGE" port L2-SW-0-p6 grp 91:E0:F0:00:00:3B permanent vid 1   # S59
bridge mdb add dev "$BRIDGE" port L2-SW-0-p11 grp 91:E0:F0:00:00:3C permanent vid 1   # S60
bridge mdb add dev "$BRIDGE" port L2-SW-0-p0 grp 91:E0:F0:00:00:3D permanent vid 1   # S61
bridge mdb add dev "$BRIDGE" port L2-SW-0-p1 grp 91:E0:F0:00:00:3E permanent vid 1   # S62
bridge mdb add dev "$BRIDGE" port L2-SW-0-p0 grp 91:E0:F0:00:00:3F permanent vid 1   # S63
bridge mdb add dev "$BRIDGE" port L2-SW-0-p6 grp 91:E0:F0:00:00:41 permanent vid 1   # S65
bridge mdb add dev "$BRIDGE" port L2-SW-0-p11 grp 91:E0:F0:00:00:42 permanent vid 1   # S66
bridge mdb add dev "$BRIDGE" port L2-SW-0-p0 grp 91:E0:F0:00:00:43 permanent vid 1   # S67
bridge mdb add dev "$BRIDGE" port L2-SW-0-p1 grp 91:E0:F0:00:00:44 permanent vid 1   # S68
bridge mdb add dev "$BRIDGE" port L2-SW-0-p0 grp 91:E0:F0:00:00:45 permanent vid 1   # S69
bridge mdb add dev "$BRIDGE" port L2-SW-0-p11 grp 91:E0:F0:00:00:47 permanent vid 1   # S71
bridge mdb add dev "$BRIDGE" port L2-SW-0-p1 grp 91:E0:F0:00:00:48 permanent vid 1   # S72
bridge mdb add dev "$BRIDGE" port L2-SW-0-p0 grp 91:E0:F0:00:00:49 permanent vid 1   # S73
bridge mdb add dev "$BRIDGE" port L2-SW-0-p9 grp 91:E0:F0:00:00:4A permanent vid 1   # S74
bridge mdb add dev "$BRIDGE" port L2-SW-0-p0 grp 91:E0:F0:00:00:4B permanent vid 1   # S75
bridge mdb add dev "$BRIDGE" port L2-SW-0-p6 grp 91:E0:F0:00:00:4D permanent vid 1   # S77
bridge mdb add dev "$BRIDGE" port L2-SW-0-p11 grp 91:E0:F0:00:00:4E permanent vid 1   # S78
bridge mdb add dev "$BRIDGE" port L2-SW-0-p0 grp 91:E0:F0:00:00:4F permanent vid 1   # S79
bridge mdb add dev "$BRIDGE" port L2-SW-0-p9 grp 91:E0:F0:00:00:50 permanent vid 1   # S80
bridge mdb add dev "$BRIDGE" port L2-SW-0-p0 grp 91:E0:F0:00:00:51 permanent vid 1   # S81
bridge mdb add dev "$BRIDGE" port L2-SW-0-p6 grp 91:E0:F0:00:00:53 permanent vid 1   # S83
bridge mdb add dev "$BRIDGE" port L2-SW-0-p11 grp 91:E0:F0:00:00:54 permanent vid 1   # S84
bridge mdb add dev "$BRIDGE" port L2-SW-0-p0 grp 91:E0:F0:00:00:55 permanent vid 1   # S85
bridge mdb add dev "$BRIDGE" port L2-SW-0-p0 grp 91:E0:F0:00:00:56 permanent vid 1   # S86
bridge mdb add dev "$BRIDGE" port L2-SW-0-p6 grp 91:E0:F0:00:00:57 permanent vid 1   # S87
bridge mdb add dev "$BRIDGE" port L2-SW-0-p0 grp 91:E0:F0:00:00:58 permanent vid 1   # S88
bridge mdb add dev "$BRIDGE" port L2-SW-0-p9 grp 91:E0:F0:00:00:59 permanent vid 1   # S89
bridge mdb add dev "$BRIDGE" port L2-SW-0-p9 grp 91:E0:F0:00:00:5A permanent vid 1   # S90
bridge mdb add dev "$BRIDGE" port L2-SW-0-p0 grp 91:E0:F0:00:00:5B permanent vid 1   # S91
bridge mdb add dev "$BRIDGE" port L2-SW-0-p0 grp 91:E0:F0:00:00:5C permanent vid 1   # S92
bridge mdb add dev "$BRIDGE" port L2-SW-0-p0 grp 91:E0:F0:00:00:5D permanent vid 1   # S93
bridge mdb add dev "$BRIDGE" port L2-SW-0-p4 grp 91:E0:F0:00:00:5E permanent vid 1   # S94
bridge mdb add dev "$BRIDGE" port L2-SW-0-p0 grp 91:E0:F0:00:00:5F permanent vid 1   # S95
bridge mdb add dev "$BRIDGE" port L2-SW-0-p6 grp 91:E0:F0:00:00:60 permanent vid 1   # S96
bridge mdb add dev "$BRIDGE" port L2-SW-0-p0 grp 91:E0:F0:00:00:61 permanent vid 1   # S97
bridge mdb add dev "$BRIDGE" port L2-SW-0-p0 grp 91:E0:F0:00:01:64 permanent vid 1   # S356
bridge mdb add dev "$BRIDGE" port L2-SW-0-p7 grp 91:E0:F0:00:01:65 permanent vid 1   # S357
bridge mdb add dev "$BRIDGE" port L2-SW-0-p0 grp 91:E0:F0:00:01:66 permanent vid 1   # S358
bridge mdb add dev "$BRIDGE" port L2-SW-0-p7 grp 91:E0:F0:00:01:67 permanent vid 1   # S359
bridge mdb add dev "$BRIDGE" port L2-SW-0-p7 grp 91:E0:F0:00:01:68 permanent vid 1   # S360

# L2-SW-1
bridge vlan add dev L2-SW-1-p0 vid 1
bridge vlan add dev L2-SW-1-p1 vid 1
bridge vlan add dev L2-SW-1-p2 vid 1
bridge vlan add dev L2-SW-1-p3 vid 1
bridge vlan add dev L2-SW-1-p5 vid 1
bridge mdb add dev "$BRIDGE" port L2-SW-1-p3 grp 91:E0:F0:00:00:33 permanent vid 1   # S51
bridge mdb add dev "$BRIDGE" port L2-SW-1-p1 grp 91:E0:F0:00:00:34 permanent vid 1   # S52
bridge mdb add dev "$BRIDGE" port L2-SW-1-p2 grp 91:E0:F0:00:00:35 permanent vid 1   # S53
bridge mdb add dev "$BRIDGE" port L2-SW-1-p2 grp 91:E0:F0:00:00:36 permanent vid 1   # S54
bridge mdb add dev "$BRIDGE" port L2-SW-1-p2 grp 91:E0:F0:00:00:37 permanent vid 1   # S55
bridge mdb add dev "$BRIDGE" port L2-SW-1-p5 grp 91:E0:F0:00:00:38 permanent vid 1   # S56
bridge mdb add dev "$BRIDGE" port L2-SW-1-p2 grp 91:E0:F0:00:00:39 permanent vid 1   # S57
bridge mdb add dev "$BRIDGE" port L2-SW-1-p2 grp 91:E0:F0:00:00:3B permanent vid 1   # S59
bridge mdb add dev "$BRIDGE" port L2-SW-1-p2 grp 91:E0:F0:00:00:3C permanent vid 1   # S60
bridge mdb add dev "$BRIDGE" port L2-SW-1-p2 grp 91:E0:F0:00:00:3D permanent vid 1   # S61
bridge mdb add dev "$BRIDGE" port L2-SW-1-p5 grp 91:E0:F0:00:00:3E permanent vid 1   # S62
bridge mdb add dev "$BRIDGE" port L2-SW-1-p2 grp 91:E0:F0:00:00:3F permanent vid 1   # S63
bridge mdb add dev "$BRIDGE" port L2-SW-1-p2 grp 91:E0:F0:00:00:41 permanent vid 1   # S65
bridge mdb add dev "$BRIDGE" port L2-SW-1-p2 grp 91:E0:F0:00:00:42 permanent vid 1   # S66
bridge mdb add dev "$BRIDGE" port L2-SW-1-p2 grp 91:E0:F0:00:00:43 permanent vid 1   # S67
bridge mdb add dev "$BRIDGE" port L2-SW-1-p5 grp 91:E0:F0:00:00:44 permanent vid 1   # S68
bridge mdb add dev "$BRIDGE" port L2-SW-1-p2 grp 91:E0:F0:00:00:45 permanent vid 1   # S69
bridge mdb add dev "$BRIDGE" port L2-SW-1-p2 grp 91:E0:F0:00:00:47 permanent vid 1   # S71
bridge mdb add dev "$BRIDGE" port L2-SW-1-p5 grp 91:E0:F0:00:00:48 permanent vid 1   # S72
bridge mdb add dev "$BRIDGE" port L2-SW-1-p2 grp 91:E0:F0:00:00:49 permanent vid 1   # S73

# L2-SW-2
bridge vlan add dev L2-SW-2-p0 vid 1
bridge vlan add dev L2-SW-2-p1 vid 1
bridge vlan add dev L2-SW-2-p3 vid 1
bridge vlan add dev L2-SW-2-p4 vid 1
bridge vlan add dev L2-SW-2-p5 vid 1
bridge vlan add dev L2-SW-2-p7 vid 1
bridge mdb add dev "$BRIDGE" port L2-SW-2-p3 grp 91:E0:F0:00:00:38 permanent vid 1   # S56
bridge mdb add dev "$BRIDGE" port L2-SW-2-p7 grp 91:E0:F0:00:00:39 permanent vid 1   # S57
bridge mdb add dev "$BRIDGE" port L2-SW-2-p0 grp 91:E0:F0:00:00:3A permanent vid 1   # S58
bridge mdb add dev "$BRIDGE" port L2-SW-2-p7 grp 91:E0:F0:00:00:3B permanent vid 1   # S59
bridge mdb add dev "$BRIDGE" port L2-SW-2-p7 grp 91:E0:F0:00:00:3C permanent vid 1   # S60
bridge mdb add dev "$BRIDGE" port L2-SW-2-p7 grp 91:E0:F0:00:00:3D permanent vid 1   # S61
bridge mdb add dev "$BRIDGE" port L2-SW-2-p5 grp 91:E0:F0:00:00:3E permanent vid 1   # S62
bridge mdb add dev "$BRIDGE" port L2-SW-2-p7 grp 91:E0:F0:00:00:3F permanent vid 1   # S63
bridge mdb add dev "$BRIDGE" port L2-SW-2-p7 grp 91:E0:F0:00:00:41 permanent vid 1   # S65
bridge mdb add dev "$BRIDGE" port L2-SW-2-p7 grp 91:E0:F0:00:00:42 permanent vid 1   # S66
bridge mdb add dev "$BRIDGE" port L2-SW-2-p7 grp 91:E0:F0:00:00:43 permanent vid 1   # S67
bridge mdb add dev "$BRIDGE" port L2-SW-2-p5 grp 91:E0:F0:00:00:44 permanent vid 1   # S68
bridge mdb add dev "$BRIDGE" port L2-SW-2-p7 grp 91:E0:F0:00:00:45 permanent vid 1   # S69
bridge mdb add dev "$BRIDGE" port L2-SW-2-p7 grp 91:E0:F0:00:00:47 permanent vid 1   # S71
bridge mdb add dev "$BRIDGE" port L2-SW-2-p5 grp 91:E0:F0:00:00:48 permanent vid 1   # S72
bridge mdb add dev "$BRIDGE" port L2-SW-2-p7 grp 91:E0:F0:00:00:49 permanent vid 1   # S73

# L2-SW-3
bridge vlan add dev L2-SW-3-p0 vid 1
bridge vlan add dev L2-SW-3-p1 vid 1
bridge vlan add dev L2-SW-3-p3 vid 1
bridge vlan add dev L2-SW-3-p4 vid 1
bridge vlan add dev L2-SW-3-p5 vid 1
bridge vlan add dev L2-SW-3-p7 vid 1
bridge mdb add dev "$BRIDGE" port L2-SW-3-p3 grp 91:E0:F0:00:00:3E permanent vid 1   # S62
bridge mdb add dev "$BRIDGE" port L2-SW-3-p7 grp 91:E0:F0:00:00:3F permanent vid 1   # S63
bridge mdb add dev "$BRIDGE" port L2-SW-3-p0 grp 91:E0:F0:00:00:40 permanent vid 1   # S64
bridge mdb add dev "$BRIDGE" port L2-SW-3-p7 grp 91:E0:F0:00:00:41 permanent vid 1   # S65
bridge mdb add dev "$BRIDGE" port L2-SW-3-p7 grp 91:E0:F0:00:00:42 permanent vid 1   # S66
bridge mdb add dev "$BRIDGE" port L2-SW-3-p7 grp 91:E0:F0:00:00:43 permanent vid 1   # S67
bridge mdb add dev "$BRIDGE" port L2-SW-3-p5 grp 91:E0:F0:00:00:44 permanent vid 1   # S68
bridge mdb add dev "$BRIDGE" port L2-SW-3-p7 grp 91:E0:F0:00:00:45 permanent vid 1   # S69
bridge mdb add dev "$BRIDGE" port L2-SW-3-p7 grp 91:E0:F0:00:00:47 permanent vid 1   # S71
bridge mdb add dev "$BRIDGE" port L2-SW-3-p5 grp 91:E0:F0:00:00:48 permanent vid 1   # S72
bridge mdb add dev "$BRIDGE" port L2-SW-3-p7 grp 91:E0:F0:00:00:49 permanent vid 1   # S73

# L2-SW-4
bridge vlan add dev L2-SW-4-p0 vid 1
bridge vlan add dev L2-SW-4-p1 vid 1
bridge vlan add dev L2-SW-4-p3 vid 1
bridge vlan add dev L2-SW-4-p4 vid 1
bridge vlan add dev L2-SW-4-p7 vid 1
bridge mdb add dev "$BRIDGE" port L2-SW-4-p0 grp 91:E0:F0:00:00:44 permanent vid 1   # S68
bridge mdb add dev "$BRIDGE" port L2-SW-4-p7 grp 91:E0:F0:00:00:45 permanent vid 1   # S69
bridge mdb add dev "$BRIDGE" port L2-SW-4-p0 grp 91:E0:F0:00:00:46 permanent vid 1   # S70
bridge mdb add dev "$BRIDGE" port L2-SW-4-p7 grp 91:E0:F0:00:00:47 permanent vid 1   # S71
bridge mdb add dev "$BRIDGE" port L2-SW-4-p0 grp 91:E0:F0:00:00:48 permanent vid 1   # S72
bridge mdb add dev "$BRIDGE" port L2-SW-4-p7 grp 91:E0:F0:00:00:49 permanent vid 1   # S73

# L2-SW-5
bridge vlan add dev L2-SW-5-p0 vid 1
bridge vlan add dev L2-SW-5-p1 vid 1
bridge vlan add dev L2-SW-5-p3 vid 1
bridge vlan add dev L2-SW-5-p6 vid 1
bridge vlan add dev L2-SW-5-p7 vid 1
bridge mdb add dev "$BRIDGE" port L2-SW-5-p3 grp 91:E0:F0:00:00:4A permanent vid 1   # S74
bridge mdb add dev "$BRIDGE" port L2-SW-5-p0 grp 91:E0:F0:00:00:4B permanent vid 1   # S75
bridge mdb add dev "$BRIDGE" port L2-SW-5-p7 grp 91:E0:F0:00:00:4C permanent vid 1   # S76
bridge mdb add dev "$BRIDGE" port L2-SW-5-p0 grp 91:E0:F0:00:00:4D permanent vid 1   # S77
bridge mdb add dev "$BRIDGE" port L2-SW-5-p0 grp 91:E0:F0:00:00:4E permanent vid 1   # S78
bridge mdb add dev "$BRIDGE" port L2-SW-5-p0 grp 91:E0:F0:00:00:4F permanent vid 1   # S79

# L2-SW-6
bridge vlan add dev L2-SW-6-p0 vid 1
bridge vlan add dev L2-SW-6-p1 vid 1
bridge vlan add dev L2-SW-6-p3 vid 1
bridge vlan add dev L2-SW-6-p4 vid 1
bridge vlan add dev L2-SW-6-p6 vid 1
bridge vlan add dev L2-SW-6-p7 vid 1
bridge mdb add dev "$BRIDGE" port L2-SW-6-p4 grp 91:E0:F0:00:00:4A permanent vid 1   # S74
bridge mdb add dev "$BRIDGE" port L2-SW-6-p0 grp 91:E0:F0:00:00:4B permanent vid 1   # S75
bridge mdb add dev "$BRIDGE" port L2-SW-6-p0 grp 91:E0:F0:00:00:4D permanent vid 1   # S77
bridge mdb add dev "$BRIDGE" port L2-SW-6-p0 grp 91:E0:F0:00:00:4E permanent vid 1   # S78
bridge mdb add dev "$BRIDGE" port L2-SW-6-p0 grp 91:E0:F0:00:00:4F permanent vid 1   # S79
bridge mdb add dev "$BRIDGE" port L2-SW-6-p3 grp 91:E0:F0:00:00:50 permanent vid 1   # S80
bridge mdb add dev "$BRIDGE" port L2-SW-6-p0 grp 91:E0:F0:00:00:51 permanent vid 1   # S81
bridge mdb add dev "$BRIDGE" port L2-SW-6-p7 grp 91:E0:F0:00:00:52 permanent vid 1   # S82
bridge mdb add dev "$BRIDGE" port L2-SW-6-p0 grp 91:E0:F0:00:00:53 permanent vid 1   # S83
bridge mdb add dev "$BRIDGE" port L2-SW-6-p0 grp 91:E0:F0:00:00:54 permanent vid 1   # S84
bridge mdb add dev "$BRIDGE" port L2-SW-6-p0 grp 91:E0:F0:00:00:55 permanent vid 1   # S85

# L2-SW-7
bridge vlan add dev L2-SW-7-p0 vid 1
bridge vlan add dev L2-SW-7-p1 vid 1
bridge vlan add dev L2-SW-7-p2 vid 1
bridge vlan add dev L2-SW-7-p3 vid 1
bridge vlan add dev L2-SW-7-p4 vid 1
bridge mdb add dev "$BRIDGE" port L2-SW-7-p4 grp 91:E0:F0:00:00:4A permanent vid 1   # S74
bridge mdb add dev "$BRIDGE" port L2-SW-7-p0 grp 91:E0:F0:00:00:4B permanent vid 1   # S75
bridge mdb add dev "$BRIDGE" port L2-SW-7-p0 grp 91:E0:F0:00:00:4D permanent vid 1   # S77
bridge mdb add dev "$BRIDGE" port L2-SW-7-p0 grp 91:E0:F0:00:00:4E permanent vid 1   # S78
bridge mdb add dev "$BRIDGE" port L2-SW-7-p0 grp 91:E0:F0:00:00:4F permanent vid 1   # S79
bridge mdb add dev "$BRIDGE" port L2-SW-7-p4 grp 91:E0:F0:00:00:50 permanent vid 1   # S80
bridge mdb add dev "$BRIDGE" port L2-SW-7-p0 grp 91:E0:F0:00:00:51 permanent vid 1   # S81
bridge mdb add dev "$BRIDGE" port L2-SW-7-p0 grp 91:E0:F0:00:00:53 permanent vid 1   # S83
bridge mdb add dev "$BRIDGE" port L2-SW-7-p0 grp 91:E0:F0:00:00:54 permanent vid 1   # S84
bridge mdb add dev "$BRIDGE" port L2-SW-7-p0 grp 91:E0:F0:00:00:55 permanent vid 1   # S85
bridge mdb add dev "$BRIDGE" port L2-SW-7-p0 grp 91:E0:F0:00:00:56 permanent vid 1   # S86
bridge mdb add dev "$BRIDGE" port L2-SW-7-p0 grp 91:E0:F0:00:00:57 permanent vid 1   # S87
bridge mdb add dev "$BRIDGE" port L2-SW-7-p0 grp 91:E0:F0:00:00:58 permanent vid 1   # S88

# L2-SW-8
bridge vlan add dev L2-SW-8-p0 vid 1
bridge vlan add dev L2-SW-8-p1 vid 1
bridge vlan add dev L2-SW-8-p2 vid 1
bridge vlan add dev L2-SW-8-p3 vid 1
bridge vlan add dev L2-SW-8-p4 vid 1
bridge mdb add dev "$BRIDGE" port L2-SW-8-p4 grp 91:E0:F0:00:00:4A permanent vid 1   # S74
bridge mdb add dev "$BRIDGE" port L2-SW-8-p0 grp 91:E0:F0:00:00:4B permanent vid 1   # S75
bridge mdb add dev "$BRIDGE" port L2-SW-8-p0 grp 91:E0:F0:00:00:4D permanent vid 1   # S77
bridge mdb add dev "$BRIDGE" port L2-SW-8-p0 grp 91:E0:F0:00:00:4E permanent vid 1   # S78
bridge mdb add dev "$BRIDGE" port L2-SW-8-p0 grp 91:E0:F0:00:00:4F permanent vid 1   # S79
bridge mdb add dev "$BRIDGE" port L2-SW-8-p4 grp 91:E0:F0:00:00:50 permanent vid 1   # S80
bridge mdb add dev "$BRIDGE" port L2-SW-8-p0 grp 91:E0:F0:00:00:51 permanent vid 1   # S81
bridge mdb add dev "$BRIDGE" port L2-SW-8-p0 grp 91:E0:F0:00:00:53 permanent vid 1   # S83
bridge mdb add dev "$BRIDGE" port L2-SW-8-p0 grp 91:E0:F0:00:00:54 permanent vid 1   # S84
bridge mdb add dev "$BRIDGE" port L2-SW-8-p0 grp 91:E0:F0:00:00:55 permanent vid 1   # S85
bridge mdb add dev "$BRIDGE" port L2-SW-8-p0 grp 91:E0:F0:00:00:56 permanent vid 1   # S86
bridge mdb add dev "$BRIDGE" port L2-SW-8-p0 grp 91:E0:F0:00:00:57 permanent vid 1   # S87
bridge mdb add dev "$BRIDGE" port L2-SW-8-p0 grp 91:E0:F0:00:00:58 permanent vid 1   # S88
bridge mdb add dev "$BRIDGE" port L2-SW-8-p3 grp 91:E0:F0:00:00:59 permanent vid 1   # S89
bridge mdb add dev "$BRIDGE" port L2-SW-8-p1 grp 91:E0:F0:00:00:5A permanent vid 1   # S90
bridge mdb add dev "$BRIDGE" port L2-SW-8-p0 grp 91:E0:F0:00:00:5B permanent vid 1   # S91
bridge mdb add dev "$BRIDGE" port L2-SW-8-p0 grp 91:E0:F0:00:00:5C permanent vid 1   # S92
bridge mdb add dev "$BRIDGE" port L2-SW-8-p0 grp 91:E0:F0:00:00:5D permanent vid 1   # S93

# L3-SW-0
bridge vlan add dev L3-SW-0-p1 vid 1
bridge vlan add dev L3-SW-0-p3 vid 1
bridge vlan add dev L3-SW-0-p4 vid 1
bridge vlan add dev L3-SW-0-p5 vid 1
bridge vlan add dev L3-SW-0-p6 vid 1
bridge vlan add dev L3-SW-0-p9 vid 1
bridge vlan add dev L3-SW-0-p11 vid 1
bridge mdb add dev "$BRIDGE" port L3-SW-0-p3 grp 91:E0:F0:00:00:62 permanent vid 1   # S98
bridge mdb add dev "$BRIDGE" port L3-SW-0-p3 grp 91:E0:F0:00:00:63 permanent vid 1   # S99
bridge mdb add dev "$BRIDGE" port L3-SW-0-p1 grp 91:E0:F0:00:00:64 permanent vid 1   # S100
bridge mdb add dev "$BRIDGE" port L3-SW-0-p1 grp 91:E0:F0:00:00:65 permanent vid 1   # S101
bridge mdb add dev "$BRIDGE" port L3-SW-0-p1 grp 91:E0:F0:00:00:66 permanent vid 1   # S102
bridge mdb add dev "$BRIDGE" port L3-SW-0-p3 grp 91:E0:F0:00:00:67 permanent vid 1   # S103
bridge mdb add dev "$BRIDGE" port L3-SW-0-p1 grp 91:E0:F0:00:00:68 permanent vid 1   # S104
bridge mdb add dev "$BRIDGE" port L3-SW-0-p1 grp 91:E0:F0:00:00:69 permanent vid 1   # S105
bridge mdb add dev "$BRIDGE" port L3-SW-0-p1 grp 91:E0:F0:00:00:6A permanent vid 1   # S106
bridge mdb add dev "$BRIDGE" port L3-SW-0-p3 grp 91:E0:F0:00:00:6B permanent vid 1   # S107
bridge mdb add dev "$BRIDGE" port L3-SW-0-p1 grp 91:E0:F0:00:00:6C permanent vid 1   # S108
bridge mdb add dev "$BRIDGE" port L3-SW-0-p1 grp 91:E0:F0:00:00:6D permanent vid 1   # S109
bridge mdb add dev "$BRIDGE" port L3-SW-0-p1 grp 91:E0:F0:00:00:6E permanent vid 1   # S110
bridge mdb add dev "$BRIDGE" port L3-SW-0-p3 grp 91:E0:F0:00:00:6F permanent vid 1   # S111
bridge mdb add dev "$BRIDGE" port L3-SW-0-p1 grp 91:E0:F0:00:00:70 permanent vid 1   # S112
bridge mdb add dev "$BRIDGE" port L3-SW-0-p9 grp 91:E0:F0:00:00:72 permanent vid 1   # S114
bridge mdb add dev "$BRIDGE" port L3-SW-0-p3 grp 91:E0:F0:00:00:73 permanent vid 1   # S115
bridge mdb add dev "$BRIDGE" port L3-SW-0-p1 grp 91:E0:F0:00:00:74 permanent vid 1   # S116
bridge mdb add dev "$BRIDGE" port L3-SW-0-p11 grp 91:E0:F0:00:00:75 permanent vid 1   # S117
bridge mdb add dev "$BRIDGE" port L3-SW-0-p1 grp 91:E0:F0:00:00:76 permanent vid 1   # S118
bridge mdb add dev "$BRIDGE" port L3-SW-0-p1 grp 91:E0:F0:00:00:77 permanent vid 1   # S119
bridge mdb add dev "$BRIDGE" port L3-SW-0-p1 grp 91:E0:F0:00:00:78 permanent vid 1   # S120
bridge mdb add dev "$BRIDGE" port L3-SW-0-p1 grp 91:E0:F0:00:00:79 permanent vid 1   # S121
bridge mdb add dev "$BRIDGE" port L3-SW-0-p6 grp 91:E0:F0:00:00:7A permanent vid 1   # S122
bridge mdb add dev "$BRIDGE" port L3-SW-0-p1 grp 91:E0:F0:00:00:7B permanent vid 1   # S123
bridge mdb add dev "$BRIDGE" port L3-SW-0-p11 grp 91:E0:F0:00:00:7C permanent vid 1   # S124
bridge mdb add dev "$BRIDGE" port L3-SW-0-p11 grp 91:E0:F0:00:00:7D permanent vid 1   # S125
bridge mdb add dev "$BRIDGE" port L3-SW-0-p1 grp 91:E0:F0:00:00:7E permanent vid 1   # S126
bridge mdb add dev "$BRIDGE" port L3-SW-0-p1 grp 91:E0:F0:00:00:7F permanent vid 1   # S127
bridge mdb add dev "$BRIDGE" port L3-SW-0-p1 grp 91:E0:F0:00:00:80 permanent vid 1   # S128
bridge mdb add dev "$BRIDGE" port L3-SW-0-p1 grp 91:E0:F0:00:00:81 permanent vid 1   # S129
bridge mdb add dev "$BRIDGE" port L3-SW-0-p11 grp 91:E0:F0:00:00:82 permanent vid 1   # S130
bridge mdb add dev "$BRIDGE" port L3-SW-0-p1 grp 91:E0:F0:00:00:83 permanent vid 1   # S131
bridge mdb add dev "$BRIDGE" port L3-SW-0-p1 grp 91:E0:F0:00:00:84 permanent vid 1   # S132
bridge mdb add dev "$BRIDGE" port L3-SW-0-p4 grp 91:E0:F0:00:00:85 permanent vid 1   # S133
bridge mdb add dev "$BRIDGE" port L3-SW-0-p1 grp 91:E0:F0:00:00:86 permanent vid 1   # S134
bridge mdb add dev "$BRIDGE" port L3-SW-0-p6 grp 91:E0:F0:00:00:87 permanent vid 1   # S135
bridge mdb add dev "$BRIDGE" port L3-SW-0-p1 grp 91:E0:F0:00:00:88 permanent vid 1   # S136
bridge mdb add dev "$BRIDGE" port L3-SW-0-p5 grp 91:E0:F0:00:01:69 permanent vid 1   # S361
bridge mdb add dev "$BRIDGE" port L3-SW-0-p1 grp 91:E0:F0:00:01:6A permanent vid 1   # S362
bridge mdb add dev "$BRIDGE" port L3-SW-0-p5 grp 91:E0:F0:00:01:6B permanent vid 1   # S363
bridge mdb add dev "$BRIDGE" port L3-SW-0-p5 grp 91:E0:F0:00:01:6C permanent vid 1   # S364
bridge mdb add dev "$BRIDGE" port L3-SW-0-p1 grp 91:E0:F0:00:01:70 permanent vid 1   # S368

# L3-SW-1
bridge vlan add dev L3-SW-1-p0 vid 1
bridge vlan add dev L3-SW-1-p1 vid 1
bridge vlan add dev L3-SW-1-p3 vid 1
bridge vlan add dev L3-SW-1-p6 vid 1
bridge vlan add dev L3-SW-1-p7 vid 1
bridge mdb add dev "$BRIDGE" port L3-SW-1-p1 grp 91:E0:F0:00:00:62 permanent vid 1   # S98
bridge mdb add dev "$BRIDGE" port L3-SW-1-p3 grp 91:E0:F0:00:00:63 permanent vid 1   # S99
bridge mdb add dev "$BRIDGE" port L3-SW-1-p6 grp 91:E0:F0:00:00:64 permanent vid 1   # S100
bridge mdb add dev "$BRIDGE" port L3-SW-1-p6 grp 91:E0:F0:00:00:65 permanent vid 1   # S101
bridge mdb add dev "$BRIDGE" port L3-SW-1-p6 grp 91:E0:F0:00:00:66 permanent vid 1   # S102
bridge mdb add dev "$BRIDGE" port L3-SW-1-p7 grp 91:E0:F0:00:00:67 permanent vid 1   # S103
bridge mdb add dev "$BRIDGE" port L3-SW-1-p6 grp 91:E0:F0:00:00:68 permanent vid 1   # S104
bridge mdb add dev "$BRIDGE" port L3-SW-1-p6 grp 91:E0:F0:00:00:69 permanent vid 1   # S105
bridge mdb add dev "$BRIDGE" port L3-SW-1-p6 grp 91:E0:F0:00:00:6A permanent vid 1   # S106
bridge mdb add dev "$BRIDGE" port L3-SW-1-p7 grp 91:E0:F0:00:00:6B permanent vid 1   # S107
bridge mdb add dev "$BRIDGE" port L3-SW-1-p6 grp 91:E0:F0:00:00:6C permanent vid 1   # S108
bridge mdb add dev "$BRIDGE" port L3-SW-1-p6 grp 91:E0:F0:00:00:6D permanent vid 1   # S109
bridge mdb add dev "$BRIDGE" port L3-SW-1-p6 grp 91:E0:F0:00:00:6E permanent vid 1   # S110
bridge mdb add dev "$BRIDGE" port L3-SW-1-p7 grp 91:E0:F0:00:00:6F permanent vid 1   # S111
bridge mdb add dev "$BRIDGE" port L3-SW-1-p6 grp 91:E0:F0:00:00:70 permanent vid 1   # S112
bridge mdb add dev "$BRIDGE" port L3-SW-1-p6 grp 91:E0:F0:00:00:72 permanent vid 1   # S114
bridge mdb add dev "$BRIDGE" port L3-SW-1-p7 grp 91:E0:F0:00:00:73 permanent vid 1   # S115
bridge mdb add dev "$BRIDGE" port L3-SW-1-p6 grp 91:E0:F0:00:00:74 permanent vid 1   # S116

# L3-SW-2
bridge vlan add dev L3-SW-2-p0 vid 1
bridge vlan add dev L3-SW-2-p1 vid 1
bridge vlan add dev L3-SW-2-p3 vid 1
bridge vlan add dev L3-SW-2-p5 vid 1
bridge vlan add dev L3-SW-2-p7 vid 1
bridge mdb add dev "$BRIDGE" port L3-SW-2-p1 grp 91:E0:F0:00:00:67 permanent vid 1   # S103
bridge mdb add dev "$BRIDGE" port L3-SW-2-p5 grp 91:E0:F0:00:00:68 permanent vid 1   # S104
bridge mdb add dev "$BRIDGE" port L3-SW-2-p5 grp 91:E0:F0:00:00:69 permanent vid 1   # S105
bridge mdb add dev "$BRIDGE" port L3-SW-2-p5 grp 91:E0:F0:00:00:6A permanent vid 1   # S106
bridge mdb add dev "$BRIDGE" port L3-SW-2-p7 grp 91:E0:F0:00:00:6B permanent vid 1   # S107
bridge mdb add dev "$BRIDGE" port L3-SW-2-p5 grp 91:E0:F0:00:00:6C permanent vid 1   # S108
bridge mdb add dev "$BRIDGE" port L3-SW-2-p5 grp 91:E0:F0:00:00:6D permanent vid 1   # S109
bridge mdb add dev "$BRIDGE" port L3-SW-2-p5 grp 91:E0:F0:00:00:6E permanent vid 1   # S110
bridge mdb add dev "$BRIDGE" port L3-SW-2-p7 grp 91:E0:F0:00:00:6F permanent vid 1   # S111
bridge mdb add dev "$BRIDGE" port L3-SW-2-p5 grp 91:E0:F0:00:00:70 permanent vid 1   # S112
bridge mdb add dev "$BRIDGE" port L3-SW-2-p5 grp 91:E0:F0:00:00:72 permanent vid 1   # S114
bridge mdb add dev "$BRIDGE" port L3-SW-2-p7 grp 91:E0:F0:00:00:73 permanent vid 1   # S115
bridge mdb add dev "$BRIDGE" port L3-SW-2-p5 grp 91:E0:F0:00:00:74 permanent vid 1   # S116

# L3-SW-3
bridge vlan add dev L3-SW-3-p0 vid 1
bridge vlan add dev L3-SW-3-p1 vid 1
bridge vlan add dev L3-SW-3-p3 vid 1
bridge vlan add dev L3-SW-3-p5 vid 1
bridge vlan add dev L3-SW-3-p7 vid 1
bridge mdb add dev "$BRIDGE" port L3-SW-3-p1 grp 91:E0:F0:00:00:6B permanent vid 1   # S107
bridge mdb add dev "$BRIDGE" port L3-SW-3-p5 grp 91:E0:F0:00:00:6C permanent vid 1   # S108
bridge mdb add dev "$BRIDGE" port L3-SW-3-p5 grp 91:E0:F0:00:00:6D permanent vid 1   # S109
bridge mdb add dev "$BRIDGE" port L3-SW-3-p5 grp 91:E0:F0:00:00:6E permanent vid 1   # S110
bridge mdb add dev "$BRIDGE" port L3-SW-3-p7 grp 91:E0:F0:00:00:6F permanent vid 1   # S111
bridge mdb add dev "$BRIDGE" port L3-SW-3-p5 grp 91:E0:F0:00:00:70 permanent vid 1   # S112
bridge mdb add dev "$BRIDGE" port L3-SW-3-p5 grp 91:E0:F0:00:00:72 permanent vid 1   # S114
bridge mdb add dev "$BRIDGE" port L3-SW-3-p7 grp 91:E0:F0:00:00:73 permanent vid 1   # S115
bridge mdb add dev "$BRIDGE" port L3-SW-3-p5 grp 91:E0:F0:00:00:74 permanent vid 1   # S116

# L3-SW-4
bridge vlan add dev L3-SW-4-p0 vid 1
bridge vlan add dev L3-SW-4-p1 vid 1
bridge vlan add dev L3-SW-4-p3 vid 1
bridge vlan add dev L3-SW-4-p4 vid 1
bridge vlan add dev L3-SW-4-p5 vid 1
bridge mdb add dev "$BRIDGE" port L3-SW-4-p4 grp 91:E0:F0:00:00:6F permanent vid 1   # S111
bridge mdb add dev "$BRIDGE" port L3-SW-4-p5 grp 91:E0:F0:00:00:70 permanent vid 1   # S112
bridge mdb add dev "$BRIDGE" port L3-SW-4-p4 grp 91:E0:F0:00:00:71 permanent vid 1   # S113
bridge mdb add dev "$BRIDGE" port L3-SW-4-p5 grp 91:E0:F0:00:00:72 permanent vid 1   # S114
bridge mdb add dev "$BRIDGE" port L3-SW-4-p4 grp 91:E0:F0:00:00:73 permanent vid 1   # S115
bridge mdb add dev "$BRIDGE" port L3-SW-4-p5 grp 91:E0:F0:00:00:74 permanent vid 1   # S116

# L3-SW-5
bridge vlan add dev L3-SW-5-p1 vid 1
bridge vlan add dev L3-SW-5-p2 vid 1
bridge vlan add dev L3-SW-5-p3 vid 1
bridge vlan add dev L3-SW-5-p4 vid 1
bridge mdb add dev "$BRIDGE" port L3-SW-5-p1 grp 91:E0:F0:00:00:75 permanent vid 1   # S117
bridge mdb add dev "$BRIDGE" port L3-SW-5-p4 grp 91:E0:F0:00:00:76 permanent vid 1   # S118
bridge mdb add dev "$BRIDGE" port L3-SW-5-p4 grp 91:E0:F0:00:00:77 permanent vid 1   # S119
bridge mdb add dev "$BRIDGE" port L3-SW-5-p4 grp 91:E0:F0:00:00:78 permanent vid 1   # S120

# L3-SW-6
bridge vlan add dev L3-SW-6-p0 vid 1
bridge vlan add dev L3-SW-6-p1 vid 1
bridge vlan add dev L3-SW-6-p2 vid 1
bridge vlan add dev L3-SW-6-p3 vid 1
bridge vlan add dev L3-SW-6-p4 vid 1
bridge mdb add dev "$BRIDGE" port L3-SW-6-p0 grp 91:E0:F0:00:00:75 permanent vid 1   # S117
bridge mdb add dev "$BRIDGE" port L3-SW-6-p4 grp 91:E0:F0:00:00:76 permanent vid 1   # S118
bridge mdb add dev "$BRIDGE" port L3-SW-6-p4 grp 91:E0:F0:00:00:77 permanent vid 1   # S119
bridge mdb add dev "$BRIDGE" port L3-SW-6-p4 grp 91:E0:F0:00:00:78 permanent vid 1   # S120
bridge mdb add dev "$BRIDGE" port L3-SW-6-p4 grp 91:E0:F0:00:00:79 permanent vid 1   # S121
bridge mdb add dev "$BRIDGE" port L3-SW-6-p4 grp 91:E0:F0:00:00:7A permanent vid 1   # S122
bridge mdb add dev "$BRIDGE" port L3-SW-6-p4 grp 91:E0:F0:00:00:7B permanent vid 1   # S123

# L3-SW-7
bridge vlan add dev L3-SW-7-p0 vid 1
bridge vlan add dev L3-SW-7-p1 vid 1
bridge vlan add dev L3-SW-7-p2 vid 1
bridge vlan add dev L3-SW-7-p3 vid 1
bridge vlan add dev L3-SW-7-p4 vid 1
bridge mdb add dev "$BRIDGE" port L3-SW-7-p0 grp 91:E0:F0:00:00:75 permanent vid 1   # S117
bridge mdb add dev "$BRIDGE" port L3-SW-7-p4 grp 91:E0:F0:00:00:76 permanent vid 1   # S118
bridge mdb add dev "$BRIDGE" port L3-SW-7-p4 grp 91:E0:F0:00:00:77 permanent vid 1   # S119
bridge mdb add dev "$BRIDGE" port L3-SW-7-p4 grp 91:E0:F0:00:00:78 permanent vid 1   # S120
bridge mdb add dev "$BRIDGE" port L3-SW-7-p4 grp 91:E0:F0:00:00:79 permanent vid 1   # S121
bridge mdb add dev "$BRIDGE" port L3-SW-7-p4 grp 91:E0:F0:00:00:7A permanent vid 1   # S122
bridge mdb add dev "$BRIDGE" port L3-SW-7-p4 grp 91:E0:F0:00:00:7B permanent vid 1   # S123
bridge mdb add dev "$BRIDGE" port L3-SW-7-p1 grp 91:E0:F0:00:00:7C permanent vid 1   # S124
bridge mdb add dev "$BRIDGE" port L3-SW-7-p3 grp 91:E0:F0:00:00:7D permanent vid 1   # S125
bridge mdb add dev "$BRIDGE" port L3-SW-7-p4 grp 91:E0:F0:00:00:7E permanent vid 1   # S126
bridge mdb add dev "$BRIDGE" port L3-SW-7-p4 grp 91:E0:F0:00:00:7F permanent vid 1   # S127
bridge mdb add dev "$BRIDGE" port L3-SW-7-p4 grp 91:E0:F0:00:00:80 permanent vid 1   # S128

# L3-SW-8
bridge vlan add dev L3-SW-8-p0 vid 1
bridge vlan add dev L3-SW-8-p1 vid 1
bridge vlan add dev L3-SW-8-p2 vid 1
bridge vlan add dev L3-SW-8-p3 vid 1
bridge vlan add dev L3-SW-8-p4 vid 1
bridge mdb add dev "$BRIDGE" port L3-SW-8-p0 grp 91:E0:F0:00:00:75 permanent vid 1   # S117
bridge mdb add dev "$BRIDGE" port L3-SW-8-p4 grp 91:E0:F0:00:00:76 permanent vid 1   # S118
bridge mdb add dev "$BRIDGE" port L3-SW-8-p4 grp 91:E0:F0:00:00:77 permanent vid 1   # S119
bridge mdb add dev "$BRIDGE" port L3-SW-8-p4 grp 91:E0:F0:00:00:78 permanent vid 1   # S120
bridge mdb add dev "$BRIDGE" port L3-SW-8-p4 grp 91:E0:F0:00:00:79 permanent vid 1   # S121
bridge mdb add dev "$BRIDGE" port L3-SW-8-p4 grp 91:E0:F0:00:00:7A permanent vid 1   # S122
bridge mdb add dev "$BRIDGE" port L3-SW-8-p4 grp 91:E0:F0:00:00:7B permanent vid 1   # S123
bridge mdb add dev "$BRIDGE" port L3-SW-8-p0 grp 91:E0:F0:00:00:7C permanent vid 1   # S124
bridge mdb add dev "$BRIDGE" port L3-SW-8-p0 grp 91:E0:F0:00:00:7D permanent vid 1   # S125
bridge mdb add dev "$BRIDGE" port L3-SW-8-p4 grp 91:E0:F0:00:00:7E permanent vid 1   # S126
bridge mdb add dev "$BRIDGE" port L3-SW-8-p4 grp 91:E0:F0:00:00:7F permanent vid 1   # S127
bridge mdb add dev "$BRIDGE" port L3-SW-8-p4 grp 91:E0:F0:00:00:80 permanent vid 1   # S128
bridge mdb add dev "$BRIDGE" port L3-SW-8-p4 grp 91:E0:F0:00:00:81 permanent vid 1   # S129
bridge mdb add dev "$BRIDGE" port L3-SW-8-p1 grp 91:E0:F0:00:00:82 permanent vid 1   # S130
bridge mdb add dev "$BRIDGE" port L3-SW-8-p4 grp 91:E0:F0:00:00:83 permanent vid 1   # S131
bridge mdb add dev "$BRIDGE" port L3-SW-8-p4 grp 91:E0:F0:00:00:84 permanent vid 1   # S132

# L4-SW-0
bridge vlan add dev L4-SW-0-p0 vid 1
bridge vlan add dev L4-SW-0-p1 vid 1
bridge vlan add dev L4-SW-0-p3 vid 1
bridge vlan add dev L4-SW-0-p4 vid 1
bridge vlan add dev L4-SW-0-p6 vid 1
bridge vlan add dev L4-SW-0-p9 vid 1
bridge vlan add dev L4-SW-0-p11 vid 1
bridge mdb add dev "$BRIDGE" port L4-SW-0-p0 grp 91:E0:F0:00:00:89 permanent vid 1   # S137
bridge mdb add dev "$BRIDGE" port L4-SW-0-p1 grp 91:E0:F0:00:00:8A permanent vid 1   # S138
bridge mdb add dev "$BRIDGE" port L4-SW-0-p0 grp 91:E0:F0:00:00:8B permanent vid 1   # S139
bridge mdb add dev "$BRIDGE" port L4-SW-0-p0 grp 91:E0:F0:00:00:8C permanent vid 1   # S140
bridge mdb add dev "$BRIDGE" port L4-SW-0-p1 grp 91:E0:F0:00:00:8F permanent vid 1   # S143
bridge mdb add dev "$BRIDGE" port L4-SW-0-p0 grp 91:E0:F0:00:00:90 permanent vid 1   # S144
bridge mdb add dev "$BRIDGE" port L4-SW-0-p0 grp 91:E0:F0:00:00:91 permanent vid 1   # S145
bridge mdb add dev "$BRIDGE" port L4-SW-0-p1 grp 91:E0:F0:00:00:94 permanent vid 1   # S148
bridge mdb add dev "$BRIDGE" port L4-SW-0-p0 grp 91:E0:F0:00:00:95 permanent vid 1   # S149
bridge mdb add dev "$BRIDGE" port L4-SW-0-p0 grp 91:E0:F0:00:00:96 permanent vid 1   # S150
bridge mdb add dev "$BRIDGE" port L4-SW-0-p1 grp 91:E0:F0:00:00:97 permanent vid 1   # S151
bridge mdb add dev "$BRIDGE" port L4-SW-0-p0 grp 91:E0:F0:00:00:98 permanent vid 1   # S152
bridge mdb add dev "$BRIDGE" port L4-SW-0-p11 grp 91:E0:F0:00:00:9A permanent vid 1   # S154
bridge mdb add dev "$BRIDGE" port L4-SW-0-p1 grp 91:E0:F0:00:00:9B permanent vid 1   # S155
bridge mdb add dev "$BRIDGE" port L4-SW-0-p0 grp 91:E0:F0:00:00:9C permanent vid 1   # S156
bridge mdb add dev "$BRIDGE" port L4-SW-0-p9 grp 91:E0:F0:00:00:9F permanent vid 1   # S159
bridge mdb add dev "$BRIDGE" port L4-SW-0-p0 grp 91:E0:F0:00:00:A0 permanent vid 1   # S160
bridge mdb add dev "$BRIDGE" port L4-SW-0-p0 grp 91:E0:F0:00:00:A1 permanent vid 1   # S161
bridge mdb add dev "$BRIDGE" port L4-SW-0-p9 grp 91:E0:F0:00:00:A2 permanent vid 1   # S162
bridge mdb add dev "$BRIDGE" port L4-SW-0-p9 grp 91:E0:F0:00:00:A3 permanent vid 1   # S163
bridge mdb add dev "$BRIDGE" port L4-SW-0-p0 grp 91:E0:F0:00:00:A4 permanent vid 1   # S164
bridge mdb add dev "$BRIDGE" port L4-SW-0-p0 grp 91:E0:F0:00:00:A5 permanent vid 1   # S165
bridge mdb add dev "$BRIDGE" port L4-SW-0-p6 grp 91:E0:F0:00:00:A6 permanent vid 1   # S166
bridge mdb add dev "$BRIDGE" port L4-SW-0-p0 grp 91:E0:F0:00:00:A7 permanent vid 1   # S167
bridge mdb add dev "$BRIDGE" port L4-SW-0-p0 grp 91:E0:F0:00:00:A8 permanent vid 1   # S168
bridge mdb add dev "$BRIDGE" port L4-SW-0-p6 grp 91:E0:F0:00:00:A9 permanent vid 1   # S169
bridge mdb add dev "$BRIDGE" port L4-SW-0-p0 grp 91:E0:F0:00:00:AA permanent vid 1   # S170
bridge mdb add dev "$BRIDGE" port L4-SW-0-p9 grp 91:E0:F0:00:00:AB permanent vid 1   # S171
bridge mdb add dev "$BRIDGE" port L4-SW-0-p9 grp 91:E0:F0:00:00:AC permanent vid 1   # S172
bridge mdb add dev "$BRIDGE" port L4-SW-0-p0 grp 91:E0:F0:00:00:AD permanent vid 1   # S173
bridge mdb add dev "$BRIDGE" port L4-SW-0-p0 grp 91:E0:F0:00:00:AE permanent vid 1   # S174
bridge mdb add dev "$BRIDGE" port L4-SW-0-p0 grp 91:E0:F0:00:00:AF permanent vid 1   # S175
bridge mdb add dev "$BRIDGE" port L4-SW-0-p4 grp 91:E0:F0:00:00:B0 permanent vid 1   # S176
bridge mdb add dev "$BRIDGE" port L4-SW-0-p0 grp 91:E0:F0:00:00:B1 permanent vid 1   # S177
bridge mdb add dev "$BRIDGE" port L4-SW-0-p6 grp 91:E0:F0:00:00:B2 permanent vid 1   # S178
bridge mdb add dev "$BRIDGE" port L4-SW-0-p0 grp 91:E0:F0:00:00:B3 permanent vid 1   # S179
bridge mdb add dev "$BRIDGE" port L4-SW-0-p0 grp 91:E0:F0:00:01:6C permanent vid 1   # S364
bridge mdb add dev "$BRIDGE" port L4-SW-0-p3 grp 91:E0:F0:00:01:6D permanent vid 1   # S365
bridge mdb add dev "$BRIDGE" port L4-SW-0-p0 grp 91:E0:F0:00:01:6E permanent vid 1   # S366
bridge mdb add dev "$BRIDGE" port L4-SW-0-p3 grp 91:E0:F0:00:01:6F permanent vid 1   # S367
bridge mdb add dev "$BRIDGE" port L4-SW-0-p3 grp 91:E0:F0:00:01:70 permanent vid 1   # S368

# L4-SW-1
bridge vlan add dev L4-SW-1-p0 vid 1
bridge vlan add dev L4-SW-1-p1 vid 1
bridge vlan add dev L4-SW-1-p2 vid 1
bridge vlan add dev L4-SW-1-p3 vid 1
bridge vlan add dev L4-SW-1-p5 vid 1
bridge mdb add dev "$BRIDGE" port L4-SW-1-p2 grp 91:E0:F0:00:00:89 permanent vid 1   # S137
bridge mdb add dev "$BRIDGE" port L4-SW-1-p3 grp 91:E0:F0:00:00:8A permanent vid 1   # S138
bridge mdb add dev "$BRIDGE" port L4-SW-1-p2 grp 91:E0:F0:00:00:8B permanent vid 1   # S139
bridge mdb add dev "$BRIDGE" port L4-SW-1-p2 grp 91:E0:F0:00:00:8C permanent vid 1   # S140
bridge mdb add dev "$BRIDGE" port L4-SW-1-p5 grp 91:E0:F0:00:00:8F permanent vid 1   # S143
bridge mdb add dev "$BRIDGE" port L4-SW-1-p2 grp 91:E0:F0:00:00:90 permanent vid 1   # S144
bridge mdb add dev "$BRIDGE" port L4-SW-1-p2 grp 91:E0:F0:00:00:91 permanent vid 1   # S145
bridge mdb add dev "$BRIDGE" port L4-SW-1-p5 grp 91:E0:F0:00:00:94 permanent vid 1   # S148
bridge mdb add dev "$BRIDGE" port L4-SW-1-p2 grp 91:E0:F0:00:00:95 permanent vid 1   # S149
bridge mdb add dev "$BRIDGE" port L4-SW-1-p2 grp 91:E0:F0:00:00:96 permanent vid 1   # S150
bridge mdb add dev "$BRIDGE" port L4-SW-1-p5 grp 91:E0:F0:00:00:97 permanent vid 1   # S151
bridge mdb add dev "$BRIDGE" port L4-SW-1-p2 grp 91:E0:F0:00:00:98 permanent vid 1   # S152
bridge mdb add dev "$BRIDGE" port L4-SW-1-p2 grp 91:E0:F0:00:00:9A permanent vid 1   # S154
bridge mdb add dev "$BRIDGE" port L4-SW-1-p5 grp 91:E0:F0:00:00:9B permanent vid 1   # S155
bridge mdb add dev "$BRIDGE" port L4-SW-1-p2 grp 91:E0:F0:00:00:9C permanent vid 1   # S156

# L4-SW-2
bridge vlan add dev L4-SW-2-p0 vid 1
bridge vlan add dev L4-SW-2-p1 vid 1
bridge vlan add dev L4-SW-2-p4 vid 1
bridge vlan add dev L4-SW-2-p5 vid 1
bridge vlan add dev L4-SW-2-p7 vid 1
bridge mdb add dev "$BRIDGE" port L4-SW-2-p4 grp 91:E0:F0:00:00:8D permanent vid 1   # S141
bridge mdb add dev "$BRIDGE" port L4-SW-2-p0 grp 91:E0:F0:00:00:8E permanent vid 1   # S142
bridge mdb add dev "$BRIDGE" port L4-SW-2-p0 grp 91:E0:F0:00:00:8F permanent vid 1   # S143
bridge mdb add dev "$BRIDGE" port L4-SW-2-p7 grp 91:E0:F0:00:00:90 permanent vid 1   # S144
bridge mdb add dev "$BRIDGE" port L4-SW-2-p7 grp 91:E0:F0:00:00:91 permanent vid 1   # S145
bridge mdb add dev "$BRIDGE" port L4-SW-2-p5 grp 91:E0:F0:00:00:94 permanent vid 1   # S148
bridge mdb add dev "$BRIDGE" port L4-SW-2-p7 grp 91:E0:F0:00:00:95 permanent vid 1   # S149
bridge mdb add dev "$BRIDGE" port L4-SW-2-p7 grp 91:E0:F0:00:00:96 permanent vid 1   # S150
bridge mdb add dev "$BRIDGE" port L4-SW-2-p5 grp 91:E0:F0:00:00:97 permanent vid 1   # S151
bridge mdb add dev "$BRIDGE" port L4-SW-2-p7 grp 91:E0:F0:00:00:98 permanent vid 1   # S152
bridge mdb add dev "$BRIDGE" port L4-SW-2-p7 grp 91:E0:F0:00:00:9A permanent vid 1   # S154
bridge mdb add dev "$BRIDGE" port L4-SW-2-p5 grp 91:E0:F0:00:00:9B permanent vid 1   # S155
bridge mdb add dev "$BRIDGE" port L4-SW-2-p7 grp 91:E0:F0:00:00:9C permanent vid 1   # S156

# L4-SW-3
bridge vlan add dev L4-SW-3-p0 vid 1
bridge vlan add dev L4-SW-3-p1 vid 1
bridge vlan add dev L4-SW-3-p4 vid 1
bridge vlan add dev L4-SW-3-p5 vid 1
bridge vlan add dev L4-SW-3-p7 vid 1
bridge mdb add dev "$BRIDGE" port L4-SW-3-p4 grp 91:E0:F0:00:00:92 permanent vid 1   # S146
bridge mdb add dev "$BRIDGE" port L4-SW-3-p0 grp 91:E0:F0:00:00:93 permanent vid 1   # S147
bridge mdb add dev "$BRIDGE" port L4-SW-3-p0 grp 91:E0:F0:00:00:94 permanent vid 1   # S148
bridge mdb add dev "$BRIDGE" port L4-SW-3-p7 grp 91:E0:F0:00:00:95 permanent vid 1   # S149
bridge mdb add dev "$BRIDGE" port L4-SW-3-p7 grp 91:E0:F0:00:00:96 permanent vid 1   # S150
bridge mdb add dev "$BRIDGE" port L4-SW-3-p5 grp 91:E0:F0:00:00:97 permanent vid 1   # S151
bridge mdb add dev "$BRIDGE" port L4-SW-3-p7 grp 91:E0:F0:00:00:98 permanent vid 1   # S152
bridge mdb add dev "$BRIDGE" port L4-SW-3-p7 grp 91:E0:F0:00:00:9A permanent vid 1   # S154
bridge mdb add dev "$BRIDGE" port L4-SW-3-p5 grp 91:E0:F0:00:00:9B permanent vid 1   # S155
bridge mdb add dev "$BRIDGE" port L4-SW-3-p7 grp 91:E0:F0:00:00:9C permanent vid 1   # S156

# L4-SW-4
bridge vlan add dev L4-SW-4-p0 vid 1
bridge vlan add dev L4-SW-4-p1 vid 1
bridge vlan add dev L4-SW-4-p3 vid 1
bridge vlan add dev L4-SW-4-p4 vid 1
bridge vlan add dev L4-SW-4-p7 vid 1
bridge mdb add dev "$BRIDGE" port L4-SW-4-p0 grp 91:E0:F0:00:00:97 permanent vid 1   # S151
bridge mdb add dev "$BRIDGE" port L4-SW-4-p7 grp 91:E0:F0:00:00:98 permanent vid 1   # S152
bridge mdb add dev "$BRIDGE" port L4-SW-4-p0 grp 91:E0:F0:00:00:99 permanent vid 1   # S153
bridge mdb add dev "$BRIDGE" port L4-SW-4-p7 grp 91:E0:F0:00:00:9A permanent vid 1   # S154
bridge mdb add dev "$BRIDGE" port L4-SW-4-p0 grp 91:E0:F0:00:00:9B permanent vid 1   # S155
bridge mdb add dev "$BRIDGE" port L4-SW-4-p7 grp 91:E0:F0:00:00:9C permanent vid 1   # S156

# L4-SW-5
bridge vlan add dev L4-SW-5-p0 vid 1
bridge vlan add dev L4-SW-5-p1 vid 1
bridge vlan add dev L4-SW-5-p2 vid 1
bridge vlan add dev L4-SW-5-p6 vid 1
bridge mdb add dev "$BRIDGE" port L4-SW-5-p6 grp 91:E0:F0:00:00:9D permanent vid 1   # S157
bridge mdb add dev "$BRIDGE" port L4-SW-5-p2 grp 91:E0:F0:00:00:9E permanent vid 1   # S158
bridge mdb add dev "$BRIDGE" port L4-SW-5-p2 grp 91:E0:F0:00:00:9F permanent vid 1   # S159
bridge mdb add dev "$BRIDGE" port L4-SW-5-p0 grp 91:E0:F0:00:00:A0 permanent vid 1   # S160
bridge mdb add dev "$BRIDGE" port L4-SW-5-p0 grp 91:E0:F0:00:00:A1 permanent vid 1   # S161

# L4-SW-6
bridge vlan add dev L4-SW-6-p0 vid 1
bridge vlan add dev L4-SW-6-p1 vid 1
bridge vlan add dev L4-SW-6-p3 vid 1
bridge vlan add dev L4-SW-6-p4 vid 1
bridge vlan add dev L4-SW-6-p6 vid 1
bridge vlan add dev L4-SW-6-p7 vid 1
bridge mdb add dev "$BRIDGE" port L4-SW-6-p4 grp 91:E0:F0:00:00:9F permanent vid 1   # S159
bridge mdb add dev "$BRIDGE" port L4-SW-6-p0 grp 91:E0:F0:00:00:A0 permanent vid 1   # S160
bridge mdb add dev "$BRIDGE" port L4-SW-6-p0 grp 91:E0:F0:00:00:A1 permanent vid 1   # S161
bridge mdb add dev "$BRIDGE" port L4-SW-6-p3 grp 91:E0:F0:00:00:A2 permanent vid 1   # S162
bridge mdb add dev "$BRIDGE" port L4-SW-6-p1 grp 91:E0:F0:00:00:A3 permanent vid 1   # S163
bridge mdb add dev "$BRIDGE" port L4-SW-6-p0 grp 91:E0:F0:00:00:A4 permanent vid 1   # S164
bridge mdb add dev "$BRIDGE" port L4-SW-6-p0 grp 91:E0:F0:00:00:A5 permanent vid 1   # S165
bridge mdb add dev "$BRIDGE" port L4-SW-6-p0 grp 91:E0:F0:00:00:A6 permanent vid 1   # S166
bridge mdb add dev "$BRIDGE" port L4-SW-6-p0 grp 91:E0:F0:00:00:A7 permanent vid 1   # S167

# L4-SW-7
bridge vlan add dev L4-SW-7-p0 vid 1
bridge vlan add dev L4-SW-7-p1 vid 1
bridge vlan add dev L4-SW-7-p2 vid 1
bridge vlan add dev L4-SW-7-p3 vid 1
bridge vlan add dev L4-SW-7-p4 vid 1
bridge mdb add dev "$BRIDGE" port L4-SW-7-p4 grp 91:E0:F0:00:00:9F permanent vid 1   # S159
bridge mdb add dev "$BRIDGE" port L4-SW-7-p0 grp 91:E0:F0:00:00:A0 permanent vid 1   # S160
bridge mdb add dev "$BRIDGE" port L4-SW-7-p0 grp 91:E0:F0:00:00:A1 permanent vid 1   # S161
bridge mdb add dev "$BRIDGE" port L4-SW-7-p4 grp 91:E0:F0:00:00:A2 permanent vid 1   # S162
bridge mdb add dev "$BRIDGE" port L4-SW-7-p4 grp 91:E0:F0:00:00:A3 permanent vid 1   # S163
bridge mdb add dev "$BRIDGE" port L4-SW-7-p0 grp 91:E0:F0:00:00:A4 permanent vid 1   # S164
bridge mdb add dev "$BRIDGE" port L4-SW-7-p0 grp 91:E0:F0:00:00:A5 permanent vid 1   # S165
bridge mdb add dev "$BRIDGE" port L4-SW-7-p0 grp 91:E0:F0:00:00:A6 permanent vid 1   # S166
bridge mdb add dev "$BRIDGE" port L4-SW-7-p0 grp 91:E0:F0:00:00:A7 permanent vid 1   # S167
bridge mdb add dev "$BRIDGE" port L4-SW-7-p0 grp 91:E0:F0:00:00:A8 permanent vid 1   # S168
bridge mdb add dev "$BRIDGE" port L4-SW-7-p0 grp 91:E0:F0:00:00:A9 permanent vid 1   # S169
bridge mdb add dev "$BRIDGE" port L4-SW-7-p0 grp 91:E0:F0:00:00:AA permanent vid 1   # S170

# L4-SW-8
bridge vlan add dev L4-SW-8-p0 vid 1
bridge vlan add dev L4-SW-8-p1 vid 1
bridge vlan add dev L4-SW-8-p2 vid 1
bridge vlan add dev L4-SW-8-p3 vid 1
bridge vlan add dev L4-SW-8-p4 vid 1
bridge mdb add dev "$BRIDGE" port L4-SW-8-p4 grp 91:E0:F0:00:00:9F permanent vid 1   # S159
bridge mdb add dev "$BRIDGE" port L4-SW-8-p0 grp 91:E0:F0:00:00:A0 permanent vid 1   # S160
bridge mdb add dev "$BRIDGE" port L4-SW-8-p0 grp 91:E0:F0:00:00:A1 permanent vid 1   # S161
bridge mdb add dev "$BRIDGE" port L4-SW-8-p4 grp 91:E0:F0:00:00:A2 permanent vid 1   # S162
bridge mdb add dev "$BRIDGE" port L4-SW-8-p4 grp 91:E0:F0:00:00:A3 permanent vid 1   # S163
bridge mdb add dev "$BRIDGE" port L4-SW-8-p0 grp 91:E0:F0:00:00:A4 permanent vid 1   # S164
bridge mdb add dev "$BRIDGE" port L4-SW-8-p0 grp 91:E0:F0:00:00:A5 permanent vid 1   # S165
bridge mdb add dev "$BRIDGE" port L4-SW-8-p0 grp 91:E0:F0:00:00:A6 permanent vid 1   # S166
bridge mdb add dev "$BRIDGE" port L4-SW-8-p0 grp 91:E0:F0:00:00:A7 permanent vid 1   # S167
bridge mdb add dev "$BRIDGE" port L4-SW-8-p0 grp 91:E0:F0:00:00:A8 permanent vid 1   # S168
bridge mdb add dev "$BRIDGE" port L4-SW-8-p0 grp 91:E0:F0:00:00:A9 permanent vid 1   # S169
bridge mdb add dev "$BRIDGE" port L4-SW-8-p0 grp 91:E0:F0:00:00:AA permanent vid 1   # S170
bridge mdb add dev "$BRIDGE" port L4-SW-8-p3 grp 91:E0:F0:00:00:AB permanent vid 1   # S171
bridge mdb add dev "$BRIDGE" port L4-SW-8-p1 grp 91:E0:F0:00:00:AC permanent vid 1   # S172
bridge mdb add dev "$BRIDGE" port L4-SW-8-p0 grp 91:E0:F0:00:00:AD permanent vid 1   # S173
bridge mdb add dev "$BRIDGE" port L4-SW-8-p0 grp 91:E0:F0:00:00:AE permanent vid 1   # S174
bridge mdb add dev "$BRIDGE" port L4-SW-8-p0 grp 91:E0:F0:00:00:AF permanent vid 1   # S175

# L5-SW-0
bridge vlan add dev L5-SW-0-p1 vid 1
bridge vlan add dev L5-SW-0-p3 vid 1
bridge vlan add dev L5-SW-0-p4 vid 1
bridge vlan add dev L5-SW-0-p5 vid 1
bridge vlan add dev L5-SW-0-p6 vid 1
bridge vlan add dev L5-SW-0-p9 vid 1
bridge vlan add dev L5-SW-0-p11 vid 1
bridge mdb add dev "$BRIDGE" port L5-SW-0-p3 grp 91:E0:F0:00:00:B4 permanent vid 1   # S180
bridge mdb add dev "$BRIDGE" port L5-SW-0-p3 grp 91:E0:F0:00:00:B5 permanent vid 1   # S181
bridge mdb add dev "$BRIDGE" port L5-SW-0-p1 grp 91:E0:F0:00:00:B6 permanent vid 1   # S182
bridge mdb add dev "$BRIDGE" port L5-SW-0-p1 grp 91:E0:F0:00:00:B7 permanent vid 1   # S183
bridge mdb add dev "$BRIDGE" port L5-SW-0-p1 grp 91:E0:F0:00:00:B8 permanent vid 1   # S184
bridge mdb add dev "$BRIDGE" port L5-SW-0-p3 grp 91:E0:F0:00:00:B9 permanent vid 1   # S185
bridge mdb add dev "$BRIDGE" port L5-SW-0-p1 grp 91:E0:F0:00:00:BA permanent vid 1   # S186
bridge mdb add dev "$BRIDGE" port L5-SW-0-p9 grp 91:E0:F0:00:00:BC permanent vid 1   # S188
bridge mdb add dev "$BRIDGE" port L5-SW-0-p3 grp 91:E0:F0:00:00:BD permanent vid 1   # S189
bridge mdb add dev "$BRIDGE" port L5-SW-0-p1 grp 91:E0:F0:00:00:BE permanent vid 1   # S190
bridge mdb add dev "$BRIDGE" port L5-SW-0-p3 grp 91:E0:F0:00:00:BF permanent vid 1   # S191
bridge mdb add dev "$BRIDGE" port L5-SW-0-p3 grp 91:E0:F0:00:00:C0 permanent vid 1   # S192
bridge mdb add dev "$BRIDGE" port L5-SW-0-p1 grp 91:E0:F0:00:00:C1 permanent vid 1   # S193
bridge mdb add dev "$BRIDGE" port L5-SW-0-p1 grp 91:E0:F0:00:00:C2 permanent vid 1   # S194
bridge mdb add dev "$BRIDGE" port L5-SW-0-p6 grp 91:E0:F0:00:00:C3 permanent vid 1   # S195
bridge mdb add dev "$BRIDGE" port L5-SW-0-p1 grp 91:E0:F0:00:00:C4 permanent vid 1   # S196
bridge mdb add dev "$BRIDGE" port L5-SW-0-p1 grp 91:E0:F0:00:00:C5 permanent vid 1   # S197
bridge mdb add dev "$BRIDGE" port L5-SW-0-p6 grp 91:E0:F0:00:00:C6 permanent vid 1   # S198
bridge mdb add dev "$BRIDGE" port L5-SW-0-p1 grp 91:E0:F0:00:00:C7 permanent vid 1   # S199
bridge mdb add dev "$BRIDGE" port L5-SW-0-p11 grp 91:E0:F0:00:00:C8 permanent vid 1   # S200
bridge mdb add dev "$BRIDGE" port L5-SW-0-p1 grp 91:E0:F0:00:00:C9 permanent vid 1   # S201
bridge mdb add dev "$BRIDGE" port L5-SW-0-p9 grp 91:E0:F0:00:00:CB permanent vid 1   # S203
bridge mdb add dev "$BRIDGE" port L5-SW-0-p11 grp 91:E0:F0:00:00:CC permanent vid 1   # S204
bridge mdb add dev "$BRIDGE" port L5-SW-0-p1 grp 91:E0:F0:00:00:CD permanent vid 1   # S205
bridge mdb add dev "$BRIDGE" port L5-SW-0-p11 grp 91:E0:F0:00:00:CE permanent vid 1   # S206
bridge mdb add dev "$BRIDGE" port L5-SW-0-p1 grp 91:E0:F0:00:00:CF permanent vid 1   # S207
bridge mdb add dev "$BRIDGE" port L5-SW-0-p6 grp 91:E0:F0:00:00:D1 permanent vid 1   # S209
bridge mdb add dev "$BRIDGE" port L5-SW-0-p9 grp 91:E0:F0:00:00:D2 permanent vid 1   # S210
bridge mdb add dev "$BRIDGE" port L5-SW-0-p1 grp 91:E0:F0:00:00:D3 permanent vid 1   # S211
bridge mdb add dev "$BRIDGE" port L5-SW-0-p1 grp 91:E0:F0:00:00:D4 permanent vid 1   # S212
bridge mdb add dev "$BRIDGE" port L5-SW-0-p6 grp 91:E0:F0:00:00:D5 permanent vid 1   # S213
bridge mdb add dev "$BRIDGE" port L5-SW-0-p1 grp 91:E0:F0:00:00:D6 permanent vid 1   # S214
bridge mdb add dev "$BRIDGE" port L5-SW-0-p11 grp 91:E0:F0:00:00:D7 permanent vid 1   # S215
bridge mdb add dev "$BRIDGE" port L5-SW-0-p11 grp 91:E0:F0:00:00:D8 permanent vid 1   # S216
bridge mdb add dev "$BRIDGE" port L5-SW-0-p1 grp 91:E0:F0:00:00:D9 permanent vid 1   # S217
bridge mdb add dev "$BRIDGE" port L5-SW-0-p1 grp 91:E0:F0:00:00:DA permanent vid 1   # S218
bridge mdb add dev "$BRIDGE" port L5-SW-0-p1 grp 91:E0:F0:00:00:DB permanent vid 1   # S219
bridge mdb add dev "$BRIDGE" port L5-SW-0-p4 grp 91:E0:F0:00:00:DC permanent vid 1   # S220
bridge mdb add dev "$BRIDGE" port L5-SW-0-p1 grp 91:E0:F0:00:00:DD permanent vid 1   # S221
bridge mdb add dev "$BRIDGE" port L5-SW-0-p6 grp 91:E0:F0:00:00:DE permanent vid 1   # S222
bridge mdb add dev "$BRIDGE" port L5-SW-0-p1 grp 91:E0:F0:00:00:DF permanent vid 1   # S223
bridge mdb add dev "$BRIDGE" port L5-SW-0-p5 grp 91:E0:F0:00:01:71 permanent vid 1   # S369
bridge mdb add dev "$BRIDGE" port L5-SW-0-p1 grp 91:E0:F0:00:01:72 permanent vid 1   # S370
bridge mdb add dev "$BRIDGE" port L5-SW-0-p5 grp 91:E0:F0:00:01:73 permanent vid 1   # S371
bridge mdb add dev "$BRIDGE" port L5-SW-0-p5 grp 91:E0:F0:00:01:74 permanent vid 1   # S372
bridge mdb add dev "$BRIDGE" port L5-SW-0-p1 grp 91:E0:F0:00:01:78 permanent vid 1   # S376

# L5-SW-1
bridge vlan add dev L5-SW-1-p0 vid 1
bridge vlan add dev L5-SW-1-p1 vid 1
bridge vlan add dev L5-SW-1-p3 vid 1
bridge vlan add dev L5-SW-1-p6 vid 1
bridge vlan add dev L5-SW-1-p7 vid 1
bridge mdb add dev "$BRIDGE" port L5-SW-1-p1 grp 91:E0:F0:00:00:B4 permanent vid 1   # S180
bridge mdb add dev "$BRIDGE" port L5-SW-1-p3 grp 91:E0:F0:00:00:B5 permanent vid 1   # S181
bridge mdb add dev "$BRIDGE" port L5-SW-1-p6 grp 91:E0:F0:00:00:B6 permanent vid 1   # S182
bridge mdb add dev "$BRIDGE" port L5-SW-1-p6 grp 91:E0:F0:00:00:B7 permanent vid 1   # S183
bridge mdb add dev "$BRIDGE" port L5-SW-1-p6 grp 91:E0:F0:00:00:B8 permanent vid 1   # S184
bridge mdb add dev "$BRIDGE" port L5-SW-1-p7 grp 91:E0:F0:00:00:B9 permanent vid 1   # S185
bridge mdb add dev "$BRIDGE" port L5-SW-1-p6 grp 91:E0:F0:00:00:BA permanent vid 1   # S186
bridge mdb add dev "$BRIDGE" port L5-SW-1-p6 grp 91:E0:F0:00:00:BC permanent vid 1   # S188
bridge mdb add dev "$BRIDGE" port L5-SW-1-p7 grp 91:E0:F0:00:00:BD permanent vid 1   # S189
bridge mdb add dev "$BRIDGE" port L5-SW-1-p6 grp 91:E0:F0:00:00:BE permanent vid 1   # S190
bridge mdb add dev "$BRIDGE" port L5-SW-1-p7 grp 91:E0:F0:00:00:BF permanent vid 1   # S191
bridge mdb add dev "$BRIDGE" port L5-SW-1-p7 grp 91:E0:F0:00:00:C0 permanent vid 1   # S192
bridge mdb add dev "$BRIDGE" port L5-SW-1-p6 grp 91:E0:F0:00:00:C1 permanent vid 1   # S193
bridge mdb add dev "$BRIDGE" port L5-SW-1-p6 grp 91:E0:F0:00:00:C2 permanent vid 1   # S194
bridge mdb add dev "$BRIDGE" port L5-SW-1-p6 grp 91:E0:F0:00:00:C3 permanent vid 1   # S195
bridge mdb add dev "$BRIDGE" port L5-SW-1-p6 grp 91:E0:F0:00:00:C4 permanent vid 1   # S196
bridge mdb add dev "$BRIDGE" port L5-SW-1-p6 grp 91:E0:F0:00:00:C5 permanent vid 1   # S197
bridge mdb add dev "$BRIDGE" port L5-SW-1-p6 grp 91:E0:F0:00:00:C6 permanent vid 1   # S198
bridge mdb add dev "$BRIDGE" port L5-SW-1-p6 grp 91:E0:F0:00:00:C7 permanent vid 1   # S199

# L5-SW-2
bridge vlan add dev L5-SW-2-p0 vid 1
bridge vlan add dev L5-SW-2-p1 vid 1
bridge vlan add dev L5-SW-2-p3 vid 1
bridge vlan add dev L5-SW-2-p4 vid 1
bridge vlan add dev L5-SW-2-p5 vid 1
bridge vlan add dev L5-SW-2-p7 vid 1
bridge mdb add dev "$BRIDGE" port L5-SW-2-p4 grp 91:E0:F0:00:00:B9 permanent vid 1   # S185
bridge mdb add dev "$BRIDGE" port L5-SW-2-p5 grp 91:E0:F0:00:00:BA permanent vid 1   # S186
bridge mdb add dev "$BRIDGE" port L5-SW-2-p4 grp 91:E0:F0:00:00:BB permanent vid 1   # S187
bridge mdb add dev "$BRIDGE" port L5-SW-2-p5 grp 91:E0:F0:00:00:BC permanent vid 1   # S188
bridge mdb add dev "$BRIDGE" port L5-SW-2-p4 grp 91:E0:F0:00:00:BD permanent vid 1   # S189
bridge mdb add dev "$BRIDGE" port L5-SW-2-p5 grp 91:E0:F0:00:00:BE permanent vid 1   # S190
bridge mdb add dev "$BRIDGE" port L5-SW-2-p7 grp 91:E0:F0:00:00:BF permanent vid 1   # S191
bridge mdb add dev "$BRIDGE" port L5-SW-2-p7 grp 91:E0:F0:00:00:C0 permanent vid 1   # S192
bridge mdb add dev "$BRIDGE" port L5-SW-2-p5 grp 91:E0:F0:00:00:C1 permanent vid 1   # S193
bridge mdb add dev "$BRIDGE" port L5-SW-2-p5 grp 91:E0:F0:00:00:C2 permanent vid 1   # S194
bridge mdb add dev "$BRIDGE" port L5-SW-2-p5 grp 91:E0:F0:00:00:C3 permanent vid 1   # S195
bridge mdb add dev "$BRIDGE" port L5-SW-2-p5 grp 91:E0:F0:00:00:C4 permanent vid 1   # S196
bridge mdb add dev "$BRIDGE" port L5-SW-2-p5 grp 91:E0:F0:00:00:C5 permanent vid 1   # S197
bridge mdb add dev "$BRIDGE" port L5-SW-2-p5 grp 91:E0:F0:00:00:C6 permanent vid 1   # S198
bridge mdb add dev "$BRIDGE" port L5-SW-2-p5 grp 91:E0:F0:00:00:C7 permanent vid 1   # S199

# L5-SW-3
bridge vlan add dev L5-SW-3-p0 vid 1
bridge vlan add dev L5-SW-3-p1 vid 1
bridge vlan add dev L5-SW-3-p3 vid 1
bridge vlan add dev L5-SW-3-p4 vid 1
bridge vlan add dev L5-SW-3-p5 vid 1
bridge vlan add dev L5-SW-3-p7 vid 1
bridge mdb add dev "$BRIDGE" port L5-SW-3-p1 grp 91:E0:F0:00:00:BF permanent vid 1   # S191
bridge mdb add dev "$BRIDGE" port L5-SW-3-p3 grp 91:E0:F0:00:00:C0 permanent vid 1   # S192
bridge mdb add dev "$BRIDGE" port L5-SW-3-p5 grp 91:E0:F0:00:00:C1 permanent vid 1   # S193
bridge mdb add dev "$BRIDGE" port L5-SW-3-p5 grp 91:E0:F0:00:00:C2 permanent vid 1   # S194
bridge mdb add dev "$BRIDGE" port L5-SW-3-p5 grp 91:E0:F0:00:00:C3 permanent vid 1   # S195
bridge mdb add dev "$BRIDGE" port L5-SW-3-p5 grp 91:E0:F0:00:00:C4 permanent vid 1   # S196
bridge mdb add dev "$BRIDGE" port L5-SW-3-p5 grp 91:E0:F0:00:00:C5 permanent vid 1   # S197
bridge mdb add dev "$BRIDGE" port L5-SW-3-p5 grp 91:E0:F0:00:00:C6 permanent vid 1   # S198
bridge mdb add dev "$BRIDGE" port L5-SW-3-p5 grp 91:E0:F0:00:00:C7 permanent vid 1   # S199

# L5-SW-4
bridge vlan add dev L5-SW-4-p0 vid 1
bridge vlan add dev L5-SW-4-p1 vid 1
bridge vlan add dev L5-SW-4-p3 vid 1
bridge vlan add dev L5-SW-4-p5 vid 1
bridge mdb add dev "$BRIDGE" port L5-SW-4-p5 grp 91:E0:F0:00:00:C5 permanent vid 1   # S197
bridge mdb add dev "$BRIDGE" port L5-SW-4-p5 grp 91:E0:F0:00:00:C6 permanent vid 1   # S198
bridge mdb add dev "$BRIDGE" port L5-SW-4-p5 grp 91:E0:F0:00:00:C7 permanent vid 1   # S199

# L5-SW-5
bridge vlan add dev L5-SW-5-p1 vid 1
bridge vlan add dev L5-SW-5-p3 vid 1
bridge vlan add dev L5-SW-5-p4 vid 1
bridge vlan add dev L5-SW-5-p6 vid 1
bridge vlan add dev L5-SW-5-p7 vid 1
bridge mdb add dev "$BRIDGE" port L5-SW-5-p6 grp 91:E0:F0:00:00:C8 permanent vid 1   # S200
bridge mdb add dev "$BRIDGE" port L5-SW-5-p4 grp 91:E0:F0:00:00:C9 permanent vid 1   # S201
bridge mdb add dev "$BRIDGE" port L5-SW-5-p6 grp 91:E0:F0:00:00:CA permanent vid 1   # S202
bridge mdb add dev "$BRIDGE" port L5-SW-5-p4 grp 91:E0:F0:00:00:CB permanent vid 1   # S203
bridge mdb add dev "$BRIDGE" port L5-SW-5-p6 grp 91:E0:F0:00:00:CC permanent vid 1   # S204
bridge mdb add dev "$BRIDGE" port L5-SW-5-p4 grp 91:E0:F0:00:00:CD permanent vid 1   # S205

# L5-SW-6
bridge vlan add dev L5-SW-6-p0 vid 1
bridge vlan add dev L5-SW-6-p1 vid 1
bridge vlan add dev L5-SW-6-p3 vid 1
bridge vlan add dev L5-SW-6-p4 vid 1
bridge vlan add dev L5-SW-6-p6 vid 1
bridge vlan add dev L5-SW-6-p7 vid 1
bridge mdb add dev "$BRIDGE" port L5-SW-6-p0 grp 91:E0:F0:00:00:C8 permanent vid 1   # S200
bridge mdb add dev "$BRIDGE" port L5-SW-6-p4 grp 91:E0:F0:00:00:C9 permanent vid 1   # S201
bridge mdb add dev "$BRIDGE" port L5-SW-6-p4 grp 91:E0:F0:00:00:CB permanent vid 1   # S203
bridge mdb add dev "$BRIDGE" port L5-SW-6-p0 grp 91:E0:F0:00:00:CC permanent vid 1   # S204
bridge mdb add dev "$BRIDGE" port L5-SW-6-p4 grp 91:E0:F0:00:00:CD permanent vid 1   # S205
bridge mdb add dev "$BRIDGE" port L5-SW-6-p1 grp 91:E0:F0:00:00:CE permanent vid 1   # S206
bridge mdb add dev "$BRIDGE" port L5-SW-6-p4 grp 91:E0:F0:00:00:CF permanent vid 1   # S207
bridge mdb add dev "$BRIDGE" port L5-SW-6-p6 grp 91:E0:F0:00:00:D0 permanent vid 1   # S208
bridge mdb add dev "$BRIDGE" port L5-SW-6-p4 grp 91:E0:F0:00:00:D1 permanent vid 1   # S209
bridge mdb add dev "$BRIDGE" port L5-SW-6-p4 grp 91:E0:F0:00:00:D2 permanent vid 1   # S210
bridge mdb add dev "$BRIDGE" port L5-SW-6-p4 grp 91:E0:F0:00:00:D3 permanent vid 1   # S211

# L5-SW-7
bridge vlan add dev L5-SW-7-p0 vid 1
bridge vlan add dev L5-SW-7-p1 vid 1
bridge vlan add dev L5-SW-7-p2 vid 1
bridge vlan add dev L5-SW-7-p3 vid 1
bridge vlan add dev L5-SW-7-p4 vid 1
bridge mdb add dev "$BRIDGE" port L5-SW-7-p0 grp 91:E0:F0:00:00:C8 permanent vid 1   # S200
bridge mdb add dev "$BRIDGE" port L5-SW-7-p4 grp 91:E0:F0:00:00:C9 permanent vid 1   # S201
bridge mdb add dev "$BRIDGE" port L5-SW-7-p4 grp 91:E0:F0:00:00:CB permanent vid 1   # S203
bridge mdb add dev "$BRIDGE" port L5-SW-7-p0 grp 91:E0:F0:00:00:CC permanent vid 1   # S204
bridge mdb add dev "$BRIDGE" port L5-SW-7-p4 grp 91:E0:F0:00:00:CD permanent vid 1   # S205
bridge mdb add dev "$BRIDGE" port L5-SW-7-p0 grp 91:E0:F0:00:00:CE permanent vid 1   # S206
bridge mdb add dev "$BRIDGE" port L5-SW-7-p4 grp 91:E0:F0:00:00:CF permanent vid 1   # S207
bridge mdb add dev "$BRIDGE" port L5-SW-7-p4 grp 91:E0:F0:00:00:D1 permanent vid 1   # S209
bridge mdb add dev "$BRIDGE" port L5-SW-7-p4 grp 91:E0:F0:00:00:D2 permanent vid 1   # S210
bridge mdb add dev "$BRIDGE" port L5-SW-7-p4 grp 91:E0:F0:00:00:D3 permanent vid 1   # S211
bridge mdb add dev "$BRIDGE" port L5-SW-7-p4 grp 91:E0:F0:00:00:D4 permanent vid 1   # S212
bridge mdb add dev "$BRIDGE" port L5-SW-7-p4 grp 91:E0:F0:00:00:D5 permanent vid 1   # S213
bridge mdb add dev "$BRIDGE" port L5-SW-7-p4 grp 91:E0:F0:00:00:D6 permanent vid 1   # S214

# L5-SW-8
bridge vlan add dev L5-SW-8-p0 vid 1
bridge vlan add dev L5-SW-8-p1 vid 1
bridge vlan add dev L5-SW-8-p2 vid 1
bridge vlan add dev L5-SW-8-p3 vid 1
bridge vlan add dev L5-SW-8-p4 vid 1
bridge mdb add dev "$BRIDGE" port L5-SW-8-p0 grp 91:E0:F0:00:00:C8 permanent vid 1   # S200
bridge mdb add dev "$BRIDGE" port L5-SW-8-p4 grp 91:E0:F0:00:00:C9 permanent vid 1   # S201
bridge mdb add dev "$BRIDGE" port L5-SW-8-p4 grp 91:E0:F0:00:00:CB permanent vid 1   # S203
bridge mdb add dev "$BRIDGE" port L5-SW-8-p0 grp 91:E0:F0:00:00:CC permanent vid 1   # S204
bridge mdb add dev "$BRIDGE" port L5-SW-8-p4 grp 91:E0:F0:00:00:CD permanent vid 1   # S205
bridge mdb add dev "$BRIDGE" port L5-SW-8-p0 grp 91:E0:F0:00:00:CE permanent vid 1   # S206
bridge mdb add dev "$BRIDGE" port L5-SW-8-p4 grp 91:E0:F0:00:00:CF permanent vid 1   # S207
bridge mdb add dev "$BRIDGE" port L5-SW-8-p4 grp 91:E0:F0:00:00:D1 permanent vid 1   # S209
bridge mdb add dev "$BRIDGE" port L5-SW-8-p4 grp 91:E0:F0:00:00:D2 permanent vid 1   # S210
bridge mdb add dev "$BRIDGE" port L5-SW-8-p4 grp 91:E0:F0:00:00:D3 permanent vid 1   # S211
bridge mdb add dev "$BRIDGE" port L5-SW-8-p4 grp 91:E0:F0:00:00:D4 permanent vid 1   # S212
bridge mdb add dev "$BRIDGE" port L5-SW-8-p4 grp 91:E0:F0:00:00:D5 permanent vid 1   # S213
bridge mdb add dev "$BRIDGE" port L5-SW-8-p4 grp 91:E0:F0:00:00:D6 permanent vid 1   # S214
bridge mdb add dev "$BRIDGE" port L5-SW-8-p1 grp 91:E0:F0:00:00:D7 permanent vid 1   # S215
bridge mdb add dev "$BRIDGE" port L5-SW-8-p3 grp 91:E0:F0:00:00:D8 permanent vid 1   # S216
bridge mdb add dev "$BRIDGE" port L5-SW-8-p4 grp 91:E0:F0:00:00:D9 permanent vid 1   # S217
bridge mdb add dev "$BRIDGE" port L5-SW-8-p4 grp 91:E0:F0:00:00:DA permanent vid 1   # S218
bridge mdb add dev "$BRIDGE" port L5-SW-8-p4 grp 91:E0:F0:00:00:DB permanent vid 1   # S219

# L6-SW-0
bridge vlan add dev L6-SW-0-p0 vid 1
bridge vlan add dev L6-SW-0-p1 vid 1
bridge vlan add dev L6-SW-0-p3 vid 1
bridge vlan add dev L6-SW-0-p4 vid 1
bridge vlan add dev L6-SW-0-p6 vid 1
bridge vlan add dev L6-SW-0-p9 vid 1
bridge vlan add dev L6-SW-0-p11 vid 1
bridge mdb add dev "$BRIDGE" port L6-SW-0-p1 grp 91:E0:F0:00:00:E0 permanent vid 1   # S224
bridge mdb add dev "$BRIDGE" port L6-SW-0-p1 grp 91:E0:F0:00:00:E1 permanent vid 1   # S225
bridge mdb add dev "$BRIDGE" port L6-SW-0-p0 grp 91:E0:F0:00:00:E2 permanent vid 1   # S226
bridge mdb add dev "$BRIDGE" port L6-SW-0-p0 grp 91:E0:F0:00:00:E3 permanent vid 1   # S227
bridge mdb add dev "$BRIDGE" port L6-SW-0-p0 grp 91:E0:F0:00:00:E4 permanent vid 1   # S228
bridge mdb add dev "$BRIDGE" port L6-SW-0-p1 grp 91:E0:F0:00:00:E5 permanent vid 1   # S229
bridge mdb add dev "$BRIDGE" port L6-SW-0-p1 grp 91:E0:F0:00:00:E6 permanent vid 1   # S230
bridge mdb add dev "$BRIDGE" port L6-SW-0-p0 grp 91:E0:F0:00:00:E7 permanent vid 1   # S231
bridge mdb add dev "$BRIDGE" port L6-SW-0-p0 grp 91:E0:F0:00:00:E8 permanent vid 1   # S232
bridge mdb add dev "$BRIDGE" port L6-SW-0-p6 grp 91:E0:F0:00:00:E9 permanent vid 1   # S233
bridge mdb add dev "$BRIDGE" port L6-SW-0-p0 grp 91:E0:F0:00:00:EA permanent vid 1   # S234
bridge mdb add dev "$BRIDGE" port L6-SW-0-p1 grp 91:E0:F0:00:00:EB permanent vid 1   # S235
bridge mdb add dev "$BRIDGE" port L6-SW-0-p0 grp 91:E0:F0:00:00:EC permanent vid 1   # S236
bridge mdb add dev "$BRIDGE" port L6-SW-0-p11 grp 91:E0:F0:00:00:EE permanent vid 1   # S238
bridge mdb add dev "$BRIDGE" port L6-SW-0-p1 grp 91:E0:F0:00:00:EF permanent vid 1   # S239
bridge mdb add dev "$BRIDGE" port L6-SW-0-p0 grp 91:E0:F0:00:00:F0 permanent vid 1   # S240
bridge mdb add dev "$BRIDGE" port L6-SW-0-p1 grp 91:E0:F0:00:00:F1 permanent vid 1   # S241
bridge mdb add dev "$BRIDGE" port L6-SW-0-p1 grp 91:E0:F0:00:00:F2 permanent vid 1   # S242
bridge mdb add dev "$BRIDGE" port L6-SW-0-p0 grp 91:E0:F0:00:00:F3 permanent vid 1   # S243
bridge mdb add dev "$BRIDGE" port L6-SW-0-p0 grp 91:E0:F0:00:00:F4 permanent vid 1   # S244
bridge mdb add dev "$BRIDGE" port L6-SW-0-p6 grp 91:E0:F0:00:00:F5 permanent vid 1   # S245
bridge mdb add dev "$BRIDGE" port L6-SW-0-p0 grp 91:E0:F0:00:00:F6 permanent vid 1   # S246
bridge mdb add dev "$BRIDGE" port L6-SW-0-p11 grp 91:E0:F0:00:00:FA permanent vid 1   # S250
bridge mdb add dev "$BRIDGE" port L6-SW-0-p9 grp 91:E0:F0:00:00:FB permanent vid 1   # S251
bridge mdb add dev "$BRIDGE" port L6-SW-0-p9 grp 91:E0:F0:00:00:FC permanent vid 1   # S252
bridge mdb add dev "$BRIDGE" port L6-SW-0-p0 grp 91:E0:F0:00:00:FD permanent vid 1   # S253
bridge mdb add dev "$BRIDGE" port L6-SW-0-p0 grp 91:E0:F0:00:00:FE permanent vid 1   # S254
bridge mdb add dev "$BRIDGE" port L6-SW-0-p6 grp 91:E0:F0:00:00:FF permanent vid 1   # S255
bridge mdb add dev "$BRIDGE" port L6-SW-0-p0 grp 91:E0:F0:00:01:00 permanent vid 1   # S256
bridge mdb add dev "$BRIDGE" port L6-SW-0-p9 grp 91:E0:F0:00:01:01 permanent vid 1   # S257
bridge mdb add dev "$BRIDGE" port L6-SW-0-p0 grp 91:E0:F0:00:01:02 permanent vid 1   # S258
bridge mdb add dev "$BRIDGE" port L6-SW-0-p11 grp 91:E0:F0:00:01:04 permanent vid 1   # S260
bridge mdb add dev "$BRIDGE" port L6-SW-0-p9 grp 91:E0:F0:00:01:05 permanent vid 1   # S261
bridge mdb add dev "$BRIDGE" port L6-SW-0-p0 grp 91:E0:F0:00:01:06 permanent vid 1   # S262
bridge mdb add dev "$BRIDGE" port L6-SW-0-p9 grp 91:E0:F0:00:01:07 permanent vid 1   # S263
bridge mdb add dev "$BRIDGE" port L6-SW-0-p9 grp 91:E0:F0:00:01:08 permanent vid 1   # S264
bridge mdb add dev "$BRIDGE" port L6-SW-0-p0 grp 91:E0:F0:00:01:09 permanent vid 1   # S265
bridge mdb add dev "$BRIDGE" port L6-SW-0-p0 grp 91:E0:F0:00:01:0A permanent vid 1   # S266
bridge mdb add dev "$BRIDGE" port L6-SW-0-p0 grp 91:E0:F0:00:01:0B permanent vid 1   # S267
bridge mdb add dev "$BRIDGE" port L6-SW-0-p4 grp 91:E0:F0:00:01:0C permanent vid 1   # S268
bridge mdb add dev "$BRIDGE" port L6-SW-0-p0 grp 91:E0:F0:00:01:0D permanent vid 1   # S269
bridge mdb add dev "$BRIDGE" port L6-SW-0-p6 grp 91:E0:F0:00:01:0E permanent vid 1   # S270
bridge mdb add dev "$BRIDGE" port L6-SW-0-p0 grp 91:E0:F0:00:01:0F permanent vid 1   # S271
bridge mdb add dev "$BRIDGE" port L6-SW-0-p0 grp 91:E0:F0:00:01:74 permanent vid 1   # S372
bridge mdb add dev "$BRIDGE" port L6-SW-0-p3 grp 91:E0:F0:00:01:75 permanent vid 1   # S373
bridge mdb add dev "$BRIDGE" port L6-SW-0-p0 grp 91:E0:F0:00:01:76 permanent vid 1   # S374
bridge mdb add dev "$BRIDGE" port L6-SW-0-p3 grp 91:E0:F0:00:01:77 permanent vid 1   # S375
bridge mdb add dev "$BRIDGE" port L6-SW-0-p3 grp 91:E0:F0:00:01:78 permanent vid 1   # S376

# L6-SW-1
bridge vlan add dev L6-SW-1-p0 vid 1
bridge vlan add dev L6-SW-1-p1 vid 1
bridge vlan add dev L6-SW-1-p2 vid 1
bridge vlan add dev L6-SW-1-p3 vid 1
bridge vlan add dev L6-SW-1-p5 vid 1
bridge mdb add dev "$BRIDGE" port L6-SW-1-p3 grp 91:E0:F0:00:00:E0 permanent vid 1   # S224
bridge mdb add dev "$BRIDGE" port L6-SW-1-p1 grp 91:E0:F0:00:00:E1 permanent vid 1   # S225
bridge mdb add dev "$BRIDGE" port L6-SW-1-p2 grp 91:E0:F0:00:00:E2 permanent vid 1   # S226
bridge mdb add dev "$BRIDGE" port L6-SW-1-p2 grp 91:E0:F0:00:00:E3 permanent vid 1   # S227
bridge mdb add dev "$BRIDGE" port L6-SW-1-p2 grp 91:E0:F0:00:00:E4 permanent vid 1   # S228
bridge mdb add dev "$BRIDGE" port L6-SW-1-p5 grp 91:E0:F0:00:00:E5 permanent vid 1   # S229
bridge mdb add dev "$BRIDGE" port L6-SW-1-p5 grp 91:E0:F0:00:00:E6 permanent vid 1   # S230
bridge mdb add dev "$BRIDGE" port L6-SW-1-p2 grp 91:E0:F0:00:00:E7 permanent vid 1   # S231
bridge mdb add dev "$BRIDGE" port L6-SW-1-p2 grp 91:E0:F0:00:00:E8 permanent vid 1   # S232
bridge mdb add dev "$BRIDGE" port L6-SW-1-p2 grp 91:E0:F0:00:00:E9 permanent vid 1   # S233
bridge mdb add dev "$BRIDGE" port L6-SW-1-p2 grp 91:E0:F0:00:00:EA permanent vid 1   # S234
bridge mdb add dev "$BRIDGE" port L6-SW-1-p5 grp 91:E0:F0:00:00:EB permanent vid 1   # S235
bridge mdb add dev "$BRIDGE" port L6-SW-1-p2 grp 91:E0:F0:00:00:EC permanent vid 1   # S236
bridge mdb add dev "$BRIDGE" port L6-SW-1-p2 grp 91:E0:F0:00:00:EE permanent vid 1   # S238
bridge mdb add dev "$BRIDGE" port L6-SW-1-p5 grp 91:E0:F0:00:00:EF permanent vid 1   # S239
bridge mdb add dev "$BRIDGE" port L6-SW-1-p2 grp 91:E0:F0:00:00:F0 permanent vid 1   # S240
bridge mdb add dev "$BRIDGE" port L6-SW-1-p5 grp 91:E0:F0:00:00:F1 permanent vid 1   # S241
bridge mdb add dev "$BRIDGE" port L6-SW-1-p5 grp 91:E0:F0:00:00:F2 permanent vid 1   # S242
bridge mdb add dev "$BRIDGE" port L6-SW-1-p2 grp 91:E0:F0:00:00:F3 permanent vid 1   # S243
bridge mdb add dev "$BRIDGE" port L6-SW-1-p2 grp 91:E0:F0:00:00:F4 permanent vid 1   # S244
bridge mdb add dev "$BRIDGE" port L6-SW-1-p2 grp 91:E0:F0:00:00:F5 permanent vid 1   # S245
bridge mdb add dev "$BRIDGE" port L6-SW-1-p2 grp 91:E0:F0:00:00:F6 permanent vid 1   # S246

# L6-SW-2
bridge vlan add dev L6-SW-2-p0 vid 1
bridge vlan add dev L6-SW-2-p1 vid 1
bridge vlan add dev L6-SW-2-p3 vid 1
bridge vlan add dev L6-SW-2-p4 vid 1
bridge vlan add dev L6-SW-2-p5 vid 1
bridge vlan add dev L6-SW-2-p7 vid 1
bridge mdb add dev "$BRIDGE" port L6-SW-2-p3 grp 91:E0:F0:00:00:E5 permanent vid 1   # S229
bridge mdb add dev "$BRIDGE" port L6-SW-2-p1 grp 91:E0:F0:00:00:E6 permanent vid 1   # S230
bridge mdb add dev "$BRIDGE" port L6-SW-2-p7 grp 91:E0:F0:00:00:E7 permanent vid 1   # S231
bridge mdb add dev "$BRIDGE" port L6-SW-2-p7 grp 91:E0:F0:00:00:E8 permanent vid 1   # S232
bridge mdb add dev "$BRIDGE" port L6-SW-2-p7 grp 91:E0:F0:00:00:E9 permanent vid 1   # S233
bridge mdb add dev "$BRIDGE" port L6-SW-2-p7 grp 91:E0:F0:00:00:EA permanent vid 1   # S234
bridge mdb add dev "$BRIDGE" port L6-SW-2-p5 grp 91:E0:F0:00:00:EB permanent vid 1   # S235
bridge mdb add dev "$BRIDGE" port L6-SW-2-p7 grp 91:E0:F0:00:00:EC permanent vid 1   # S236
bridge mdb add dev "$BRIDGE" port L6-SW-2-p7 grp 91:E0:F0:00:00:EE permanent vid 1   # S238
bridge mdb add dev "$BRIDGE" port L6-SW-2-p5 grp 91:E0:F0:00:00:EF permanent vid 1   # S239
bridge mdb add dev "$BRIDGE" port L6-SW-2-p7 grp 91:E0:F0:00:00:F0 permanent vid 1   # S240
bridge mdb add dev "$BRIDGE" port L6-SW-2-p5 grp 91:E0:F0:00:00:F1 permanent vid 1   # S241
bridge mdb add dev "$BRIDGE" port L6-SW-2-p5 grp 91:E0:F0:00:00:F2 permanent vid 1   # S242
bridge mdb add dev "$BRIDGE" port L6-SW-2-p7 grp 91:E0:F0:00:00:F3 permanent vid 1   # S243
bridge mdb add dev "$BRIDGE" port L6-SW-2-p7 grp 91:E0:F0:00:00:F4 permanent vid 1   # S244
bridge mdb add dev "$BRIDGE" port L6-SW-2-p7 grp 91:E0:F0:00:00:F5 permanent vid 1   # S245
bridge mdb add dev "$BRIDGE" port L6-SW-2-p7 grp 91:E0:F0:00:00:F6 permanent vid 1   # S246

# L6-SW-3
bridge vlan add dev L6-SW-3-p0 vid 1
bridge vlan add dev L6-SW-3-p1 vid 1
bridge vlan add dev L6-SW-3-p3 vid 1
bridge vlan add dev L6-SW-3-p4 vid 1
bridge vlan add dev L6-SW-3-p5 vid 1
bridge vlan add dev L6-SW-3-p7 vid 1
bridge mdb add dev "$BRIDGE" port L6-SW-3-p0 grp 91:E0:F0:00:00:EB permanent vid 1   # S235
bridge mdb add dev "$BRIDGE" port L6-SW-3-p7 grp 91:E0:F0:00:00:EC permanent vid 1   # S236
bridge mdb add dev "$BRIDGE" port L6-SW-3-p0 grp 91:E0:F0:00:00:ED permanent vid 1   # S237
bridge mdb add dev "$BRIDGE" port L6-SW-3-p7 grp 91:E0:F0:00:00:EE permanent vid 1   # S238
bridge mdb add dev "$BRIDGE" port L6-SW-3-p0 grp 91:E0:F0:00:00:EF permanent vid 1   # S239
bridge mdb add dev "$BRIDGE" port L6-SW-3-p7 grp 91:E0:F0:00:00:F0 permanent vid 1   # S240
bridge mdb add dev "$BRIDGE" port L6-SW-3-p5 grp 91:E0:F0:00:00:F1 permanent vid 1   # S241
bridge mdb add dev "$BRIDGE" port L6-SW-3-p5 grp 91:E0:F0:00:00:F2 permanent vid 1   # S242
bridge mdb add dev "$BRIDGE" port L6-SW-3-p7 grp 91:E0:F0:00:00:F3 permanent vid 1   # S243
bridge mdb add dev "$BRIDGE" port L6-SW-3-p7 grp 91:E0:F0:00:00:F4 permanent vid 1   # S244
bridge mdb add dev "$BRIDGE" port L6-SW-3-p7 grp 91:E0:F0:00:00:F5 permanent vid 1   # S245
bridge mdb add dev "$BRIDGE" port L6-SW-3-p7 grp 91:E0:F0:00:00:F6 permanent vid 1   # S246

# L6-SW-4
bridge vlan add dev L6-SW-4-p0 vid 1
bridge vlan add dev L6-SW-4-p1 vid 1
bridge vlan add dev L6-SW-4-p3 vid 1
bridge vlan add dev L6-SW-4-p4 vid 1
bridge vlan add dev L6-SW-4-p7 vid 1
bridge mdb add dev "$BRIDGE" port L6-SW-4-p3 grp 91:E0:F0:00:00:F1 permanent vid 1   # S241
bridge mdb add dev "$BRIDGE" port L6-SW-4-p1 grp 91:E0:F0:00:00:F2 permanent vid 1   # S242
bridge mdb add dev "$BRIDGE" port L6-SW-4-p7 grp 91:E0:F0:00:00:F3 permanent vid 1   # S243
bridge mdb add dev "$BRIDGE" port L6-SW-4-p7 grp 91:E0:F0:00:00:F4 permanent vid 1   # S244
bridge mdb add dev "$BRIDGE" port L6-SW-4-p7 grp 91:E0:F0:00:00:F5 permanent vid 1   # S245
bridge mdb add dev "$BRIDGE" port L6-SW-4-p7 grp 91:E0:F0:00:00:F6 permanent vid 1   # S246

# L6-SW-5
bridge vlan add dev L6-SW-5-p0 vid 1
bridge vlan add dev L6-SW-5-p1 vid 1
bridge vlan add dev L6-SW-5-p2 vid 1
bridge vlan add dev L6-SW-5-p5 vid 1
bridge vlan add dev L6-SW-5-p6 vid 1
bridge mdb add dev "$BRIDGE" port L6-SW-5-p6 grp 91:E0:F0:00:00:F7 permanent vid 1   # S247
bridge mdb add dev "$BRIDGE" port L6-SW-5-p2 grp 91:E0:F0:00:00:F8 permanent vid 1   # S248
bridge mdb add dev "$BRIDGE" port L6-SW-5-p2 grp 91:E0:F0:00:00:F9 permanent vid 1   # S249
bridge mdb add dev "$BRIDGE" port L6-SW-5-p0 grp 91:E0:F0:00:00:FA permanent vid 1   # S250
bridge mdb add dev "$BRIDGE" port L6-SW-5-p6 grp 91:E0:F0:00:00:FB permanent vid 1   # S251
bridge mdb add dev "$BRIDGE" port L6-SW-5-p2 grp 91:E0:F0:00:00:FC permanent vid 1   # S252
bridge mdb add dev "$BRIDGE" port L6-SW-5-p0 grp 91:E0:F0:00:00:FD permanent vid 1   # S253

# L6-SW-6
bridge vlan add dev L6-SW-6-p0 vid 1
bridge vlan add dev L6-SW-6-p1 vid 1
bridge vlan add dev L6-SW-6-p2 vid 1
bridge vlan add dev L6-SW-6-p3 vid 1
bridge vlan add dev L6-SW-6-p4 vid 1
bridge mdb add dev "$BRIDGE" port L6-SW-6-p0 grp 91:E0:F0:00:00:FA permanent vid 1   # S250
bridge mdb add dev "$BRIDGE" port L6-SW-6-p4 grp 91:E0:F0:00:00:FB permanent vid 1   # S251
bridge mdb add dev "$BRIDGE" port L6-SW-6-p4 grp 91:E0:F0:00:00:FC permanent vid 1   # S252
bridge mdb add dev "$BRIDGE" port L6-SW-6-p0 grp 91:E0:F0:00:00:FD permanent vid 1   # S253
bridge mdb add dev "$BRIDGE" port L6-SW-6-p0 grp 91:E0:F0:00:00:FE permanent vid 1   # S254
bridge mdb add dev "$BRIDGE" port L6-SW-6-p0 grp 91:E0:F0:00:00:FF permanent vid 1   # S255
bridge mdb add dev "$BRIDGE" port L6-SW-6-p0 grp 91:E0:F0:00:01:00 permanent vid 1   # S256

# L6-SW-7
bridge vlan add dev L6-SW-7-p0 vid 1
bridge vlan add dev L6-SW-7-p1 vid 1
bridge vlan add dev L6-SW-7-p3 vid 1
bridge vlan add dev L6-SW-7-p4 vid 1
bridge vlan add dev L6-SW-7-p6 vid 1
bridge vlan add dev L6-SW-7-p7 vid 1
bridge mdb add dev "$BRIDGE" port L6-SW-7-p0 grp 91:E0:F0:00:00:FA permanent vid 1   # S250
bridge mdb add dev "$BRIDGE" port L6-SW-7-p4 grp 91:E0:F0:00:00:FB permanent vid 1   # S251
bridge mdb add dev "$BRIDGE" port L6-SW-7-p4 grp 91:E0:F0:00:00:FC permanent vid 1   # S252
bridge mdb add dev "$BRIDGE" port L6-SW-7-p0 grp 91:E0:F0:00:00:FD permanent vid 1   # S253
bridge mdb add dev "$BRIDGE" port L6-SW-7-p0 grp 91:E0:F0:00:00:FE permanent vid 1   # S254
bridge mdb add dev "$BRIDGE" port L6-SW-7-p0 grp 91:E0:F0:00:00:FF permanent vid 1   # S255
bridge mdb add dev "$BRIDGE" port L6-SW-7-p0 grp 91:E0:F0:00:01:00 permanent vid 1   # S256
bridge mdb add dev "$BRIDGE" port L6-SW-7-p7 grp 91:E0:F0:00:01:01 permanent vid 1   # S257
bridge mdb add dev "$BRIDGE" port L6-SW-7-p0 grp 91:E0:F0:00:01:02 permanent vid 1   # S258
bridge mdb add dev "$BRIDGE" port L6-SW-7-p7 grp 91:E0:F0:00:01:03 permanent vid 1   # S259
bridge mdb add dev "$BRIDGE" port L6-SW-7-p0 grp 91:E0:F0:00:01:04 permanent vid 1   # S260
bridge mdb add dev "$BRIDGE" port L6-SW-7-p7 grp 91:E0:F0:00:01:05 permanent vid 1   # S261
bridge mdb add dev "$BRIDGE" port L6-SW-7-p0 grp 91:E0:F0:00:01:06 permanent vid 1   # S262

# L6-SW-8
bridge vlan add dev L6-SW-8-p0 vid 1
bridge vlan add dev L6-SW-8-p1 vid 1
bridge vlan add dev L6-SW-8-p2 vid 1
bridge vlan add dev L6-SW-8-p3 vid 1
bridge vlan add dev L6-SW-8-p4 vid 1
bridge mdb add dev "$BRIDGE" port L6-SW-8-p0 grp 91:E0:F0:00:00:FA permanent vid 1   # S250
bridge mdb add dev "$BRIDGE" port L6-SW-8-p4 grp 91:E0:F0:00:00:FB permanent vid 1   # S251
bridge mdb add dev "$BRIDGE" port L6-SW-8-p4 grp 91:E0:F0:00:00:FC permanent vid 1   # S252
bridge mdb add dev "$BRIDGE" port L6-SW-8-p0 grp 91:E0:F0:00:00:FD permanent vid 1   # S253
bridge mdb add dev "$BRIDGE" port L6-SW-8-p0 grp 91:E0:F0:00:00:FE permanent vid 1   # S254
bridge mdb add dev "$BRIDGE" port L6-SW-8-p0 grp 91:E0:F0:00:00:FF permanent vid 1   # S255
bridge mdb add dev "$BRIDGE" port L6-SW-8-p0 grp 91:E0:F0:00:01:00 permanent vid 1   # S256
bridge mdb add dev "$BRIDGE" port L6-SW-8-p4 grp 91:E0:F0:00:01:01 permanent vid 1   # S257
bridge mdb add dev "$BRIDGE" port L6-SW-8-p0 grp 91:E0:F0:00:01:02 permanent vid 1   # S258
bridge mdb add dev "$BRIDGE" port L6-SW-8-p0 grp 91:E0:F0:00:01:04 permanent vid 1   # S260
bridge mdb add dev "$BRIDGE" port L6-SW-8-p4 grp 91:E0:F0:00:01:05 permanent vid 1   # S261
bridge mdb add dev "$BRIDGE" port L6-SW-8-p0 grp 91:E0:F0:00:01:06 permanent vid 1   # S262
bridge mdb add dev "$BRIDGE" port L6-SW-8-p3 grp 91:E0:F0:00:01:07 permanent vid 1   # S263
bridge mdb add dev "$BRIDGE" port L6-SW-8-p1 grp 91:E0:F0:00:01:08 permanent vid 1   # S264
bridge mdb add dev "$BRIDGE" port L6-SW-8-p0 grp 91:E0:F0:00:01:09 permanent vid 1   # S265
bridge mdb add dev "$BRIDGE" port L6-SW-8-p0 grp 91:E0:F0:00:01:0A permanent vid 1   # S266
bridge mdb add dev "$BRIDGE" port L6-SW-8-p0 grp 91:E0:F0:00:01:0B permanent vid 1   # S267

# L7-SW-0
bridge vlan add dev L7-SW-0-p1 vid 1
bridge vlan add dev L7-SW-0-p3 vid 1
bridge vlan add dev L7-SW-0-p4 vid 1
bridge vlan add dev L7-SW-0-p5 vid 1
bridge vlan add dev L7-SW-0-p6 vid 1
bridge vlan add dev L7-SW-0-p9 vid 1
bridge vlan add dev L7-SW-0-p11 vid 1
bridge mdb add dev "$BRIDGE" port L7-SW-0-p1 grp 91:E0:F0:00:01:10 permanent vid 1   # S272
bridge mdb add dev "$BRIDGE" port L7-SW-0-p3 grp 91:E0:F0:00:01:11 permanent vid 1   # S273
bridge mdb add dev "$BRIDGE" port L7-SW-0-p1 grp 91:E0:F0:00:01:12 permanent vid 1   # S274
bridge mdb add dev "$BRIDGE" port L7-SW-0-p1 grp 91:E0:F0:00:01:13 permanent vid 1   # S275
bridge mdb add dev "$BRIDGE" port L7-SW-0-p3 grp 91:E0:F0:00:01:14 permanent vid 1   # S276
bridge mdb add dev "$BRIDGE" port L7-SW-0-p1 grp 91:E0:F0:00:01:15 permanent vid 1   # S277
bridge mdb add dev "$BRIDGE" port L7-SW-0-p9 grp 91:E0:F0:00:01:17 permanent vid 1   # S279
bridge mdb add dev "$BRIDGE" port L7-SW-0-p3 grp 91:E0:F0:00:01:18 permanent vid 1   # S280
bridge mdb add dev "$BRIDGE" port L7-SW-0-p1 grp 91:E0:F0:00:01:19 permanent vid 1   # S281
bridge mdb add dev "$BRIDGE" port L7-SW-0-p3 grp 91:E0:F0:00:01:1A permanent vid 1   # S282
bridge mdb add dev "$BRIDGE" port L7-SW-0-p1 grp 91:E0:F0:00:01:1B permanent vid 1   # S283
bridge mdb add dev "$BRIDGE" port L7-SW-0-p1 grp 91:E0:F0:00:01:1C permanent vid 1   # S284
bridge mdb add dev "$BRIDGE" port L7-SW-0-p3 grp 91:E0:F0:00:01:1D permanent vid 1   # S285
bridge mdb add dev "$BRIDGE" port L7-SW-0-p3 grp 91:E0:F0:00:01:1E permanent vid 1   # S286
bridge mdb add dev "$BRIDGE" port L7-SW-0-p1 grp 91:E0:F0:00:01:1F permanent vid 1   # S287
bridge mdb add dev "$BRIDGE" port L7-SW-0-p1 grp 91:E0:F0:00:01:20 permanent vid 1   # S288
bridge mdb add dev "$BRIDGE" port L7-SW-0-p6 grp 91:E0:F0:00:01:21 permanent vid 1   # S289
bridge mdb add dev "$BRIDGE" port L7-SW-0-p1 grp 91:E0:F0:00:01:22 permanent vid 1   # S290
bridge mdb add dev "$BRIDGE" port L7-SW-0-p1 grp 91:E0:F0:00:01:23 permanent vid 1   # S291
bridge mdb add dev "$BRIDGE" port L7-SW-0-p6 grp 91:E0:F0:00:01:24 permanent vid 1   # S292
bridge mdb add dev "$BRIDGE" port L7-SW-0-p1 grp 91:E0:F0:00:01:25 permanent vid 1   # S293
bridge mdb add dev "$BRIDGE" port L7-SW-0-p1 grp 91:E0:F0:00:01:26 permanent vid 1   # S294
bridge mdb add dev "$BRIDGE" port L7-SW-0-p6 grp 91:E0:F0:00:01:27 permanent vid 1   # S295
bridge mdb add dev "$BRIDGE" port L7-SW-0-p1 grp 91:E0:F0:00:01:28 permanent vid 1   # S296
bridge mdb add dev "$BRIDGE" port L7-SW-0-p11 grp 91:E0:F0:00:01:29 permanent vid 1   # S297
bridge mdb add dev "$BRIDGE" port L7-SW-0-p1 grp 91:E0:F0:00:01:2A permanent vid 1   # S298
bridge mdb add dev "$BRIDGE" port L7-SW-0-p9 grp 91:E0:F0:00:01:2C permanent vid 1   # S300
bridge mdb add dev "$BRIDGE" port L7-SW-0-p11 grp 91:E0:F0:00:01:2D permanent vid 1   # S301
bridge mdb add dev "$BRIDGE" port L7-SW-0-p1 grp 91:E0:F0:00:01:2E permanent vid 1   # S302
bridge mdb add dev "$BRIDGE" port L7-SW-0-p11 grp 91:E0:F0:00:01:2F permanent vid 1   # S303
bridge mdb add dev "$BRIDGE" port L7-SW-0-p11 grp 91:E0:F0:00:01:30 permanent vid 1   # S304
bridge mdb add dev "$BRIDGE" port L7-SW-0-p1 grp 91:E0:F0:00:01:31 permanent vid 1   # S305
bridge mdb add dev "$BRIDGE" port L7-SW-0-p1 grp 91:E0:F0:00:01:32 permanent vid 1   # S306
bridge mdb add dev "$BRIDGE" port L7-SW-0-p1 grp 91:E0:F0:00:01:33 permanent vid 1   # S307
bridge mdb add dev "$BRIDGE" port L7-SW-0-p4 grp 91:E0:F0:00:01:34 permanent vid 1   # S308
bridge mdb add dev "$BRIDGE" port L7-SW-0-p1 grp 91:E0:F0:00:01:35 permanent vid 1   # S309
bridge mdb add dev "$BRIDGE" port L7-SW-0-p6 grp 91:E0:F0:00:01:36 permanent vid 1   # S310
bridge mdb add dev "$BRIDGE" port L7-SW-0-p1 grp 91:E0:F0:00:01:37 permanent vid 1   # S311
bridge mdb add dev "$BRIDGE" port L7-SW-0-p5 grp 91:E0:F0:00:01:79 permanent vid 1   # S377
bridge mdb add dev "$BRIDGE" port L7-SW-0-p1 grp 91:E0:F0:00:01:7A permanent vid 1   # S378
bridge mdb add dev "$BRIDGE" port L7-SW-0-p5 grp 91:E0:F0:00:01:7B permanent vid 1   # S379
bridge mdb add dev "$BRIDGE" port L7-SW-0-p5 grp 91:E0:F0:00:01:7C permanent vid 1   # S380
bridge mdb add dev "$BRIDGE" port L7-SW-0-p1 grp 91:E0:F0:00:01:80 permanent vid 1   # S384

# L7-SW-1
bridge vlan add dev L7-SW-1-p0 vid 1
bridge vlan add dev L7-SW-1-p1 vid 1
bridge vlan add dev L7-SW-1-p3 vid 1
bridge vlan add dev L7-SW-1-p6 vid 1
bridge vlan add dev L7-SW-1-p7 vid 1
bridge mdb add dev "$BRIDGE" port L7-SW-1-p6 grp 91:E0:F0:00:01:10 permanent vid 1   # S272
bridge mdb add dev "$BRIDGE" port L7-SW-1-p1 grp 91:E0:F0:00:01:11 permanent vid 1   # S273
bridge mdb add dev "$BRIDGE" port L7-SW-1-p6 grp 91:E0:F0:00:01:12 permanent vid 1   # S274
bridge mdb add dev "$BRIDGE" port L7-SW-1-p6 grp 91:E0:F0:00:01:13 permanent vid 1   # S275
bridge mdb add dev "$BRIDGE" port L7-SW-1-p7 grp 91:E0:F0:00:01:14 permanent vid 1   # S276
bridge mdb add dev "$BRIDGE" port L7-SW-1-p6 grp 91:E0:F0:00:01:15 permanent vid 1   # S277
bridge mdb add dev "$BRIDGE" port L7-SW-1-p6 grp 91:E0:F0:00:01:17 permanent vid 1   # S279
bridge mdb add dev "$BRIDGE" port L7-SW-1-p7 grp 91:E0:F0:00:01:18 permanent vid 1   # S280
bridge mdb add dev "$BRIDGE" port L7-SW-1-p6 grp 91:E0:F0:00:01:19 permanent vid 1   # S281
bridge mdb add dev "$BRIDGE" port L7-SW-1-p7 grp 91:E0:F0:00:01:1A permanent vid 1   # S282
bridge mdb add dev "$BRIDGE" port L7-SW-1-p6 grp 91:E0:F0:00:01:1B permanent vid 1   # S283
bridge mdb add dev "$BRIDGE" port L7-SW-1-p6 grp 91:E0:F0:00:01:1C permanent vid 1   # S284
bridge mdb add dev "$BRIDGE" port L7-SW-1-p7 grp 91:E0:F0:00:01:1D permanent vid 1   # S285
bridge mdb add dev "$BRIDGE" port L7-SW-1-p7 grp 91:E0:F0:00:01:1E permanent vid 1   # S286
bridge mdb add dev "$BRIDGE" port L7-SW-1-p6 grp 91:E0:F0:00:01:1F permanent vid 1   # S287
bridge mdb add dev "$BRIDGE" port L7-SW-1-p6 grp 91:E0:F0:00:01:20 permanent vid 1   # S288
bridge mdb add dev "$BRIDGE" port L7-SW-1-p6 grp 91:E0:F0:00:01:21 permanent vid 1   # S289
bridge mdb add dev "$BRIDGE" port L7-SW-1-p6 grp 91:E0:F0:00:01:22 permanent vid 1   # S290

# L7-SW-2
bridge vlan add dev L7-SW-2-p0 vid 1
bridge vlan add dev L7-SW-2-p1 vid 1
bridge vlan add dev L7-SW-2-p3 vid 1
bridge vlan add dev L7-SW-2-p4 vid 1
bridge vlan add dev L7-SW-2-p5 vid 1
bridge vlan add dev L7-SW-2-p7 vid 1
bridge mdb add dev "$BRIDGE" port L7-SW-2-p4 grp 91:E0:F0:00:01:14 permanent vid 1   # S276
bridge mdb add dev "$BRIDGE" port L7-SW-2-p5 grp 91:E0:F0:00:01:15 permanent vid 1   # S277
bridge mdb add dev "$BRIDGE" port L7-SW-2-p4 grp 91:E0:F0:00:01:16 permanent vid 1   # S278
bridge mdb add dev "$BRIDGE" port L7-SW-2-p5 grp 91:E0:F0:00:01:17 permanent vid 1   # S279
bridge mdb add dev "$BRIDGE" port L7-SW-2-p4 grp 91:E0:F0:00:01:18 permanent vid 1   # S280
bridge mdb add dev "$BRIDGE" port L7-SW-2-p5 grp 91:E0:F0:00:01:19 permanent vid 1   # S281
bridge mdb add dev "$BRIDGE" port L7-SW-2-p7 grp 91:E0:F0:00:01:1A permanent vid 1   # S282
bridge mdb add dev "$BRIDGE" port L7-SW-2-p5 grp 91:E0:F0:00:01:1B permanent vid 1   # S283
bridge mdb add dev "$BRIDGE" port L7-SW-2-p5 grp 91:E0:F0:00:01:1C permanent vid 1   # S284
bridge mdb add dev "$BRIDGE" port L7-SW-2-p7 grp 91:E0:F0:00:01:1D permanent vid 1   # S285
bridge mdb add dev "$BRIDGE" port L7-SW-2-p7 grp 91:E0:F0:00:01:1E permanent vid 1   # S286
bridge mdb add dev "$BRIDGE" port L7-SW-2-p5 grp 91:E0:F0:00:01:1F permanent vid 1   # S287
bridge mdb add dev "$BRIDGE" port L7-SW-2-p5 grp 91:E0:F0:00:01:20 permanent vid 1   # S288
bridge mdb add dev "$BRIDGE" port L7-SW-2-p5 grp 91:E0:F0:00:01:21 permanent vid 1   # S289
bridge mdb add dev "$BRIDGE" port L7-SW-2-p5 grp 91:E0:F0:00:01:22 permanent vid 1   # S290

# L7-SW-3
bridge vlan add dev L7-SW-3-p0 vid 1
bridge vlan add dev L7-SW-3-p1 vid 1
bridge vlan add dev L7-SW-3-p3 vid 1
bridge vlan add dev L7-SW-3-p5 vid 1
bridge vlan add dev L7-SW-3-p7 vid 1
bridge mdb add dev "$BRIDGE" port L7-SW-3-p1 grp 91:E0:F0:00:01:1A permanent vid 1   # S282
bridge mdb add dev "$BRIDGE" port L7-SW-3-p5 grp 91:E0:F0:00:01:1B permanent vid 1   # S283
bridge mdb add dev "$BRIDGE" port L7-SW-3-p5 grp 91:E0:F0:00:01:1C permanent vid 1   # S284
bridge mdb add dev "$BRIDGE" port L7-SW-3-p7 grp 91:E0:F0:00:01:1D permanent vid 1   # S285
bridge mdb add dev "$BRIDGE" port L7-SW-3-p7 grp 91:E0:F0:00:01:1E permanent vid 1   # S286
bridge mdb add dev "$BRIDGE" port L7-SW-3-p5 grp 91:E0:F0:00:01:1F permanent vid 1   # S287
bridge mdb add dev "$BRIDGE" port L7-SW-3-p5 grp 91:E0:F0:00:01:20 permanent vid 1   # S288
bridge mdb add dev "$BRIDGE" port L7-SW-3-p5 grp 91:E0:F0:00:01:21 permanent vid 1   # S289
bridge mdb add dev "$BRIDGE" port L7-SW-3-p5 grp 91:E0:F0:00:01:22 permanent vid 1   # S290

# L7-SW-4
bridge vlan add dev L7-SW-4-p0 vid 1
bridge vlan add dev L7-SW-4-p1 vid 1
bridge vlan add dev L7-SW-4-p3 vid 1
bridge vlan add dev L7-SW-4-p4 vid 1
bridge vlan add dev L7-SW-4-p5 vid 1
bridge mdb add dev "$BRIDGE" port L7-SW-4-p1 grp 91:E0:F0:00:01:1D permanent vid 1   # S285
bridge mdb add dev "$BRIDGE" port L7-SW-4-p3 grp 91:E0:F0:00:01:1E permanent vid 1   # S286
bridge mdb add dev "$BRIDGE" port L7-SW-4-p5 grp 91:E0:F0:00:01:1F permanent vid 1   # S287
bridge mdb add dev "$BRIDGE" port L7-SW-4-p5 grp 91:E0:F0:00:01:20 permanent vid 1   # S288
bridge mdb add dev "$BRIDGE" port L7-SW-4-p5 grp 91:E0:F0:00:01:21 permanent vid 1   # S289
bridge mdb add dev "$BRIDGE" port L7-SW-4-p5 grp 91:E0:F0:00:01:22 permanent vid 1   # S290

# L7-SW-5
bridge vlan add dev L7-SW-5-p1 vid 1
bridge vlan add dev L7-SW-5-p2 vid 1
bridge vlan add dev L7-SW-5-p3 vid 1
bridge vlan add dev L7-SW-5-p4 vid 1
bridge mdb add dev "$BRIDGE" port L7-SW-5-p4 grp 91:E0:F0:00:01:23 permanent vid 1   # S291
bridge mdb add dev "$BRIDGE" port L7-SW-5-p4 grp 91:E0:F0:00:01:24 permanent vid 1   # S292
bridge mdb add dev "$BRIDGE" port L7-SW-5-p4 grp 91:E0:F0:00:01:25 permanent vid 1   # S293

# L7-SW-6
bridge vlan add dev L7-SW-6-p0 vid 1
bridge vlan add dev L7-SW-6-p1 vid 1
bridge vlan add dev L7-SW-6-p2 vid 1
bridge vlan add dev L7-SW-6-p3 vid 1
bridge vlan add dev L7-SW-6-p4 vid 1
bridge mdb add dev "$BRIDGE" port L7-SW-6-p4 grp 91:E0:F0:00:01:23 permanent vid 1   # S291
bridge mdb add dev "$BRIDGE" port L7-SW-6-p4 grp 91:E0:F0:00:01:24 permanent vid 1   # S292
bridge mdb add dev "$BRIDGE" port L7-SW-6-p4 grp 91:E0:F0:00:01:25 permanent vid 1   # S293
bridge mdb add dev "$BRIDGE" port L7-SW-6-p4 grp 91:E0:F0:00:01:26 permanent vid 1   # S294
bridge mdb add dev "$BRIDGE" port L7-SW-6-p4 grp 91:E0:F0:00:01:27 permanent vid 1   # S295
bridge mdb add dev "$BRIDGE" port L7-SW-6-p4 grp 91:E0:F0:00:01:28 permanent vid 1   # S296

# L7-SW-7
bridge vlan add dev L7-SW-7-p0 vid 1
bridge vlan add dev L7-SW-7-p1 vid 1
bridge vlan add dev L7-SW-7-p3 vid 1
bridge vlan add dev L7-SW-7-p4 vid 1
bridge vlan add dev L7-SW-7-p6 vid 1
bridge vlan add dev L7-SW-7-p7 vid 1
bridge mdb add dev "$BRIDGE" port L7-SW-7-p4 grp 91:E0:F0:00:01:23 permanent vid 1   # S291
bridge mdb add dev "$BRIDGE" port L7-SW-7-p4 grp 91:E0:F0:00:01:24 permanent vid 1   # S292
bridge mdb add dev "$BRIDGE" port L7-SW-7-p4 grp 91:E0:F0:00:01:25 permanent vid 1   # S293
bridge mdb add dev "$BRIDGE" port L7-SW-7-p4 grp 91:E0:F0:00:01:26 permanent vid 1   # S294
bridge mdb add dev "$BRIDGE" port L7-SW-7-p4 grp 91:E0:F0:00:01:27 permanent vid 1   # S295
bridge mdb add dev "$BRIDGE" port L7-SW-7-p4 grp 91:E0:F0:00:01:28 permanent vid 1   # S296
bridge mdb add dev "$BRIDGE" port L7-SW-7-p6 grp 91:E0:F0:00:01:29 permanent vid 1   # S297
bridge mdb add dev "$BRIDGE" port L7-SW-7-p4 grp 91:E0:F0:00:01:2A permanent vid 1   # S298
bridge mdb add dev "$BRIDGE" port L7-SW-7-p6 grp 91:E0:F0:00:01:2B permanent vid 1   # S299
bridge mdb add dev "$BRIDGE" port L7-SW-7-p4 grp 91:E0:F0:00:01:2C permanent vid 1   # S300
bridge mdb add dev "$BRIDGE" port L7-SW-7-p6 grp 91:E0:F0:00:01:2D permanent vid 1   # S301
bridge mdb add dev "$BRIDGE" port L7-SW-7-p4 grp 91:E0:F0:00:01:2E permanent vid 1   # S302

# L7-SW-8
bridge vlan add dev L7-SW-8-p0 vid 1
bridge vlan add dev L7-SW-8-p1 vid 1
bridge vlan add dev L7-SW-8-p2 vid 1
bridge vlan add dev L7-SW-8-p3 vid 1
bridge vlan add dev L7-SW-8-p4 vid 1
bridge mdb add dev "$BRIDGE" port L7-SW-8-p4 grp 91:E0:F0:00:01:23 permanent vid 1   # S291
bridge mdb add dev "$BRIDGE" port L7-SW-8-p4 grp 91:E0:F0:00:01:24 permanent vid 1   # S292
bridge mdb add dev "$BRIDGE" port L7-SW-8-p4 grp 91:E0:F0:00:01:25 permanent vid 1   # S293
bridge mdb add dev "$BRIDGE" port L7-SW-8-p4 grp 91:E0:F0:00:01:26 permanent vid 1   # S294
bridge mdb add dev "$BRIDGE" port L7-SW-8-p4 grp 91:E0:F0:00:01:27 permanent vid 1   # S295
bridge mdb add dev "$BRIDGE" port L7-SW-8-p4 grp 91:E0:F0:00:01:28 permanent vid 1   # S296
bridge mdb add dev "$BRIDGE" port L7-SW-8-p0 grp 91:E0:F0:00:01:29 permanent vid 1   # S297
bridge mdb add dev "$BRIDGE" port L7-SW-8-p4 grp 91:E0:F0:00:01:2A permanent vid 1   # S298
bridge mdb add dev "$BRIDGE" port L7-SW-8-p4 grp 91:E0:F0:00:01:2C permanent vid 1   # S300
bridge mdb add dev "$BRIDGE" port L7-SW-8-p0 grp 91:E0:F0:00:01:2D permanent vid 1   # S301
bridge mdb add dev "$BRIDGE" port L7-SW-8-p4 grp 91:E0:F0:00:01:2E permanent vid 1   # S302
bridge mdb add dev "$BRIDGE" port L7-SW-8-p1 grp 91:E0:F0:00:01:2F permanent vid 1   # S303
bridge mdb add dev "$BRIDGE" port L7-SW-8-p3 grp 91:E0:F0:00:01:30 permanent vid 1   # S304
bridge mdb add dev "$BRIDGE" port L7-SW-8-p4 grp 91:E0:F0:00:01:31 permanent vid 1   # S305
bridge mdb add dev "$BRIDGE" port L7-SW-8-p4 grp 91:E0:F0:00:01:32 permanent vid 1   # S306
bridge mdb add dev "$BRIDGE" port L7-SW-8-p4 grp 91:E0:F0:00:01:33 permanent vid 1   # S307

# L8-SW-0
bridge vlan add dev L8-SW-0-p0 vid 1
bridge vlan add dev L8-SW-0-p1 vid 1
bridge vlan add dev L8-SW-0-p3 vid 1
bridge vlan add dev L8-SW-0-p4 vid 1
bridge vlan add dev L8-SW-0-p6 vid 1
bridge vlan add dev L8-SW-0-p9 vid 1
bridge vlan add dev L8-SW-0-p11 vid 1
bridge mdb add dev "$BRIDGE" port L8-SW-0-p1 grp 91:E0:F0:00:01:38 permanent vid 1   # S312
bridge mdb add dev "$BRIDGE" port L8-SW-0-p1 grp 91:E0:F0:00:01:39 permanent vid 1   # S313
bridge mdb add dev "$BRIDGE" port L8-SW-0-p0 grp 91:E0:F0:00:01:3A permanent vid 1   # S314
bridge mdb add dev "$BRIDGE" port L8-SW-0-p0 grp 91:E0:F0:00:01:3B permanent vid 1   # S315
bridge mdb add dev "$BRIDGE" port L8-SW-0-p0 grp 91:E0:F0:00:01:3C permanent vid 1   # S316
bridge mdb add dev "$BRIDGE" port L8-SW-0-p1 grp 91:E0:F0:00:01:3D permanent vid 1   # S317
bridge mdb add dev "$BRIDGE" port L8-SW-0-p0 grp 91:E0:F0:00:01:3E permanent vid 1   # S318
bridge mdb add dev "$BRIDGE" port L8-SW-0-p11 grp 91:E0:F0:00:01:40 permanent vid 1   # S320
bridge mdb add dev "$BRIDGE" port L8-SW-0-p1 grp 91:E0:F0:00:01:41 permanent vid 1   # S321
bridge mdb add dev "$BRIDGE" port L8-SW-0-p0 grp 91:E0:F0:00:01:42 permanent vid 1   # S322
bridge mdb add dev "$BRIDGE" port L8-SW-0-p1 grp 91:E0:F0:00:01:43 permanent vid 1   # S323
bridge mdb add dev "$BRIDGE" port L8-SW-0-p0 grp 91:E0:F0:00:01:44 permanent vid 1   # S324
bridge mdb add dev "$BRIDGE" port L8-SW-0-p0 grp 91:E0:F0:00:01:45 permanent vid 1   # S325
bridge mdb add dev "$BRIDGE" port L8-SW-0-p1 grp 91:E0:F0:00:01:46 permanent vid 1   # S326
bridge mdb add dev "$BRIDGE" port L8-SW-0-p1 grp 91:E0:F0:00:01:47 permanent vid 1   # S327
bridge mdb add dev "$BRIDGE" port L8-SW-0-p0 grp 91:E0:F0:00:01:48 permanent vid 1   # S328
bridge mdb add dev "$BRIDGE" port L8-SW-0-p0 grp 91:E0:F0:00:01:49 permanent vid 1   # S329
bridge mdb add dev "$BRIDGE" port L8-SW-0-p0 grp 91:E0:F0:00:01:4A permanent vid 1   # S330
bridge mdb add dev "$BRIDGE" port L8-SW-0-p9 grp 91:E0:F0:00:01:4B permanent vid 1   # S331
bridge mdb add dev "$BRIDGE" port L8-SW-0-p0 grp 91:E0:F0:00:01:4C permanent vid 1   # S332
bridge mdb add dev "$BRIDGE" port L8-SW-0-p11 grp 91:E0:F0:00:01:4E permanent vid 1   # S334
bridge mdb add dev "$BRIDGE" port L8-SW-0-p9 grp 91:E0:F0:00:01:4F permanent vid 1   # S335
bridge mdb add dev "$BRIDGE" port L8-SW-0-p0 grp 91:E0:F0:00:01:50 permanent vid 1   # S336
bridge mdb add dev "$BRIDGE" port L8-SW-0-p9 grp 91:E0:F0:00:01:51 permanent vid 1   # S337
bridge mdb add dev "$BRIDGE" port L8-SW-0-p0 grp 91:E0:F0:00:01:52 permanent vid 1   # S338
bridge mdb add dev "$BRIDGE" port L8-SW-0-p0 grp 91:E0:F0:00:01:53 permanent vid 1   # S339
bridge mdb add dev "$BRIDGE" port L8-SW-0-p0 grp 91:E0:F0:00:01:54 permanent vid 1   # S340
bridge mdb add dev "$BRIDGE" port L8-SW-0-p9 grp 91:E0:F0:00:01:55 permanent vid 1   # S341
bridge mdb add dev "$BRIDGE" port L8-SW-0-p0 grp 91:E0:F0:00:01:56 permanent vid 1   # S342
bridge mdb add dev "$BRIDGE" port L8-SW-0-p0 grp 91:E0:F0:00:01:57 permanent vid 1   # S343
bridge mdb add dev "$BRIDGE" port L8-SW-0-p9 grp 91:E0:F0:00:01:58 permanent vid 1   # S344
bridge mdb add dev "$BRIDGE" port L8-SW-0-p9 grp 91:E0:F0:00:01:59 permanent vid 1   # S345
bridge mdb add dev "$BRIDGE" port L8-SW-0-p0 grp 91:E0:F0:00:01:5A permanent vid 1   # S346
bridge mdb add dev "$BRIDGE" port L8-SW-0-p0 grp 91:E0:F0:00:01:5B permanent vid 1   # S347
bridge mdb add dev "$BRIDGE" port L8-SW-0-p0 grp 91:E0:F0:00:01:5C permanent vid 1   # S348
bridge mdb add dev "$BRIDGE" port L8-SW-0-p4 grp 91:E0:F0:00:01:5D permanent vid 1   # S349
bridge mdb add dev "$BRIDGE" port L8-SW-0-p0 grp 91:E0:F0:00:01:5E permanent vid 1   # S350
bridge mdb add dev "$BRIDGE" port L8-SW-0-p6 grp 91:E0:F0:00:01:5F permanent vid 1   # S351
bridge mdb add dev "$BRIDGE" port L8-SW-0-p0 grp 91:E0:F0:00:01:60 permanent vid 1   # S352
bridge mdb add dev "$BRIDGE" port L8-SW-0-p0 grp 91:E0:F0:00:01:7C permanent vid 1   # S380
bridge mdb add dev "$BRIDGE" port L8-SW-0-p3 grp 91:E0:F0:00:01:7D permanent vid 1   # S381
bridge mdb add dev "$BRIDGE" port L8-SW-0-p0 grp 91:E0:F0:00:01:7E permanent vid 1   # S382
bridge mdb add dev "$BRIDGE" port L8-SW-0-p3 grp 91:E0:F0:00:01:7F permanent vid 1   # S383
bridge mdb add dev "$BRIDGE" port L8-SW-0-p3 grp 91:E0:F0:00:01:80 permanent vid 1   # S384

# L8-SW-1
bridge vlan add dev L8-SW-1-p0 vid 1
bridge vlan add dev L8-SW-1-p1 vid 1
bridge vlan add dev L8-SW-1-p2 vid 1
bridge vlan add dev L8-SW-1-p3 vid 1
bridge vlan add dev L8-SW-1-p5 vid 1
bridge mdb add dev "$BRIDGE" port L8-SW-1-p3 grp 91:E0:F0:00:01:38 permanent vid 1   # S312
bridge mdb add dev "$BRIDGE" port L8-SW-1-p1 grp 91:E0:F0:00:01:39 permanent vid 1   # S313
bridge mdb add dev "$BRIDGE" port L8-SW-1-p2 grp 91:E0:F0:00:01:3A permanent vid 1   # S314
bridge mdb add dev "$BRIDGE" port L8-SW-1-p2 grp 91:E0:F0:00:01:3B permanent vid 1   # S315
bridge mdb add dev "$BRIDGE" port L8-SW-1-p2 grp 91:E0:F0:00:01:3C permanent vid 1   # S316
bridge mdb add dev "$BRIDGE" port L8-SW-1-p5 grp 91:E0:F0:00:01:3D permanent vid 1   # S317
bridge mdb add dev "$BRIDGE" port L8-SW-1-p2 grp 91:E0:F0:00:01:3E permanent vid 1   # S318
bridge mdb add dev "$BRIDGE" port L8-SW-1-p2 grp 91:E0:F0:00:01:40 permanent vid 1   # S320
bridge mdb add dev "$BRIDGE" port L8-SW-1-p5 grp 91:E0:F0:00:01:41 permanent vid 1   # S321
bridge mdb add dev "$BRIDGE" port L8-SW-1-p2 grp 91:E0:F0:00:01:42 permanent vid 1   # S322
bridge mdb add dev "$BRIDGE" port L8-SW-1-p5 grp 91:E0:F0:00:01:43 permanent vid 1   # S323
bridge mdb add dev "$BRIDGE" port L8-SW-1-p2 grp 91:E0:F0:00:01:44 permanent vid 1   # S324
bridge mdb add dev "$BRIDGE" port L8-SW-1-p2 grp 91:E0:F0:00:01:45 permanent vid 1   # S325
bridge mdb add dev "$BRIDGE" port L8-SW-1-p5 grp 91:E0:F0:00:01:46 permanent vid 1   # S326
bridge mdb add dev "$BRIDGE" port L8-SW-1-p5 grp 91:E0:F0:00:01:47 permanent vid 1   # S327
bridge mdb add dev "$BRIDGE" port L8-SW-1-p2 grp 91:E0:F0:00:01:48 permanent vid 1   # S328
bridge mdb add dev "$BRIDGE" port L8-SW-1-p2 grp 91:E0:F0:00:01:49 permanent vid 1   # S329
bridge mdb add dev "$BRIDGE" port L8-SW-1-p2 grp 91:E0:F0:00:01:4A permanent vid 1   # S330

# L8-SW-2
bridge vlan add dev L8-SW-2-p0 vid 1
bridge vlan add dev L8-SW-2-p1 vid 1
bridge vlan add dev L8-SW-2-p3 vid 1
bridge vlan add dev L8-SW-2-p4 vid 1
bridge vlan add dev L8-SW-2-p5 vid 1
bridge vlan add dev L8-SW-2-p7 vid 1
bridge mdb add dev "$BRIDGE" port L8-SW-2-p0 grp 91:E0:F0:00:01:3D permanent vid 1   # S317
bridge mdb add dev "$BRIDGE" port L8-SW-2-p7 grp 91:E0:F0:00:01:3E permanent vid 1   # S318
bridge mdb add dev "$BRIDGE" port L8-SW-2-p0 grp 91:E0:F0:00:01:3F permanent vid 1   # S319
bridge mdb add dev "$BRIDGE" port L8-SW-2-p7 grp 91:E0:F0:00:01:40 permanent vid 1   # S320
bridge mdb add dev "$BRIDGE" port L8-SW-2-p0 grp 91:E0:F0:00:01:41 permanent vid 1   # S321
bridge mdb add dev "$BRIDGE" port L8-SW-2-p7 grp 91:E0:F0:00:01:42 permanent vid 1   # S322
bridge mdb add dev "$BRIDGE" port L8-SW-2-p5 grp 91:E0:F0:00:01:43 permanent vid 1   # S323
bridge mdb add dev "$BRIDGE" port L8-SW-2-p7 grp 91:E0:F0:00:01:44 permanent vid 1   # S324
bridge mdb add dev "$BRIDGE" port L8-SW-2-p7 grp 91:E0:F0:00:01:45 permanent vid 1   # S325
bridge mdb add dev "$BRIDGE" port L8-SW-2-p5 grp 91:E0:F0:00:01:46 permanent vid 1   # S326
bridge mdb add dev "$BRIDGE" port L8-SW-2-p5 grp 91:E0:F0:00:01:47 permanent vid 1   # S327
bridge mdb add dev "$BRIDGE" port L8-SW-2-p7 grp 91:E0:F0:00:01:48 permanent vid 1   # S328
bridge mdb add dev "$BRIDGE" port L8-SW-2-p7 grp 91:E0:F0:00:01:49 permanent vid 1   # S329
bridge mdb add dev "$BRIDGE" port L8-SW-2-p7 grp 91:E0:F0:00:01:4A permanent vid 1   # S330

# L8-SW-3
bridge vlan add dev L8-SW-3-p0 vid 1
bridge vlan add dev L8-SW-3-p1 vid 1
bridge vlan add dev L8-SW-3-p3 vid 1
bridge vlan add dev L8-SW-3-p5 vid 1
bridge vlan add dev L8-SW-3-p7 vid 1
bridge mdb add dev "$BRIDGE" port L8-SW-3-p3 grp 91:E0:F0:00:01:43 permanent vid 1   # S323
bridge mdb add dev "$BRIDGE" port L8-SW-3-p7 grp 91:E0:F0:00:01:44 permanent vid 1   # S324
bridge mdb add dev "$BRIDGE" port L8-SW-3-p7 grp 91:E0:F0:00:01:45 permanent vid 1   # S325
bridge mdb add dev "$BRIDGE" port L8-SW-3-p5 grp 91:E0:F0:00:01:46 permanent vid 1   # S326
bridge mdb add dev "$BRIDGE" port L8-SW-3-p5 grp 91:E0:F0:00:01:47 permanent vid 1   # S327
bridge mdb add dev "$BRIDGE" port L8-SW-3-p7 grp 91:E0:F0:00:01:48 permanent vid 1   # S328
bridge mdb add dev "$BRIDGE" port L8-SW-3-p7 grp 91:E0:F0:00:01:49 permanent vid 1   # S329
bridge mdb add dev "$BRIDGE" port L8-SW-3-p7 grp 91:E0:F0:00:01:4A permanent vid 1   # S330

# L8-SW-4
bridge vlan add dev L8-SW-4-p0 vid 1
bridge vlan add dev L8-SW-4-p1 vid 1
bridge vlan add dev L8-SW-4-p3 vid 1
bridge vlan add dev L8-SW-4-p7 vid 1
bridge mdb add dev "$BRIDGE" port L8-SW-4-p3 grp 91:E0:F0:00:01:46 permanent vid 1   # S326
bridge mdb add dev "$BRIDGE" port L8-SW-4-p1 grp 91:E0:F0:00:01:47 permanent vid 1   # S327
bridge mdb add dev "$BRIDGE" port L8-SW-4-p7 grp 91:E0:F0:00:01:48 permanent vid 1   # S328
bridge mdb add dev "$BRIDGE" port L8-SW-4-p7 grp 91:E0:F0:00:01:49 permanent vid 1   # S329
bridge mdb add dev "$BRIDGE" port L8-SW-4-p7 grp 91:E0:F0:00:01:4A permanent vid 1   # S330

# L8-SW-5
bridge vlan add dev L8-SW-5-p0 vid 1
bridge vlan add dev L8-SW-5-p1 vid 1
bridge vlan add dev L8-SW-5-p3 vid 1
bridge vlan add dev L8-SW-5-p6 vid 1
bridge vlan add dev L8-SW-5-p7 vid 1
bridge mdb add dev "$BRIDGE" port L8-SW-5-p7 grp 91:E0:F0:00:01:4B permanent vid 1   # S331
bridge mdb add dev "$BRIDGE" port L8-SW-5-p0 grp 91:E0:F0:00:01:4C permanent vid 1   # S332
bridge mdb add dev "$BRIDGE" port L8-SW-5-p7 grp 91:E0:F0:00:01:4D permanent vid 1   # S333
bridge mdb add dev "$BRIDGE" port L8-SW-5-p0 grp 91:E0:F0:00:01:4E permanent vid 1   # S334
bridge mdb add dev "$BRIDGE" port L8-SW-5-p7 grp 91:E0:F0:00:01:4F permanent vid 1   # S335
bridge mdb add dev "$BRIDGE" port L8-SW-5-p0 grp 91:E0:F0:00:01:50 permanent vid 1   # S336

# L8-SW-6
bridge vlan add dev L8-SW-6-p0 vid 1
bridge vlan add dev L8-SW-6-p1 vid 1
bridge vlan add dev L8-SW-6-p2 vid 1
bridge vlan add dev L8-SW-6-p3 vid 1
bridge vlan add dev L8-SW-6-p4 vid 1
bridge mdb add dev "$BRIDGE" port L8-SW-6-p4 grp 91:E0:F0:00:01:4B permanent vid 1   # S331
bridge mdb add dev "$BRIDGE" port L8-SW-6-p0 grp 91:E0:F0:00:01:4C permanent vid 1   # S332
bridge mdb add dev "$BRIDGE" port L8-SW-6-p0 grp 91:E0:F0:00:01:4E permanent vid 1   # S334
bridge mdb add dev "$BRIDGE" port L8-SW-6-p4 grp 91:E0:F0:00:01:4F permanent vid 1   # S335
bridge mdb add dev "$BRIDGE" port L8-SW-6-p0 grp 91:E0:F0:00:01:50 permanent vid 1   # S336
bridge mdb add dev "$BRIDGE" port L8-SW-6-p3 grp 91:E0:F0:00:01:51 permanent vid 1   # S337
bridge mdb add dev "$BRIDGE" port L8-SW-6-p0 grp 91:E0:F0:00:01:52 permanent vid 1   # S338
bridge mdb add dev "$BRIDGE" port L8-SW-6-p0 grp 91:E0:F0:00:01:53 permanent vid 1   # S339

# L8-SW-7
bridge vlan add dev L8-SW-7-p0 vid 1
bridge vlan add dev L8-SW-7-p1 vid 1
bridge vlan add dev L8-SW-7-p2 vid 1
bridge vlan add dev L8-SW-7-p3 vid 1
bridge vlan add dev L8-SW-7-p4 vid 1
bridge mdb add dev "$BRIDGE" port L8-SW-7-p4 grp 91:E0:F0:00:01:4B permanent vid 1   # S331
bridge mdb add dev "$BRIDGE" port L8-SW-7-p0 grp 91:E0:F0:00:01:4C permanent vid 1   # S332
bridge mdb add dev "$BRIDGE" port L8-SW-7-p0 grp 91:E0:F0:00:01:4E permanent vid 1   # S334
bridge mdb add dev "$BRIDGE" port L8-SW-7-p4 grp 91:E0:F0:00:01:4F permanent vid 1   # S335
bridge mdb add dev "$BRIDGE" port L8-SW-7-p0 grp 91:E0:F0:00:01:50 permanent vid 1   # S336
bridge mdb add dev "$BRIDGE" port L8-SW-7-p4 grp 91:E0:F0:00:01:51 permanent vid 1   # S337
bridge mdb add dev "$BRIDGE" port L8-SW-7-p0 grp 91:E0:F0:00:01:52 permanent vid 1   # S338
bridge mdb add dev "$BRIDGE" port L8-SW-7-p0 grp 91:E0:F0:00:01:53 permanent vid 1   # S339
bridge mdb add dev "$BRIDGE" port L8-SW-7-p0 grp 91:E0:F0:00:01:54 permanent vid 1   # S340
bridge mdb add dev "$BRIDGE" port L8-SW-7-p3 grp 91:E0:F0:00:01:55 permanent vid 1   # S341
bridge mdb add dev "$BRIDGE" port L8-SW-7-p0 grp 91:E0:F0:00:01:56 permanent vid 1   # S342
bridge mdb add dev "$BRIDGE" port L8-SW-7-p0 grp 91:E0:F0:00:01:57 permanent vid 1   # S343

# L8-SW-8
bridge vlan add dev L8-SW-8-p0 vid 1
bridge vlan add dev L8-SW-8-p1 vid 1
bridge vlan add dev L8-SW-8-p2 vid 1
bridge vlan add dev L8-SW-8-p3 vid 1
bridge vlan add dev L8-SW-8-p4 vid 1
bridge mdb add dev "$BRIDGE" port L8-SW-8-p4 grp 91:E0:F0:00:01:4B permanent vid 1   # S331
bridge mdb add dev "$BRIDGE" port L8-SW-8-p0 grp 91:E0:F0:00:01:4C permanent vid 1   # S332
bridge mdb add dev "$BRIDGE" port L8-SW-8-p0 grp 91:E0:F0:00:01:4E permanent vid 1   # S334
bridge mdb add dev "$BRIDGE" port L8-SW-8-p4 grp 91:E0:F0:00:01:4F permanent vid 1   # S335
bridge mdb add dev "$BRIDGE" port L8-SW-8-p0 grp 91:E0:F0:00:01:50 permanent vid 1   # S336
bridge mdb add dev "$BRIDGE" port L8-SW-8-p4 grp 91:E0:F0:00:01:51 permanent vid 1   # S337
bridge mdb add dev "$BRIDGE" port L8-SW-8-p0 grp 91:E0:F0:00:01:52 permanent vid 1   # S338
bridge mdb add dev "$BRIDGE" port L8-SW-8-p0 grp 91:E0:F0:00:01:53 permanent vid 1   # S339
bridge mdb add dev "$BRIDGE" port L8-SW-8-p0 grp 91:E0:F0:00:01:54 permanent vid 1   # S340
bridge mdb add dev "$BRIDGE" port L8-SW-8-p4 grp 91:E0:F0:00:01:55 permanent vid 1   # S341
bridge mdb add dev "$BRIDGE" port L8-SW-8-p0 grp 91:E0:F0:00:01:56 permanent vid 1   # S342
bridge mdb add dev "$BRIDGE" port L8-SW-8-p0 grp 91:E0:F0:00:01:57 permanent vid 1   # S343
bridge mdb add dev "$BRIDGE" port L8-SW-8-p3 grp 91:E0:F0:00:01:58 permanent vid 1   # S344
bridge mdb add dev "$BRIDGE" port L8-SW-8-p1 grp 91:E0:F0:00:01:59 permanent vid 1   # S345
bridge mdb add dev "$BRIDGE" port L8-SW-8-p0 grp 91:E0:F0:00:01:5A permanent vid 1   # S346
bridge mdb add dev "$BRIDGE" port L8-SW-8-p0 grp 91:E0:F0:00:01:5B permanent vid 1   # S347
bridge mdb add dev "$BRIDGE" port L8-SW-8-p0 grp 91:E0:F0:00:01:5C permanent vid 1   # S348
