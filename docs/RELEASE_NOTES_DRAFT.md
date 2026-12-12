# Release notes draft — repository upgrade

Prepared on 2026-11-28. This historical draft describes the repository upgrade and does not announce a new paper publication or DOI. The subsequent GitHub release and its later Zenodo deposit are documented in [v1.0.1 release notes](releases/v1.0.1.md).

## Research materials and navigation

- Reorganize the English README around the circulating-iron system, capacity and reliability, anticipatory coordination, and the corridor and national cases.
- Map all 6 main figures, 17 supplementary figures and 9 supplementary tables to their producers, inputs, availability and verification status.
- Include a small, traceable E2/E3 result package: one E2 MAT file and four episode/summary CSVs, with original filenames, sizes, SHA-256 hashes and terms.
- Add a standalone Fig. 2c redraw that exports PNG, PDF and FIG without weather downloads, training or experiment evaluation.
- Clarify reproduction paths, citation metadata, contribution rules and artifact provenance.

## English source annotations

- Translate MATLAB comments/help text, the Python preprocessing documentation and standalone runtime diagnostics into English.
- Preserve the algorithms, parameters, data-bearing strings, table keys, bilingual label mappings and test assertions.
- Check executable content independently of annotation changes and preserve the original numeric artifact bytes.

## Verification

The 2026-11-28 checks passed 144 static paper-protocol checks and all 177 tests in the existing 39-class manifest. Saved E2/E3 episodes reproduce the corresponding year-aware summaries within the documented CSV-precision tolerance. The exported Fig. 2c matches the saved data at all 30 method-curve points and 400 geometric-tail points. See [VALIDATION.md](../VALIDATION.md) for environment, evidence and repeatable commands.

The scientific executable content, model parameters, numerical inputs and test assertions are preserved; source-file bytes change with translated comments and standalone diagnostic text. The included result files retain their supplied bytes.

## Archive boundary

At the time of this draft, the software v1.0.0 archive did not include the upgrade's added examples, documentation or English annotation/message edits, and a later Zenodo version was deferred. The subsequent [software v1.0.1 archive](https://doi.org/10.5281/zenodo.25116077) preserves GitHub tag `v1.0.1` at commit `76a0791f6f04f0d6233e259b5372bbb58e913135`, including those changes and the later figure patch. The [archive record](ARCHIVING.md) documents the exact snapshot, file hashes and separate dataset update; the [citation file](../CITATION.cff) now identifies that software version DOI. Earlier archives remain available under their original identifiers.

Full independent reproduction remains unverified. Original design-scan evidence, complete weather provenance, trained checkpoints and permitted map inputs remain outstanding. The [figure index](FIGURE_INDEX.md) also records caption/renderer differences that require author reconciliation before a full figure release. This upgrade establishes a saved-result redraw and code checks; it does not regenerate all manuscript experiments.
