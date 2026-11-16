# Reproducing the research

This source snapshot accompanies the manuscript **Cross-regional iron circulation bridges the low-carbon transition of coal power and the growth of renewables**. It has not been validated as a complete reproduction of the manuscript's numerical results.

## Required environment

- MATLAB R2023b or later, Deep Learning Toolbox and Optimization Toolbox.
- Optional Gurobi MATLAB interface for dispatch/MPC performance. The built-in fallback is `linprog`.
- Optional GPU support requires a compatible MATLAB GPU environment. CPU execution is supported.
- Network access for historical weather acquisition; API availability and quotas affect downloads.

## Recovered design configuration

`config/params_paper.m` reads `config/design_point.mat`. The original source ZIP omitted this file. It is now included, recovered by copying the complete `p.design` structure from the supplied run's `config.mat`. Ten separately supplied configurations contain exactly the same design structure. See [the recovery record](config/DESIGN_POINT.md) for values, hashes and limitations.

The recovered design selects power multiplier 0.75, 1.75 million tonnes of circulating mass and kappa 1.04. The three stations each have 1,275 MW charging power, totaling 3,825 MW. The saved selection rule and scan timestamps are preserved. The fallback configuration without the artifact defaults to 2.0 million tonnes; removing the file is not an equivalent reproduction setup.

This recovery restores the selected parameter structure, not the original selection experiment. The original standalone MAT file, candidate scan tables and validation-year episode records were not supplied. The recovered file does not contain the original candidate table `T`. Those materials are still needed to independently verify why this design was selected or to reproduce the selection procedure.

`designScan(pMults, cMasses, merge)` evaluates candidates and writes an initial minimum-cost selection. `designSelect(stamps, 1)` then applies the paired one-standard-error rule and selects the lowest unserved load among statistically tied designs. Its input stamps refer to scan directories under `results/designScan/`. The default `designScan()` grid omits the reported 1.75 Mt candidate and is not documented as the full manuscript scan grid. The original grid and any boundary expansions must be recovered before claiming reproduction of the design-selection experiment.

`main` does not automatically run either design-selection function. Its `import` stage runs the paper preflight. With the recovered design, the static protocol checks and unit tests pass. A complete clean-checkout weather-download, training and numerical reproduction run has not been performed.

The supplied final run fingerprint lists 194 MATLAB source paths: 155 files still present in this repository match their recorded hashes exactly, and 39 recorded paths are absent. Three absent paths are included by the training-source comparison (`policies/policyTheorem1.m`, `utils/linearCostCrossing.m`, `utils/v2RuntimeInfo.m`), so compatibility with historical training caches must be reconciled before reusing them. The log also records resumed runs after source changes; the final fingerprint does not establish the generating revision of every cached experiment block.

## Data boundaries

The corridor protocol uses 1995–2014 training, 2015–2019 validation and 2020–2024 test years. Required tail coverage is checked by the data preparation/preflight code. Load is a temperature-responsive reconstruction, not metered plant demand. The national assessment describes 2014–2023 weather with a 2019 system structure.

Preserve downloaded inputs, query metadata, SHA256 records, processed inputs and configuration alongside each run. Partial national calculations can be produced from fewer available years; check complete coverage and final stage status before comparing them with the manuscript's ten-year results. See `data/writeWeatherProvenance.m`, `eval/paperProtocolPreflight.m` and [DATA_SOURCES.md](DATA_SOURCES.md).

## Run and inspect

Map-based figures additionally require separately provided, permitted geographic assets. The original `plots/geo/china_map.mat` and `china_provinces.geojson` files are excluded pending provenance confirmation. This also affects regeneration of the national tables from raw GPPD data. The supplied numeric CSVs remain available for model input. See [geographic inputs](plots/geo/README.md).

Once the prerequisites are restored, use the test command in [README.md](README.md), followed by `main(struct('debug', true))`. Inspect the returned summary and saved progress, not just the shell exit code. Single-stage calls still obey dependencies and may report that a prerequisite is pending.

The default pipeline may train several models and run substantial optimization workloads. No runtime guarantee is made. Full numerical reproduction has not been run as part of repository packaging.

## Expected outputs

- Experiment blocks E1–E7, capacity checks and model checks under `results/`.
- Main Figures 2–6; supplementary Figures 1–14 and 16–17.
- Generated supplementary Tables 2, 3, 4, 6 and 8.
- Figure 1, Supplementary Figure 15 and the remaining tables are separate manuscript materials.

Preserve the exact code commit, MATLAB/toolbox versions, solver version, seeds, selected design, input hashes and evaluation outputs for a release archive. No project Zenodo DOI or article DOI is claimed by this snapshot.
