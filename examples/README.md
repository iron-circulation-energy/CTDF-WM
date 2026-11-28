# Redraw Fig. 2c from the saved result

From the repository root, run the following in MATLAB R2023b.

```matlab
addpath('examples');
files = redraw_saved_result();
```

For a shell invocation from the same folder, run `matlab -batch "addpath('examples'); files = redraw_saved_result(); disp(files)"`.

The example requires base MATLAB with graphics export support, the repository's `config/` and `plots/` functions, and [the saved E2 MAT file](../artifacts/paper/e2_results.mat). The solver and training toolboxes belong to the full experiment workflow. The redraw reads the saved E2 result and uses `params_paper()` for the plot style, with no downloads, simulation, or training.

The function writes `results/examples/mass_risk_curve.png`, `.pdf`, and `.fig` under the repository root. It returns their absolute paths as `files.png`, `files.pdf`, and `files.fig`. Once `examples/` is on the MATLAB path, the defaults work from any current folder. To use different directories, call `redraw_saved_result(artifactDir, outputDir)`. Use `""` for either default. The artifact directory must contain `e2_results.mat`. Relative directory overrides resolve against MATLAB's current folder.

The standalone plot uses the same `F21_reliabilityCurve` routine as panel c in `paperFigures.m`. Its horizontal coordinate is circulating mass `c/M_crit` and its plotted method values are `max((eventF_mean - Pinf)/(1 - Pinf), 1e-4)`. The `eventFloor` helper estimates `Pinf` as the mean event-based starvation frequency for CTDF-WM over `[M_crit, 2*M_crit]` in the saved summary. The dashed geometric tail and the mass references also come from the saved result. This example redraws the supplied curve. See the [reproduction guide](../REPRODUCING.md) for the separate process of rerunning the numerical experiments.
