[![Code DOI](https://zenodo.org/badge/DOI/10.5281/zenodo.25116077.svg)](https://doi.org/10.5281/zenodo.25116077)
[![Data DOI](https://zenodo.org/badge/DOI/10.5281/zenodo.25116167.svg)](https://doi.org/10.5281/zenodo.25116167)

# CTDF-WM

**Cross-regional iron circulation for coal-plant reuse and long-duration renewable storage**

Iron can carry renewable energy between regions: surplus electricity regenerates returning iron oxide, retrofitted coal plants burn the iron using their retained steam cycles, and the captured oxide returns for the next charge. This repository models that material loop, its storage capacity and reliability, and the coordination needed when transport takes days to weeks.

It accompanies **“Cross-regional iron circulation bridges the low-carbon transition of coal power and the growth of renewables”** by Yuqian Liu, Guojian Sun, Peng Sun, Mao Yang, Yun Teng and Zhe Chen. Maintained by the [Iron Circulation Energy organization](https://github.com/iron-circulation-energy).

| Start here | What you can do |
| --- | --- |
| [Paper figures and tables](docs/FIGURE_INDEX.md) | Find the experiment, plotting function, inputs and availability for a paper output. |
| [Saved-result example](examples/README.md) | Redraw the mass–risk curve from the earlier Fig. 2c using the small included E2 result. |
| [Reproduction guide](REPRODUCING.md) | Check the environment, run tests and understand prerequisites for fresh experiments. |
| [Validation record](VALIDATION.md) | See exactly which checks were run and what they establish. |
| [Contributing](CONTRIBUTING.md) | Report a problem or propose a change with the research team. |

## Research overview

The study connects coal-plant reuse and renewable storage at three levels:

- **A circulating storage system.** A daily iron–oxide model links reduction stations, transfer hubs, retrofitted plants and delayed rail/water transport. Material inventories are measured in tonnes of iron equivalent.
- **Capacity and reliability.** Critical circulating mass describes aggregate shortage risk. Charging and logistics capacity constrain the range in which this mass can be used effectively; sufficient aggregate mass alone does not eliminate local shortages.
- **Anticipatory coordination.** The conservation-constrained temporal difference flow world model (**CTDF-WM**) predicts future-state distributions across the material turnover and selects joint operating policies. Its comparisons use common information, test years and random-number streams.

The Haoji railway–Yangtze River corridor supplies the operational case study. A separate 31-province assessment compares storage routes and their least-cost combinations. The manuscript reports iron leading the **single-route comparison in 22 provinces** and entering the **joint storage mix in 29**. The corridor's reported saving of approximately **1.7 × 10⁸ CNY/year** is conditional on the comprehensive accounting assumptions, including 2030 electrolysis/reduction costs and marginal rail freight; it is not an unconditional retrofit benefit. See the [figure index](docs/FIGURE_INDEX.md) and [data and scenario boundaries](DATA_SOURCES.md).

## Try a saved-result example

```sh
git clone https://github.com/iron-circulation-energy/CTDF-WM.git
cd CTDF-WM
```

In MATLAB, with the repository as the current folder:

```matlab
addpath('examples');
files = redraw_saved_result();
```

The example uses the included [paper artifacts](artifacts/paper/README.md) and the existing plotting function. It writes `results/examples/mass_risk_curve.png`, `.pdf` and `.fig`. It does not download weather, train a model or rerun the underlying experiments. See [example requirements and output checks](examples/README.md).

![Mass-attributable starvation against circulating mass, redrawn from the supplied E2 results](docs/assets/mass_risk_curve.png)

*Saved-result illustration for the earlier Fig. 2c. The horizontal axis is mass relative to the critical mass; the vertical axis removes the estimated local-shortage floor from event starvation probability. This is a redraw of supplied results, not a new simulation.*

## Availability and validation

This repository snapshot includes research code, the recovered selected design configuration, and a small E2/E3 result package with [file hashes and provenance](artifacts/paper/manifest.csv). The [validation record](VALIDATION.md) separates unit tests, saved-data consistency and figure redrawing.

The [dataset v1.0.1 archive](https://doi.org/10.5281/zenodo.25116167) provides additional weather files, experiment structures and figure/table exports; follow the [installation paths](REPRODUCING.md#3-install-the-zenodo-data). Full independent reproduction remains unverified. Original design-scan records, historical training checkpoints and gaps in weather provenance remain outstanding; map-based figures require separately sourced geographic inputs. These conditions are listed beside the affected outputs in the [figure index](docs/FIGURE_INDEX.md).

## Data sources

- ETOPO 2022 15 Arc-Second Global Relief Model, NOAA National Centers for Environmental Information, [https://doi.org/10.25921/fd45-gt74](https://doi.org/10.25921/fd45-gt74). The supplied regional relief subset is included at [`plots/geo/etopo_cn.nc`](plots/geo/etopo_cn.nc).

The updated main-text Figures 2–6 are generated by [`plots/paperFigures.m`](plots/paperFigures.m) and [`plots/ne/`](plots/ne). They also require the existing regional/national result files and the separately supplied, permitted provincial boundaries at `plots/geo/china_provinces.geojson`; Figure 3a requires the original design-scan table `T`. The saved-result example and the existing figure index describe the earlier figure layout.

## Environment and code

The project targets **MATLAB R2023b or later**, with the **Deep Learning Toolbox** and **Optimization Toolbox** for tests and experiments. Gurobi is optional; dispatch and stochastic MPC fall back to `linprog`. GPU use is optional. Weather acquisition requires network access; the saved-result example uses local inputs.

| Location | Purpose |
| --- | --- |
| [`env/`](env), [`topo/`](topo) | Daily material balances and delayed logistics |
| [`capacity/`](capacity), [`config/`](config) | Critical mass, configuration and selected design |
| [`ctdf/`](ctdf), [`policies/`](policies), [`baselines/`](baselines) | CTDF-WM, operating policies and comparison methods |
| [`eval/`](eval), [`tests/`](tests) | Experiments E1–E7, statistics and tests |
| [`national/`](national) | Provincial route assessment and storage portfolios |
| [`plots/`](plots) | Main and supplementary figure functions |
| [`artifacts/paper/`](artifacts/paper), [`examples/`](examples) | Curated saved results and their redraw entry point |

Fresh experiments use [`main.m`](main.m). After [placing the archived data](REPRODUCING.md#3-install-the-zenodo-data) and checking the remaining inputs, run from the repository root in MATLAB:

```matlab
out = main;
out.summary
```

The paper workflow runs `download → import → tests → train → proposed → comparison → national → figures`. Rerun the same command after an interruption to resume compatible local progress in `results/main_progress_paper.mat`. Completed stages are skipped except `figures`, which refreshes the exports. Inspect `out.summary`: failed or waiting stages do not necessarily make MATLAB exit with an error. See [full workflow and resume details](REPRODUCING.md#4-run-and-resume-the-paper-workflow), including the distinction between archived results and a local resume cache.

## Cite and contribute

Use [CITATION.cff](CITATION.cff) to cite [CTDF-WM v1.0.1](https://github.com/iron-circulation-energy/CTDF-WM/releases/tag/v1.0.1). Author shorthand: **(Liu, Sun, Sun, Yang, Teng & Chen)**. The [software v1.0.1 archive](https://doi.org/10.5281/zenodo.25116077) preserves all 378 files at the release tag, commit `76a0791f6f04f0d6233e259b5372bbb58e913135`. The live repository includes subsequent archive-link documentation updates; the tag and archived source snapshot remain fixed.

The [dataset v1.0.1](https://doi.org/10.5281/zenodo.25116167) updates attribution and archive documentation while retaining every scientific data/result file and all 75 historical figure files unchanged. Its figures retain the earlier layout; they are not new exports of the revised Figures 2–6 plotting code.

The historical [software v1.0.0](https://doi.org/10.5281/zenodo.24053372) and [dataset v1.0.0](https://doi.org/10.5281/zenodo.24053519) archives retain their version-specific DOIs and existing contents. Cite those DOIs when using the corresponding archives; for later GitHub changes, record the release tag or exact commit (`git rev-parse HEAD`). No article DOI is claimed. The [artifact README](artifacts/paper/README.md) explains attribution for the included saved results.

Archives are maintained manually through **New version** on the existing Zenodo records. See [archive versions and maintenance](docs/ARCHIVING.md) for the all-version concept DOIs, reciprocal links and the release checklist.

Issues are welcome for installation, data and reproducibility problems. Pull requests should explain their scientific impact and validation. See [CONTRIBUTING.md](CONTRIBUTING.md) and [GOVERNANCE.md](GOVERNANCE.md) for the shared maintenance workflow.

Original software and documentation use the [MIT License](LICENSE). Research outputs and third-party inputs have their own applicable terms; see [artifact terms](artifacts/paper/README.md) and [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md).
