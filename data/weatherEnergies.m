function [EW, ES, EL] = weatherEnergies(reg, eW, eS, eL, doy, p)
%WEATHERENERGIES Compute daily energy from latent states.
%   EW = capW·24·min(cfWmax, cfW(doy)·mW(reg)·max(0, 1 + eW))
%   ES = capS·24·min(cfSmax, cfS(doy)·mS(reg)·max(0, 1 + eS))
%   EL = L̄·24·lf(doy)·(1 + eL)
%   reg is 1 (normal), 2 (low wind/solar), or 3 (surplus); inputs may be arrays of matching size. Units: MWh.

w = p.weather;
cfW = w.cfW0 + w.cfWamp * cos(2 * pi * (doy - w.cfWpeak) / 365);
cfS = w.cfS0 + w.cfSamp * cos(2 * pi * (doy - w.cfSpeak) / 365);
mW = reshape(w.mW(reg), size(reg));
mS = reshape(w.mS(reg), size(reg));
EW = p.re.capW * 24 * min(w.cfWmax, cfW .* mW .* max(0, 1 + eW));
ES = p.re.capS * 24 * min(w.cfSmax, cfS .* mS .* max(0, 1 + eS));
lf = 1 + w.lAmp1 * cos(2 * pi * (doy - w.lPeak1) / 365) + w.lAmp2 * cos(4 * pi * (doy - w.lPeak2) / 365);
EL = p.load.mean * 24 * lf .* (1 + eL);
end
