"""Public level differences from MTA escalator inventory, not survey elevations."""

RAIL_PLATFORM = 1.0922  # existing A Division reference
LOWER_RISE = {"plaza": 8.030, "middle": 3.890, "battery": 5.883}
UPPER_RISE = {"plaza": 6.096, "middle": 10.236, "battery": 7.408}
PLAZA = RAIL_PLATFORM + LOWER_RISE["plaza"] + UPPER_RISE["plaza"]
BATTERY = RAIL_PLATFORM + LOWER_RISE["battery"] + UPPER_RISE["battery"]
RECTOR = 8.44


def street(north):
    def blend(a, b, lo, hi):
        t = min(1.0, max(0.0, (north-lo)/(hi-lo)))
        return a+(b-a)*t*t*(3-2*t)
    if north < 155:
        return blend(PLAZA, BATTERY, 25, 45)
    return blend(BATTERY, RECTOR, 155, 465)


def flight(key):
    rise = LOWER_RISE[key]
    return round(rise/.172), rise
