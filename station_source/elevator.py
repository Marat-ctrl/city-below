"""A playable two-sided lift cab on the platform, not the real shaft layout."""


def build(b):
    z = b.level
    s = 19.81
    shell_half = 1.28
    door_half = 0.665
    b.layer("11 | Platform elevator")
    b.box("nickel",0,s,z-.045,2.52,2.48,.09)
    b.box("enamel",0,s,z+2.797,2.56,2.49,1.10)
    b.box("lamp",0,s,z+2.215,1.55,.47,.036)
    b.box("steel",0,s,z+2.261,1.64,.52,.06)
    side_width = shell_half - door_half
    for side in (-1,1):
        for d in (-1,1):
            b.box("enamel",side*(door_half+side_width/2),s+d*1.17,z+1.12,side_width,.15,2.24)
            b.box("steel",side*0.68,s+d*1.287,z+1.10,.046,.069,2.19)
            b.box("black",0,s+d*1.273,z+2.263,.37,.036,.10)
            b.box("signal",0,s+d*1.298,z+2.267,.115,.021,.029)
            if side == 1:
                b.box("steel",.965,s+d*1.269,z+1.108,.164,.042,.302)
                b.box("railseat",.965,s+d*1.297,z+1.14,.051,.035,.054)
                b.box("signal",.965,s+d*1.31,z+1.184,.041,.019,.019)
        b.box("enamel",side*1.235,s,z+1.126,.09,2.50,2.252)
        b.box("nickel",side*1.174,s,z+1.12,.025,2.15,2.145)
        b.rod("steel",(side*1.109,s-.82,z+.875),(side*1.109,s+.82,z+.875),.024)
        b.box("rose",side*1.277,s,z+.078,.027,2.49,.148)
    b.flush("Lift cabin and jambs")
    for d,key in ((-1,"lift_platform_south"),(1,"lift_platform_north")):
        for side,move in ((-1,"SL"),(1,"SR")):
            b.box("silver",side*.332,s+d*1.223,z+1.069,.657,.049,2.126)
            b.box("nickel",side*.017,s+d*1.254,z+1.069,.027,.014,2.123)
            b.flush(f"InteractiveDoor__{key}__{move}")
