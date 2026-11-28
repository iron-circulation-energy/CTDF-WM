function st = sampleStates(ctx, W, lib, years, nStates, w0, c, seed)
%SAMPLESTATES Draw test states for successor-measure ground truth and model checks.
%   For state m: choose random start day d0 in years(1 + mod(m − 1, numel(years))), run reference policy π_{w0} for
%   warmup + U{0..30} days, then take the current state (deterministic material initialization, total circulating iron mass c).
%   Assign each state a candidate joint policy ids(:, m) = lib.candidates(:, 1 + mod(m − 1, nCand)) to test the model conditioned on w.
%   Output st: S0 (D×m), c0 (1×m), ids, emb0 (dimW×m), snap (material x, quality gInv/gLine, pLast, z),
%            hs (current hidden state and realized daily energy: reg, eW, eS, eL, doy, EW, ES, EL, carbon, h2), year, day.

p = ctx.p;
rs = RandStream('twister', 'Seed', seed);
D = ctx.L.D;
nC = size(lib.candidates, 2);
st.S0 = zeros(D, nStates);
st.c0 = c * ones(1, nStates);
st.ids = zeros(lib.nAgents, nStates);
st.snap = cell(1, nStates);
st.hs = cell(1, nStates);
st.year = zeros(1, nStates);
st.day = zeros(1, nStates);
for m = 1:nStates
    y = years(1 + mod(m - 1, numel(years)));
    T = p.exp.warmup + randi(rs, [0, 30]);
    valid = validWeatherStarts(W(y), p, T + 1, years);
    if isempty(valid)
        error('sampleStates:split', 'No state window remains inside the requested weather split.');
    end
    d0 = valid(randi(rs, numel(valid)));
    seg = buildSegment(W(y), d0, T + 1, p);
    env = IronRustEnv(ctx);
    env.reset(seed + m, c, p.exp.initSOC, struct('seg', seg));
    for t = 1:T
        env.step(policyAct(env.getObs(), w0, ctx));
    end
    k = env.k;
    st.S0(:, m) = env.stateVector();
    st.snap{m} = struct('x', env.x, 'gInv', env.gInv, 'gLine', env.gLine, 'pLast', env.pLast, 'z', env.z);
    st.hs{m} = struct('reg', seg.reg(k), 'eW', seg.eW(k), 'eS', seg.eS(k), 'eL', seg.eL(k), 'doy', seg.doy(k), ...
        'EW', seg.EW(k), 'ES', seg.ES(k), 'EL', seg.EL(k), 'carbon', seg.carbon, 'h2', seg.h2);
    st.ids(:, m) = lib.candidates(:, 1 + mod(m - 1, nC));
    st.year(m) = y;
    absoluteDay=d0+k-1;
    if isfield(W(y),'sourceYearIndex') && numel(W(y).sourceYearIndex)==W(y).N
        st.year(m)=W(y).sourceYearIndex(absoluteDay);
    end
    % A state warmed up across New Year belongs to its actual source-year
    % cluster, not the year in which the warm-up segment began.
    st.day(m) = seg.doy(k);
end
st.emb0 = embeddingsFromIds(lib, st.ids);
end
