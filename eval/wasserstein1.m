function d = wasserstein1(X, Y, opts)
%WASSERSTEIN1 1-Wasserstein distance between two empirical distributions (columns are samples, Euclidean distance).
%   opts.method：
%     'auto'   (default) Solve exactly when sample count ≤ opts.exactMax (default 512); otherwise use sliced W1;
%     'exact'  Use matchpairs for optimal assignment with equal sample counts (exact), otherwise solve the transport problem with linprog (exact);
%     'sliced' Average 1D W1 over random projections (opts.nDirs directions fixed by opts.seed), multiplied by √D to match the scale of Euclidean W1.
%   Cross-check both methods on small samples (see tests/TestW1).

if nargin < 3
    opts = struct();
end
method = getf(opts, 'method', 'auto');
exactMax = getf(opts, 'exactMax', 512);
nX = size(X, 2);
nY = size(Y, 2);
if strcmpi(method, 'auto')
    if max(nX, nY) <= exactMax
        method = 'exact';
    else
        method = 'sliced';
    end
end
X = double(X);
Y = double(Y);
switch lower(method)
    case 'exact'
        C2 = zeros(nX, nY);                       % Accumulate squared differences dimension by dimension (avoid cancellation in the expanded formula)
        for d = 1:size(X, 1)
            C2 = C2 + (X(d, :)' - Y(d, :)) .^ 2;
        end
        C = sqrt(C2);                             % nX×nY
        if nX == nY
            M = matchpairs(C, nX * max(C(:)) + 1);   % Unmatched cost exceeds any complete matching's total cost, ensuring complete matching
            d = sum(C(sub2ind(size(C), M(:, 1), M(:, 2)))) / nX;
        else
            a = ones(nX, 1) / nX;
            b = ones(nY, 1) / nY;
            Aeq = [kron(ones(1, nY), speye(nX)); kron(speye(nY), ones(1, nX))];
            beq = [a; b];
            opt = optimoptions('linprog', 'Display', 'none');
            [~, d] = linprog(C(:), [], [], Aeq, beq, zeros(nX * nY, 1), [], opt);
        end
    case 'sliced'
        nDirs = getf(opts, 'nDirs', 256);
        rs = RandStream('twister', 'Seed', getf(opts, 'seed', 1));
        Dm = size(X, 1);
        V = randn(rs, Dm, nDirs);
        V = V ./ sqrt(sum(V .^ 2, 1));
        px = sort(V' * X, 2);
        py = sort(V' * Y, 2);
        % Integrate empirical inverse CDFs over their combined jump grid.
        % A max(nX,nY)-point midpoint rule is not exact when counts differ.
        edges = unique([(0:nX)/nX, (0:nY)/nY]);
        weights = diff(edges);
        qs = edges(1:end-1) + weights/2;
        ix = min(nX, max(1, ceil(qs*nX)));
        iy = min(nY, max(1, ceil(qs*nY)));
        d1 = abs(px(:,ix)-py(:,iy))*weights';
        d = mean(d1) * sqrt(Dm);
    otherwise
        error('wasserstein1:method', 'Unknown method %s.', method);
end
end

function v = getf(s, f, dflt)
if isfield(s, f) && ~isempty(s.(f))
    v = s.(f);
else
    v = dflt;
end
end
