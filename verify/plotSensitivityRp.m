function fpath = plotSensitivityRp(S, out_dir)
%PLOTSENSITIVITYRP Wykres wrazliwosci rezystancji wewnetrznej podstacji.
%
%   fpath = PLOTSENSITIVITYRP(S, out_dir) tworzy rysunek odpowiadajacy
%   etykiecie fig:wrazliwosc_rp, na podstawie wyniku proby SENSITIVITYRP.
%   Rysunek (figure(20)) pozostaje otwarty i jest zapisywany w formatach
%   PDF i SVG.
%
%   Wykres slupkowy grupowany: na osi poziomej podstacje, w kazdej grupie
%   slupki odpowiadajace kolejnym odstepstwom danych wejsciowych, na osi
%   pionowej zmiana wzgledna R_p w procentach wzgledem wartosci przyjetej.
%   Wariant nie dotyczacy danej podstacji (wartosc NaN) nie jest
%   rysowany: moc zwarciowa 110 kV dotyczy wylacznie transformacji
%   jednostopniowej, a postac wzoru (4) wylacznie dwustopniowej.
%
%   Zobacz tez: SENSITIVITYRP, RUNVERIFICATION

if nargin < 2 || isempty(out_dir)
    out_dir = fullfile(fileparts(fileparts(mfilename('fullpath'))), 'out');
end
if ~exist(out_dir, 'dir')
    mkdir(out_dir);
end

fpath = '';
if isempty(S) || ~isfield(S, 'Rp_ref')
    return
end

n   = numel(S);
ref = [S.Rp_ref];

f4 = [S.Rp_f4alt];
f4(~isnan([S.Rp_szw_lo])) = NaN;   % wzor (4) tylko dla dwustopniowej

R = [[S.Rp_line_lo]; [S.Rp_line_hi]; [S.Rp_szw_lo]; [S.Rp_szw_hi]; ...
     f4; [S.Rp_6p]];
D = 100 * (R - ref) ./ ref;        % wiersze: warianty, kolumny: podstacje

names = cell(1, n);
for k = 1:n
    names{k} = ptName(S(k).name);
end

fh = figure(20); clf(fh);
set(fh, 'Color', 'w', 'Name', 'fig_wrazliwosc_rp', 'NumberTitle', 'off');

bar(1:n, D', 'grouped');
hold on; grid on;
yline(0, 'k-', 'HandleVisibility', 'off');
set(gca, 'XTick', 1:n, 'XTickLabel', names);
ylabel('Zmiana R_{p}, %');
legend({'kabel SN i linia 110 kV \times0,5', ...
        'kabel SN i linia 110 kV \times2', ...
        'S_{zw} sieci 110 kV 300 MVA', ...
        'S_{zw} sieci 110 kV 3000 MVA', ...
        'alternatywna postać U_{d0}', ...
        'prostownik 6-pulsowy'}, ...
       'Location', 'northoutside', 'NumColumns', 3, 'Box', 'off');
title('Wrażliwość rezystancji wewnętrznej podstacji');

set(fh, 'Units', 'centimeters', 'Position', [2 2 16 9]);
set(fh, 'PaperUnits', 'centimeters', 'PaperSize', [16 9], ...
        'PaperPosition', [0 0 16 9]);

fpath = fullfile(out_dir, 'fig_wrazliwosc_rp.pdf');
print(fh, fpath, '-dpdf', '-r300');
print(fh, fullfile(out_dir, 'fig_wrazliwosc_rp.svg'), '-dsvg');
figure(fh);
drawnow;

end

% ===============================================================
function s = ptName(code)
%PTNAME Pelna nazwa podstacji na podstawie skrotu uzywanego w modelu.
names = struct('PLA', 'PT Pląskowice', 'SZR', 'PT Szreniawa', ...
               'OLE', 'PT Oleszno',    'LAC', 'PT Łachów');
c = upper(strtrim(code));
if isfield(names, c)
    s = names.(c);
else
    s = code;
end
end
