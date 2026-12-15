# Experiment artifacts

Start with the [experiment results](../EXPERIMENT_RESULTS.md) for the latest findings and the [Docker replay guide](../../../docker/gnss-sdr/README.md) for the reproducible receiver setup.

| Folder | Contents |
| --- | --- |
| [`assist/`](assist/) | Assistance XML grouped by source and purpose |
| [`logs/`](logs/) | GNSS-SDR logs and summary text by experiment family |
| [`local_evidence/`](local_evidence/) | Published subsets of server-side run evidence |

The earlier F9T/Lime experiments are documented in the [April 29 handoff](../LIMESDR_F9T_HANDOFF_20260429.md). The [latest F9T XML snapshot in this archive](assist/f9t_latest/) and [focused logs](logs/f9t_lime_current/) record that workflow.

## Findings (start here)

Record new findings here instead of writing a new dated handoff, so evidence, conclusions and logs stay together.

One file per investigation, named `YYYY-MM_topic.md`. Each states the conclusion first, then the evidence, then open items. Link the logs, configs and figures it relies on.

- [2026-11 Rubidium check and independent receiver](findings/2026-11_rubidium-check-and-independent-receiver.md)
- [2026-12 Pluto+ GPS captures and a MATLAB position fix](findings/2026-12_pluto-captures-and-matlab-fix.md)
