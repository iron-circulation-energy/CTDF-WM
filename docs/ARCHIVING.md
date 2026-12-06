# Archives and manual version maintenance

The project maintains its existing Zenodo deposits manually. GitHub is the development repository; each Zenodo version identifies a fixed archive. The public metadata and ZIP checksums were checked on 2026-11-28; the dataset checksum and installation layout are in [REPRODUCING.md](../REPRODUCING.md#3-install-the-zenodo-data).

| Record | Version DOI (v1.0.0) | Concept DOI (all versions) | Record licence |
| --- | --- | --- | --- |
| Software | [10.5281/zenodo.24053372](https://doi.org/10.5281/zenodo.24053372) | [10.5281/zenodo.24053371](https://doi.org/10.5281/zenodo.24053371) | MIT |
| Dataset | [10.5281/zenodo.24053519](https://doi.org/10.5281/zenodo.24053519) | [10.5281/zenodo.24053518](https://doi.org/10.5281/zenodo.24053518) | CC BY 4.0, with third-party terms retained |

The README DOI badges point to the specific v1.0.0 records. [CITATION.cff](../CITATION.cff) identifies the GitHub v1.0.1 release, which has no assigned Zenodo DOI. A concept DOI represents the version family and resolves to the latest version. For reproducibility, cite the version actually used; if a revision uses a newer archive, update that version citation. An unchanged concept DOI does not make an older version DOI identify newer files. [Zenodo DOI versioning](https://zenodo.org/help/versioning)

## Relationship to GitHub

The software ZIP contains 297 MATLAB/Python/numeric-input/selected-design files that are byte-identical to their counterparts in the GitHub upgrade at `861c0a8`. The live repository additionally contains later documentation, the small E2/E3 example package, the redraw/verification entry points and English annotation/message edits. The existing Zenodo v1.0.0 DOI does not archive those later additions. The exact historical Git commit that originally produced the experimental results remains unresolved.

The root [LICENSE](../LICENSE) retains the archived software's MIT terms, with its copyright line updated to the six current authors. The GitHub [saved-data licence](../artifacts/paper/LICENSE) records the same six authors under the existing CC BY 4.0 terms. The dataset record declares CC BY 4.0; preserve its attribution and third-party notices. A software licence does not replace data-source terms.

GitHub [v1.0.1](https://github.com/iron-circulation-energy/CTDF-WM/releases/tag/v1.0.1) updates the author metadata and attribution. The checked-in [.zenodo.json](../.zenodo.json) is a local metadata file; adding it does not edit a Zenodo record. This release does not update Zenodo metadata or files. A new manual Zenodo version remains deferred until external review has passed; the existing software and dataset archives remain unchanged.

## Publish a subsequent version

1. Finish and review the GitHub changes. Record the exact commit, validation scope, data version and file checksums; prepare a versioned ZIP and release notes.
2. Open the existing software or dataset record above and choose **New version**. Upload the new files to that version draft and describe which commit and data it preserves. Update the dataset separately only when its contents change.
3. Publish the new version when its archive is ready. Retain the existing version family rather than starting an unrelated deposit. Zenodo assigns a new version DOI and retains the concept DOI. [Manage versions](https://help.zenodo.org/docs/deposit/manage-versions/)
4. Update GitHub badges, `CITATION.cff` and manuscript references as appropriate for the version used. Keep prior version links in release notes so earlier results remain traceable.
5. Preserve the [GitHub repository](https://github.com/iron-circulation-energy/CTDF-WM) link in each Zenodo record's software metadata, add the relevant commit/tag for the new archive, and retain the companion code or data DOI. Both current records already expose the GitHub URL through `code:codeRepository`, and their descriptions cross-reference each other's DOI. These links do not turn on automatic archiving.

This workflow does not need the repository's Zenodo GitHub integration enabled. When that integration is enabled, a GitHub Release can trigger automated archiving; an ordinary Git push or PR merge is not that release event. A new automatically archived release should not be assumed to update this manually maintained record family. Keep automated archiving off for this repository when following this manual workflow. [Zenodo GitHub archiving](https://help.zenodo.org/docs/github/archive-software/github-upload/)

Editing a record's descriptive metadata or reciprocal links does not itself require a new file version. No GitHub Release or new Zenodo version is created by adding the badges. Account integration settings and Zenodo metadata changes are separate from this repository documentation update.
