function fpath = plotDiscretisation(D, out_dir)
%PLOTDISCRETISATION Wykres zbieznosci wynikow w funkcji kroku dyskretyzacji.
%
%   fpath = PLOTDISCRETISATION(D, out_dir) tworzy rysunek odpowiadajacy
%   etykiecie fig:zbieznosc_dyskretyzacji, na podstawie wyniku proby
%   sprawdzajacej DISCRETISATIONSTUDY. Rysunek (figure(9)) pozostaje
%   otwarty i jest zapisywany w formatach PDF i SVG.
%
%   Rysunek sklada sie z dwoch czesci: zaleznosci bledu wzglednego
%   napiecia minimalnego oraz strat energii od kroku przestrzennego
%   oraz analogicznej zaleznosci od kroku czasowego. Obie osie sa
%   logarytmiczne, poniewaz przy zbieznosci potegowej zaleznosc
%   przyjmuje wowczas postac linii prostej, ktorej nachylenie jest
%   rownowazne rzedowi zbieznosci.
%
%   Punkt odniesienia, wzgledem ktorego liczone sa bledy, jest z zalozenia
%   obarczony bledem zerowym i nie jest przedstawiany.
%
%   Zobacz tez: DISCRETISATIONSTUDY, RUNVERIFICATION

if nargin < 2 || isempty(out_dir)
    out_dir = fullfile(fileparts(fileparts(mfilename('fullpath'))), 'out');
end
if ~exist(out_dir, 'dir')
    mkdir(out_dir);
end

fpath = '';
if isempty(D) || ~isfield(D, 'err_U')
    return
end

fh = figure(9); clf(fh);
set(fh, 'Color', 'w', 'Name', 'fig_zbieznosc_dyskretyzacji', 'NumberTitle', 'off');

% --- Krok przestrzenny ---
sgtitle('Zbieżność wyników w funkcji kroku dyskretyzacji');

subplot(1, 2, 1);
n = numel(D.dl) - 1;
loglog(D.dl(1:n), max(100 * D.err_U(1:n), eps), '-o', 'LineWidth', 1.3, ...
       'DisplayName', 'U_{min}');
hold on; grid on;
loglog(D.dl(1:n), max(100 * D.err_E(1:n), eps), '--s', 'LineWidth', 1.3, ...
       'DisplayName', 'straty energii');
if isfield(D, 'dl_rec')
    xline(D.dl_rec, 'k:', 'HandleVisibility', 'off');
end
xlabel('Krok przestrzenny \Deltal, m');
ylabel('Błąd względny, %');
legend('Location', 'northwest', 'Box', 'off');
title(['rząd zbieżności ' strrep(sprintf('%.2f', D.order_U), '.', ',')]);

% --- Krok czasowy ---
subplot(1, 2, 2);
m = numel(D.dt) - 1;
loglog(D.dt(1:m), max(100 * D.err_U_t(1:m), eps), '-o', 'LineWidth', 1.3, ...
       'DisplayName', 'U_{min}');
hold on; grid on;
loglog(D.dt(1:m), max(100 * D.err_E_t(1:m), eps), '--s', 'LineWidth', 1.3, ...
       'DisplayName', 'straty energii');
if isfield(D, 'dt_rec')
    xline(D.dt_rec, 'k:', 'HandleVisibility', 'off');
end
xlabel('Krok czasowy \Deltat, s');
ylabel('Błąd względny, %');
legend('Location', 'northwest', 'Box', 'off');

set(fh, 'Units', 'centimeters', 'Position', [2 2 16 7]);
set(fh, 'PaperUnits', 'centimeters', 'PaperSize', [16 7], ...
        'PaperPosition', [0 0 16 7]);

fpath = fullfile(out_dir, 'fig_zbieznosc_dyskretyzacji.pdf');
print(fh, fpath, '-dpdf', '-r300');
print(fh, fullfile(out_dir, 'fig_zbieznosc_dyskretyzacji.svg'), '-dsvg');
figure(fh);
drawnow;

end
