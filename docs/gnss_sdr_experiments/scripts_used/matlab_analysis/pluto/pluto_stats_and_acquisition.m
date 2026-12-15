% Signal statistics, spectrum and 3-point GPS acquisition for 2 MS/s cf32 captures. Edit the file list.
% Written Dec 2026 for the Pluto+ captures. Paths are hard-coded to C:\Users\Alexk\Downloads and the script folder; edit them first.
% See results/findings/2026-12_pluto-captures-and-matlab-fix.md

out = fileparts(mfilename('fullpath'));
fs = 2e6; fIF = 500e3; M = 8000; K = 40; dopp = -50e3:150:50e3;
C = zeros(M,32);
for s = 1:32
    c = 1 - 2*double(gnssCACode(s,"GPS"));
    C(:,s) = conj(fft(c(mod(floor((0:M-1).'*1.023e6/fs),1023)+1)));
end
for name = ["pluto_rx2_45" "pluto"]
    file = fullfile('C:\Users\Alexk\Downloads',name + ".cf32");
    info = dir(file); N = info.bytes/8; dur = N/fs;
    fprintf('\n===== %s: %d samples, %.1f s =====\n',name,N,dur);
    fid = fopen(file,'r'); s1 = [0 0]; s2 = [0 0]; sIQ = 0; pkv = 0; clip = 0; bad = 0; p = []; P = 0; nP = 0;
    while true
        d = fread(fid,[2 10*fs],'single=>double'); if isempty(d), break, end
        bad = bad + sum(~isfinite(d(:))); n = size(d,2);
        s1 = s1 + sum(d,2).'; s2 = s2 + sum(d.^2,2).'; sIQ = sIQ + sum(d(1,:).*d(2,:));
        pkv = max(pkv,max(abs(d(:)))); clip = clip + sum(any(abs(d)>0.98,1));
        x = complex(d(1,:),d(2,:)).';
        p = [p; 10*log10(mean(abs(reshape(x(1:floor(n/2000)*2000),2000,[])).^2)).']; %#ok<AGROW>
        [Pk,f] = pwelch(x,hann(4096),2048,4096,fs,'centered'); P = P + Pk*n; nP = nP + n;
    end
    mu = s1/N; sd = sqrt(s2/N - mu.^2);
    fprintf('mean I %.5f Q %.5f | std %.5f %.5f | imbalance %.3f dB | IQ corr %.4f\n',mu,sd,20*log10(sd(1)/sd(2)),(sIQ/N-prod(mu))/prod(sd));
    fprintf('peak %.3f, clipped fraction %.2g, nonfinite %d\n',pkv,clip/N,bad);
    P = 10*log10(P/nP); med = median(P);
    [v,ix] = sort(P,'descend'); shown = [];
    fprintf('spurs (kHz, dB over median):');
    for k = 1:numel(ix)
        if v(k)-med < 3 || numel(shown) == 5, break, end
        if all(abs(f(ix(k))-shown) > 20e3), shown(end+1) = f(ix(k)); fprintf(' [%.1f %.1f]',f(ix(k))/1e3,v(k)-med); end %#ok<SAGROW>
    end
    [~,z0] = min(abs(f)); fprintf('\nDC bin %.1f dB over median\n',P(z0)-med);
    fprintf('1 ms power dB: 5%% %.2f, median %.2f, 95%% %.2f\n',prctile(p,[5 50 95]));
    thr = (prctile(p,5)+prctile(p,95))/2; hi = movmedian(p,15) > thr; r = find(diff(hi)==1);
    if prctile(p,95)-prctile(p,5) > 2 && numel(r) > 2
        fprintf('on/off: %d bursts, median period %.0f ms, duty %.0f%%\n',numel(r),median(diff(r)),100*mean(hi));
    else
        fprintf('no clear on/off power pattern\n');
    end
    h = figure('Visible','off','Position',[0 0 1100 700]);
    subplot(2,1,1); plot(f/1e3,P); grid on; xlabel('Baseband frequency (kHz)'); ylabel('PSD (dB/Hz)');
    title(name + " spectrum",'Interpreter','none'); xline(500,'--','GPS L1 expected');
    subplot(2,1,2); plot((0:numel(p)-1)*1e-3,movmean(p,10)); grid on; xlabel('Time (s)'); ylabel('Power (dB)');
    exportgraphics(h,fullfile(out,name + "_spectrum.png"),'Resolution',110); close(h)

    for t0 = [0 round(dur/2) floor(dur)-2]
        fseek(fid,t0*fs*8,'bof'); d = fread(fid,[2 M*K],'single=>double'); seg = complex(d(1,:),d(2,:)).';
        n = (0:M*K-1).'; best = zeros(1,32); ratio = best; bf = best; bc = best;
        for fd = dopp
            y = fft(reshape(seg.*exp(-2j*pi*(fIF+fd)*n/fs),M,K)); acc = zeros(M,32);
            for k = 1:K
                acc = acc + circshift(abs(ifft(y(:,k).*C)).^2, round((k-1)*4e-3*fd/1575.42e6*fs), 1);
            end
            [m,i] = max(acc,[],1);
            for s = find(m > best)
                a = acc(:,s); best(s) = m(s); bf(s) = fd; bc(s) = i(s);
                for rep = 0:3, a(mod(i(s)-1+rep*2000+(-4:4),M)+1) = 0; end
                ratio(s) = m(s)/max(a);
            end
        end
        [rs,o] = sort(ratio,'descend');
        fprintf('t=%d s  PRN ratio Doppler code:',t0);
        for k = 1:9, s = o(k); fprintf('\n   %2d %5.2f %7d %5d',s,rs(k),bf(s),mod(bc(s)-1,2000)); end
        fprintf('\n');
    end
    fclose(fid);
end
