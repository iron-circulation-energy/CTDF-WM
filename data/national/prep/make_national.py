"""Prepare national-assessment inputs (one-time preprocessing).

Outputs are already included in data/national/; MATLAB reads only the CSVs.
Usage: python3 make_national.py <GPPD csv> <provincial GeoJSON> <output directory>
  GPPD: WRI Global Power Plant Database v1.3.0 (CC BY 4.0),
        https://github.com/wri/global-power-plant-database (output_database/global_power_plant_database.csv)
  GeoJSON: user-supplied standard provincial boundary map of China
           (plots/geo/china_provinces.geojson, EPSG:4490).

Outputs:
  coal_plants_cn.csv  Chinese coal plants (GPPD primary_fuel = Coal, source = GCPT), assigned by point-in-polygon tests.
                      Plants outside all polygons due to coastline simplification are assigned to the nearest province
                      if within 50 km; the distance is recorded in distKm.
  re_points_cn.csv    Provincial wind/PV representative sites: capacity-weighted medoids of the corresponding GPPD plants.
                      Each medoid is an actual plant minimizing the weighted sum of great-circle distances to other plants.
                      Use two sites (weighted k-medoids, k = 2) when the weighted RMS distance exceeds 350 km and there are
                      at least 10 plants; weights are the cluster capacity shares. If a province has no GPPD wind plants,
                      use the PV medoid (method = pvMedoid); if neither exists, use the mean of the vertices of the
                      largest provincial polygon ring (method = label).
  provinces_cn.csv    Provincial names, national-standard codes, abbreviations, label points and inclusion flags.
                      Hong Kong, Macao and Taiwan lack 2019 statistics and are excluded from the assessment.
"""
import csv
import json
import math
import sys

import numpy as np
from matplotlib.path import Path

R_EARTH = 6371.0


def hav(lon1, lat1, lon2, lat2):
    lon1, lat1, lon2, lat2 = map(np.radians, (lon1, lat1, lon2, lat2))
    a = np.sin((lat2 - lat1) / 2) ** 2 + np.cos(lat1) * np.cos(lat2) * np.sin((lon2 - lon1) / 2) ** 2
    return 2 * R_EARTH * np.arcsin(np.sqrt(np.minimum(1.0, a)))


def load_prov(geo):
    g = json.load(open(geo, encoding='utf-8'))
    prov = []
    for f in g['features']:
        if f['geometry']['type'] != 'MultiPolygon':
            continue
        name = f['properties']['name']
        gb = f['properties'].get('gb', '')
        polys = []
        for poly in f['geometry']['coordinates']:
            outer = np.asarray(poly[0], float)
            holes = [np.asarray(h, float) for h in poly[1:]]
            polys.append((Path(outer[:, :2]), [Path(h[:, :2]) for h in holes], outer[:, :2]))
        big = max(polys, key=lambda t: len(t[2]))[2]
        prov.append(dict(name=name, gb=gb, polys=polys, label=big.mean(axis=0)))
    prov.sort(key=lambda d: d['gb'])
    return prov


def locate(prov, lon, lat):
    pt = (lon, lat)
    for i, p in enumerate(prov):
        for outer, holes, _ in p['polys']:
            if outer.contains_point(pt) and not any(h.contains_point(pt) for h in holes):
                return i, 0.0
    # Nearest province (minimum distance to a boundary vertex).
    best, bd = -1, 1e9
    for i, p in enumerate(prov):
        for _, _, ring in p['polys']:
            d = hav(lon, lat, ring[:, 0], ring[:, 1]).min()
            if d < bd:
                best, bd = i, d
    return best, bd


def wmedoid(lon, lat, w, idx):
    D = hav(lon[idx][:, None], lat[idx][:, None], lon[idx][None, :], lat[idx][None, :])
    c = (D * w[idx][None, :]).sum(axis=1)
    k = idx[int(np.argmin(c))]
    rms = math.sqrt((w[idx] * hav(lon[k], lat[k], lon[idx], lat[idx]) ** 2).sum() / w[idx].sum())
    return k, rms


def kmedoids2(lon, lat, w, idx, iters=50):
    # Initialize with the weighted medoid and the plant farthest from it by weighted distance.
    k1, _ = wmedoid(lon, lat, w, idx)
    d = hav(lon[k1], lat[k1], lon[idx], lat[idx]) * np.sqrt(w[idx])
    k2 = idx[int(np.argmax(d))]
    med = [k1, k2]
    for _ in range(iters):
        D = np.stack([hav(lon[m], lat[m], lon[idx], lat[idx]) for m in med])
        lab = D.argmin(axis=0)
        new = []
        for c in range(2):
            sub = idx[lab == c]
            if len(sub) == 0:
                new.append(med[c])
                continue
            new.append(wmedoid(lon, lat, w, sub)[0])
        if new == med:
            break
        med = new
    D = np.stack([hav(lon[m], lat[m], lon[idx], lat[idx]) for m in med])
    lab = D.argmin(axis=0)
    wt = [w[idx][lab == c].sum() for c in range(2)]
    return med, wt


def main(gppd, geo, out):
    prov = load_prov(geo)
    rows = list(csv.DictReader(open(gppd, encoding='utf-8')))
    chn = [r for r in rows if r['country'] == 'CHN']
    # 1. Coal-fired power plants.
    # Use GCPT records only: the other 72 Chinese coal records in GPPD (Industry About, etc.) mostly duplicate GCPT entries or have inconsistent fuel labels.
    coal = [r for r in chn if r['primary_fuel'] == 'Coal' and r['source'] == 'GCPT']
    with open(f'{out}/coal_plants_cn.csv', 'w', newline='', encoding='utf-8') as fh:
        wtr = csv.writer(fh)
        wtr.writerow(['gppd_id', 'name', 'prov', 'lon', 'lat', 'mw', 'year', 'owner', 'source', 'distKm'])
        nout = 0
        for r in coal:
            lon, lat = float(r['longitude']), float(r['latitude'])
            i, d = locate(prov, lon, lat)
            if d > 50:
                print('Far from land; skipping:', r['name'], lon, lat, round(d, 1))
                nout += 1
                continue
            yr = r['commissioning_year']
            yr = '' if yr == '' else str(int(round(float(yr))))
            wtr.writerow([r['gppd_idnr'], r['name'], prov[i]['name'], f'{lon:.4f}', f'{lat:.4f}',
                          f"{float(r['capacity_mw']):.1f}", yr, r['owner'], r['source'], f'{d:.1f}'])
    # 2. Representative wind and PV sites.
    with open(f'{out}/re_points_cn.csv', 'w', newline='', encoding='utf-8') as fh:
        wtr = csv.writer(fh)
        wtr.writerow(['prov', 'kind', 'k', 'lon', 'lat', 'weight', 'nPlants', 'mwGPPD', 'rmsKm', 'method', 'siteName'])
        med1 = {}
        for kind, fuel in (('pv', 'Solar'), ('wind', 'Wind')):
            sel = [r for r in chn if r['primary_fuel'] == fuel]
            lon = np.array([float(r['longitude']) for r in sel])
            lat = np.array([float(r['latitude']) for r in sel])
            w = np.array([float(r['capacity_mw']) for r in sel])
            pid = np.array([locate(prov, a, b)[0] for a, b in zip(lon, lat)])
            for i, p in enumerate(prov):
                if p['name'] in ('香港特别行政区', '澳门特别行政区', '台湾省'):
                    continue
                idx = np.where(pid == i)[0]
                mw = w[idx].sum()
                if len(idx) == 0:
                    if kind == 'wind' and p['name'] in med1:
                        a, b, nm = med1[p['name']]
                        wtr.writerow([p['name'], kind, 1, f'{a:.4f}', f'{b:.4f}', '1', 0, '0', '', 'pvMedoid', nm])
                    else:
                        L = p['label']
                        wtr.writerow([p['name'], kind, 1, f'{L[0]:.4f}', f'{L[1]:.4f}', '1', 0, '0', '', 'label', ''])
                    continue
                k, rms = wmedoid(lon, lat, w, idx)
                if kind == 'pv':
                    med1[p['name']] = (lon[k], lat[k], sel[k]['name'])
                if rms > 350 and len(idx) >= 10:
                    med, wt = kmedoids2(lon, lat, w, idx)
                    for c in range(2):
                        m = med[c]
                        wtr.writerow([p['name'], kind, c + 1, f'{lon[m]:.4f}', f'{lat[m]:.4f}', f'{wt[c] / mw:.3f}',
                                      len(idx), f'{mw:.0f}', f'{rms:.0f}', 'kmedoids2', sel[m]['name']])
                else:
                    wtr.writerow([p['name'], kind, 1, f'{lon[k]:.4f}', f'{lat[k]:.4f}', '1', len(idx), f'{mw:.0f}',
                                  f'{rms:.0f}', 'medoid', sel[k]['name']])
    # 3. Province list (names, national-standard codes and label points).
    with open(f'{out}/provinces_cn.csv', 'w', newline='', encoding='utf-8') as fh:
        wtr = csv.writer(fh)
        wtr.writerow(['prov', 'gb', 'short', 'labelLon', 'labelLat', 'assessed'])
        for p in prov:
            short = p['name']
            for suf in ('维吾尔自治区', '壮族自治区', '回族自治区', '特别行政区', '自治区', '省', '市'):
                if short.endswith(suf):
                    short = short[: -len(suf)]
                    break
            ass = 0 if p['name'] in ('香港特别行政区', '澳门特别行政区', '台湾省') else 1
            wtr.writerow([p['name'], p['gb'], short, f"{p['label'][0]:.4f}", f"{p['label'][1]:.4f}", ass])


if __name__ == '__main__':
    main(sys.argv[1], sys.argv[2], sys.argv[3])
