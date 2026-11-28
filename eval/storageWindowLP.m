function o = storageWindowLP(w, P, sp, p, opt)
%STORAGEWINDOWLP Hourly dispatch LP for alternatives (same model as baselines/storageDispatchLP), with optional initial stored energy,
% end-of-window stored-energy value, and execution segment for rolling limited-foresight dispatch storageDispatchRolling; without opt, results match storageDispatchLP.
% opt (optional, for rolling limited-foresight dispatch storageDispatchRolling):
%   e0         Initial stored energy (MWh, default 0.5·E_cap)
%   termValue  Unit value of stored energy at window end (CNY/MWh stored); if given, enter −termValue·e_N in the objective with no terminal constraint,
%              default empty, imposing terminal constraint e_N ≥ e_0 (original perfect-foresight convention)
%   commitH    Count energy and cost only over the first commitH hours (execution segment), and return stored energy eCommit at that time (default all hours)
% Variable order: ch, dis, e, bk, cur, shed, ovg, each of length Nh.
RE = w.RE(:);
D = w.D(:);
Nh = numel(RE);
iC = (1:Nh)';
iD = Nh + iC;
iE = 2 * Nh + iC;
iB = 3 * Nh + iC;
iU = 4 * Nh + iC;
iS = 5 * Nh + iC;
iO = 6 * Nh + iC;
nv = 7 * Nh;
if nargin < 5 || isempty(opt)
    opt = struct();
end
Ecap = P * sp.hours / sp.etaDischarge;
e0 = 0.5 * Ecap;
if isfield(opt, 'e0') && ~isempty(opt.e0)
    e0 = min(max(opt.e0, 0), Ecap);
end
termValue = [];
if isfield(opt, 'termValue')
    termValue = opt.termValue;
end
cH = Nh;
if isfield(opt, 'commitH') && ~isempty(opt.commitH)
    cH = min(Nh, opt.commitH);
end
% Power balance
Ab = sparse([iC; iC; iC; iC; iC; iC], [iD; iC; iB; iU; iS; iO], ...
    [ones(Nh, 1); -ones(Nh, 1); ones(Nh, 1); -ones(Nh, 1); ones(Nh, 1); -ones(Nh, 1)], Nh, nv);
bb = D - RE;
% Storage dynamics: e_t − e_{t−1} − η_c·ch_t + dis_t/η_d = 0 (right-hand side e_0 at t = 1)
rowsE = [iC; iC(2:end); iC; iC];
colsE = [iE; iE(1:end - 1); iC; iD];
valsE = [ones(Nh, 1); -ones(Nh - 1, 1); -sp.etaCharge * ones(Nh, 1); ones(Nh, 1) / sp.etaDischarge];
As = sparse(rowsE, colsE, valsE, Nh, nv);
bs = zeros(Nh, 1);
bs(1) = e0;
cBk = p.backup.fuelCost + w.carbon * p.backup.ef;
f = zeros(nv, 1);
f(iB) = cBk;
f(iU) = p.cost.piCur;
f(iS) = p.cost.piShed;
f(iO) = p.cost.piShed;
f([iC; iD]) = 0.01;                           % Tiny charge/discharge cost to avoid simultaneous charging and discharging (excluded from operating cost)
lb = zeros(nv, 1);
ub = inf(nv, 1);
ub([iC; iD]) = P;
ub(iE) = Ecap;
if isempty(termValue)
    lb(iE(end)) = min(e0, Ecap);
else
    f(iE(end)) = f(iE(end)) - termValue;
end
ub(iB) = p.backup.pmax;
ub(iU) = RE;
Ain = sparse(0, nv);
bin = zeros(0, 1);
Aeq = [Ab; As];
beq = [bb; bs];
% Operating constraints (opt.real or sp.real.on): comparable to unit and material constraints in the retrofit scenario. Represent hydrogen turbines and electrolyzers by online capacities u and v
% (linearized unit commitment), with output at least the minimum-load fraction and turbine startup costs; salt-cavern injection/withdrawal rates are limited (full inventory in injDays/wdDays days);
% injection compression proportionally reduces charging efficiency. Append new variables u, v, su after original variables.
R = struct('on', false);
if isfield(sp, 'real') && isstruct(sp.real)
    R = sp.real;
end
if isfield(opt, 'real') && ~isempty(opt.real)
    R.on = logical(opt.real);
end
if isfield(R, 'on') && R.on
    iUo = nv + iC; iVo = nv + Nh + iC; iSu = nv + 2 * Nh + iC;
    nv2 = nv + 3 * Nh;
    Ain = [Ain, sparse(0, 3 * Nh)];
    Aeq = [Aeq, sparse(size(Aeq, 1), 3 * Nh)];
    % Compression energy: charging efficiency η_c(1 − compLoss)
    Aeq(Nh + iC, iC) = -sp.etaCharge * (1 - R.compLoss) * speye(Nh);
    f = [f; zeros(Nh, 1); zeros(Nh, 1); R.startCost * ones(Nh, 1)];
    lb = [lb; zeros(3 * Nh, 1)];
    ub = [ub; P * ones(Nh, 1); P * ones(Nh, 1); inf(Nh, 1)];
    I = speye(Nh);
    Z = sparse(Nh, nv2);
    % dis ≤ u，turbMin·u ≤ dis；ch ≤ v，elMin·v ≤ ch
    A1 = Z; A1(:, iD) = I; A1(:, iUo) = -I;
    A2 = Z; A2(:, iD) = -I; A2(:, iUo) = R.turbMin * I;
    A3 = Z; A3(:, iC) = I; A3(:, iVo) = -I;
    A4 = Z; A4(:, iC) = -I; A4(:, iVo) = R.elMin * I;
    % Startup: su_t ≥ u_t − u_{t−1} (initial value 0 at t = 1)
    Dm = I - spdiags(ones(Nh, 1), -1, Nh, Nh);
    A5 = Z; A5(:, iUo) = Dm; A5(:, iSu) = -I;
    % Salt-cavern withdrawal and injection rates: dis/η_d ≤ E_cap/(24·wdDays), η_c·ch ≤ E_cap/(24·injDays)
    ub(iD) = min(ub(iD), sp.etaDischarge * Ecap / (24 * R.wdDays));
    ub(iC) = min(ub(iC), Ecap / (24 * R.injDays) / max(sp.etaCharge, eps));
    u0 = 0;
    if isfield(opt, 'u0') && ~isempty(opt.u0), u0 = opt.u0; end
    b5 = zeros(Nh, 1);
    b5(1) = u0;
    Ain = [Ain; A1; A2; A3; A4; A5];
    bin = [bin; zeros(4 * Nh, 1); b5];
    nv = nv2;
end
prob = struct('f', f, 'Aineq', Ain, 'bineq', bin, 'Aeq', Aeq, 'beq', beq, 'lb', lb, 'ub', ub);
[x, ~, ef, info] = solveLP(prob, p.inner.solver);
if ef ~= 1
    error('retirementCounterfactual:solve', 'Retirement-scenario dispatch solve failed (%s).', string(info.status));
end
h = (1:cH)';
o.eue = sum(x(iS(h)));
o.op = cBk * sum(x(iB(h))) + p.cost.piCur * sum(x(iU(h))) + p.cost.piShed * (sum(x(iS(h))) + sum(x(iO(h))));
if isfield(R, 'on') && R.on
    o.op = o.op + R.startCost * sum(x(iSu(h)));      % Include startup cost in operating cost
end
o.cur = sum(x(iU(h)));
o.RE = sum(RE(h));
o.eCommit = x(iE(cH));
if isfield(R, 'on') && R.on
    o.uCommit = x(iUo(cH));
end
o.cBk = cBk;
end

