% DOP from satellite angles, and per-satellite C/N0 from non-coherent power against off-peak noise.
% Written Dec 2026 for the Pluto+ captures. Paths are hard-coded to C:\Users\Alexk\Downloads and the script folder; edit them first.
% See results/findings/2026-12_pluto-captures-and-matlab-fix.md

el = [47 45 43 70]; az = [165 235 295 218];          % PRN 7 17 22 30
H = [cosd(el).*sind(az); cosd(el).*cosd(az); sind(el); ones(1,4)].';
G = inv(H.'*H); g = diag(G);
fprintf('GDOP %.2f PDOP %.2f HDOP %.2f VDOP %.2f TDOP %.2f NDOP %.2f EDOP %.2f\n', ...
  sqrt(sum(g)),sqrt(sum(g(1:3))),sqrt(sum(g(1:2))),sqrt(g(3)),sqrt(g(4)),sqrt(g(2)),sqrt(g(1)));

fs = 2e6; fIF = 500e3; fL1 = 1575.42e6;
files = {'pluto_rx2',    [7 17 22 30], [-2300 2200 1900 -500], [1617 1560 996 1981];
         'pluto_rx2_45', [7 17 22 30], [-2300 2200 1900 -650], [711 138 1607 880];
         'pluto',        [4 9],        [-3800 -3200],          [1070 1459]};
for f = 1:3
    fid = fopen(['C:\Users\Alexk\Downloads\' files{f,1} '.cf32'],'r');
    prns = files{f,2}; fd = files{f,3}; lag = files{f,4}; n = numel(prns);
    ca = cell(1,n); for c = 1:n, ca{c} = 1 - 2*double(gnssCACode(prns(c),"GPS")); end
    res = cell(1,n); t = 0; offs = -4:0.5:4; noff = [300 500 700 900 1100 1300 1500 1700];
    while true
        d = fread(fid,[2 fs],'single=>double'); if size(d,2) < fs, break, end
        x = reshape(complex(d(1,:),d(2,:)),2000,1000);
        for c = 1:n
            best = -inf;
            for df = [-30 0 30]
                y = x .* reshape(exp(-2j*pi*(fIF+fd(c)+df)*(0:fs-1)/fs),2000,1000);
                pw = zeros(numel(offs)+numel(noff),1);
                for b = 0:9
                    lg = lag(c) - fd(c)/fL1*fs*0.1*(b+0.5);
                    R = zeros(2000,numel(pw)); all_ = [offs noff];
                    for k = 1:numel(pw)
                        R(:,k) = ca{c}(mod(floor(((0:1999).' - lg - all_(k))*1.023e6/fs),1023)+1);
                    end
                    pw = pw + sum(abs(R.'*y(:,b*100+(1:100))).^2,2);
                end
                [m,i] = max(pw(1:numel(offs)));
                if m > best, best = m; bdf = df; bo = offs(i); N0 = mean(pw(numel(offs)+1:end)); end
            end
            res{c}(end+1) = (best - N0)/N0;            % linear SNR in 1 ms
            fd(c) = fd(c) + 0.5*bdf;
            lag(c) = lag(c) - fd(c)/fL1*fs + 0.3*bo;
        end
        t = t + 1;
    end
    fclose(fid);
    cn = zeros(1,n);
    fprintf('%s (%d s):',files{f,1},t);
    for c = 1:n
        cn(c) = 10*log10(max(mean(res{c}),eps)/1e-3); fprintf('  PRN %d %.1f',prns(c),cn(c));
    end
    fprintf('  | mean of satellites %.1f dB-Hz\n',mean(cn));
end
