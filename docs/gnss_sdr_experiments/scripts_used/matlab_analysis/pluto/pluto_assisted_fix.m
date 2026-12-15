% Assisted snapshot fix from code.mat: integer milliseconds from a rough start position, solve x, y, z, clock and time offset. Needs eph/brdc346.rnx.
% Written Dec 2026 for the Pluto+ captures. Paths are hard-coded to C:\Users\Alexk\Downloads and the script folder; edit them first.
% See results/findings/2026-12_pluto-captures-and-matlab-fix.md

here = fileparts(mfilename('fullpath')); load(fullfile(here,'code.mat'));
nav = rinexread(fullfile(here,'eph','brdc346.rnx')); G = nav.GPS;
c = 299792458; we = 7.2921151467e-5; ms = 1e-3;
truth = [41.880672751 -87.643897782 263.81];
t0 = datetime(2026,12,12,19,1,15);
sub = [];
for sv = unique(G.SatelliteID).'
    r = G(G.SatelliteID==sv,:); [~,i] = min(abs(r.Time - t0)); sub = [sub; r(i,:)]; %#ok<AGROW>
end
G = sub;
priors = [42.10 -87.90 200; 41.60 -87.30 200];
sets = {[1 4 7 9 14 30],[1 4 9 14 30],[4 7 9 14 30]};
for pr = 1:2
  for s = 1:numel(sets)
    ids = sets{s}; n = numel(ids);
    z = arrayfun(@(p) code(prns==p),ids).'/2e6;
    X = [lla2ecef(priors(pr,:),'WGS84').'; 0; 0]; N = [];
    for it = 1:10
        rho = zeros(n,1); H = zeros(n,5);
        for k = 1:n
            R = 0.075*c;
            for q = 1:3
                tx = t0 + seconds(X(5) - R/c);
                [p,v,id] = gnssconstellation(tx,G); m = find(id==ids(k)); if isempty(m), error("PRN %d missing at it %d, time offset %.1f s, X=%s",ids(k),it,X(5),mat2str(X.',6)); end; p = p(m,:).'; v = v(m,:).';
                th = we*R/c; Rz = [cos(th) sin(th) 0; -sin(th) cos(th) 0; 0 0 1];
                pr_ = Rz*p; R = norm(pr_-X(1:3));
            end
            r = G(G.SatelliteID==ids(k),:); [~,i] = min(abs(r.Time - tx)); r = r(i,:);
            dt = seconds(tx - r.Time);
            dts = r.SVClockBias + r.SVClockDrift*dt - 2*dot(p,v)/c^2 - r.TGD;
            u = (pr_-X(1:3))/R;
            el = asin(dot(u,X(1:3)/norm(X(1:3))));
            trop = 2.47/(sin(max(el,0.05))+0.0121);
            rho(k) = R - c*dts + trop;
            H(k,:) = [-u.' 1 dot(Rz*v,u)];
        end
        if isempty(N)        % integer milliseconds, fixed from the rough starting point
            ref = find(ids==9);
            b = z(ref) - mod(rho(ref)/c, ms);
            N = round((rho/c + b - z)/ms);
            X(4) = c*(z(ref) + N(ref)*ms - rho(ref)/c);
        end
        meas = c*(z + N*ms);
        res = meas - rho - X(4);
        dX = H\res; X = X + dX;
    end
    lla = ecef2lla(X(1:3).','WGS84');
    e = lla2ecef([lla(1:2) 0],'WGS84') - lla2ecef([truth(1:2) 0],'WGS84');
    fprintf('prior %d, PRNs %-16s: lat %.5f lon %.5f h %.0f m | horiz error %.0f m, height error %.0f m | time offset %.2f s | rms residual %.0f m\n', ...
      pr, mat2str(ids), lla, norm(e), lla(3)-truth(3), X(5), sqrt(mean((res - H*dX).^2)));
    if pr==1 && s==1, fprintf('   residuals (m): %s\n', mat2str(round((res-H*dX).'))); end
    G_ = (H(:,1:4).'*H(:,1:4))\eye(4); if pr==1, fprintf('   PDOP %.1f\n',sqrt(trace(G_(1:3,1:3)))); end
  end
end
