function out = checkMassBalance(ctx, W, years, c, nDays, seed)
%CHECKMASSBALANCE Numerical checks of active-mass conservation and the state-of-charge identity.
%   Under dispatchMode = 'direct', simulate nDays consecutive days with random actions (join weather-year segments and pass material states between segments):
%     random iron burn b ~ U(0, 1.2)·(iron available that day), random reduction ρ ~ U(0, 1.2)·(oxide available that day) (the environment clips and records excess requests),
%     random shipments (each link ships U(0,1)·F̄_e with probability 0.5; the environment clips to source-node inventory).
%   Check each day:
%     (1) Network conservation |1ᵀx_{k+1} − c| / c (the environment raises an error at its internal tolerance of 1e−9);
%     (2) State-of-charge identity SOC_{k+1} − SOC_k = (Σ_j ρ_{j,k} + Σ_j u_{j,k} − Σ_i b_{i,k}) / c;
%         also report the magnitude of the iron makeup term Σu/c;
%     (3) Total-oxide identity ΔOx = Σ(1 − ℓ_i)b_i − Σρ_j, and reserve identity ΔV = Σℓ_i b_i − Σu_j;
%     (4) Nonnegativity min(x) ≥ −1e−9·c.
%   Inputs: W, a struct array of weather years; years, the years used (training years); c, total circulating iron mass (t); nDays, simulation days.
%   Output out: maxConsRel, maxSocErr, maxOxErr, maxVErr, minX, maxMakeupTerm, nDays, nShortFe, nShortOx, pass.

p = ctx.p;
idx = ctx.idx;
rs = RandStream('twister', 'Seed', seed);
segLen = min(300, p.weather.daysPerYear);
oxMask = (idx.matOf == 2);
x = [];
gInv = [];
gLine = [];
done = 0;
maxCons = 0;
maxSoc = 0;
maxOx = 0;
maxV = 0;
minX = inf;
maxMk = 0;
nShortFe = 0;
nShortOx = 0;
env = IronRustEnv(ctx);
while done < nDays
    y = years(randi(rs, numel(years)));
    len = min(segLen, nDays - done);
    d0 = randi(rs, [1, p.weather.daysPerYear - len + 1]);
    seg = buildSegment(W(y), d0, len, p);
    sc = struct('seg', seg, 'dispatchMode', 'direct');
    if isempty(x)
        env.reset(seed, c, 0.5, sc);
    else
        sc.x0 = x;
        sc.gInv0 = gInv;
        sc.gLine0 = gLine;
        env.reset(seed, c, 0.5, sc);
    end
    for t = 1:len
        x0 = env.x;
        soc0 = env.soc();
        ox0 = sum(x0(oxMask));
        v0 = x0(idx.V);
        % Amount available that day (including arrivals)
        arrFe = zeros(idx.n, 1);
        for e = 1:ctx.topo.nE
            arrFe(idx.lineTgt(e)) = arrFe(idx.lineTgt(e)) + x0(idx.qFirst(e));
        end
        avFe = x0(idx.IFe) + arrFe(idx.IFe);
        avOx = x0(idx.SOx) + arrFe(idx.SOx);
        a.burn = 1.2 * rand(rs, ctx.topo.nP, 1) .* avFe;
        a.red = 1.2 * rand(rs, ctx.topo.nR, 1) .* avOx;
        a.f = (rand(rs, ctx.topo.nE, 1) < 0.5) .* rand(rs, ctx.topo.nE, 1) .* ctx.topo.Fcap(:);
        a.o = false(ctx.topo.nP, 1);
        a.bcap = zeros(ctx.topo.nP, 1);
        a.beta = zeros(ctx.topo.nP, 1);
        a.rho = zeros(ctx.topo.nR, 1);
        info = env.step(a);
        x1 = env.x;
        nShortFe = nShortFe + any(info.shortFe > 1e-9);
        nShortOx = nShortOx + any(info.shortOx > 1e-9);
        maxCons = max(maxCons, abs(sum(x1) - c) / c);
        dSoc = env.soc() - soc0;
        pred = (sum(info.rho) + sum(info.u) - sum(info.b)) / c;
        maxSoc = max(maxSoc, abs(dSoc - pred));
        maxMk = max(maxMk, sum(info.u) / c);
        dOx = sum(x1(oxMask)) - ox0;
        maxOx = max(maxOx, abs(dOx - (sum((1 - p.plant.loss(:)) .* info.b) - sum(info.rho))) / c);
        dV = x1(idx.V) - v0;
        maxV = max(maxV, abs(dV - (sum(p.plant.loss(:) .* info.b) - sum(info.u))) / c);
        minX = min(minX, min(x1) / c);
    end
    x = env.x;
    gInv = env.gInv;
    gLine = env.gLine;
    done = done + len;
end
out.nDays = done;
out.maxConsRel = maxCons;
out.maxSocErr = maxSoc;
out.maxOxErr = maxOx;
out.maxVErr = maxV;
out.minXRel = minX;
out.maxMakeupTerm = maxMk;
out.nShortFe = nShortFe;
out.nShortOx = nShortOx;
out.pass = maxCons <= 1e-9 && maxSoc <= 1e-9 && maxOx <= 1e-9 && maxV <= 1e-9 && minX >= -1e-9;
end
