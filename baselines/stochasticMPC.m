function [a, info] = stochasticMPC(obs, ctx, mpc, rs)
%STOCHASTICMPC M2 stochastic model predictive control: two-stage scenario-based rolling optimization over the same linear material model (Eq. (7)).
%   Horizon H_MPC = mpc.Hm days (default 2·T_loop); power is aggregated into T4 periods per day (period-average power, Δ = 24/T4 h).
%   Scenarios: day 1 uses actual conditions (as for other methods); days 2 through Hf+1 use daily energy forecasts from the shared forecaster (equal information access);
%   later days use actual daily energy after starting days in the training years with the same weather state and day-of-year difference no greater than doyWindow (S scenarios, sampled with rs).
%   Nonanticipativity: all day-1 decisions share one variable set across scenarios (equivalent to first-stage nonanticipativity constraints).
%   Constraints in each daily block:
%     Material dynamics x_{d+1} = M_x·x_d + M_b·b_d + M_ρ·ρ_d + M_f·f_d, x ≥ 0 (implying inventory feasibility for iron combustion, reduction, and dispatch);
%     Energy coupling: η_i·h_Fe·b_i + E^NH3_i = Δ·Σ_τ p_{i,τ}, e^red_j·ρ_j = Δ·Σ_τ p^red_{j,τ};
%     Power balance (period averages): Σ_i p_{i,τ} − Σ_j p^red_{j,τ} + p^bk_τ − P^cur_τ + P^shed_τ − P^ovg_τ = D_τ − P^RE_τ;
%     Bounds: p ≤ p̄, p^red ≤ p̄^red·availability, ρ ≤ ρ̄·availability, f ≤ F̄ (actual capacity on day 1, rated capacity thereafter),
%             E^NH3 ≤ β̄·Δ·Σp, p^bk ≤ backup capacity, P^cur ≤ P^RE; inventory + reservations for all inbound material in transit ≤ storage capacity,
%             enforced after conversion and after each shipment in fixed route order, consistent with the execution environment.
%   Objective: expected cost (day-1 weight 1, scenario-day weight γ^(d−1)/S): operation, ammonia co-firing, backup, curtailment and load-shedding penalties, logistics, and iron replenishment;
%         (storage cost c^hd·1ᵀx = c^hd·c is constant and excluded from optimization); terminal material is valued in either of two ways:
%         mpc.terminalMode = 'shortfall': terminal iron below terminalFrac × initial iron is penalized at v_Fe;
%         mpc.terminalMode = 'value' (inventory value, analogous to hydropower water value): all iron on each scenario's final day earns m·v_Fe, and all oxide earns
%         oxValueFrac·m·v_Fe (discount γ^(H−1)), with m = ironValueMult tuned on the validation year;
%         v_Fe = mean(η)·h_Fe·(backup fuel price + carbon price·emission factor). Valuing only backup fuel makes terminal iron insufficient to cover oxide return freight,
%         so optimization abandons return transport and reduction, gradually depleting the cycle; inventory value rewards these activities within the horizon.
%         If mpc.terminalNet is true, each component's terminal value deducts the minimum transport cost to its point of use (iron to a power plant, oxide to a reduction station; mpcSetup).
%   Linear relaxation: daily commitment, minimum output, and hourly ramping are excluded from MPC (integer constraints); the first-day plan is rounded by commitFrac and passed to
%   the environment's inner dispatch for execution. Solver: p.mpc.solver (direct Gurobi interface, YALMIP + Gurobi, or linprog); the LP optimality gap is recorded as 0.
%   Outputs a (o, bcap, beta, rho, f) and info (time, buildTime, status, obj, nVar, nEq, nIneq, gap, Hm, S).

t0 = tic;
p = ctx.p;
topo = ctx.topo;
idx = ctx.idx;
nP = topo.nP;
nR = topo.nR;
nE = topo.nE;
n = idx.n;
nInv = idx.nInv;
T4 = mpc.T4;
Dt = 24 / T4;
S = mpc.S;
Hm = mpc.Hm;
lay = mpc.lay;
nb = lay.nb;
M = mpc.M;

% ---------------- Scenario weather ----------------
EW = zeros(S, Hm);
ES = zeros(S, Hm);
EL = zeros(S, Hm);
DY = zeros(S, Hm);
doy0 = obs.hidden.doy;
nFc = min(mpc.Hf + 1, Hm);
for d = 1:nFc
    EW(:, d) = obs.fc.EW(d);
    ES(:, d) = obs.fc.ES(d);
    EL(:, d) = obs.fc.EL(d);
    DY(:, d) = mod(doy0 - 1 + (d - 1), 365) + 1;
end
if Hm > nFc
    starts = pickAnalogs(mpc.bank, obs.hidden.reg, doy0, ctx.p.mpc.doyWindow, S, rs);
    for s = 1:S
        Yb = mpc.bank.Y{mpc.bank.year(starts(s))};
        t0b = mpc.bank.day(starts(s));
        for d = nFc + 1:Hm
            tt = t0b + d - 1;
            EW(s, d) = Yb.EW(tt);
            ES(s, d) = Yb.ES(tt);
            EL(s, d) = Yb.EL(tt);
            DY(s, d) = Yb.doy(tt);
        end
    end
end
[REh, Dh] = hourlyProfiles(EW(:)', ES(:)', EL(:)', DY(:)', p.weather);      % 24×(S·Hm)
REp = squeeze(mean(reshape(REh, Dt, T4, S * Hm), 1));                     % T4×(S·Hm)
Dp = squeeze(mean(reshape(Dh, Dt, T4, S * Hm), 1));
REp = reshape(REp, T4, S, Hm);
Dp = reshape(Dp, T4, S, Hm);

% ---------------- Daily block list ----------------
NB = 1 + S * (Hm - 1);
blkS = zeros(NB, 1);
blkD = ones(NB, 1);
pred = zeros(NB, 1);
wgt = ones(NB, 1);
for s = 1:S
    for d = 2:Hm
        b = 1 + (s - 1) * (Hm - 1) + (d - 1);
        blkS(b) = s;
        blkD(b) = d;
        if d == 2
            pred(b) = 1;
        else
            pred(b) = b - 1;
        end
        wgt(b) = mpc.gamma ^ (d - 1) / S;
    end
end
lastBlk = 1 + (1:S)' * (Hm - 1);
nv = NB * nb + S;
off = (0:NB - 1)' * nb;

% ---------------- Single-block pattern (relative indices) ----------------
eta = obs.etaEff(:);
eRed = obs.eRedEff(:);
hFe = p.iron.hFe;
[rb, cb, vb] = find(M.Mb);
[rr, cr, vr] = find(M.Mr);
[rf, cf, vf] = find(M.Mf);
[rx, cx, vx] = find(M.Mx);
% Own-block terms
Ir = [(1:n)'; rb; rr; rf];
Jc = [lay.iX; lay.iB(cb); lay.iR(cr); lay.iF(cf)];
Vv = [ones(n, 1); -vb; -vr; -vf];
for i = 1:nP
    Ir = [Ir; n + i; n + i; (n + i) * ones(T4, 1)]; %#ok<AGROW>
    Jc = [Jc; lay.iB(i); lay.iN(i); lay.iP(i, :)']; %#ok<AGROW>
    Vv = [Vv; eta(i) * hFe; 1; -Dt * ones(T4, 1)]; %#ok<AGROW>
end
for j = 1:nR
    Ir = [Ir; n + nP + j; (n + nP + j) * ones(T4, 1)]; %#ok<AGROW>
    Jc = [Jc; lay.iR(j); lay.iRd(j, :)']; %#ok<AGROW>
    Vv = [Vv; eRed(j); -Dt * ones(T4, 1)]; %#ok<AGROW>
end
for tau = 1:T4
    r0 = n + nP + nR + tau;
    Ir = [Ir; r0 * ones(nP + nR + 4, 1)]; %#ok<AGROW>
    Jc = [Jc; lay.iP(:, tau); lay.iRd(:, tau); lay.iBk(tau); lay.iCu(tau); lay.iSh(tau); lay.iOg(tau)]; %#ok<AGROW>
    Vv = [Vv; ones(nP, 1); -ones(nR, 1); 1; -1; 1; -1]; %#ok<AGROW>
end
nSelf = numel(Ir);
% Predecessor coupling terms (−M_x·x_pred)
nPred = numel(rx);

% ---------------- Assemble equality constraints ----------------
nEqB = lay.nEqB;
hasPred = pred > 0;
nTrip = NB * nSelf + nnz(hasPred) * nPred;
I = zeros(nTrip, 1);
J = zeros(nTrip, 1);
V = zeros(nTrip, 1);
beq = zeros(NB * nEqB, 1);
ptr = 0;
x0 = obs.x(:);
for b = 1:NB
    rows = (b - 1) * nEqB;
    I(ptr + (1:nSelf)) = rows + Ir;
    J(ptr + (1:nSelf)) = off(b) + Jc;
    V(ptr + (1:nSelf)) = Vv;
    ptr = ptr + nSelf;
    if hasPred(b)
        I(ptr + (1:nPred)) = rows + rx;
        J(ptr + (1:nPred)) = off(pred(b)) + lay.iX(cx);
        V(ptr + (1:nPred)) = -vx;
        ptr = ptr + nPred;
    else
        beq(rows + (1:n)) = M.Mx * x0;
    end
    s = max(blkS(b), 1);
    d = blkD(b);
    beq(rows + n + nP + nR + (1:T4)) = Dp(:, s, d) - REp(:, s, d);
end
Aeq = sparse(I, J, V, NB * nEqB, nv);

% ---------------- Inequalities: hard storage reservations at each stage and terminal iron ----------------
iron0 = sum(x0(ctx.ironMask));
ironCols = lay.iX(ctx.ironMask);
nIr = numel(ironCols);
[capacityBlock,capacityBound] = mpcCapacityBlock(ctx,mpc);
capacityA = [kron(speye(NB),capacityBlock), sparse(NB*size(capacityBlock,1),S)];
I2 = zeros(S * (nIr + 1), 1);
J2 = I2;
V2 = I2;
bineq = zeros(S, 1);
ptr = 0;
for s = 1:S
    r0 = s;
    I2(ptr + (1:nIr + 1)) = r0;
    J2(ptr + (1:nIr + 1)) = [off(lastBlk(s)) + ironCols; NB * nb + s];
    V2(ptr + (1:nIr + 1)) = -1;
    ptr = ptr + nIr + 1;
    bineq(r0) = -p.mpc.terminalFrac * iron0;
end
Aineq = [capacityA; sparse(I2(1:ptr), J2(1:ptr), V2(1:ptr), S, nv)];
bineq = [repmat(capacityBound,NB,1);bineq];
% Ammonia remains a bounded blend even when the LP runs at part load.
nh3Rows = zeros(NB*nP*(T4+1),1);
nh3Cols = nh3Rows;
nh3Vals = nh3Rows;
ptr = 0;
for b = 1:NB
    for i = 1:nP
        jj = ptr + (1:T4+1);
        nh3Rows(jj) = (b-1)*nP+i;
        nh3Cols(jj) = off(b) + [lay.iN(i); lay.iP(i,:)'];
        nh3Vals(jj) = [1; -p.plant.betaMax(i)*Dt*ones(T4,1)];
        ptr = ptr + T4+1;
    end
end
Aineq = [Aineq; sparse(nh3Rows,nh3Cols,nh3Vals,NB*nP,nv)];
bineq = [bineq; zeros(NB*nP,1)];

% ---------------- Objective and bounds ----------------
cBk = p.backup.fuelCost + obs.hidden.carbon * p.backup.ef;
cNH3 = p.cost.nh3Base + p.cost.nh3PerH2 * obs.hidden.h2;
vFe = mean(eta) * hFe * cBk;
fBlk = zeros(nb, 1);
fBlk(lay.iP) = Dt * repmat(p.plant.cop(:), T4, 1);
fBlk(lay.iBk) = Dt * cBk;
fBlk(lay.iCu) = Dt * p.cost.piCur;
fBlk(lay.iSh) = Dt * p.cost.piShed;
fBlk(lay.iOg) = Dt * p.cost.piShed;
fBlk(lay.iN) = cNH3;
fBlk(lay.iF) = ctx.lineCostPerT;
fBlk(lay.iB) = p.cost.cMk * p.plant.loss(:);
fBlk(lay.iOv) = p.cost.overflowPenalty;
f = zeros(nv, 1);
lb = zeros(nv, 1);
ub = inf(nv, 1);
for b = 1:NB
    f(off(b) + (1:nb)) = wgt(b) * fBlk;
    s = max(blkS(b), 1);
    d = blkD(b);
    if d == 1
        avail = obs.rhoAvail(:);
        Fc = obs.Fcap(:);
    else
        avail = ones(nR, 1);
        Fc = topo.Fcap(:);
    end
    u = inf(nb, 1);
    u(lay.iR) = p.station.rhoMax(:) .* avail;
    u(lay.iF) = Fc;
    u(lay.iN) = p.plant.betaMax(:) .* p.plant.pmax(:) * 24;
    u(lay.iP) = repmat(p.plant.pmax(:), 1, T4);
    u(lay.iRd) = repmat(p.station.pRedMax(:) .* avail, 1, T4);
    u(lay.iBk) = p.backup.pmax;
    u(lay.iCu) = REp(:, s, d);
    ub(off(b) + (1:nb)) = u;
end
f(NB * nb + (1:S)) = vFe / S;
if strcmpi(getfOr(mpc, 'terminalMode', 'shortfall'), 'value')
    f(NB * nb + (1:S)) = 0;                                   % No longer use a terminal-shortfall penalty
    vT = getfOr(mpc, 'ironValueMult', 1) * vFe;
    wT = mpc.gamma ^ (Hm - 1) / S;
    oxMask = (idx.matOf == 2);
    oxCols = lay.iX(oxMask);
    dFe = zeros(nIr, 1);
    dOx = zeros(nnz(oxMask), 1);
    if isfield(mpc, 'termDeduct') && getfOr(mpc, 'terminalNet', false)
        dFe = mpc.termDeduct(ctx.ironMask);
        dOx = mpc.termDeduct(oxMask);
    end
    vFeT = max(vT - dFe, 0);
    vOxT = max(getfOr(mpc, 'oxValueFrac', 0.5) * vT - dOx, 0);
    for s = 1:S
        f(off(lastBlk(s)) + ironCols) = f(off(lastBlk(s)) + ironCols) - wT * vFeT;
        f(off(lastBlk(s)) + oxCols) = f(off(lastBlk(s)) + oxCols) - wT * vOxT;
    end
end
buildTime = toc(t0);

% ---------------- Solve ----------------
prob = struct('f', f, 'Aineq', Aineq, 'bineq', bineq, 'Aeq', Aeq, 'beq', beq, 'lb', lb, 'ub', ub);
[xs, fval, ef, sinfo] = solveLP(prob, mpc.solver);
if ef ~= 1
    error('stochasticMPC:solve', 'Stochastic MPC solve failed (%s).', string(sinfo.status));
end
xs = min(max(xs, lb), ub);

% ---------------- First-day plan → environment action ----------------
b1 = xs(lay.iB);
r1 = xs(lay.iR);
f1 = xs(lay.iF);
n1 = xs(lay.iN);
P1 = reshape(xs(lay.iP), nP, T4);
E = Dt * sum(P1, 2);
Emin = plantMinEnergy(p, obs.pLast);
o = (E >= p.mpc.commitFrac * Emin) & (E > 1e-6);
arr = zeros(n, 1);
for e = 1:nE
    arr(idx.lineTgt(e)) = arr(idx.lineTgt(e)) + x0(idx.qFirst(e));
end
avFe = x0(idx.IFe) + arr(idx.IFe);
sl = p.mpc.burnSlack;
a.o = o;
a.bcap = o .* min(avFe, max(b1 * (1 + sl), Emin ./ (eta * hFe)));
% beta is the ammonia share of actual planned generation, including at part
% load; dividing by nameplate energy would shrink the executable allowance.
a.beta = o .* min(p.plant.betaMax(:), (n1 > 1e-6) .* n1 ./ max(E,1e-12) * (1 + sl));
a.rho = min(p.station.rhoMax(:) .* obs.rhoAvail(:), r1 * (1 + sl) + 1e-6);
a.f = f1;

info.time = sinfo.time;
info.buildTime = buildTime;
info.totalTime = toc(t0);
info.status = sinfo.status;
info.solver = sinfo.solver;
info.obj = fval;
info.nVar = nv;
info.nEq = size(Aeq, 1);
info.nIneq = size(Aineq, 1);
info.gap = 0;
info.Hm = Hm;
info.S = S;
info.firstPlan = struct('burn',b1,'red',r1,'f',f1,'x',xs(lay.iX));
info.capacityExcess = max([0;capacityA*xs-repmat(capacityBound,NB,1)]);
end

function starts = pickAnalogs(bank, reg, doy, win, S, rs)
% Sample scenario starting days conditional on matching weather state + day-of-year window (training years only)
dd = abs(bank.doy - doy);
dd = min(dd, 365 - dd);
cand = find(bank.reg == reg & dd <= win);
if numel(cand) < S
    cand = find(dd <= win);
end
if isempty(cand)
    cand = 1:numel(bank.day);
end
if numel(cand) >= S
    starts = cand(randperm(rs, numel(cand), S));
else
    starts = cand(randi(rs, numel(cand), 1, S));
end
end

function v = getfOr(s, f, d)
if isfield(s, f) && ~isempty(s.(f))
    v = s.(f);
else
    v = d;
end
end
