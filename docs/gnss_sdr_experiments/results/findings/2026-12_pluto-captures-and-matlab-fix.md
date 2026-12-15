# Pluto+ GPS Captures and a MATLAB Position Fix (Dec 2026)

Analysis of four GPS L1 recordings from the Pluto+ (RX2, 2 MS/s, centre 1574.92 MHz, so GPS sits at +500 kHz), using MATLAB R2026a with the Navigation, Satellite Communications and Aerospace toolboxes. The scripts are in [scripts_used/matlab_analysis/pluto](../../scripts_used/matlab_analysis/pluto).

**Bottom line**

- The Pluto+ receives GPS. `pluto_rx2_45.cf32` gave a four-satellite fix 9 m horizontally from a reference position, using a receiver written for this analysis, not GNSS-SDR.
- The other recordings are much weaker. The antenna is indoors, which probably explains most of that.
- A fix from the weak `pluto.cf32` needed downloaded orbit data and long integration. It lands 147 m from the reference, so it is only a rough fix.
- Nothing here has been run through GNSS-SDR. The Docker replay config for `pluto_rx2_45.cf32` was written but never run (no Docker or WSL on this machine).

## 1. The captures

| File | Length | Recorded | Notes |
| --- | ---: | --- | --- |
| `pluto_rx2.cf32` | 20 s | unknown (about Dec 10) | no `.json` |
| `pluto_rx2_45.cf32` | 45 s | Dec 10, 21:04 UTC (from the satellite data) | no `.json` |
| `pluto.cf32` | 120 s | Dec 12, 19:01:15 UTC | RX2, 60 dB, `wall_seconds` 121.4 |
| `pluto_run_snowy.cf32` | 150 s | unknown | no `.json` |

File modification times are download times, not recording times. Capture settings come from `pluto_capture.py` defaults except where a `.json` exists.

## 2. Signal statistics

| | `rx2` | `rx2_45` | `pluto` | `run_snowy` |
| --- | ---: | ---: | ---: | ---: |
| Median 1 ms power (dB) | -19.7 | -19.1 | -17.8 | -17.0 |
| Peak I/Q | 0.49 | 0.50 | 0.58 | 0.61 |
| Spur near +66 kHz (dB over median) | 9.4 | 9.1 | 8.7 | 10.9 |
| 256 ms on/off power pattern | yes | yes | none clear | none clear |

- No clipping, no invalid samples, no I/Q imbalance and no DC spike in any file (the Pluto removes DC).
- **Unexplained:** `rx2` and `rx2_45` show the noise floor stepping up by about 3.8 dB every 256 ms, high about half the time. The +66 kHz spur stays at the same absolute level, so this looks like added wideband noise, not a gain change. Cause unknown. A terminated-input test would separate an internal cause from an external one; it was not done.
- The `rx2` files also have brief carrier-phase jumps (about a second apart in the stretch plotted) that break an ordinary phase-locked loop.

## 3. Satellites found

| Capture | Method | Satellites |
| --- | --- | --- |
| `rx2`, `rx2_45` | blind acquisition, 4 ms x 40 | PRN 7, 17, 22, 30, at the same Dopplers in both |
| `pluto` | blind acquisition | PRN 9, 4 (marginal) |
| `pluto` | predicted Dopplers from downloaded broadcast orbits, 120 s integration | PRN 9, 4, 14, 1, 30; PRN 7 probable |
| `run_snowy` | blind acquisition | PRN 6; PRN 30 marginal |

A detection is accepted when it repeats across separate parts of the file and its code position drifts as its Doppler predicts. Satellites below the horizon were searched as noise controls, and scored under 5 against 8 to 275 for real detections.

Average C/N0 (dB-Hz), from non-coherent power against off-peak noise:

| PRN | `rx2` | `rx2_45` | `pluto` |
| --- | ---: | ---: | ---: |
| 7 | 36.7 | 36.9 | |
| 17 | 31.9 | 33.2 | |
| 22 | 28.6 | 28.2 | |
| 30 | 29.5 | 29.2 | |
| 4 | | | 26.7 |
| 9 | | | 30.8 |
| mean | 31.7 | 31.9 | 28.7 |

The orbit file was the public IGS broadcast file `BRDC00WRD_R_20263460000_01D_MN.rnx` from BKG, for 2026 day 346.

## 4. Position results

Reference position supplied for the antenna: 41.880672751, -87.643897782, 263.81 m (sub-2 cm standard deviation). Our heights are above the WGS84 ellipsoid; the reference's height datum was not stated.

**`pluto_rx2_45.cf32`: from-scratch fix** (own tracking, message decoding, least squares; PRNs 7, 17, 22, 30)

| | |
| --- | --- |
| Median of 83 solutions | 41.88061, -87.64396, 254 m |
| Error vs reference | about 7 m south, 5 m west (9 m horizontal), 10 m low |
| Scatter between solutions | median 38 m, 95% within 107 m |
| DOP | GDOP 7.6, PDOP 6.1, HDOP 3.2, VDOP 5.2, TDOP 4.5 |
| Time from satellite data | Dec 10, 21:04:37 UTC |

- Four satellites is the minimum, so there is no redundancy to check the solution. No ionosphere correction was applied.
- Signs checked: measured Dopplers match those predicted from the decoded orbits (offsets of 1 to 3 Hz), and the opposite sign would leave a 9 kHz mismatch. Flipping the satellite clock correction moves the answer more than a thousand kilometres.
- Tracking needed the strongest satellite (PRN 7) to supply the carrier phase for the weaker three because of the phase jumps.

**`pluto.cf32`: assisted fix** (downloaded orbits, rough start position, code positions only)

| Satellites | Horizontal error | Height error |
| --- | ---: | ---: |
| 1, 4, 7, 9, 14, 30 | 147 m | -57 m |
| without PRN 7 | 128 m | +127 m |
| without PRN 1 | 314 m | -85 m |

- Starting the solver 32 km and 63 km from the reference gave identical answers. The six-satellite residuals were 7 to 26 m, which shows the millisecond counts are right.
- The reference was used only to predict Dopplers when searching for satellites. The code positions are measured independently.
- Accuracy is limited by one sample being 150 m, indoor multipath, PRN 1 being only 6 degrees above the horizon, and no ionosphere correction.

## 5. Open items

- Run `pluto_rx2_45.cf32` through GNSS-SDR (config saved as `pluto_rx2_45_replay.conf`, untested). Its 500 kHz IF, 2 MS/s CF32 format and PRN list 7, 17, 22, 30 are known.
- Find the cause of the 256 ms noise pattern and the phase jumps.
- `pluto_run_snowy.cf32` has no metadata and was only screened (PRN 6 solid, PRN 30 marginal). No orbit-assisted search was run on it.
- Record where the antenna is and what changed between captures. All were taken indoors with the same setup, yet `pluto.cf32` and `run_snowy` are much weaker than `rx2_45`.
- Keep the `.json` next to every capture.
- Not yet reconciled with the LimeSDR findings in the November finding. This work shows nothing about the Lime hardware.
