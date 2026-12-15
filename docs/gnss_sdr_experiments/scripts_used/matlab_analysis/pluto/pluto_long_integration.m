% Predict satellites from a RINEX nav file, integrate 4 ms x 120 s along predicted Doppler, and measure sub-sample code positions. Needs eph/brdc346.rnx. Writes code.mat.
% Written Dec 2026 for the Pluto+ captures. Paths are hard-coded to C:\Users\Alexk\Downloads and the script folder; edit them first.
% See results/findings/2026-12_pluto-captures-and-matlab-fix.md

here = fileparts(mfilename('fullpath'));
nav = rinexread(fullfile(here,'eph','brdc346.rnx'));
rx = [41.880672751 -87.643897782 263.81];
fs = 2e6; fIF = 500e3; fL1 = 1575.42e6; lam = 299792458/fL1; M = 8000;
t0 = datetime(2026,12,12,19,1,15);            % UTC, from pluto.cf32.json
nsec = 120;
P0 = lla2ecef(rx,'WGS84');
fdT = nan(nsec,32); el = nan(nsec,32);
for k = 1:nsec
    [p,v,st] = gnssconstellation(t0 + seconds(k-0.5), nav.GPS);
    u = p - P0; u = u./vecnorm(u,2,2);
    up0 = [cosd(rx(1))*cosd(rx(2)) cosd(rx(1))*sind(rx(2)) sind(rx(1))]; e = asind(u*up0.');
    fdT(k,st) = -sum(v.*u,2).'/lam; el(k,st) = e.';
end
up = find(el(60,:) > 5); down = find(el(60,:) < -20); ctrl = down(1:min(3,end));
prns = [1 4 7 9 14 30]; ctrl = [];
fprintf('Predicted above 5 deg (PRN elev Doppler):');
for s = up, fprintf('  [%d %.0f %.0f]',s,el(60,s),fdT(60,s)); end
fprintf('\nControls below horizon: %s\n', mat2str(ctrl));

C = zeros(M,numel(prns));
for j = 1:numel(prns)
    c = 1 - 2*double(gnssCACode(prns(j),"GPS"));
    C(:,j) = conj(fft(c(mod(floor((0:M-1).'*1.023e6/fs),1023)+1)));
end
off = -150:50:150;
acc = zeros(2000,numel(off),numel(prns),4);   % four 30 s quarters
fid = fopen('C:\Users\Alexk\Downloads\pluto.cf32','r');
lagShift = zeros(1,numel(prns)); n = (0:fs-1).';
for k = 1:nsec
    d = fread(fid,[2 fs],'single=>single'); x = complex(d(1,:),d(2,:)).';
    q = ceil(k/30);
    for j = 1:numel(prns)
        f = fdT(k,prns(j));
        sh = lagShift(j) + 0.5*f/fL1*fs;          % undo code Doppler
        for b = 1:numel(off)
            y = x .* single(exp(-2j*pi*mod((fIF+f+off(b))*n/fs,1)));
            r = ifft(fft(reshape(y,M,[])).*single(C(:,j)));
            pw = sum(abs(r).^2,2);
            pw = sum(reshape(double(pw),2000,4),2);
            acc(:,b,j,q) = acc(:,b,j,q) + real(ifft(fft(pw).*exp(-2j*pi*[0:999 -1000:-1].'*sh/2000)));
        end
        lagShift(j) = lagShift(j) + f/fL1*fs;
    end
end
fclose(fid);

code = zeros(1,6);
for j = 1:6
    a = sum(acc(:,:,j,:),4); [~,i] = max(a(:)); [i1,b] = ind2sub(size(a),i); col = a(:,b);
    nb = col(mod(i1-1+(-2:2),2000)+1); base = median(col);
    w = max(nb - base - 0.25*(max(nb)-base),0);      % centroid of the peak top
    code(j) = mod(i1-1 + sum((-2:2).'.*w)/sum(w), 2000);
    fprintf('PRN %2d code position %.2f samples\n',prns(j),code(j));
end
save(fullfile(here,'code.mat'),'code','prns');
