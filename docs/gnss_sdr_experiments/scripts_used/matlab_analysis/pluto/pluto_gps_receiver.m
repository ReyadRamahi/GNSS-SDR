% Minimal GPS L1 C/A receiver: tracking (PRN 7 carrier aids the others), LNAV decode, single-point fix. Seeds are the acquisition results for pluto_rx2_45.cf32.
% Written Dec 2026 for the Pluto+ captures. Paths are hard-coded to C:\Users\Alexk\Downloads and the script folder; edit them first.
% See results/findings/2026-12_pluto-captures-and-matlab-fix.md

% Minimal GPS L1 C/A receiver: tracking, LNAV decode, single-point position.
fs = 2e6; fIF = 500e3; fL1 = 1575.42e6; T = 1e-3;
prns  = [7 17 22 30]; dopp0 = [-2300 2200 1900 -650]; code0 = [711 138 1607 880];
fid = fopen('C:\Users\Alexk\Downloads\pluto_rx2_45.cf32','r');
d = fread(fid,[2 inf],'single=>single'); fclose(fid);
x = complex(d(1,:),d(2,:)).'; clear d
N = numel(x);
S = struct([]);
for c = 1:4
    prn = prns(c);
    ca = 1 - 2*double(gnssCACode(prn,"GPS"));
    nms = floor(N/2000) - 3;
    P = zeros(nms,1); tau = P; fdl = P;
    k0 = code0(c); rem = 0; ph = 0; freq = dopp0(c); fcar = freq; rate = 1.023e6*(1+freq/fL1); prev = 0;
    n = 0; cyc = 0; th = zeros(nms,1); mid = th;
    while n < nms
        step = rate/fs; L = ceil((1023-rem)/step);
        if k0 + L > N, break, end
        n = n + 1;
        t = (0:L-1).';
        cp = rem + t*step;
        if c > 1   % carrier follows PRN 7, which removes receiver phase jumps
            df = dopp0(c) - dopp0(1);
            a0 = interp1(tm7, th7, k0, 'linear', 'extrap') + df*k0/fs;
            a1 = interp1(tm7, th7, k0+L, 'linear', 'extrap') + df*(k0+L)/fs;
            y = double(x(k0+1:k0+L)) .* exp(-2j*pi*(fIF*(k0+t)/fs + a0 + (a1-a0)*t/L));
            freq = dopp0(c); fcar = freq;
        else
            y = double(x(k0+1:k0+L)) .* exp(-2j*pi*(ph + (fIF+fcar)*t/fs));
        end
        th(n) = cyc + fcar*L/fs/2; mid(n) = k0 + L/2; cyc = cyc + fcar*L/fs;
        E = sum(y.*ca(mod(floor(cp+0.5),1023)+1));
        Pr = sum(y.*ca(mod(floor(cp),1023)+1));
        La = sum(y.*ca(mod(floor(cp-0.5),1023)+1));
        P(n) = Pr; tau(n) = k0 - rem/step; fdl(n) = freq;
        ph = mod(ph + (fIF+fcar)*L/fs, 1);
        rem = rem + L*step - 1023; k0 = k0 + L;
        e = atan(imag(Pr)/real(Pr))/(2*pi);              % Costas, cycles
        if c == 1 && n < 800 && n > 1                              % frequency pull-in
            z = Pr*conj(prev); if real(z) < 0, z = -z; end
            freq = freq + 0.03*angle(z)/(2*pi*T);
        end
        if c > 1
        elseif n < 400, fcar = freq;
        else
            B = 18; if n > 3000, B = 12; end
            wn = B/0.53;
            freq = freq + wn^2*T*e;
            fcar = freq + 1.414*wn*e;
        end
        prev = Pr;
        dll = 0.5*(abs(E)-abs(La))/(abs(E)+abs(La));
        Bd = 2; if n > 2000, Bd = 0.8; end
        rate = 1.023e6*(1+freq/fL1) + 4*Bd*dll;
    end
    P = P(1:n);
    if c == 1
        phi = unwrap(angle(movsum(P.^2,21)))/2;
        th7 = th(1:n) + phi/(2*pi); tm7 = mid(1:n);
    else       % fit the remaining relative Doppler and drift, then the slow phase
        tt = (0:n-1).'*1e-3; best = 0;
        for r = -3:0.02:3
            F = fft((P.*exp(-1j*pi*r*tt.^2)).^2, 2^19); [m,i] = max(abs(F));
            if m > best, best = m; rr = r; f2 = (i-1)*1000/2^19; end
        end
        if f2 > 500, f2 = f2 - 1000; end
        P = P.*exp(-2j*pi*(f2/2*tt + rr/2*tt.^2));
        fprintf('PRN %d relative Doppler fit: %.2f Hz, %.2f Hz/s\n', prn, f2/2, rr);
        W = 201; if c == 2, W = 41; end
        phi = unwrap(angle(movsum(P.^2,W)))/2;
    end
    soft = real(P.*exp(-1j*phi));
    S(c).prn = prn; S(c).P = P.*exp(-1j*phi); S(c).tau = tau(1:n); S(c).soft = soft;
    w = 1001:n; I = real(P(w)); Q = imag(P(w));
    S(c).cn0 = 10*log10(mean(abs(I))^2/(2*var(Q))/T);
    lock = arrayfun(@(a) mean(abs(real(P(a:a+999))))/mean(abs(imag(P(a:a+999)))), 1:1000:n-999);
    fprintf('PRN %2d: tracked %d ms, C/N0 %.1f dB-Hz, Doppler %.0f Hz, |I|/|Q| median %.2f, seconds with |I|/|Q|<1.5: %d\n', ...
        prn, n, S(c).cn0, median(fdl(1001:n)), median(lock), sum(lock<1.5));
end

%% Bit sync, subframes, ephemeris
for c = 1:4
    s = sign(S(c).soft); s(1:1000) = 0;
    tr = find(s(2:end).*s(1:end-1) < 0) + 1;
    h = histcounts(mod(tr-1,20),-0.5:19.5); [hm,off] = max(h); off = off-1;
    first = 1001 + mod(off - 1000, 20);
    nb = floor((numel(S(c).P)-first+1)/20);
    soft = sum(reshape(S(c).soft(first:first+20*nb-1),20,nb),1);
    b = double(soft > 0);
    eph = struct(); ref = []; got = [];
    pre = [1 0 0 0 1 0 1 1];
    for k = 3:nb-299
        inv = [];
        if isequal(b(k:k+7),pre), inv = 0; elseif isequal(b(k:k+7),1-pre), inv = 1; end
        if isempty(inv), continue, end
        bb = xor(b,inv);
        D = zeros(1,300); ok = true;
        for w = 0:9
            i = k + 30*w;
            [dw,good] = parity(bb(i:i+29), bb(i-2), bb(i-1));
            ok = ok && good; if ~good, break, end
            D(30*w+(1:30)) = [dw bb(i+24:i+29)];
        end
        if ~ok, continue, end
        id = U(D,50:52); tow = U(D,31:47);
        if id < 1 || id > 5, continue, end
        ref = [first + (k-1)*20, tow*6 - 6];   % ms index of subframe start, its GPS time
        got(end+1) = id; %#ok<SAGROW>
        pi_ = 3.1415926535898;
        if id == 1
            eph.WN = U(D,61:70); eph.health = U(D,77:82); eph.TGD = I2(D,197:204)*2^-31;
            eph.IODC = U(D,[83:84 211:218]); eph.toc = U(D,219:234)*16;
            eph.af2 = I2(D,241:248)*2^-55; eph.af1 = I2(D,249:264)*2^-43; eph.af0 = I2(D,271:292)*2^-31;
        elseif id == 2
            eph.IODE2 = U(D,61:68); eph.Crs = I2(D,69:84)*2^-5; eph.dn = I2(D,91:106)*2^-43*pi_;
            eph.M0 = I2(D,[107:114 121:144])*2^-31*pi_; eph.Cuc = I2(D,151:166)*2^-29;
            eph.e = U(D,[167:174 181:204])*2^-33; eph.Cus = I2(D,211:226)*2^-29;
            eph.sqrtA = U(D,[227:234 241:264])*2^-19; eph.toe = U(D,271:286)*16;
        elseif id == 3
            eph.Cic = I2(D,61:76)*2^-29; eph.Om0 = I2(D,[77:84 91:114])*2^-31*pi_;
            eph.Cis = I2(D,121:136)*2^-29; eph.i0 = I2(D,[137:144 151:174])*2^-31*pi_;
            eph.Crc = I2(D,181:196)*2^-5; eph.om = I2(D,[197:204 211:234])*2^-31*pi_;
            eph.OmD = I2(D,241:264)*2^-43*pi_; eph.IODE3 = U(D,271:278);
            eph.IDOT = I2(D,279:292)*2^-43*pi_;
        end
    end
    complete = isfield(eph,'af0') && isfield(eph,'toe') && isfield(eph,'Om0') && ...
        eph.IODE2 == eph.IODE3 && eph.IODE2 == mod(eph.IODC,256);
    S(c).eph = eph; S(c).ref = ref; S(c).ok = complete;
    fprintf('PRN %2d: bit sync %d/%d transitions on one phase, subframes passing parity: %s, ephemeris complete %d', ...
        prns(c), hm, numel(tr), mat2str(got), complete);
    if complete, fprintf(', health %d, week(mod 1024) %d', eph.health, eph.WN); end
    fprintf('\n');
end

%% Position
use = find([S.ok]);
if numel(use) < 4, fprintf('Only %d satellites with ephemeris: no fix.\n',numel(use)); return, end
cl = 299792458; we = 7.2921151467e-5;
sol = []; X = [0;0;0;0];
for tsec = 3:0.5:44
    Tr = tsec*fs; tx = zeros(4,1); pos = zeros(3,4); clk = tx;
    if any(arrayfun(@(a) Tr > a.tau(end), S(use))), break, end
    for j = 1:4
        a = S(use(j));
        nfr = interp1(a.tau, 1:numel(a.tau), Tr);
        tsv = a.ref(2) + (nfr - a.ref(1))*1e-3;
        [~,dts] = satpos(a.eph, tsv);
        tx(j) = tsv - dts;
        [pos(:,j),dts] = satpos(a.eph, tx(j)); clk(j) = dts;
    end
    tr0 = max(tx) + 0.075; rho = (tr0 - tx)*cl;
    for it = 1:10
        H = zeros(4); r = zeros(4,1);
        for j = 1:4
            tt = norm(pos(:,j)-X(1:3))/cl; th = we*tt;
            p = [cos(th) sin(th) 0; -sin(th) cos(th) 0; 0 0 1]*pos(:,j);
            u = p - X(1:3); R = norm(u); trop = 0;
            if norm(X(1:3)) > 6e6 && it > 3
                el = asin(dot(u/R, X(1:3)/norm(X(1:3))));
                trop = 2.47/(sin(max(el,0.05))+0.0121);
            end
            r(j) = rho(j) - (R + X(4) + trop);
            H(j,:) = [-u.'/R 1];
        end
        X = X + H\r;
    end
    lla = ecef2lla(X(1:3).','WGS84');
    sol(end+1,:) = [tsec lla X(1:3).' tr0 - X(4)/cl]; %#ok<SAGROW>
end
m = median(sol(:,5:7),1); ml = ecef2lla(m,'WGS84');
dist = vecnorm(sol(:,5:7)-m,2,2);
G = (H.'*H)\eye(4);
fprintf('\n%d solutions from t=%.1f to %.1f s\n',size(sol,1),sol(1,1),sol(end,1));
fprintf('median position: lat %.5f lon %.5f height %.1f m\n',ml);
fprintf('scatter about median: median %.1f m, 95%% %.1f m\n',median(dist),prctile(dist,95));
fprintf('GDOP %.1f\n',sqrt(trace(G)));
week = S(use(1)).eph.WN + 2048;
utc = datetime(1980,1,6) + days(7*week) + seconds(sol(1,8) - 18);
fprintf('UTC of first solution (from satellite data): %s\n', string(utc,'yyyy-MM-dd HH:mm:ss'));
for j = 1:4
    p = satpos(S(use(j)).eph, sol(end,8));
    la = ml(1); lo = ml(2);
    R = [-sind(lo) cosd(lo) 0; -sind(la)*cosd(lo) -sind(la)*sind(lo) cosd(la); cosd(la)*cosd(lo) cosd(la)*sind(lo) sind(la)];
    v = R*(p - lla2ecef(ml,'WGS84').'); e1 = v(1); n1 = v(2); u1 = v(3);
    fprintf('PRN %2d elevation %.0f deg, azimuth %.0f deg\n',S(use(j)).prn, atan2d(u1,hypot(e1,n1)), mod(atan2d(e1,n1),360));
end

function v = U(D,i), v = 0; for b = D(i), v = v*2 + b; end, end
function v = I2(D,i), v = U(D,i); if D(i(1)), v = v - 2^numel(i); end, end
function [d,ok] = parity(w,p29,p30)
d = double(xor(w(1:24),p30));
sets = {[1 2 3 5 6 10 11 12 13 14 17 18 20 23], [2 3 4 6 7 11 12 13 14 15 18 19 21 24], ...
 [1 3 4 5 7 8 12 13 14 15 16 19 20 22], [2 4 5 6 8 9 13 14 15 16 17 20 21 23], ...
 [1 3 5 6 7 9 10 14 15 16 17 18 21 22 24], [3 5 6 8 9 10 11 13 15 19 22 23 24]};
prev = [p29 p30 p29 p30 p30 p29];
ok = true;
for k = 1:6, ok = ok && mod(prev(k) + sum(d(sets{k})),2) == w(24+k); end
end
function [p,dt] = satpos(e,t)
mu = 3.986005e14; we = 7.2921151467e-5; F = -4.442807633e-10;
A = e.sqrtA^2; tk = wrapw(t - e.toe);
M = e.M0 + (sqrt(mu/A^3) + e.dn)*tk; E = M;
for k = 1:12, E = M + e.e*sin(E); end
nu = atan2(sqrt(1-e.e^2)*sin(E), cos(E)-e.e);
phi = nu + e.om;
u = phi + e.Cus*sin(2*phi) + e.Cuc*cos(2*phi);
r = A*(1-e.e*cos(E)) + e.Crs*sin(2*phi) + e.Crc*cos(2*phi);
i = e.i0 + e.IDOT*tk + e.Cis*sin(2*phi) + e.Cic*cos(2*phi);
O = e.Om0 + (e.OmD - we)*tk - we*e.toe;
xo = r*cos(u); yo = r*sin(u);
p = [xo*cos(O) - yo*cos(i)*sin(O); xo*sin(O) + yo*cos(i)*cos(O); yo*sin(i)];
tc = wrapw(t - e.toc);
dt = e.af0 + e.af1*tc + e.af2*tc^2 + F*e.e*e.sqrtA*sin(E) - e.TGD;
end
function t = wrapw(t), if t > 302400, t = t - 604800; elseif t < -302400, t = t + 604800; end, end
