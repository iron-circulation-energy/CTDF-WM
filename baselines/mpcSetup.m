function mpc = mpcSetup(ctx, W, trainYears, opts)
%MPCSETUP Static data for stochastic MPC (M2): horizon, scenario bank, and daily linear material mapping.
%   The daily material mapping follows the same order as the environment step (Eq. (5)):
%       x_{k+1} = M_x·x_k + M_b·b_k + M_ρ·ρ_k + M_f·f_k
%   M_x: arrivals a_{e,k} = q_{e,1,k} enter destination inventories; remaining pipeline cells advance by one cell;
%   M_b: iron combustion b_i subtracts from I^Fe_i, (1 − ℓ_i)·b_i enters I^Ox_i, and loss ℓ_i·b_i enters V and is replenished that day according to reduction-station shares
%        (u_j = share_j·Σ_i ℓ_i·b_i, matching the environment's iron-replenishment rule when V is sufficient);
%   M_ρ: reduction ρ_j transfers S^Ox_j to S^Fe_j; M_f: shipments enter the farthest pipeline cell q_{e,τ_e} from the source node.
%   Matrix columns sum to zero (M_x columns sum to 1), so 1ᵀx is conserved.
%   Scenario bank: daily weather states, day of year, and daily energy from training years, sampled conditionally on current weather state + seasonal window.
%   Optional opts fields: S, horizonFactor, ironValueMult, terminalNet (override p.mpc for validation-set tuning).
%   Output mpc: S, Hm, Hf, T4, gamma, solver, bank, M (Mx, Mb, Mr, Mf), lay (variable layout).

p = ctx.p;
if nargin < 4
    opts = struct();
end
mpc.S = getf(opts, 'S', p.mpc.S);
hf = getf(opts, 'horizonFactor', p.mpc.horizonFactor);
mpc.Hm = max(ceil(hf * ctx.Tl.mean - 1e-9), ceil(ctx.Tl.mean) + 1);
mpc.Hf = min(p.mpc.Hf, mpc.Hm - 1);
mpc.T4 = p.mpc.periods;
if mod(24, mpc.T4) ~= 0
    error('mpcSetup:periods', 'The number of periods per day must divide 24 exactly.');
end
mpc.gamma = p.mpc.gamma;
mpc.terminalMode = getf(p.mpc, 'terminalMode', 'shortfall');
mpc.ironValueMult = getf(opts, 'ironValueMult', getf(p.mpc, 'ironValueMult', 1));
mpc.oxValueFrac = getf(p.mpc, 'oxValueFrac', 0.5);
mpc.terminalNet = logical(getf(opts, 'terminalNet', getf(p.mpc, 'terminalNet', false)));
mpc.solver = p.mpc.solver;

% Scenario bank
bank.year = [];
bank.day = [];
bank.reg = [];
bank.doy = [];
bank.Y = cell(1, numel(trainYears));
for m = 1:numel(trainYears)
    Wy = W(trainYears(m));
    bank.Y{m} = struct('reg', Wy.reg, 'doy', Wy.doy, 'EW', Wy.EW, 'ES', Wy.ES, 'EL', Wy.EL, 'N', Wy.N);
    dd = validWeatherStarts(Wy,p,mpc.Hm,trainYears);
    bank.year = [bank.year, m * ones(1, numel(dd))];
    bank.day = [bank.day, dd];
    bank.reg = [bank.reg, Wy.reg(dd)];
    bank.doy = [bank.doy, Wy.doy(dd)];
end
mpc.bank = bank;
if isempty(bank.day)
    error('mpcSetup:emptyBank','No training-only weather windows are long enough for the MPC horizon.');
end

% Daily linear material mapping
idx = ctx.idx;
topo = ctx.topo;
n = idx.n;
nP = topo.nP;
nR = topo.nR;
nE = topo.nE;
Mx = speye(n);
for e = 1:nE
    q = idx.q{e};
    Mx(q, q) = 0; %#ok<SPRIX>
    Mx(idx.lineTgt(e), q(1)) = 1; %#ok<SPRIX>
    for d = 1:numel(q) - 1
        Mx(q(d), q(d + 1)) = 1; %#ok<SPRIX>
    end
end
Mb = sparse(n, nP);
for i = 1:nP
    li = p.plant.loss(i);
    Mb(idx.IFe(i), i) = -1; %#ok<SPRIX>
    Mb(idx.IOx(i), i) = 1 - li; %#ok<SPRIX>
    Mb(idx.SFe, i) = Mb(idx.SFe, i) + li * ctx.shareR; %#ok<SPRIX>
end
Mr = sparse(n, nR);
for j = 1:nR
    Mr(idx.SOx(j), j) = -1; %#ok<SPRIX>
    Mr(idx.SFe(j), j) = 1; %#ok<SPRIX>
end
Mf = sparse(n, nE);
for e = 1:nE
    Mf(idx.lineSrc(e), e) = -1; %#ok<SPRIX>
    Mf(idx.qLast(e), e) = 1; %#ok<SPRIX>
end
chk = max(abs([sum(Mx, 1) - 1, sum(Mb, 1), sum(Mr, 1), sum(Mf, 1)]));
if chk > 1e-12
    error('mpcSetup:conservation', 'The daily material mapping is not conservative (column-sum deviation %.2e).', chk);
end
mpc.M = struct('Mx', Mx, 'Mb', Mb, 'Mr', Mr, 'Mf', Mf);
% Location adjustment of terminal inventory value (terminalNet): subtract each component's minimum transport cost to its point of use—iron to any power plant, oxide to any reduction station;
% in-transit components start from their route destination (this route's freight cost was charged at dispatch). This prevents end-of-horizon shipments from being suppressed by paying freight without adding value.
mpc.termDeduct = zeros(n, 1);
if mpc.terminalNet
    dist = zeros(topo.nNodes, 2);
    for mat = 1:2
        dmat = inf(topo.nNodes, 1);
        if mat == 1
            dmat(topo.P) = 0;
        else
            dmat(topo.R) = 0;
        end
        for it = 1:topo.nNodes
            for e = find(topo.mat(:)' == mat)
                dmat(topo.from(e)) = min(dmat(topo.from(e)), ctx.lineCostPerT(e) + dmat(topo.to(e)));
            end
        end
        dmat(~isfinite(dmat)) = 0;
        dist(:, mat) = dmat;
    end
    for g = 1:topo.nNodes
        for mat = 1:2
            k = idx.nodeInv(g, mat);
            if k > 0
                mpc.termDeduct(k) = dist(g, mat);
            end
        end
    end
    for e = 1:nE
        mpc.termDeduct(idx.q{e}) = dist(topo.to(e), topo.mat(e));
    end
end

% Variable layout (single-day block)
T4 = mpc.T4;
lay.iB = (1:nP)';
lay.iR = nP + (1:nR)';
lay.iF = nP + nR + (1:nE)';
lay.iN = nP + nR + nE + (1:nP)';
o = nP + nR + nE + nP;
lay.iP = o + reshape(1:nP * T4, nP, T4);
o = o + nP * T4;
lay.iRd = o + reshape(1:nR * T4, nR, T4);
o = o + nR * T4;
lay.iBk = o + (1:T4);
o = o + T4;
lay.iCu = o + (1:T4);
o = o + T4;
lay.iSh = o + (1:T4);
o = o + T4;
lay.iOg = o + (1:T4);
o = o + T4;
lay.iX = o + (1:n)';
o = o + n;
lay.iOv = o + (1:idx.nInv)';
lay.nb = o + idx.nInv;
lay.nEqB = n + nP + nR + T4;
mpc.lay = lay;
end

function v = getf(s, f, d)
if isfield(s, f) && ~isempty(s.(f))
    v = s.(f);
else
    v = d;
end
end
