# Track overlap and vertical levels

The running model uses the same corrected corridor for rails and train poses. A coincident head can be clipped without removing its entire running lane. The roadbed and lining are also built only for the remaining slices where a second corridor joins an existing lane. This is a renderer change, not a claim that close schematic train centre lines always use the same physical track.

| Crossing | Confirmed ordering | Source |
| --- | --- | --- |
| Jay St–MetroTech | IND A/C/F above the BMT R level | [Willoughby construction contractor](https://www.citnalta.com/masstransit), [NYCT escalator ES356](https://data.ny.gov/resource/94fv-bak7.json?equipment_code=ES356), [1934 engineering article](https://www.nycsubway.org/wiki/Jay-Smith_Street_and_Fulton_Street_Subway_%281934%29) |
| Lexington Av/53 St at 51 St | Lexington local above the deep 53rd Street IND line | [NYC Planning East Midtown FEIS](https://www.nyc.gov/assets/planning/download/pdf/applicants/env-review/east_midtown/12_feis.pdf#page=128), [NYCT escalator ES269](https://data.ny.gov/resource/94fv-bak7.json?equipment_code=ES269) |
| Livonia Av/Junius St | 3 above L | [NYC Planning photograph looking down from the IRT](https://www.nyc.gov/assets/planning/download/pdf/plans/transportation/deck04.pdf#page=35), [MTA assessment](https://future.mta.info/documents/20-YearNeedsAssessment_ReportandAppendix.pdf#page=51) |
| Fulton St | Lexington 4/5 above A/C | [Project drawing reproduced in engineering report](https://www.engr.psu.edu/ae/thesis/portfolios/2012/MTT5034/Final%20Report.pdf#page=201), [project engineering team](https://www.arup.com/globalassets/downloads/arup-journal/the-arup-journal-2013-issue-2.pdf#page=74) |
| Delancey/Essex | Nassau J/M/Z above F | [City Planning transit assessment](https://www.nyc.gov/html/oec/downloads/pdf/dme_projects/11DME012M/dgeis/11DME012M_DGEIS_13_Transportation.pdf#page=16), [station-level descriptions](manhattan-transfer-references.md#14-delancey-st--essex-st) |
| 14 St/Sixth Av | Sixth Avenue F/M above L | [MTA public escalator and elevator inventory](https://data.ny.gov/Transportation/MTA-NYCT-Elevator-and-Escalator-Inventory/94fv-bak7), [station-level descriptions](manhattan-transfer-references.md#10-14-st--6-av--7-av) |
| Botanic Garden/Franklin Av | Franklin Shuttle above Eastern Parkway IRT | [NYCT junction engineering report, p. 11 and 28](https://www.vanshnookenraggen.com/_index/wp-content/uploads/2018/03/IRT-Nostrand-Junction-Report.pdf#page=11) |
| Bowling Green | Lexington 4/5 above Broadway R/W | [Contemporary engineering feature, February 1919](https://www.worldradiohistory.com/Archive-Electrical-Experimenter/EE-1919-02.pdf#page=20) |
| Lorimer St/Metropolitan Av | Canarsie L above Crosstown G | [STV station upgrade documentation](https://stvinc.com/insight/mta-nyc-transit-accessibility-upgrades/), [NYCT street elevator EL776](https://data.ny.gov/resource/94fv-bak7.json?equipment_code=EL776), [EL779](https://data.ny.gov/resource/94fv-bak7.json?equipment_code=EL779) |
| Vernon/Jackson | Flushing 7 above Crosstown G | [1929 Eagle construction report](https://bklyn.newspapers.com/image/59882699/), [NYC Planning alignment study](https://www.nyc.gov/assets/planning/download/pdf/plans-studies/western-queens/western_queens_transportation_final_report.pdf#page=125) |
| Sixth Avenue express bypass | B/D run below local F/M between W 4 St and Herald Square; different from Canarsie L | [NYCTA construction report](https://images.cf.nycsubway.org/images/pdf/nyct_annual_report_1967.pdf#page=11), [1961 construction account](https://www.nytimes.com/1961/04/19/archives/construction-of-new-ind-tunnel-for-6th-ave-line-begins-today.html). The rail-to-rail gap at the L crossing is modeled. |
| 149 St–Grand Concourse | 4 above the lower 2/5 approach | [NYCT Subway Speed and Capacity, p. 44](https://www.mta.info/document/13046#page=44) |

The horizontal reference is MTA Track LRS where a track pair can be matched. Its zero Z values are not elevations. Platform and concourse sources establish ordering; the modeled rail offsets, blend lengths and resulting gaps are not survey data. The Lenox 142 St junction remains flat, as described in NYCT's report. This pass does not infer a new switch or a grade separation from a map crossing alone.

## Regressions

`tests/city_running_rail_overlap.gd` measures assembled rail bed/lining and a shallow turnout; `tests/city_rail_head_overlap.gd` measures the faces of a single coincident railhead; `tests/city_confirmed_rail_crossings.gd` and `tests/city_149th_crossing_clearance.gd` assert both corridors remain with the documented order. `tests/city_smooth_approaches.gd` covers Prospect Park F/G, the Z at Chauncey/Gates and 6X. Running the old exact tunnel and ten-car boarding suites remains required for release.

Atlantic Av: [NYS ESD existing conditions](https://esd.ny.gov/sites/default/files/media/document/2014-AY-4D-Operational-Transportation.pdf#page=82) and the [MTA Track LRS](https://data.ny.gov/d/dyuj-5if7) support the Eastern Parkway IRT above the BMT-F Fourth Avenue tracks, not above a Brighton crossing at this same point. The D/N/R corridor is fitted below the IRT in the game. B/Q use BMT-A3/A4 here; their alignment roughly 90 m away was not moved.

At Canal St the daytime N and Q approach on the Manhattan Bridge uses the mean of LRS H1/H2, adjusted across a roughly 393 m approach. That branch runs under Nassau J/Z. R/W and the overnight N use the distinct Broadway local branch and were not lowered. Sources: [MTA revenue schedules](https://data.ny.gov/d/g8es-h7gb), [MTA Track LRS](https://data.ny.gov/d/dyuj-5if7), [Public Service Commission history](https://www.nycsubway.org/wiki/Fifty_Years_of_Rapid_Transit_%281918%29).

## Fourth Avenue local and express

Between Atlantic Av–Barclays Ctr and 59 St, the game uses MTA Track LRS inner tracks BMT-F3/F4 to fit a shared horizontal reference. During the day D/N use the inner pair; R and the representative overnight N use the outer pair. The [MTA revenue schedules](https://data.ny.gov/d/g8es-h7gb) distinguish the stopping patterns. Game lane spacing, vertical curves, and turnout details are not measurements. Atlantic's Fourth Avenue island platforms are linked through an above-track mezzanine; exact stair dimensions are modeled. The lane, clearance and walk tests are `city_fourth_avenue_lanes`, `city_fourth_avenue_clearance`, `city_atlantic_mezzanine`, and `city_in_place_transfer`.

## Culver: Bergen St to 7 Av

At Smith–9 Sts and 4 Av–9 St the game separates the outer F/G local tracks from the inner limited F express pair. The 7 Av platforms use both faces and connect through an upper mezzanine. The [NYC Gowanus FEIS](https://www.nyc.gov/assets/planning/download/pdf/applicants/env-review/gowanus/14-feis.pdf#page=72) and the [MTA limited F express service bulletin](https://www.mta.info/document/10221#page=1) document the platform and stopping patterns. Lower Bergen is through-only in the game, not an explorable public stop.

The horizontal fit uses [MTA Track LRS](https://data.ny.gov/d/dyuj-5if7). The game retains the previous platform elevations and smooths the connecting rail profile. The vertical profile is modeled, not measured from LRS. Test scripts cover separate running lines, grade continuity, and paths from the local platforms to the public landings.

## South Ferry terminal

The City Below turnback now holds the consist at the same berth while the cab changes ends, then moves along the existing modeled crossover. Another arrival is held before the terminal route until the last car clears it. The game uses the detailed station curve for the whole platform, not the generic track spacing briefly used near the portal. The mesh itself is unchanged. Closed-door tests cover both the continuous turnback and a second train waiting; terminals without a modeled route still use the old transition.
