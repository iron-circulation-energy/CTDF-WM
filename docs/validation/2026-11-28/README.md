# Validation evidence — 2026-11-28

These files record checks performed for the repository upgrade. The interpretation and limitations are in [VALIDATION.md](../../../VALIDATION.md).

| File | Evidence |
| --- | --- |
| [baseline-summary.json](baseline-summary.json) | Scientific source commit, environment, 177-test result and 144-check static protocol result |
| [tests.csv](tests.csv) | Individual test names, pass/fail/incomplete flags and durations |
| [static-checks.csv](static-checks.csv) | Individual protocol check identifiers and statuses, with local input paths omitted |
| [saved-results-check.json](saved-results-check.json) | Year-aware E2/E3 summary comparisons and saved FIG coordinate checks |
| [saved-summary-comparison.csv](saved-summary-comparison.csv) | Per-column finite/NaN counts and numeric differences |
| [checked-files.json](checked-files.json) | SHA-256 and sizes for the checked example, verification function, original plotter, floor helper and README image |

For this earlier repository-upgrade check, the scientific code and test manifest were unchanged from `14fc9df4c9f9f7af45693d13f71ecb4cdbf188f3`. The artifact bytes are independently identified by the [paper manifest](../../../artifacts/paper/manifest.csv). The report records the code and data checks available for this upgrade, without claiming the exact historical revision that originally generated the saved experiments.

To rerun the saved-data checks, call [verify_saved_results](../verify_saved_results.m) from MATLAB. It writes new reports to the ignored `results/validation/` directory; it does not overwrite this dated evidence. The original test command is in [REPRODUCING.md](../../../REPRODUCING.md#2-check-configuration-and-run-the-tests).
