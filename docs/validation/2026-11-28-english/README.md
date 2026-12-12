# English annotation and message cleanup: validation

Checked on 2026-11-28 against pre-cleanup commit [`6116677c7c8a4168178097f48445c8d4328eb9c9`](https://github.com/iron-circulation-energy/CTDF-WM/commit/6116677c7c8a4168178097f48445c8d4328eb9c9).

The cleanup changes 241 source files: 2,506 MATLAB comment tokens, six Python comments, one Python module docstring, and 282 standalone message literals (281 MATLAB, one Python). Existing equation-reference numbers are retained; stale panel annotations are aligned with the actual drivers (F05/F21/F22: Fig. 2b/c/d; N05: Supplementary Fig. 12). Scientific code, parameters, numeric artifacts and test assertions are preserved.

## Evidence

| File | Scope and observed result |
| --- | --- |
| [source-text-check.json](source-text-check.json) | All 291 MATLAB files checked with a lexer. Every non-comment token is unchanged except an explicit list of 281 human-facing string literals; format specifiers and escapes match. Python tokens and AST match after restoring the module docstring and one print message. Contains current source-file checksums and 16 byte-identical pre-existing tracked MAT/CSV files. |
| [comment-boundary-check.json](comment-boundary-check.json) | MATLAB's own parser independently confirmed all 2,506 extracted comment spans; no exceptions. |
| [matlab-source-check.json](matlab-source-check.json) | All 291 current MATLAB files parse. MATLAB's canonical executable source matches the baseline after restoring only the approved message text. |
| [test-summary.json](test-summary.json), [tests.csv](tests.csv) | Existing manifest: 39 classes, 177 passed, no failures or incomplete tests; 63.14 seconds excluding startup. MATLAB R2023b Update 1, macOS ARM64, Deep Learning Toolbox and Optimization Toolbox; `linprog` fallback, no Gurobi. |
| [static-checks.csv](static-checks.csv) | 144 static paper-protocol checks passed. |
| [saved-results-check.json](saved-results-check.json), [saved-summary-comparison.csv](saved-summary-comparison.csv) | E2: 450 episodes → 30 groups, 1,140 finite values. E3: 260 episodes → 20 groups, 1,368 finite values and 172 NaNs. Same CSV-precision tolerance as the earlier check. Fig. 2c: two 15-point method curves and 400 geometric-tail points match; PNG, PDF and FIG exported. |

Chinese strings used as identifiers, persisted status values, table labels, source-data values, test expectations or bilingual plot mappings remain unchanged. They are outside this annotation-only cleanup; the default plotting language remains English. Diagnostics that include those data values may still display Chinese names or labels.

The source comparison permits only reviewed human-facing messages, including error/warning bodies and log descriptions; exception identifiers, format arguments and control flow are unchanged. An independent review sampled translation fidelity, scientific units and panel references. It does not establish a new scientific result or revalidate every modeling assumption.

Source-file checksums change when comments change. Historical validation records, archive fingerprints and the existing cache-compatibility logic are preserved; no cache is relabeled as compatible. The earlier [repository-upgrade evidence](../2026-11-28/README.md) remains a separate record. At the date of this validation, GitHub contained the cleanup and the Zenodo v1.0.0 archives were unchanged, with a later manual version deferred. The subsequent v1.0.1 archive is described in [archive versions and maintenance](../../ARCHIVING.md); it does not turn this historical test result into a new runtime validation.

Repeat the static checks and manifest tests with the commands in [REPRODUCING.md](../../../REPRODUCING.md); repeat saved-data and figure checks with `addpath('docs/validation'); verify_saved_results();`. This validation did not rerun full training or the full manuscript experiment suite. Existing reproduction limitations in [VALIDATION.md](../../../VALIDATION.md) still apply.
