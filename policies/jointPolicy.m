function w = jointPolicy(lib, id)
%JOINTPOLICY Assemble parameters and policy embedding from joint-policy ID id ([plants(nP); reduction stations(nR); logistics(1)]).
%   Embedding: concatenate parameters normalized to [0,1] using lib.ranges (plants 3·nP, stations 2·nR, logistics 4).

id = id(:);
nP = lib.nP;
nR = lib.nR;
ip = id(1:nP);
ir = id(nP + (1:nR));
il = id(end);
rg = lib.ranges;
w.id = id;
w.kRes = lib.plant.kRes(ip);
w.band = lib.plant.band(ip);
w.thNH3 = lib.plant.thNH3(ip);
w.kapRho = lib.station.kapRho(ir);
w.kOx = lib.station.kOx(ir);
w.omega = lib.logistics.omega(il);
w.psi = lib.logistics.psi(il);
w.hubDays = lib.logistics.hubDays(il);
w.fwd = lib.logistics.fwd(il);
w.emb = policyEmbedding(w, rg);
end
