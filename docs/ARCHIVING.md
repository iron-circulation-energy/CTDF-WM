# Archives and manual version maintenance

The project maintains its existing Zenodo deposits manually. GitHub is the development repository; each Zenodo version identifies a fixed archive. The v1.0.1 archives were deposited on 2026-12-12; both public records were checked for the six-author order and affiliations, version, licence, reciprocal links, file size and matching MD5. The dataset checksum and installation layout are also in [REPRODUCING.md](../REPRODUCING.md#3-install-the-zenodo-data).

| Record | Version DOI (v1.0.1) | Concept DOI (all versions) | Record licence |
| --- | --- | --- | --- |
| Software | [10.5281/zenodo.25116077](https://doi.org/10.5281/zenodo.25116077) | [10.5281/zenodo.24053371](https://doi.org/10.5281/zenodo.24053371) | MIT |
| Dataset | [10.5281/zenodo.25116167](https://doi.org/10.5281/zenodo.25116167) | [10.5281/zenodo.24053518](https://doi.org/10.5281/zenodo.24053518) | CC BY 4.0, with third-party terms retained |

The README DOI badges point to the specific v1.0.1 records. [CITATION.cff](../CITATION.cff) identifies the software v1.0.1 archive. A concept DOI represents the version family and resolves to the latest version. For reproducibility, cite the version actually used; if a revision uses a newer archive, update that version citation. An unchanged concept DOI does not make an older version DOI identify newer files. [Zenodo DOI versioning](https://zenodo.org/help/versioning)

## Version 1.0.1 and its GitHub snapshot

`CTDF-WM_Software_v1.0.1.zip` preserves all 378 tracked files at GitHub [tag v1.0.1](https://github.com/iron-circulation-energy/CTDF-WM/releases/tag/v1.0.1), commit `76a0791f6f04f0d6233e259b5372bbb58e913135`, tree `9141913fc1455604c268b92922188955a3e118f3`. Each member was compared with its Git blob and is byte-identical. This includes the saved E2/E3 example, English annotation/message cleanup, revised Figures 2–6 plotting functions, ETOPO relief subset and six-author metadata. The source tag is unchanged. Later commits on `main` update archive links and documentation; they are not part of that archived tag.

The code ZIP preserves the original release documentation, including its v1.0.0 DOI badges and statements that the release had not yet been deposited on Zenodo. Those statements describe its publication status on 2026-12-06. The Zenodo record and this live documentation provide the subsequent archive information without rewriting the fixed source snapshot.

`CTDF-WM_Dataset_v1.0.1.zip` updates only `README.txt`, `CITATION.cff`, `LICENSE_AND_ATTRIBUTION.txt`, `MANIFEST.json` and `SHA256SUMS.txt`. The other 1,037 members, including every scientific data/result file, provenance file and all 75 archived figure files, retain their v1.0.0 bytes. The figure files preserve the earlier layout; no new outputs from the December 2026 Figures 2–6 redraw are included. The dataset citation and attribution now record all six authors and their affiliations.

Both ZIPs pass CRC checks. This archive update used static metadata and file-integrity verification only: no MATLAB execution, model training, simulation or figure generation was performed. Earlier runtime checks do not validate the new plotting code or establish full independent reproduction. Original design-scan table `T`, historical training checkpoints, main progress cache and permitted geographic boundary inputs remain separate requirements. The exact historical Git commit that originally produced the saved experimental results remains unresolved.

| Archive file | Bytes | MD5 |
| --- | ---: | --- |
| `CTDF-WM_Software_v1.0.1.zip` | 36,039,639 | `45b6f32b04cfecf686092a9870fb530d` |
| `CTDF-WM_Dataset_v1.0.1.zip` | 196,412,204 | `58824b5735471a31f40485746468b122` |

SHA-256 checksums:

```text
a33e0e11c1a87c6806a225033af3809289b9ae268362054297de4700089e154c  CTDF-WM_Software_v1.0.1.zip
b95586c55a9b481a2c9c39c3f58b948fbfe38c03d4bf34e769060e77b65795ae  CTDF-WM_Dataset_v1.0.1.zip
```

The root [LICENSE](../LICENSE) retains MIT terms, with all six authors in its copyright line. The GitHub [saved-data licence](../artifacts/paper/LICENSE) records the same six authors under CC BY 4.0. Preserve the dataset's attribution and third-party notices; a software licence does not replace data-source terms. The checked-in [.zenodo.json](../.zenodo.json) records software metadata and the companion dataset DOI; editing this file alone does not edit a Zenodo record.

## Historical version 1.0.0

| Record | Version DOI (v1.0.0) |
| --- | --- |
| Software | [10.5281/zenodo.24053372](https://doi.org/10.5281/zenodo.24053372) |
| Dataset | [10.5281/zenodo.24053519](https://doi.org/10.5281/zenodo.24053519) |

The original software ZIP contains 297 MATLAB/Python/numeric-input/selected-design files that match their counterparts in the earlier GitHub upgrade at `861c0a8`. It does not archive the later examples, documentation, English cleanup or plotting update. The original dataset ZIP is 196,475,713 bytes with MD5 `cac9f3e5d7534a3d305d6924eb5fd914`. Both v1.0.0 archives remain available as fixed versions; use their identifiers when citing those exact archives.

## Publish a subsequent version

1. Finish and review the GitHub changes. Record the exact commit, validation scope, data version and file checksums; prepare a versioned ZIP and release notes.
2. Open the existing software or dataset record above and choose **New version**. Upload the new files to that version draft and describe which commit and data it preserves. Update the dataset separately only when its contents change.
3. Publish the new version when its archive is ready. Retain the existing version family rather than starting an unrelated deposit. Zenodo assigns a new version DOI and retains the concept DOI. [Manage versions](https://help.zenodo.org/docs/deposit/manage-versions/)
4. Update GitHub badges, `CITATION.cff` and manuscript references as appropriate for the version used. Keep prior version links in release notes so earlier results remain traceable.
5. Preserve the [GitHub repository](https://github.com/iron-circulation-energy/CTDF-WM) link in each Zenodo record's software metadata, add the relevant commit/tag for the new archive, and retain the companion code or data DOI. Descriptions and related-work identifiers cross-reference the companion version. These links do not turn on automatic archiving.

This workflow does not need the repository's Zenodo GitHub integration enabled. When that integration is enabled, a GitHub Release can trigger automated archiving; an ordinary Git push or PR merge is not that release event. A new automatically archived release should not be assumed to update this manually maintained record family. Keep automated archiving off for this repository when following this manual workflow. [Zenodo GitHub archiving](https://help.zenodo.org/docs/github/archive-software/github-upload/)

Editing a record's descriptive metadata or reciprocal links does not itself require a new file version. No additional GitHub Release or new Zenodo version is created by updating the badges after a deposit. Account integration settings and Zenodo metadata changes are separate from repository documentation changes.
