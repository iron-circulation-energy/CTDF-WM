# Validation record

Latest MATLAB runtime validation: **2026-11-28**. Those checks cover the existing test manifest and the included saved-result path. They do not establish full independent reproduction of the manuscript.

## 2026-12-12: archive integrity

The software v1.0.1 ZIP was compared file by file with GitHub tag `v1.0.1`, commit `76a0791f6f04f0d6233e259b5372bbb58e913135`: all 378 files match their tracked Git blobs. Dataset v1.0.1 changes only three attribution/description files and two integrity manifests; its other 1,037 members, including all 75 historical figure files, match v1.0.0 byte for byte. Both ZIPs pass CRC checks. See [archive scope and checksums](docs/ARCHIVING.md).

This is file-integrity and metadata verification only. MATLAB was not run for this archive update, and the earlier runtime results below do not validate the December plotting changes or a full-paper rerun.

## 2026-11-28: English annotations and independent messages

The cleanup preserves algorithms, parameters, numeric inputs and test assertions while translating 2,506 MATLAB comment tokens, six Python comments, one Python module docstring and 282 standalone message literals. Chinese data labels, persisted status values and bilingual mappings remain unchanged. Equation references are retained, and stale figure numbers in comments are aligned with the actual drivers.

All 291 MATLAB files parse and match the pre-cleanup executable source after restoring only approved message text. A separate lexer comparison checks every other non-comment token and each message's format specifiers. The Python AST is unchanged apart from its module docstring and one print message. All 16 pre-existing tracked MAT/CSV files are byte-identical to commit `6116677`.

The existing manifest passed **177/177 tests** in **63.14 seconds**, with **144/144 static protocol checks**. E2/E3 saved summaries and all 430 Fig. 2c curve points passed the existing checks; PNG, PDF and FIG exports were produced. The environment is the same MATLAB R2023b Update 1 setup documented below. See [the cleanup evidence and checked-file manifest](docs/validation/2026-11-28-english/README.md).

This check covers an annotation/message change, not a full experiment rerun. Historical fingerprints and cache checks remain intact. At the time of this check, the cleanup was synchronized to GitHub only and the Zenodo v1.0.0 archives remained unchanged. The later software v1.0.1 archive includes the cleanup; its separate archive-integrity check is recorded above.

## 2026-11-28: repository upgrade

Environment: macOS ARM64, MATLAB R2023b Update 1 (`23.2.0.2380103`, MACA64), Deep Learning Toolbox and Optimization Toolbox. Gurobi was unavailable; the existing solver fallback was `linprog`.

The scientific source baseline was commit [`14fc9df4c9f9f7af45693d13f71ecb4cdbf188f3`](https://github.com/iron-circulation-energy/CTDF-WM/commit/14fc9df4c9f9f7af45693d13f71ecb4cdbf188f3). That repository upgrade preserved all existing MATLAB source, numerical inputs and test assertions. New MATLAB code is limited to the saved-result example and its publication checks. The example and the five data files first appear in commit [`ad4f222`](https://github.com/iron-circulation-energy/CTDF-WM/commit/ad4f222).

| Check | Observed result |
| --- | --- |
| Static paper-protocol checks | 144 passed |
| Existing test manifest | 39 classes; 177 passed, 0 failed, 0 incomplete |
| Test execution time | 65.57 seconds, excluding MATLAB startup |
| E2 saved-data aggregation | 450 episode rows → 30 summary groups; 1,140 finite numeric values matched |
| E3 saved-data aggregation | 260 episode rows → 20 summary groups; 1,368 finite numeric values and 172 NaN entries matched |
| Fig. 2c plotted coordinates | M0 and M1: 15 points each; geometric tail: 400 points; all within absolute tolerance `1e-12` |
| Fig. 2c exports | Nonempty PNG, PDF and FIG; PNG visually inspected for labels, curves, clipping and pending panels |
| Example portability | Default inputs work from another current folder; relative directory overrides work; caller search path restored |
| Missing-input diagnostics | Missing MAT, missing `e2`, missing summary column and missing capacity field report errors |
| Artifact provenance | All five files byte-identical to the supplied originals; SHA-256 and sizes match the manifest |

Machine-readable evidence is in [docs/validation/2026-11-28](docs/validation/2026-11-28). The [artifact manifest](artifacts/paper/manifest.csv) identifies the precise data bytes. The E2 MAT file has SHA-256 `c7625676eb7348ebb8909203c2ed334c44ace1950504f00bfa6c61828ed7d39e`; it is the unchanged supplied `results(1).mat`, and MATLAB `isequaln` matched all 11 E2 fields against the supplied consolidated result.

### Summary comparison

The check calls the existing `statsUtils('summaryTable', ...)`, which aggregates within weather years before computing across-year statistics. E2 is grouped by `method/c`; E3 by `method/scenario`. Group keys, labels and NaN patterns match exactly. Finite values satisfy `abs(actual - expected) <= 1e-12 + 1e-12*abs(expected)`, accounting for the CSV's finite decimal precision.

The largest absolute differences were `1.02996826171875e-4` for E2 and `6.103515625e-5` for E3; these occur on large-valued columns. The largest fractions of the allowed per-value tolerance were 0.044 and 0.206 respectively. No source values were replaced. Per-column counts and differences are recorded in [saved-summary-comparison.csv](docs/validation/2026-11-28/saved-summary-comparison.csv).

### Saved-figure check

At this earlier repository-upgrade check, the original `F21_reliabilityCurve` and `eventFloor` functions were unchanged from the scientific baseline. For this E2 artifact, `Mcrit = 1.5919983068897114e6` tonnes and `Pinf = 0.5921121216997138`. The check reads the exported FIG's line objects and compares their x coordinates to `c/Mcrit`, their method y coordinates to `max((eventF_mean - Pinf)/(1 - Pinf), 1e-4)`, and the dashed tail to the stored capacity curve. It also rejects `Panel pending` text. The README image is copied from this verified export.

To repeat the saved-data and coordinate checks from the repository root:

```matlab
addpath('docs/validation');
report = verify_saved_results();
```

This writes fresh reports to `results/validation/` and the redraw to `results/examples/`. It does not train models or generate new trajectories. See [REPRODUCING.md](REPRODUCING.md) for the separate static-check and test-manifest commands.

### What remains unverified

The exact historical generating revision of the supplied experimental results, original design-scan evidence, complete weather input chain, training checkpoints and geographic assets remain unresolved. Only Fig. 2c was independently redrawn in this upgrade. Saved images and code mappings for other panels are indexed in [docs/FIGURE_INDEX.md](docs/FIGURE_INDEX.md); their existence is not evidence that they were regenerated. No full training run, full experiment rerun or numerical replication of all manuscript results was performed.

## 2026-11-16: recovered design validation

The existing test manifest was run against an isolated copy of the public source tree plus the recovered `config/design_point.mat`. Environment: macOS ARM64, MATLAB R2023b Update 1, Deep Learning Toolbox and Optimization Toolbox; Gurobi was unavailable, so dispatch used `linprog`.

| Check | Result |
| --- | --- |
| Test classes | 39 |
| Test cases | 177 |
| Passed | 177 |
| Failed / incomplete | 0 / 0 |
| Static paper-protocol checks | 144 passed |

The recovered design was checked against the supplied `config.mat` using exact MATLAB structure equality; ten supplied configurations contain the same structure. The effective settings are 1.75 million tonnes of circulating mass and 3 x 1,275 MW charging power. See [design provenance](config/DESIGN_POINT.md).

The initial 2026-11-08 source snapshot passed 174 of 177 tests. Its three `TestPaperProtocol` failures were caused by the missing selected-design artifact. Adding the recovered artifact resolves those failures without changing model code, numerical CSV inputs or test assertions.

The tests do not constitute a full replication of the paper. Original design-scan selection evidence, complete weather provenance/input files, historical source/cache compatibility and map inputs remain separate reproduction requirements. Full-paper training and a fresh comparison of all numerical outputs with the manuscript were not run during this validation. Geographic assets remain excluded pending provenance confirmation.
