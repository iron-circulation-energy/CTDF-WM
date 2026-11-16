# Validation record

Latest validation: **2026-11-16**.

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
