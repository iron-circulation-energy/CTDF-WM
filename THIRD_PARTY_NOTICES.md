# Third-party notices

The MIT licence covers the authors' original project code and documentation. Saved results, third-party inputs and separately installed software have separate terms. [Project licence](LICENSE)

## Saved CTDF-WM outputs

The five files listed in the artifact manifest match the [published dataset v1.0.0](https://doi.org/10.5281/zenodo.24053519). That record and its attribution file apply CC BY 4.0 to the authors' original data and results, while preserving third-party terms. Cite the dataset creators, title and version DOI, link the licence and identify changes. The manifest records original names and hashes; the historical generating revision remains unresolved. [Saved paper outputs](artifacts/paper/README.md#applicable-terms) · [Artifact manifest](artifacts/paper/manifest.csv)

## WRI Global Power Plant Database

World Resources Institute and the Global Power Plant Database contributors released **Global Power Plant Database v1.3.0** under Creative Commons Attribution 4.0 International. [WRI database and attribution](https://github.com/wri/global-power-plant-database) · [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/)

The bundled coal and renewable-point CSVs contain adaptations. The project selects records and fields, assigns provinces, formats coordinates and attributes, and derives representative renewable locations. Preserve source attribution, the licence link and the description of changes when redistributing these data or adaptations. [Coal plants](data/national/coal_plants_cn.csv) · [Renewable points](data/national/re_points_cn.csv) · [Preprocessing](data/national/prep/make_national.py)

## Open-Meteo and ERA5 weather

The project retrieves ERA5 reanalysis from the Copernicus Climate Change Service (C3S) through the Open-Meteo historical API. Open-Meteo offers API data under CC BY 4.0 and requires a source link beside displayed data. C3S lists CC BY 4.0 for its ERA5 single-level product. Credit both sources, link the applicable terms, and identify transformations when sharing derived weather data. [Open-Meteo licence](https://open-meteo.com/en/licence) · [C3S ERA5 catalogue](https://cds.climate.copernicus.eu/datasets/reanalysis-era5-single-levels)

Project attribution can read “Weather data via Open-Meteo, from ERA5 reanalysis by C3S. CTDF-WM applies capacity-factor conversion, calibration and daily aggregation, and reconstructs load from temperature under scenario assumptions.” [Open-Meteo](https://open-meteo.com/) · [Project data preparation](data/prepareRealData.m)

The code cites Hersbach et al. (2020), *Quarterly Journal of the Royal Meteorological Society*, volume 146, pages 1999–2049, for ERA5. API access conditions and quotas are separate from the data licence. Weather caches are excluded from Git; supplied weather files are available in the dataset archive. [Historical Weather API](https://open-meteo.com/en/docs/historical-weather-api)

## Provincial boundaries

The supplied source package contained two local geographic inputs that remain outside the repository.

- `plots/geo/china_provinces.geojson`
- `plots/geo/china_map.mat`

Their recorded provenance is “user-provided”. The original provider, redistribution terms, and correspondence to the manuscript's base-map approval number GS(2024)0650 remain unresolved. These gaps also affect permission to distribute the manuscript's embedded Figure 1. The numeric national input tables retain derived labels and spatial assignments from the supplied boundaries. [Geographic inputs](plots/geo/README.md) · [Data sources](DATA_SOURCES.md#maps-and-geographic-derivatives)

## Other national compilations

`data/national/prov_stats_2019.csv`, `data/national/uhv_dc_cn.csv`, and `data/national/salt_cn.csv` contain compiled statistics, literature-derived entries, and study classifications. These tables retain their original source labels. The complete mapping to the underlying bibliography, compilation records, and terms is unresolved. [Bundled national inputs](DATA_SOURCES.md#bundled-national-inputs)

## External software

MATLAB and its toolboxes, the optional Gurobi MATLAB interface, and Python preprocessing packages are installed separately under their own licences. [Reproduction requirements](REPRODUCING.md)
