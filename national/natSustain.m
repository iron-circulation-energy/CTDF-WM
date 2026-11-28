function Z = natSustain(R, n)
%NATSUSTAIN Sustainability indicators per MWh discharged for each fuel route (national-assessment baseline parameters); write n.outDir/national_sustainability.csv.
%   Z = natSustain(R, n)；R = natAssess(...)，n = params_national()。
%   Routes: Fe (iron powder–oxide, green-hydrogen reduction + combustion in retrofitted coal plants), NH3 (green ammonia + pure-ammonia combustion in retrofitted coal plants), H2 (green hydrogen + hydrogen turbine).
%   Indicators (per MWh discharged)
%     rte          Round-trip efficiency (discharge energy/charging electricity)
%     reInput      Required wind/solar energy MWh = 1/rte
%     h2kg         Hydrogen consumed, kg (hydrogen LHV 33.33 kWh/kg)
%     waterGross   Electrolysis water demand, m^3 (n.water.perKgH2)
%     waterRecov   Water recoverable by condensation, m^3: water from iron-route reduction Fe2O3 + 3H2 → 2Fe + 3H2O is condensed and reused in the reduction plant
%                  (using stoichiometric hydrogen demand 3·2.016/(2·55.85) t H2/t Fe and n.water.stoich L/kg H2; water from combustion of hydrogen used for heat beyond stoichiometric demand
%                  and from ammonia/hydrogen-route combustion exits with flue gas and is excluded from recovery)
%     waterNet     Net water demand, m^3
%     massT        Fuel mass transported, t (iron: outbound powder + returning oxide, (1 + m_Ox)/e_out; ammonia: liquid-ammonia mass; hydrogen: hydrogen mass)
%     ironOutT     Outbound iron powder, t = 1/e_out (compared with about 0.43 t/MWh of 5000 kcal/kg thermal coal)
%     makeupT      Makeup iron per MWh, t (per-cycle loss n.fe.loss)
%     makeupCO2Lo/Hi  Embodied makeup-iron emissions, t CO2 (n.makeupCO2 range: green-hydrogen direct reduction to blast furnace–basic oxygen furnace)
%     directCO2    Direct combustion emissions, t CO2 (0 for all three routes)
%   Qualitative NOx and particulate discussion appears in the main text and supplement: iron-powder flames are hot; staged combustion and existing denitrification control NOx, while bag filters/electrostatic precipitators recover iron-oxide particles;
%   pure-ammonia combustion requires staged combustion and selective catalytic reduction to control NOx and N2O; hydrogen turbines require low-NOx burners.

f = n.fe;
h2lhv = 33.33e-3;                                 % MWh/kg
etaFe = R.info.etaFe;
etaH2 = R.info.etaH2;
etaNH3 = R.info.etaNH3;
route = ["Fe"; "NH3"; "H2"];
rte = [etaFe; etaNH3; etaH2];
h2kg = [f.kappa / f.etaSt; n.nh3.h2PerNH3 / n.nh3.etaSt; 1 / n.h2.etaGT] / h2lhv;
waterGross = h2kg * n.water.perKgH2 / 1e3;
eOutFe = f.etaSt * f.hFe;                         % MWh/t Fe
h2Stoich = 3 * 2.016 / (2 * 55.845) * 1e3;        % kg H2/t Fe，Fe2O3 + 3H2 → 2Fe + 3H2O
waterRecov = [h2Stoich / eOutFe * n.water.stoich / 1e3; 0; 0];
massT = [(1 + f.mOx) / eOutFe; 1 / (n.nh3.etaSt * 5.17); h2kg(3) / 1e3];
ironOutT = [1 / eOutFe; NaN; NaN];
makeupT = [f.loss / eOutFe; 0; 0];
Z = table(route, rte, 1 ./ rte, h2kg, waterGross, waterRecov, waterGross - waterRecov, massT, ironOutT, makeupT, ...
    makeupT * n.makeupCO2(1), makeupT * n.makeupCO2(2), zeros(3, 1), ...
    'VariableNames', {'route', 'rte', 'reInput', 'h2kg', 'waterGross', 'waterRecov', 'waterNet', 'massT', ...
    'ironOutT', 'makeupT', 'makeupCO2Lo', 'makeupCO2Hi', 'directCO2'});
if ~exist(n.outDir, 'dir')
    mkdir(n.outDir);
end
writetable(Z, fullfile(n.outDir, 'national_sustainability.csv'), 'Encoding', 'UTF-8');
fprintf(['Sustainability indicators (per MWh discharged): round-trip efficiency: iron %.1f%%, ammonia %.1f%%, hydrogen %.1f%%; net water use: iron %.2f, ammonia %.2f, hydrogen %.2f m3; ', ...
    'fuel mass stored and transported: iron %.2f t (including returned iron oxide), ammonia %.2f t; embodied emissions of make-up iron %.4f–%.4f t CO2.\n'], ...
    100 * Z.rte, Z.waterNet, Z.massT(1:2), Z.makeupCO2Lo(1), Z.makeupCO2Hi(1));
end
