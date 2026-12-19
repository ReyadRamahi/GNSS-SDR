# SDR comparison — experiment log

GPS L1 C/A · LimeSDR-USB vs Pluto+ · Public log through EXP-006

**Decision:** Keep both radios under evaluation. The historical Lime recording works, but the paired trial did not establish a hardware winner. EXP-006 supersedes the site assumptions in EXP-004C.

This is a sanitized snapshot. Raw IQ, precise locations, receiver position outputs, internal paths, device identifiers and network details remain local.

| ID | UTC date | Status | Finding |
|---|---|---|---|
| EXP-000 | 2026-12-19 | Environment inspection complete | Existing AMD64 image runs GNSS-SDR 0.0.20; no replay or hardware comparison yet. |
| EXP-001A | 2026-12-19 | Discovery complete | Both visible; Lime settings and clock sources unverified. |
| EXP-001B | 2026-12-19 | Dependency checks complete | Single Lime driver in Docker; Pluto Python bindings absent. |
| EXP-002A | 2026-12-19 | Inspection complete | Live GNSS-SDR via FIFO proposed; native Pluto RX2 not established. |
| EXP-002B | 2026-12-19 | IQ complete, live PVT unsuccessful | Five Lime candidates, zero Pluto; no verified fix. |
| EXP-003 | 2026-12-19 | Offline DSP complete | Common spectral peak; no clear hardware winner. |
| EXP-004A | 2026-12-19 | Local inspection | No verified GPS orbit coverage for the paired capture. |
| EXP-004B | 2026-12-19 | Validated | 30 full-interval PRNs; 5/5 candidates covered at event times. |
| EXP-004C | 2026-12-19 | Four replays complete | Both failed to verify NAV or fixes even with predicted PRNs. |
| EXP-005 | 2026-12-19 | Positive control passed | 101 verified GGA fixes; check December antenna site. |
| EXP-006 | 2026-12-19 | Chicago correction | G28 marginally above horizon; same 11 guided PRNs. |

## EXP-000 — Environment validation

Verified an existing Debian AMD64 receiver image with GNSS-SDR 0.0.20-1. Historical software comparisons showed that receiver environment can affect positioning on the same IQ input. Use a common pinned receiver. No new capture.

## EXP-001A/B — Connectivity and dependencies

Both radios were reachable. A duplicate host Lime driver registration was absent from the isolated receiver image. The image included native IIO libraries but not standalone Python iio or adi bindings. Clock reference lock was not established. Passive ownership checks alone cannot guarantee exclusive access.

## EXP-002A/B — First live comparison

GNU Radio supplied the two streams to independent live GNSS-SDR instances via FIFOs, recording a single signed 16-bit interleaved IQ file per device. Common split antenna feed, 240 s, 4 MSPS, 3 MHz nominal bandwidth, +250 kHz IF, manual 50 dB. Equal gain values are not calibrated equal RF gains. No intentional reference changes. No verified sample-level synchronization.

| Result | LimeSDR | Pluto+ |
|---|---:|---:|
| Complex samples | 960,000,000 | 960,000,000 |
| Recording bytes | 3,840,000,000 | 3,840,000,000 |
| Acquisition candidates | 5 | 0 |
| Logged lock losses | 4 | 0 |
| Verified fixes | 0 | 0 |

Both recordings passed SHA-256 checks. The receiver processes did not exit cleanly after delivery; UDP monitoring produced no packets. File lengths do not establish gap-free sampling. The initial Lime bandwidth was not readable and could not be restored. Treat the five detections as candidates, not verified satellite tracks.

## EXP-003 — Offline DSP

Both average spectra peaked near LO +1.11914 MHz. Peak density was 8.72 and 8.76 dB above the respective local medians. One-second relative levels correlated at 0.963. This does not identify interference. I/Q amplitude imbalance measured −0.0250 and −0.0019 dB. No signed 16-bit rail hits or repeated adjacent aligned 1,000-sample blocks. A 22-sample Lime zero run occurred near startup. Stored code spacing differed by a factor of 16; raw amplitude is not a sensitivity metric.

## EXP-004A/B — Ephemeris

Local records did not cover the trial. Archived [BKG mixed broadcast products](https://igs.bkg.bund.de/root_ftp/IGS/BRDC/2026/353/) supplied 30 healthy GPS PRNs with full-interval coverage. All five live candidates had an applicable record at the event time; a later G31 record was not used to seed earlier epochs.

## EXP-004C and EXP-006 — Matched replays, corrected geometry

Two open and two visibility-guided file replays of the original samples. Same settings across radios: 4 ms coherent acquisition, ±8 kHz by 125 Hz, four dwells, 20 Hz initial PLL and 2 Hz DLL. Guidance restricted the PRN list, not the Doppler center. No orbit injection into positioning. Updated site geometry left the same 11 guided PRNs. The table uses the corrected results.

| Trial | Starts | Below horizon | Carrier failures | NAV | Fixes |
|---|---:|---:|---:|---:|---:|
| Lime open | 150 | 90 | 140 | 0 | 0 |
| Pluto open | 150 | 90 | 140 | 0 | 0 |
| Lime guided | 150 | 0 | 140 | 0 | 0 |
| Pluto guided | 150 | 0 | 140 | 0 | 0 |

Ten channels per run reached EOF without verified lock. The median failed tracking span of 15.957 s reflected a common failure threshold. Of 150 guided starts per radio, 14 Lime and 6 Pluto candidates were within 250 Hz of predicted Doppler. Not independent detections or oscillator measurements. Four previous live Lime candidates were below the corrected horizon; the fifth was at +0.14°. None met the 5° mask.

## EXP-005 — Historical positive control

The checksum-verified November Lime recording (300 s, 2 MSPS CF32, +500 kHz nominal IF, six preselected PRNs) produced 271 NAV messages across six satellites and 101 checksum-valid distinct GGA fix epochs, matching 101 RINEX observation epochs. Median HDOP 1.0. The 95th percentile horizontal scatter of 60.8 m was relative to the sample median, not surveyed accuracy. This reproduced standalone positioning but not the exact counts from earlier runs. It did not validate the December live capture path.
