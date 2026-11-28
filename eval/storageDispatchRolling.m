function o = storageDispatchRolling(w, P, sp, p, W, vMult)
%STORAGEDISPATCHROLLING Rolling finite-foresight dispatch for alternatives: symmetric information conditions with retrofit.
%   o = storageDispatchRolling(w, P, sp, p, W, vMult)
%   Solve an hourly LP (storageWindowLP) each day over the next W days (including today); execute only today's 24 h and carry stored energy forward daily;
%   represent the future beyond W days by terminal stored-energy unit value v_S = vMult·c^bk·η_d (1 MWh discharged replaces backup fuel and carbon costs),
%   with vMult selected by retirementForesight at reference power to minimize total evaluation-period cost (selection within the evaluation period favors the alternative).
%   Charge the difference between year-end stored energy and initial e_0 = 0.5·E_cap to operating costs at v_S (extra stored energy is a benefit), corresponding to perfect-foresight terminal constraint e_N ≥ e_0.
%   Output fields match storageDispatchLP: eue, op, cur, RE, plus eEnd, vS.

RE = reshape(w.RE, 24, []);
D = reshape(w.D, 24, []);
nd = size(RE, 2);
Ecap = P * sp.hours / sp.etaDischarge;
cBk = p.backup.fuelCost + w.carbon * p.backup.ef;
vS = vMult * cBk * sp.etaDischarge;
e = 0.5 * Ecap;
e0 = e;
u = 0;          % Online turbine capacity at the end of the previous executed segment (passed forward when operating constraints are enabled, avoiding repeated daily startup counting)
o = struct('eue', 0, 'op', 0, 'cur', 0, 'RE', 0);
for d = 1:nd
    win = d:min(nd, d + W - 1);
    wd = struct('RE', RE(:, win), 'D', D(:, win), 'carbon', w.carbon);
    r = storageWindowLP(wd, P, sp, p, struct('e0', e, 'termValue', vS, 'commitH', 24, 'u0', u));
    o.eue = o.eue + r.eue;
    o.op = o.op + r.op;
    o.cur = o.cur + r.cur;
    o.RE = o.RE + r.RE;
    e = r.eCommit;
    if isfield(r, 'uCommit'), u = r.uCommit; end
end
o.op = o.op - vS * (e - e0);
o.eEnd = e;
o.vS = vS;
end
