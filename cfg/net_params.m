function N = net_params(opts)
%NET_PARAMS Uklad zasilania odcinka CMK PT Plaskowice - PT Lachow.
%
%   N = NET_PARAMS() zwraca strukture opisujaca uklad zasilania
%   rozpatrywany w studium przypadku: PT Szreniawa, KS Mokry Las,
%   PT Oleszno oraz dwie podstacje sasiednie zapewniajace zasilanie
%   dwustronne, PT Plaskowice i PT Lachow (brief "Dane do studium
%   przypadku", rozdz. 3).
%
%   N = NET_PARAMS(opts) uwzglednia opcje interpretacji danych:
%     opts.geometry_source - 'distances' (domyslnie): polozenia obiektow
%                            z odleglosci podanych na schemacie,
%                            'chainage': polozenia z kilometrazu linii.
%                            Obie wersje roznia sie o 0,08 km na odcinku
%                            PT Plaskowice - PT Szreniawa.
%     opts.U0_source       - 'uniform' (domyslnie): U0 = 3475 V dla
%                            wszystkich podstacji (brief, rozdz. 3),
%                            'table': U0 wedlug typu zespolu (tabela 1).
%     opts.f4_include_XL   - patrz SUBSTATION_RP.
%
%   Rezystancje wewnetrzne podstacji NIE sa tu zadawane; wyznacza je
%   SUBSTATION_RP z danych zasilania SN/WN, w BUILDTOPOLOGY, dla
%   biezacej liczby czynnych zespolow.
%
%   Pola struktury:
%     obj        - wszystkie obiekty w kolejnosci kilometrazu
%                  (name, label, kind 'PT'/'KS', km, x)
%     pt         - podstacje trakcyjne (dane do wzorow (1)-(12))
%     ks         - kabiny sekcyjne
%     L_total    - dlugosc odwzorowanego odcinka, m
%     km0        - kilometraz poczatku odcinka, km
%     zones      - strefy zasilania do oceny wg PN-EN 50388-1, [x_od x_do]
%     R_rail     - rezystancja jednostkowa szyn obu torow lacznie, Ohm/km
%     R_pt_link  - rezystancja zasilacza podstacji (kabel + wylacznik), Ohm
%     R_ks_link  - rezystancja polaczenia w kabinie sekcyjnej, Ohm
%     n_tracks   - liczba torow
%
%   Zobacz tez: SUBSTATION_RP, CATENARY_TYPES, BUILDTOPOLOGY

if nargin < 1 || isempty(opts)
    opts = struct();
end
if ~isfield(opts, 'geometry_source') || isempty(opts.geometry_source)
    opts.geometry_source = 'distances';
end

N.opts = opts;
N.n_tracks = 2;

% ---------------------------------------------------------------
% Obiekty zasilania (brief, podrozdz. 3.1 - odczyt ze schematow)
% ---------------------------------------------------------------
names  = {'PLA', 'SZR', 'MLA', 'OLE', 'LAC'};
labels = {'PT Plaskowice', 'PT Szreniawa', 'KS Mokry Las', ...
          'PT Oleszno', 'PT Lachow'};
kinds  = {'PT', 'PT', 'KS', 'PT', 'PT'};
km     = [119.38, 127.40, 136.40, 144.30, 155.50];
dist   = [8.10, 9.00, 7.90, 11.20];                     % km

switch lower(opts.geometry_source)
    case 'distances'
        x = [0, cumsum(dist)] * 1000;
    case 'chainage'
        x = (km - km(1)) * 1000;
    otherwise
        error('net_params:geometry', ...
              'Nieznane zrodlo geometrii: %s.', opts.geometry_source);
end

N.km0 = km(1);
N.L_total = x(end);

N.obj = struct('name', names, 'label', labels, 'kind', kinds, ...
               'km', num2cell(km), 'x', num2cell(x));

% ---------------------------------------------------------------
% Dane podstacji trakcyjnych
% ---------------------------------------------------------------
% Parametry jednostkowe linii zasilajacych NIE wystepuja w briefie.
%   kabel SN 3x240 (Al, XLPE): R' = 0,125 Ohm/km (IEC 60228, zyla Al
%                              240 mm2, DC, 20 C), X' = 0,11 Ohm/km,
%   linia 110 kV 3x120 AFl:    R' = 0,237 Ohm/km (PN-EN 50182, przewod
%                              odpowiadajacy AFl 120, DC, 20 C),
%                              X' = 0,40 Ohm/km.
% Rezystancje potwierdzono w normach wyrobow (29.10.2026); reaktancje
% sa wartosciami typowymi (zaleza od kabla i geometrii slupa).
% Dwa zasilacze PKP 1 i PKP 2 traktowane sa jako pracujace rownolegle.
% Wplyw tych wartosci na R_p jest maly (patrz verify/sensitivityRp.m).
R_CAB = 0.125;  X_CAB = 0.11;     % Ohm/km
R_AFL = 0.237;  X_AFL = 0.40;     % Ohm/km

% Moc zwarciowa 110 kV w punkcie przylaczenia PT zasilanych bezposrednio
% z WN (PT Plaskowice, PT Lachow) nie jest podana. Przyjeto 1000 MVA,
% rzad wielkosci mocy zwarciowych GPZ z rys. 1a (903-1333 MVA).
SZW_110_ASSUMED = 1000e6;

pt = struct([]);

% --- PT Plaskowice: 2xPD-17, zasilanie 110 kV ---
k = 1;
pt(k).name    = 'PLA';
pt(k).type    = 'PD-17';
pt(k).n_units = 2;
pt(k).stage   = 1;
pt(k).SzwKSE  = SZW_110_ASSUMED;
pt(k).tm      = [];
pt(k).hv_line = lineRX(0.78, R_AFL, X_AFL, 2);      % 2x3x120 AFl
pt(k).mv_line = lineRX(0, 0, 0, 1);
pt(k).src     = 'brief 3.1: obiekt do realizacji, 110 kV ok. 0,78 km, 2x3x120 AFl';

% --- PT Szreniawa: 2xPD-16, GPZ Szreniawa 2x16 MVA ---
k = 2;
pt(k).name    = 'SZR';
pt(k).type    = 'PD-16';
pt(k).n_units = 2;
pt(k).stage   = 2;
pt(k).SzwKSE  = 903e6;
pt(k).tm      = tmData(16, 2);
pt(k).hv_line = lineRX(0, 0, 0, 1);
pt(k).mv_line = lineRX(0.08, R_CAB, X_CAB, 2);      % PKP1, PKP2 0,08 km
pt(k).src     = 'brief 3.1: GPZ Szreniawa 2x16 MVA, Szw = 903 MVA';

% --- PT Oleszno: 2xPD-16, GPZ Oleszno 2x10 MVA ---
k = 3;
pt(k).name    = 'OLE';
pt(k).type    = 'PD-16';
pt(k).n_units = 2;
pt(k).stage   = 2;
pt(k).SzwKSE  = 993e6;
pt(k).tm      = tmData(10, 2);
pt(k).hv_line = lineRX(0, 0, 0, 1);
% PKP1 1,025 km, PKP2 1,008 km; rownolegle - przyjeto dlugosc srednia
pt(k).mv_line = lineRX(mean([1.025, 1.008]), R_CAB, X_CAB, 2);
pt(k).src     = 'brief 3.1: GPZ Oleszno 2x10 MVA, Szw = 993 MVA';

% --- PT Lachow: 2xPD-17, zasilanie 110 kV ---
k = 4;
pt(k).name    = 'LAC';
pt(k).type    = 'PD-17';
pt(k).n_units = 2;
pt(k).stage   = 1;
pt(k).SzwKSE  = SZW_110_ASSUMED;
pt(k).tm      = [];
pt(k).hv_line = lineRX(0.67, R_AFL, X_AFL, 1);      % 3x120 AFl
pt(k).mv_line = lineRX(0, 0, 0, 1);
pt(k).src     = 'brief 3.1: obiekt do realizacji, 110 kV ok. 0,67 km, 3x120 AFl';

% Wspolne dla wszystkich podstacji
for k = 1:numel(pt)
    pt(k).P_NTR = 1e6;     % W; brief: 1 MVA, odbior czysto rezystancyjny
    j = find(strcmp(names, pt(k).name), 1);
    pt(k).label = labels{j};
    pt(k).x     = x(j);
    pt(k).km    = km(j);
end
N.pt = pt;

% --- Kabiny sekcyjne ---
j = find(strcmp(kinds, 'KS'));
N.ks = struct('name', names(j), 'label', labels(j), ...
              'x', num2cell(x(j)), 'km', num2cell(km(j)));

% ---------------------------------------------------------------
% Strefy zasilania do oceny napiecia uzytecznego (PN-EN 50388-1)
% ---------------------------------------------------------------
% Przyjeto strefy geograficzne pomiedzy sasiednimi podstacjami;
% granice nie zmieniaja sie w stanach awaryjnych, aby wyniki stanow
% byly porownywalne.
x_pt = [pt.x];
N.zones = [x_pt(1:end-1)', x_pt(2:end)'];
N.zone_names = cell(1, size(N.zones, 1));
for z = 1:size(N.zones, 1)
    N.zone_names{z} = sprintf('%s-%s', pt(z).name, pt(z+1).name);
end

% ---------------------------------------------------------------
% Obwod powrotny i polaczenia
% ---------------------------------------------------------------
% Brief: szyny 2 torow UIC 60 pracujace rownolegle.
N.R_rail = 7.54e-3;          % Ohm/km, oba tory lacznie

% Rezystancje zasilaczy i polaczen w kabinie: male, niezerowe.
N.R_pt_link = 1e-3;          % Ohm
N.R_ks_link = 1e-3;          % Ohm

% ---------------------------------------------------------------
% Metadane zrodlowe
% ---------------------------------------------------------------
N.src.geometry = 'brief 3.1, odczyt ze schematow 1a i 1b';
N.src.R_rail   = 'brief, rozdz. 3';
N.src.lines_R  = ['rezystancje jednostkowe: IEC 60228 (kabel SN), ' ...
                  'PN-EN 50182 (linia 110 kV)'];
N.src.lines_X  = ['reaktancje jednostkowe kabli SN i linii 110 kV - ' ...
                  'wartosci typowe [DO WERYFIKACJI]'];
N.src.SzwKSE_110 = ['moc zwarciowa 110 kV dla PT Plaskowice i PT ' ...
                    'Lachow - przyjeto 1000 MVA [DO WERYFIKACJI]'];
N.src.U0       = 'brief, rozdz. 3 (3475 V) albo tabela 1 - rozbieznosc';

N.verified.geometry   = false;   % brief: wartosci odczytane recznie
N.verified.R_rail     = true;
N.verified.lines_R    = true;
N.verified.lines_X    = false;
N.verified.SzwKSE_110 = false;
N.verified.U0         = false;

end

% ===============================================================
function L = lineRX(len_km, R_km, X_km, n_parallel)
%LINERX Rezystancja i reaktancja linii o zadanej dlugosci.
L.len = len_km;
L.R   = R_km * len_km / n_parallel;
L.X   = X_km * len_km / n_parallel;
L.n   = n_parallel;
end

% ===============================================================
function tm = tmData(S_MVA, n)
%TMDATA Parametry transformatorow WN/SN wg tabeli 3 briefu.
tab = [ 6.3, 115.0, 15.75,  7.5;
       10.0, 115.0, 15.75, 10.5;
       16.0, 115.0, 15.75, 11.0;
       25.0, 115.0, 15.75, 12.0];
k = find(abs(tab(:, 1) - S_MVA) < 1e-6, 1);
if isempty(k)
    error('net_params:tm', 'Brak transformatora %g MVA w tabeli 3.', S_MVA);
end
tm.S     = tab(k, 1) * 1e6;
tm.U1    = tab(k, 2);
tm.U2    = tab(k, 3);
tm.uz    = tab(k, 4) / 100;
tm.N     = n;
tm.U_KSE = 115e3;
end
