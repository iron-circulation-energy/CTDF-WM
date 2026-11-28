function report = verify_saved_results()
%VERIFY_SAVED_RESULTS Check the included summaries and Fig. 2c coordinates.
%   No training or simulation. Reports go to results/validation; the redraw
%   goes to results/examples. The caller's current folder is unchanged.
repo = fileparts(fileparts(fileparts(mfilename('fullpath'))));
out = fullfile(repo, 'results', 'validation');
if ~isfolder(out), mkdir(out); end
originalPath = path;
restorePath = onCleanup(@() path(originalPath));
addpath(fullfile(repo, 'eval'), fullfile(repo, 'plots'), ...
    fullfile(repo, 'config'), fullfile(repo, 'examples'));
artifact=fullfile(repo,'artifacts','paper');
summaries={};
detail=cell(0,6);
for expName={'E2','E3'}
    tag=expName{1};
    E=readtable(fullfile(artifact,[tag '_episodes.csv']));
    R=readtable(fullfile(artifact,[tag '_summary.csv']));
    vars=R.Properties.VariableNames;
    metrics=extractBefore(string(vars(endsWith(vars,'_nYears'))),'_nYears');
    if strcmp(tag,'E2'), keys={'method','c'}; else, keys={'method','scenario'}; end
    C=statsUtils('summaryTable',E,keys,cellstr(metrics));
    C=sortrows(C,keys); R=sortrows(R,keys);
    assert(isequal(C(:,keys),R(:,keys)),'Validation:Keys','%s keys differ.',tag);
    numericCount=0; nanCount=0; maxAbs=0; maxScaled=0;
    for k=1:numel(vars)
        name=vars{k};
        assert(ismember(name,C.Properties.VariableNames),'Validation:Column','Missing %s.',name);
        actual=C.(name); expected=R.(name);
        if isnumeric(expected)
            assert(isequal(isnan(actual),isnan(expected)),'Validation:NaN','NaN pattern differs in %s/%s.',tag,name);
            mask=isfinite(expected);
            assert(all(isfinite(actual(mask))),'Validation:Finite','Nonfinite result in %s/%s.',tag,name);
            delta=abs(actual(mask)-expected(mask));
            tol=1e-12+1e-12*abs(expected(mask));
            scaled=delta./tol;
            assert(all(delta<=tol),'Validation:Summary','%s/%s differs beyond CSV rounding tolerance.',tag,name);
            numericCount=numericCount+nnz(mask);nanCount=nanCount+nnz(isnan(expected));
            da=max([0;delta]); ds=max([0;scaled]);
            maxAbs=max(maxAbs,da);maxScaled=max(maxScaled,ds);
            detail(end+1,:)={tag,name,nnz(mask),nnz(isnan(expected)),da,ds}; %#ok<AGROW>
        else
            assert(isequal(string(actual),string(expected)),'Validation:Label','Labels differ in %s/%s.',tag,name);
        end
    end
    s=struct('experiment',tag,'episode_rows',height(E),'summary_rows',height(R),'numeric_values_checked',numericCount,'matching_nan_values',nanCount,'max_abs_difference',maxAbs,'max_tolerance_fraction',maxScaled);
    summaries{end+1}=s; %#ok<AGROW>
    fprintf('PASS: %s %d episode rows, %d summary rows, %d numeric values, %d NaNs\n',tag,height(E),height(R),numericCount,nanCount);
end
writetable(cell2table(detail,'VariableNames',{'experiment','column','finite_values','nan_values','max_abs_difference','max_tolerance_fraction'}),fullfile(out,'saved-summary-comparison.csv'));

% Exercise the documented default redraw entry point.
started=tic; files=redraw_saved_result(); elapsed=toc(started);
L=load(fullfile(artifact,'e2_results.mat'),'e2');e2=L.e2;
f=openfig(files.fig,'invisible'); cleaner=onCleanup(@() close(f));
styles=plotStyle(params_paper());
lines=findall(f,'Type','line');
Pinf=eventFloor(e2,'M1');
methods=unique(e2.summary.method,'stable');
curveCounts={};
for j=1:numel(methods)
    method=methods{j};
    rows=strcmp(e2.summary.method,method);
    [x,order]=sort(e2.summary.c(rows)/e2.capacity.M_crit);
    y=max((e2.summary.eventF_mean(rows)-Pinf)/(1-Pinf),1e-4);y=y(order);
    found=false;
    for k=1:numel(lines)
        ln=lines(k);
        if strcmp(ln.Marker,'o') && numel(ln.XData)==numel(x) && isnumeric(ln.MarkerFaceColor) && max(abs(ln.MarkerFaceColor-styles.methodColor(method)))<1e-12
            assert(max(abs(ln.XData(:)-x(:)))<1e-12,'Validation:CurveX','%s x differs.',method);
            assert(max(abs(ln.YData(:)-y(:)))<1e-12,'Validation:CurveY','%s q differs.',method);
            found=true; break;
        end
    end
    assert(found,'Validation:CurveMissing','Cannot identify curve for %s.',method);
    curveCounts{end+1}=struct('method',method,'points',numel(x)); %#ok<AGROW>
end
tailFound=false;
for k=1:numel(lines)
    ln=lines(k);
    if strcmp(ln.LineStyle,'--') && numel(ln.XData)==numel(e2.capacity.cFine)
        if max(abs(ln.XData(:)-e2.capacity.cFine(:)/e2.capacity.M_crit))<1e-12 && max(abs(ln.YData(:)-max(e2.capacity.PF(:),1e-4)))<1e-12
            tailFound=true;break;
        end
    end
end
assert(tailFound,'Validation:Tail','Geometric tail does not match saved capacity data.');
texts=findall(f,'Type','text');
for k=1:numel(texts)
    assert(~contains(string(texts(k).String),'Panel pending'),'Validation:Pending','Pending panel text found.');
end
for key={'png','pdf','fig'}
    outputFile=files.(key{1});assert(isfile(outputFile),'Validation:Output','Missing output.'); d=dir(outputFile);assert(d.bytes>0,'Validation:Empty','Empty output.');
end
report=struct('summary_tolerance','abs(actual-expected) <= 1e-12 + 1e-12*abs(expected); matching NaN patterns and exact labels/group keys',...
    'summaries',{summaries},'figure',struct('panel','Fig. 2c','method_curves',{curveCounts},'Pinf',Pinf,'Mcrit',e2.capacity.M_crit,'display_floor',1e-4,'geometric_tail_points',numel(e2.capacity.cFine),'curve_abs_tolerance',1e-12,'redraw_seconds',elapsed,'outputs',{{'PNG','PDF','FIG'}},'no_pending_panel',true));
fid=fopen(fullfile(out,'saved-results-check.json'),'w');fprintf(fid,'%s',jsonencode(report,PrettyPrint=true));fclose(fid);
fprintf('PASS: Fig.2c %d method curves + %d geometric-tail points, Pinf=%.15g\n',numel(methods),numel(e2.capacity.cFine),Pinf);
end
