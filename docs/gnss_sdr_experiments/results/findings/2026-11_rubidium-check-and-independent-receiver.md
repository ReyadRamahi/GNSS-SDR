# Rubidium Check, Independent Receiver, and Config Bisect (Nov 2026)

Log of the work that started as a rubidium reference check for the LimeSDR and grew into a test of whether the Lime captures contain any GPS at all.

**Bottom line**

- GNSS-SDR works. It reproduces the published CTTC fix.
- The team's 10 Hz PLL bandwidth setting was a real, separate cause of the "treadmill" (track, lose lock, repeat).
- The Lime captures contain no detectable GPS. The cause is in the radio or antenna chain and is still undiagnosed.
- The rubidium reference is unverified. The Doppler-residual test needs a capture that contains satellites, and none exists yet.

## 1. Preparing the rubidium check (Nov 9)

- Preflight found stale ephemeris: the magicEphem file was dated 11/3, six days old. It was replaced by live ephemeris from the F9T over serial, which showed G04 G07 G08 G09 G14 G21 G30.
- Capture problems:
  - The Lime dropped off USB at one point.
  - `timeout` produced a 0-byte capture.
  - Pasting commands after a foreground `gnss-sdr` sent a stray `q` that quit it.
  - Fix: run everything in tmux.
- `LimeUtil --refclk` read Lock State 1, so the external 10 MHz locks. That does not prove it is accurate.

## 2. The Doppler-residual script

- **v1 failed.** It found only noise peaks: 10 ms integration was too short, and the IQ image corrupted the search.
- **v2 fixed the method.** It adds IQ balance correction, 100 ms integration, a 4 s fine estimate and a noise baseline. On synthetic data, a 700 Hz clock error was recovered exactly.
- On the real 30 s capture it found no satellites, at ±6 kHz and at ±25 kHz. Raw I/Q std was 0.0116 and 0.0112, so imbalance is low and the noise floor looks normal.

## 3. Is there any GPS in the files at all?

- A blind scan with no ephemeris or clock assumptions found 0 PRNs in the new capture and 0 in the May corrected capture.
- A live GNSS-SDR run gave 27 tracking starts, 19 losses, 0 bit sync, with 28 distinct PRNs tracked.
- Old run logs show 22–32 distinct PRNs tracked in the treadmill runs, against a real sky of 10 at most. The May treadmill was therefore probably tracking noise.
- A white-noise file produced only 1–5 starts, against 75–180 for the real captures. The real files contain something non-random, possibly the 365 kHz spur. This is **not confirmed**, because `spectrum_check.py` has not been run on them.

## 4. Independent tools

- `gps_pipeline.py`: a standalone receiver (acquire, track, bit sync, NAV decode) with no GNSS-SDR in it.
- `make_synth_gps.py`: a synthetic signal generator with real C/A codes, drifting Doppler and valid-parity nav frames.
- The standalone receiver detected nothing on the real Lime capture, even when forced onto the F9T's PRNs.

## 5. Checking the tools against outside references

- GNSS-SDR on its official CTTC file produced a fix at 41.2748°N, 1.9877°E, matching the published answer.
- The standalone receiver on the same file decoded NAV on PRNs 1, 11, 17, 20 and 32. It has not yet been compared against GNSS-SDR's PRN list.
- The C/A code generator matches the IS-GPS-200 table for all 32 PRNs.

## 6. The GNSS-SDR config

On the synthetic file:

| Config | Tracking starts | Losses | Bit sync |
| --- | ---: | ---: | ---: |
| Reference config | 7 | 2 (both false acquisitions) | 5 PRNs |
| Team config | 23 | 17 | 1 |

One-change-at-a-time bisect:

- The 10 Hz PLL bandwidth is the culprit: 17 starts, 13 losses, 2 syncs.
- Doppler step, DLL bandwidth, channel count and the FIR filter are harmless.
- `pfa=0.005` costs one satellite.

Parked: the two weakest synthetic satellites (36–38 dB-Hz) were never acquired, and a longer dwell did not help. The standalone receiver finds them, so they are present.

## Open items

- PLL sweep on the clean and Lime-damaged synthetic files (results not yet reported).
- Run `spectrum_check.py` on the real captures.
- Antenna questions: is the antenna active and what powers it. Do the antenna / terminator / nothing power test.
- Satellite-free rubidium check: compare a steady carrier with and without `--refclk`.
- Tell the rest of the team about the stale ephemeris, the noise treadmill and the PLL setting.
