function [a, st, dg] = controllerAct(ctrl, obs, ctx, st)
%CONTROLLERACT Daily controller decision: derive outer action a from observation obs (fields o, bcap, beta, rho, f).
%   st: internal controller state (rs random stream, prevId previous day's joint-policy ID), initialized by runEpisode and passed along daily.
%   dg: diagnostics (id joint-policy ID, risk selected policy's outage risk R_w, Q value estimate, mpc solver information).
%   All methods use the same observations and forecaster outputs (information parity).

dg = struct('id', [], 'risk', NaN, 'Q', NaN, 'mpc', []);
switch ctrl.type
    case 'fixed'
        a = policyAct(obs, ctrl.w, ctx);
        dg.id = ctrl.w.id;
    case {'gpi', 'stepwise'}
        if strcmp(ctrl.type, 'gpi')
            rm = 'ghm';
        else
            rm = 'stepwise';
        end
        opts = struct('mode', ctrl.mode, 'lambda', ctrl.lambda, 'K', ctrl.K, 'rs', st.rs, 'riskMode', rm, ...
            'gammaEval', ctrl.gammaEval, 'Tcap', ctrl.Tcap, 'prevId', st.prevId);
        [id, o] = gpiSelect(ctrl.model, obs, ctx, ctrl.lib, opts);
        w = jointPolicy(ctrl.lib, id);
        a = policyAct(obs, w, ctx);
        st.prevId = id;
        dg.id = id;
        dg.risk = o.selected.R;
        dg.Q = o.selected.Q;
    case 'gpicrn'
        if ~isfield(st, 'holdLeft') || isempty(st.holdLeft)
            st.holdLeft = 0;
        end
        if st.holdLeft <= 0 || isempty(st.prevId)
            off = ctrl.offset;
            if isfield(ctrl, 'calib') && ~isempty(ctrl.calib) && strcmpi(ctrl.mode, 'central')
                off = ctrl.calib.offset(obs.c);
            end
            o2 = struct('mode', ctrl.mode, 'lambda', ctrl.lambda, 'K', ctrl.K, 'rs', st.rs, 'offset', off, ...
                'riskMode', ctrl.riskMode, 'gammaEval', ctrl.gammaEval, 'Tcap', ctrl.Tcap);
            if isfield(ctrl, 'safeZ')
                o2.safeZ = ctrl.safeZ;
                o2.baseId = ctrl.baseId;
            end
            [id, o] = gpiSelectCRN(ctrl.model, obs, ctx, ctrl.lib, o2);
            st.holdLeft = ctrl.holdDays;
            dg.risk = o.selected.R;
            dg.Q = o.selected.Q;
        else
            id = st.prevId;
        end
        st.holdLeft = st.holdLeft - 1;
        w = jointPolicy(ctrl.lib, id);
        a = policyAct(obs, w, ctx);
        st.prevId = id;
        dg.id = id;
    case 'mpc'
        [a, mi] = stochasticMPC(obs, ctx, ctrl.mpc, st.rs);
        dg.mpc = mi;
    otherwise
        error('controllerAct:type', 'Unknown controller type %s.', ctrl.type);
end
end
