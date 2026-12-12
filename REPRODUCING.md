# Reproducing the research

This source snapshot accompanies the manuscript **Cross-regional iron circulation bridges the low-carbon transition of coal power and the growth of renewables**. It has not been validated as a complete reproduction of the manuscript's numerical results.

## Choose a path

| Purpose | Entry point | Inputs and evidence |
| --- | --- | --- |
| Inspect paper outputs | [Figure/table index](docs/FIGURE_INDEX.md) | Availability and dependencies for each output; an existing image is distinct from verified regeneration. |
| Redraw a saved result | [Saved-result example](examples/README.md) | Included E2 result, original plotting function, PNG/PDF/FIG outputs. No model fitting or trajectory evaluation. |
| Check configuration and code | Commands below | Recovered selected design, static protocol report and existing test manifest. |
| Recompute experiments | `main(struct('debug', true))`, after restoring its inputs | Weather preparation, training, evaluation and figure stages. Full independent reproduction remains unverified. |

## 1. Redraw the included E2 result

From the repository root in MATLAB:

```matlab
addpath('examples');
files = redraw_saved_result();
```

The example reads `artifacts/paper/e2_results.mat` and writes `results/examples/mass_risk_curve.{png,pdf,fig}`. Compare the result with the [validation record](VALIDATION.md). The figure corresponds to Fig. 2c: its x coordinate is `c/Mcrit`, and its y coordinate is `q = (P - Pinf)/(1 - Pinf)`, displayed with a lower limit of `1e-4`. `eventFloor` estimates `Pinf` using the high-mass interval `[Mcrit, 2*Mcrit]`. Raw event starvation probabilities are therefore not the plotted y values.

Source filenames, exact hashes and terms are in the [artifact manifest](artifacts/paper/manifest.csv) and [artifact README](artifacts/paper/README.md). This example establishes a saved-result plotting path; it does not rerun the experiment that produced the data.

## 2. Check configuration and run the tests

From the repository root in MATLAB:

```matlab
setupPaths;
p = params_paper();
report = paperProtocolPreflight(p, [], ...
    struct('mode', 'static', 'throwOnError', true));
disp(report.checks);

listed = strtrim(splitlines(fileread('tests/TEST_MANIFEST.txt')));
listed = listed(~cellfun(@isempty, listed));
testResults = runtests(fullfile('tests', strcat(listed, '.m')));
disp(table(testResults));
assert(all([testResults.Passed]), 'Tests failed or were incomplete.');
```

The static mode checks configuration without downloading or preparing weather. It does not establish data readiness. The manifest currently contains 39 test classes and 177 tests. Record the environment, elapsed time, results and commit; see [VALIDATION.md](VALIDATION.md) for executed checks and their limits.

For saved E2/E3 data, summary comparisons must use the existing `statsUtils('summaryTable', ...)` convention: aggregate within each weather year first, then calculate statistics across years. E2 uses `method/c` groups; E3 uses `method/scenario`. Match group keys and missing values, and account for CSV rounding when comparing with the included summary files. Treating all seeds as independent weather years changes the uncertainty estimate.

## Required environment

- MATLAB R2023b or later, Deep Learning Toolbox and Optimization Toolbox.
- Optional Gurobi MATLAB interface for dispatch/MPC performance. The built-in fallback is `linprog`.
- Optional GPU support requires a compatible MATLAB GPU environment. CPU execution is supported.
- Network access for historical weather acquisition; API availability and quotas affect downloads.

## 3. Install the Zenodo data

Download `CTDF-WM_Dataset_v1.0.1.zip` from the [versioned dataset record](https://doi.org/10.5281/zenodo.25116167). The file is 196,412,204 bytes with MD5 `58824b5735471a31f40485746468b122` and SHA-256 `b95586c55a9b481a2c9c39c3f58b948fbfe38c03d4bf34e769060e77b65795ae`; the ZIP also contains `SHA256SUMS.txt` and `MANIFEST.json` for its payload. Its top-level directory is `CTDF-WM-data/`. Version 1.0.1 updates attribution and archive documentation only: all scientific inputs, saved results and 75 historical figure files retain their v1.0.0 bytes. The archived figures use the earlier layout, not the December 2026 Figures 2–6 redraw.

Use the [software v1.0.1 archive](https://doi.org/10.5281/zenodo.25116077), whose top-level directory is `CTDF-WM/`, or a Git checkout of tag `v1.0.1` (commit `76a0791f6f04f0d6233e259b5372bbb58e913135`) for the exact archived source. The live `main` branch also includes subsequent archive-link documentation updates. Merge the following directories without replacing the rest of the code tree:

| From the extracted dataset | Destination relative to the code repository root |
| --- | --- |
| `CTDF-WM-data/data_real/` | `data_real/` |
| `CTDF-WM-data/results/` | `results/` |
| `CTDF-WM-data/config/design_point.mat` | `config/design_point.mat` — already bundled and byte-identical; no replacement needed |
| `CTDF-WM-data/data/national/*.csv` | `data/national/` — already bundled and byte-identical; no replacement needed |

The recovered design MAT file and six national CSVs were checked against the archive and match the repository. Keep the dataset's README, manifest, design-provenance documents and `LICENSE_AND_ATTRIBUTION.txt` with your downloaded copy; its archive-specific provenance documents do not need to replace the GitHub documentation. The resulting layout includes:

```text
CTDF-WM/
  main.m
  config/design_point.mat
  data_real/era5/raw/
  data_real/era5/haoji_daily.csv
  data_real/national/raw/
  data_real/national/national_results.mat
  results/common/20261106_131641/results_all.mat
  results/E2/20261106_131641/results.mat
  results/paper/20261106_131641/figures/
  results/paper/20261106_131641/tables/
```

The archive includes supplied regional/national weather files and historical results. Cache reuse still requires the metadata and variable checks in the code; filenames alone do not establish compatibility. Original configurations and provenance retain historical machine paths. Preserve them as records, and use the current repository's relative configuration paths for a new local run. Do not load an old `p` structure into a new run unchanged.

The dataset is **not a portable training-resume cache**: it does not contain `results/main_progress_paper.mat` or the trained model checkpoints. Original design-scan table `T` and permitted map inputs remain separate requirements. Supplying the archived data does not establish a full clean-machine numerical reproduction.

To inspect the existing archived figures without a new simulation:

```matlab
setupPaths;
showFigures(fullfile(pwd, 'results', 'paper', '20261106_131641', 'figures'));
```

## 4. Run and resume the paper workflow

With the repository root as MATLAB's current folder:

```matlab
out = main;
out.summary
```

`main.m` calls `setupPaths` internally and runs the paper stages in this order: `download`, `import`, `tests`, `train`, `proposed`, `comparison`, `national`, `figures`. The download/import stages reuse compatible weather files and prepare local inputs; training and evaluation then run the configured methods, national assessment and figure/table export. The remaining input requirements described here still apply.

Rerun `out = main;` after resolving an interruption or stage failure. With compatible settings, the workflow reads `results/main_progress_paper.mat`, skips completed stages except `figures`, and saves progress after each attempted stage. The figure stage refreshes exports. Training and evaluation also save compatible intermediate work under `results/cache/<cache-timestamp>/`; this is local progress from your run, distinct from the archived outputs.

Inspect `out.summary` for failed or waiting stages and the diary at `results/main_paper.log`. Independent stages can continue after a failure, so a successful shell exit is not proof of a completed paper run. To stop on a stage error, use `out = main(struct('debug', true));`. Final collected outputs go to `results/paper/<timestamp>/`.

A subset such as `main(struct('stages', {{'download', 'import'}}))` does not automatically run missing dependencies. `main(struct('restart', true))` starts new workflow progress while compatible downloaded inputs and model caches may still be reused; it is not a command to erase all caches. Changes to source or parameters require checking compatibility and which completed stages must be recomputed, rather than assuming a resumed run has refreshed every result.

## Recovered design configuration

`config/params_paper.m` reads `config/design_point.mat`. The original source ZIP omitted this file. It is now included, recovered by copying the complete `p.design` structure from the supplied run's `config.mat`. Ten separately supplied configurations contain exactly the same design structure. See [the recovery record](config/DESIGN_POINT.md) for values, hashes and limitations.

The recovered design selects power multiplier 0.75, 1.75 million tonnes of circulating mass and kappa 1.04. The three stations each have 1,275 MW charging power, totaling 3,825 MW. The saved selection rule and scan timestamps are preserved. The fallback configuration without the artifact defaults to 2.0 million tonnes; removing the file is not an equivalent reproduction setup.

This recovery restores the selected parameter structure, not the original selection experiment. The original standalone MAT file, candidate scan tables and validation-year episode records were not supplied. The recovered file does not contain the original candidate table `T`. Those materials are still needed to independently verify why this design was selected or to reproduce the selection procedure.

`designScan(pMults, cMasses, merge)` evaluates candidates and writes an initial minimum-cost selection. `designSelect(stamps, 1)` then applies the paired one-standard-error rule and selects the lowest unserved load among statistically tied designs. Its input stamps refer to scan directories under `results/designScan/`. The default `designScan()` grid omits the reported 1.75 Mt candidate and is not documented as the full manuscript scan grid. The original grid and any boundary expansions must be recovered before claiming reproduction of the design-selection experiment.

`main` does not automatically run either design-selection function. Its `import` stage runs the paper preflight. With the recovered design, the static protocol checks and unit tests pass. A complete clean-checkout weather-download, training and numerical reproduction run has not been performed.

At the pre-cleanup GitHub upgrade (`861c0a8`), the supplied final run fingerprint listed 194 MATLAB source paths: 155 present files matched their recorded hashes exactly, and 39 recorded paths were absent. The subsequent English annotation/message cleanup changes source-file bytes; it does not rewrite historical fingerprints or bypass the existing cache-compatibility checks. See the [current validation record](VALIDATION.md) for the executable-content comparison. Three absent paths are included by the training-source comparison (`policies/policyTheorem1.m`, `utils/linearCostCrossing.m`, `utils/v2RuntimeInfo.m`), so compatibility with historical training caches must be reconciled before reusing them. The log also records resumed runs after source changes; the final fingerprint does not establish the generating revision of every cached experiment block.

## Data boundaries

The corridor protocol uses 1995–2014 training, 2015–2019 validation and 2020–2024 test years. Required tail coverage is checked by the data preparation/preflight code. Load is a temperature-responsive reconstruction, not metered plant demand. The national assessment describes 2014–2023 weather with a 2019 system structure.

Preserve downloaded inputs, query metadata, SHA256 records, processed inputs and configuration alongside each run. Partial national calculations can be produced from fewer available years; check complete coverage and final stage status before comparing them with the manuscript's ten-year results. See `data/writeWeatherProvenance.m`, `eval/paperProtocolPreflight.m` and [DATA_SOURCES.md](DATA_SOURCES.md).

## Remaining inputs and run interpretation

Map-based figures additionally require separately provided, permitted geographic assets. The original `plots/geo/china_map.mat` and `china_provinces.geojson` files are excluded pending provenance confirmation. This also affects regeneration of the national tables from raw GPPD data. The supplied numeric CSVs remain available for model input. See [geographic inputs](plots/geo/README.md).

Once the prerequisites are restored, use the test command above, followed by `main(struct('debug', true))`. Inspect the returned summary and saved progress, not just the shell exit code. Single-stage calls still obey dependencies and may report that a prerequisite is pending.

`main(struct('case', 'smoke', ...))` uses synthetic data but still runs shared tests, model training and evaluation. It is not the lightweight saved-result example. The `figures` stage of `main` collects outputs through pipeline dependencies, and `reproduceRun` re-evaluates stored-run experiments; neither should be treated as a pure plotting command. Use `examples/redraw_saved_result.m` for the included direct redraw.

The default pipeline may train several models and run substantial optimization workloads. No runtime guarantee is made. Full numerical reproduction has not been run as part of repository packaging.

## Expected outputs

- Experiment blocks E1–E7, capacity checks and model checks under `results/`.
- Main Figures 2–6; supplementary Figures 1–14 and 16–17.
- Generated supplementary Tables 2, 3, 4, 6 and 8.
- Figure 1, Supplementary Figure 15 and the remaining tables are separate manuscript materials.

Preserve the exact code commit, MATLAB/toolbox versions, solver version, seeds, selected design, input hashes and evaluation outputs for a release archive. The [software v1.0.1](https://doi.org/10.5281/zenodo.25116077) preserves the exact GitHub release tag, and [dataset v1.0.1](https://doi.org/10.5281/zenodo.25116167) preserves the existing scientific payload with updated attribution. These are fixed archives; the live repository may contain later documentation or development changes. Historical v1.0.0 identifiers remain listed in the archive record. No article DOI is claimed. See [manual archive maintenance](docs/ARCHIVING.md) for subsequent versions and precise citation.
