# Data sources and provenance

This document records what can be established from the supplied code and data. Original project code and third-party inputs have separate terms. [Project licence](LICENSE) · [Third-party notices](THIRD_PARTY_NOTICES.md)

## Saved results and design selection

The repository includes one [saved E2 MATLAB result](artifacts/paper/e2_results.mat) and four CSVs with episode and summary metrics for E2 and E3. The [artifact manifest](artifacts/paper/manifest.csv) identifies the source filenames, SHA-256 hashes, figure and table uses, and terms for all five files. The [artifact notes](artifacts/paper/README.md) explain the source checks. The [figure and table index](docs/FIGURE_INDEX.md) identifies other required inputs and the verification status for each manuscript item.

The [selected regional design](config/DESIGN_POINT.md) was recovered from matching saved configurations. The original validation scan table `T` and its episode records are missing. The [dataset v1.0.1 archive](https://doi.org/10.5281/zenodo.25116167) provides weather inputs and processed products, E1–E7 experiment structures, national results and figure/table exports. See [installation paths](REPRODUCING.md#3-install-the-zenodo-data). The five included E2/E3 artifacts are byte-identical to their corresponding archived files. A complete historical run still requires trained checkpoints, reconciliation of weather provenance and a verified match between saved results and their generating source revision.

The [software v1.0.1 archive](https://doi.org/10.5281/zenodo.25116077) preserves GitHub tag `v1.0.1` at commit `76a0791f6f04f0d6233e259b5372bbb58e913135`. Dataset v1.0.1 updates attribution and archive documentation while retaining the scientific payload and historical figure layout from v1.0.0. Both are fixed versions; GitHub may contain later changes. [Archive versions and terms](docs/ARCHIVING.md) distinguish the version DOIs from their all-version concept DOIs.

## Bundled national inputs

The files in `data/national/` are research inputs, with a mixture of source records, derived values, and study classifications.

| File | Contents | Recorded source and processing |
| --- | --- | --- |
| [coal_plants_cn.csv](data/national/coal_plants_cn.csv) | 874 plant records | The preprocessing script identifies WRI Global Power Plant Database (GPPD) v1.3.0 as its input. It selects Chinese coal plants whose GPPD source field is `GCPT`, assigns provinces using the supplied boundaries, and writes selected plant attributes. Off-polygon points within 50 km of a boundary vertex are assigned to the nearest province. More distant coal records are omitted. |
| [re_points_cn.csv](data/national/re_points_cn.csv) | 65 wind/solar representative points | Derived from GPPD plant locations and capacities, grouped using the supplied provincial boundaries. Capacity-weighted medoids represent the plants. Sufficiently dispersed groups use two medoids. Fallbacks use a solar representative point or a polygon-derived label point. These are study sampling locations. |
| [provinces_cn.csv](data/national/provinces_cn.csv) | 34 provincial units, including 31 assessed units | Names and codes come from the supplied GeoJSON. The preprocessing script averages the coordinates of the outer ring with the most vertices to place each label. It sets `assessed` to zero for Hong Kong, Macao, and Taiwan and to one for all other entries. |
| [prov_stats_2019.csv](data/national/prov_stats_2019.csv) | Statistics for 31 provinces | The supplementary manuscript cites the National Energy Administration's 2019 wind and solar grid-operation statistics and 2019 renewable-electricity monitoring report. Renewable consumption and consumption shares are used to infer total electricity consumption. A complete row-level source and compilation record is unavailable. |
| [uhv_dc_cn.csv](data/national/uhv_dc_cn.csv) | 30 endpoint records | Literature/news compilation of UHV DC capacity, distance, year, and operating/construction status. The source table describes 29 circuits, with one three-terminal circuit represented by two receiving endpoints. A complete project-by-project source list is unavailable. |
| [salt_cn.csv](data/national/salt_cn.csv) | 11 provincial salt-cavern classifications | Literature-based site descriptions and study-assigned suitability tiers. Individual rows retain `basis`, `ref`, and `status`. Four tier-3 rows are explicitly marked `待核实` (unverified). The tiers express screening assumptions about site suitability. |

The bundled coal file has 874 records. Joining by province as the assessment loader does leaves 872 plants in assessed provinces, totaling 895.99 GW, consistent with Supplementary Table 5. The two other records are in Hong Kong. The 65 renewable-point rows represent 62 distinct coordinate pairs. The source database is distributed under CC BY 4.0. [National input loader](national/natLoadInputs.m) · [WRI Global Power Plant Database v1.3.0](https://github.com/wri/global-power-plant-database)

The preprocessing script generates the coal, renewable-point, and provincial-unit tables from the GPPD input and a compatible provincial GeoJSON. The original inputs and their source checksums are outside the public package. The statistics, UHV, and salt-cavern tables were compiled separately. [make_national.py](data/national/prep/make_national.py)

Several source entries use `[N1]`–`[N13]`. The complete item-by-item mapping between those identifiers and the manuscript bibliography or original compilation records is unresolved. [National parameter sources](config/natSources.m)

## Weather and derived time series

The data preparation stage downloads hourly ERA5 reanalysis through the Open-Meteo historical API with its `era5` model selected. Downloaded caches under `data_real/` are excluded from Git; the versioned dataset separately includes the supplied regional and national weather files. [Download implementation](data/fetchERA5OpenMeteo.m) · [Open-Meteo source and licence notice](https://open-meteo.com/en/licence) · [C3S ERA5 catalogue](https://cds.climate.copernicus.eu/datasets/reanalysis-era5-single-levels)

The regional configuration uses 1995–2024 weather, with 2025 reserved for the trailing forecast window. The declared split is 1995–2014 for weather-model fitting, 2015–2019 for validation, and 2020–2024 for evaluation. External 2019 provincial statistics provide structural calibration. The national configuration specifies 2014–2023. [Paper settings](config/params_paper.m) · [Regional defaults](config/params_default.m) · [National settings](config/params_national.m)

Regional preparation transforms hourly weather into wind and solar capacity factors, applies the configured calibration, and aggregates daily energy. Regional load is a temperature-based scenario series calibrated with provincial statistics. National load and hydro treatment likewise include model assumptions. An externally supplied load CSV has its own provenance. [Regional data preparation](data/prepareRealData.m) · [National climate inputs](national/natClimate.m)

The weather provenance manifest records request identity, processing-source hashes, raw-cache hashes, derived-file hashes, fitting years, and calibration metadata. The cache schema leaves the original pre-interpolation missing-data mask and retrieval time unrecorded. [Weather provenance writer](data/writeWeatherProvenance.m)

## Maps and geographic derivatives

The supplied `china_provinces.geojson` and `china_map.mat` are outside the repository. Their metadata identify only a supplied provincial GeoJSON in EPSG:4490, including boundary lines. The original provider, redistribution terms, and correspondence to the manuscript's base-map approval number GS(2024)0650 remain unresolved. The MAT file is a plotting derivative. National preprocessing also uses the GeoJSON for province assignment and label coordinates. [Geographic-input instructions](plots/geo/README.md)

The geographic provenance gap also affects the assignment and label coordinates derived from the supplied boundaries. The submitted Figure 1 remains in the manuscript while its publication permissions are unresolved. See the figure index for the panels requiring the map MAT. [Manuscript figure and table index](docs/FIGURE_INDEX.md)

## Parameters and interpretation

The regional and national parameter catalogues identify literature values, derived values, scenario assumptions, and entries awaiting verification. The source labels identify synthetic smoke-case placeholders and disabled exploratory modules. [Regional parameter sources](config/paramSources.m) · [National parameter sources](config/natSources.m)
