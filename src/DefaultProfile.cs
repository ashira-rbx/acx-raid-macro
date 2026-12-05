// The built-in steps of each raid, generated from TinyTask recordings:
// Curse City from ACXMacrov6.rec and ACXNoKeys.rec, Fire Clan from village2chests.rec and village2smallchest.rec.
namespace AcxRaidMacro
{
    static class DefaultProfile
    {
        // Curse City
        public const string Text = @"[section] Stage 1
when=always
enabled=1
down A ; Walk to room 1
wait 1938
hold W 2437
wait 16
up A
wait 203
hold D 828
wait 469
hold W 375
wait 203
hold A 1547
wait 94
hold W 2437
wait 63
hold A 2156
wait fight_s1_r1
hold A 1000 ; Walk to room 2
wait 78
hold W 3859
wait 16
hold W 47
wait fight_s1_r2
down A ; Walk to room 3
wait 922
hold W 2907
wait 31
up A
wait 187
hold D 610
wait 500
hold W 1468
wait 94
hold D 3563
wait 109
hold W 2734
wait 282
hold A 1531
wait 141
hold W 1156
wait fight_s1_r3
press NAV ; Pick the card (menu navigation on)
wait menu_delay
press Right ; The game's update log button
wait menu_delay
press Right ; The card
wait menu_delay
press Enter
wait card_wait
press NAV ; Press Next Stage
wait menu_delay
press NAV
wait menu_delay
press Right ; The game's update log button
wait menu_delay
press Right ; Next Stage
wait menu_delay
press Enter
wait 100
press NAV ; Menu navigation off
wait load_stage

[section] Stage 2
when=always
enabled=1
down A ; Walk to room 1
wait 3141
hold W 1844
wait 15
up A
wait 250
hold D 797
wait 750
hold W 438
wait 312
hold A 1578
wait 266
hold W 2297
wait 718
hold A 2204
wait fight_s2_r1
hold A 969 ; Walk to room 2
wait 281
hold W 4062
wait fight_s2_r2
down A ; Walk to room 3
wait 1687
hold W 2391
wait 31
up A
wait 141
hold D 703
wait 141
hold W 1500
wait 218
down D
wait 3766
down W
wait 78
up D
wait 2438
up W
wait 15
hold A 1563
wait 297
hold W 1078
wait fight_s2_r3
press NAV ; Pick the card (menu navigation on)
wait menu_delay
press Right ; The game's update log button
wait menu_delay
press Right ; The card
wait menu_delay
press Enter
wait card_wait
press NAV ; Press Next Stage
wait menu_delay
press NAV
wait menu_delay
press Right ; The game's update log button
wait menu_delay
press Right ; Next Stage
wait menu_delay
press Enter
wait 100
press NAV ; Menu navigation off
wait load_stage

[section] Stage 3
when=always
enabled=1
down A ; Walk to room 1
wait 1610
hold W 2359
wait 47
up A
wait 203
hold D 797
wait 578
hold W 2703
wait 203
hold A 2469
wait fight_s3_r1
hold A 1032 ; Walk to room 2
wait 343
hold W 4063
wait fight_s3_r2
down A ; Walk to room 3
wait 1282
hold W 2890
wait 32
up A
wait 328
hold D 593
wait 641
hold W 1469
wait 562
hold D 3219
wait 203
hold W 2031
wait 204
hold A 1546
wait 172
hold W 1125
wait fight_s3_r3
press NAV ; Pick the card (menu navigation on)
wait menu_delay
press Right ; The game's update log button
wait menu_delay
press Right ; The card
wait menu_delay
press Enter
wait card_wait
press NAV ; Press Next Stage
wait menu_delay
press NAV
wait menu_delay
press Right ; The game's update log button
wait menu_delay
press Right ; Next Stage
wait menu_delay
press Enter
wait 100
press NAV ; Menu navigation off
wait load_boss

[section] Boss + big and small chest
when=chest:big
enabled=1
down S ; Walk to the boss
wait 1531
down A
wait 3469
up S
wait 31
up A
wait 406
hold D 953
wait 422
hold W 4219
wait 562
hold W 110
wait fight_boss ; Boss fight
press INTERACT e_presses 300 ; Open the big and small chest
wait 2800
click 61.7 55.3 clicks 1100 ; Click to continue
wait 2150
press NAV ; Menu navigation on
wait menu_delay
press Down
wait menu_delay
press Left ; Select Retry
wait menu_delay
press Enter
wait menu_delay
press Up
wait menu_delay
press Right ; Select Retry in the pop-up
wait menu_delay
press Enter
wait 100
press NAV ; Menu navigation off
wait load_retry ; Raid restarts

[section] Boss + small chest
when=chest:small
enabled=1
down S ; Walk to the boss
wait 2485
hold A 2765
wait 63
up S
wait 172
hold D 922
wait 187
hold W 4156
wait fight_boss-6400 ; Boss fight
hold D 718 ; Step over to the small chest
wait 8080
press INTERACT ; Open the small chest
wait 4625
click 79.5 49.9 1 1100 ; Click to continue
wait 6560
press NAV ; Menu navigation on
wait menu_delay
press Right ; Select Retry
wait 2900
press Enter
wait 2800
press Down
wait menu_delay
press Right ; Select Retry in the pop-up
wait menu_delay
press Enter
wait load_retry-2000 ; Raid restarts
press NAV ; Menu navigation off
wait 1700
";

        // Fire Clan
        public const string Fire = @"[section] Stage 1
when=always
enabled=1
hold W 1735 ; Walk to room 1
wait fight_s1_r1
hold W 3703 ; Walk to room 2
wait fight_s1_r2
hold W 3937 ; Walk to room 3
wait fight_s1_r3
press NAV ; Pick the card (menu navigation on)
wait menu_delay
press Right ; The game's update log button
wait menu_delay
press Right ; The card
wait menu_delay
press Enter
wait card_wait
press NAV ; Press Next Stage
wait menu_delay
press NAV
wait menu_delay
press Right ; The game's update log button
wait menu_delay
press Right ; Next Stage
wait menu_delay
press Enter
wait 100
press NAV ; Menu navigation off
wait load_stage

[section] Stage 2
when=always
enabled=1
hold W 1172 ; Walk to room 1
wait fight_s2_r1
hold W 3937 ; Walk to room 2
wait fight_s2_r2
hold W 3563 ; Walk to room 3
wait fight_s2_r3
press NAV ; Pick the card (menu navigation on)
wait menu_delay
press Right ; The game's update log button
wait menu_delay
press Right ; The card
wait menu_delay
press Enter
wait card_wait
press NAV ; Press Next Stage
wait menu_delay
press NAV
wait menu_delay
press Right ; The game's update log button
wait menu_delay
press Right ; Next Stage
wait menu_delay
press Enter
wait 100
press NAV ; Menu navigation off
wait load_stage

[section] Stage 3
when=always
enabled=1
hold W 1328 ; Walk to room 1
wait fight_s3_r1
hold W 4094 ; Walk to room 2
wait fight_s3_r2
hold W 3515 ; Walk to room 3
wait fight_s3_r3
press NAV ; Pick the card (menu navigation on)
wait menu_delay
press Right ; The game's update log button
wait menu_delay
press Right ; The card
wait menu_delay
press Enter
wait card_wait
press NAV ; Press Next Stage
wait menu_delay
press NAV
wait menu_delay
press Right ; The game's update log button
wait menu_delay
press Right ; Next Stage
wait menu_delay
press Enter
wait 100
press NAV ; Menu navigation off
wait load_boss

[section] Boss + big and small chest
when=chest:big
enabled=1
hold W 1688 ; Walk to the boss
wait 531
hold D 2078
wait 578
hold W 4828
wait fight_boss+3500 ; Boss fight
hold A 219 ; Step over to the chests
wait 703
hold W 266
wait 1047
press INTERACT e_presses 300 ; Open the big and small chest
wait 3600
click 50.4 60.8 clicks 1100 ; Click to continue
wait 1735
press NAV ; Menu navigation on
wait menu_delay
press Down
wait menu_delay
press Left ; Select Retry
wait menu_delay
press Enter
wait menu_delay
press Up
wait menu_delay
press Right ; Select Retry in the pop-up
wait menu_delay
press Enter
wait 100
press NAV ; Menu navigation off
wait load_retry ; Raid restarts

[section] Boss + small chest
when=chest:small
enabled=1
hold W 1593 ; Walk to the boss
wait 516
hold D 2938
wait 1187
hold W 4969
wait fight_boss+1000 ; Boss fight
hold D 171 ; Step over to the small chest
wait 875
hold W 219
wait 3250
press INTERACT ; Open the small chest
wait 3828
click 58.9 61.8 1 1100 ; Click to continue
wait 2781
press NAV ; Menu navigation on
wait menu_delay
press Right ; Select Retry
wait menu_delay
press Enter
wait menu_delay
press Down
wait menu_delay
press Right ; Select Retry in the pop-up
wait menu_delay
press Enter
wait 100
press NAV ; Menu navigation off
wait load_retry ; Raid restarts
";
    }
}
