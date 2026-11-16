# Recovered design point

`design_point.mat` was recovered on 2026-11-16 from the `p.design` field of a supplied saved run configuration, `config.mat`, associated with run `20261106_131641`. The complete structure was copied without inferring parameter values or rerunning optimization. Ten supplied configurations, including experiment and capacity/check configurations, contain the same structure.

| Field | Saved value |
| --- | --- |
| `pMult` | 0.75 |
| `cNominal` | 1,750,000 tonnes |
| `kappa` | 1.04 |
| Effective charging power | 1,275 MW per station; 3,825 MW total |
| Original scan stamps | `20261106_114007+20261106_122556` |
| Selection rule | Least annualized cost within one paired standard error, then least unserved load among ties |
| `minCostMult` / `minCostC` | 0.5 / 1,500,000 tonnes |

The source checksum, all saved design fields, corroborating configuration names and recovered-file checksum are recorded in [design_point.provenance.json](design_point.provenance.json). The MAT file also contains a `source` structure describing this recovery. It is a newly serialized recovery, not a claim to be the original standalone MAT file byte for byte.

The original `design_point.mat`, candidate table `T`, scan tables and validation episodes were not supplied. Their absence limits verification of the selection process, but the recovered structure is sufficient for `params_paper.m` to load the saved design. Do not equate this with rerunning or independently validating design optimization.

To recover the design from the same supplied source configuration in MATLAB:

```matlab
L = load('config.mat', 'p');
design = L.p.design;
save('design_point.mat', 'design', '-v7');
```

Verify the input checksum against the provenance JSON before doing so. This produces the same selected-design structure; the MAT bytes and recovery metadata can differ. The public repository includes only the extracted design and its provenance, rather than the full run configuration containing machine-specific paths.
