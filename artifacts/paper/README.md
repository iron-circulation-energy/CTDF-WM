# Saved paper outputs

These five files come from the supplied CTDF-WM results package. [The manifest](manifest.csv) records their repository-relative paths, original basenames, byte counts, SHA-256 checksums, paper mappings, and terms reference.

| File | Contents |
| --- | --- |
| [e2_results.mat](e2_results.mat) | Saved E2 experiment structure, including the summary, capacity references, and transition estimates used to redraw Fig. 2c. |
| [E2_episodes.csv](E2_episodes.csv) | Episode-level outcomes for the circulating-mass scan behind Fig. 2. |
| [E2_summary.csv](E2_summary.csv) | Saved method-by-mass summaries for that scan. |
| [E3_episodes.csv](E3_episodes.csv) | Episode-level outcomes from the method comparisons behind Fig. 3 and Supplementary Table 2. |
| [E3_summary.csv](E3_summary.csv) | Saved method-by-scenario summaries supporting those comparisons. |

## Provenance

MATLAB R2023b verified full structural equality with `isequaln` between `e2` in the supplied `results(1).mat` and `results.e2` in `results_all.mat`. The former contains one top-level variable, `e2`, and was copied byte for byte under the name `e2_results.mat`. The four CSVs retain their original names and bytes. All five copies match the supplied input manifest's sizes and hashes.

The checks establish the identity of the saved outputs. Their correspondence to a precise historical source revision and complete input chain has yet to be established. The [MATLAB redraw example](../../examples/README.md) uses the saved E2 result to render Fig. 2c as a standalone plot.

## Applicable terms

These supplied research outputs are published with permission for inclusion in this repository. This publication assigns no additional reuse licence or DOI to the outputs. The repository's [MIT licence](../../LICENSE) applies to original project code and documentation. Research outputs and any underlying third-party data have separate terms. See [data sources](../../DATA_SOURCES.md) and [third-party notices](../../THIRD_PARTY_NOTICES.md) for the source terms documented by the project.
