function W = variant_matrix(which)
%VARIANT_MATRIX Macierz wariantow obliczeniowych studium przypadku CMK.
%
%   W = VARIANT_MATRIX() zwraca pelna macierz wariantow.
%   W = VARIANT_MATRIX(which) zwraca wybrany podzbior:
%       'main'    - macierz glowna: 8 stanow/konfiguracji x 24 przypadki
%                   ruchu = 192 warianty (tab:macierz_wariantow)
%       'sizing'  - dobor mocy i sposobu sterowania zasobnika:
%                   2 podstacje x 2 lokalizacje x 2 sposoby sterowania
%                   x 3 nastepstwa x 10 mocy = 240 wariantow
%       'etr470'  - warianty kontrolne z pociagiem ETR470 jadacym ze
%                   stala predkoscia: 4 stany x 3 nastepstwa x 2 predkosci
%                   = 24 warianty
%       'discret' - badanie wplywu dyskretyzacji, 10 wariantow
%       'cpower'  - warianty porownawcze z odbiornikiem mocy stalej:
%                   odpowiednik macierzy glownej, 192 warianty
%       'single'  - jeden pociag na torze 1 (2000 A, 200 km/h), 8 stanow
%                   i konfiguracji macierzy glownej = 8 wariantow;
%                   pokazuje wplyw kabiny sekcyjnej i pracy kabinowej
%                   wylaczonej podstacji (uwagi promotora, 12.2026)
%       'all'     - suma powyzszych, 666 wariantow
%
%   Argument which moze byc rowniez tablica nazw grup, np.
%   {'main', 'cpower'}.
%
%   PRZYPADKI BRIEFU (rozdz. 1) i ich odwzorowanie:
%     a) normalny                       - stan N,     konfiguracja A
%     b) wylaczenie PT/KS bez zasobnika - stan F-xxx, konfiguracja A
%     c) zasobnik w miejsce podstacji   - stan F-xxx, konfiguracja C
%        (ewentualnie zasobnik w KS)    - stan F-xxx, konfiguracja B
%
%   Stany pracy:
%     N      - wszystkie obiekty w ruchu
%     F-SZR  - wylaczenie PT Szreniawa
%     F-MLA  - wylaczenie KS Mokry Las
%     F-OLE  - wylaczenie PT Oleszno
%   BUILDTOPOLOGY obsluguje ponadto dowolny stan 'F-<obiekt>' oraz
%   'U-<obiekt>' (wylaczenie jednego zespolu prostownikowego), ktore nie
%   wchodza do macierzy domyslnej.
%
%   Konfiguracje zasobnika:
%     A - brak zasobnika
%     B - zasobnik w KS Mokry Las
%     C - zasobnik na szynach zbiorczych wylaczonej podstacji
%
%   Wylaczenie kabiny sekcyjnej rozpatrywane jest wylacznie w przypadku b:
%   zasobnik zabudowany w wylaczonej kabinie bylby od sieci odlaczony.
%
%   Pola rekordu wariantu:
%     id, group, case_id ('a'/'b'/'c'), state, config, fault, traffic,
%     scenario (etykieta ruchu), storage_preset, storage_control,
%     storage_override, dl, dt, load_model
%
%   Pole load_model ('current_lim'/'current'/'power') nadpisuje opcje O.load_model
%   dla danego wariantu. Wartosc pusta oznacza model z opcji globalnej.
%
%   Zobacz tez: TIMETABLE_DEFS, BUILDTOPOLOGY, MAIN

if nargin < 1 || isempty(which)
    which = 'all';
end
which = cellstr(which);
want  = @(g) any(ismember({g, 'all'}, which));

% --- Przypadki ruchu (brief, rozdz. 1) ---
headways_min = [5, 10, 15];
speeds_kmh   = [160, 200];
currents_A   = [800, 1000, 1500, 2000];

% --- Stany i konfiguracje macierzy glownej ---
combos = { ...
    'a', 'N',     'A'; ...
    'b', 'F-SZR', 'A'; ...
    'b', 'F-MLA', 'A'; ...
    'b', 'F-OLE', 'A'; ...
    'c', 'F-SZR', 'C'; ...
    'c', 'F-SZR', 'B'; ...
    'c', 'F-OLE', 'C'; ...
    'c', 'F-OLE', 'B'};

W = emptyVariant();
id = 0;

% ---------------------------------------------------------------
% Macierz glowna
% ---------------------------------------------------------------
if want('main')
    for a = 1:size(combos, 1)
        for b = 1:numel(headways_min)
            for c = 1:numel(speeds_kmh)
                for d = 1:numel(currents_A)
                    id = id + 1;
                    tr = mkTraffic(headways_min(b), speeds_kmh(c), ...
                                   currents_A(d), 'ICONST');
                    W(id) = makeVariant(id, 'main', combos{a, :}, tr);
                end
            end
        end
    end
end

% ---------------------------------------------------------------
% Dobor mocy zasobnika (przypadek c)
% ---------------------------------------------------------------
% Pojemnosc praktycznie nieograniczona; moc przemiatana. Wymagana
% energia wyznaczana jest w RUNVARIANT z przebiegu energii ogniw dla
% kilku czasow trwania awarii (O.fault_durations_min) i zestawiana
% przez SIZINGBOUNDARY. Ruch: najwiekszy prad z zakresu briefu przy
% predkosci 200 km/h, dla wszystkich nastepstw.
if want('sizing')
    % Wartosci 5,0 i 5,5 MW zageszczaja siatke w otoczeniu mocy
    % granicznej; 5,5 MW jest moca wariantu odniesienia.
    P_grid = [1, 2, 3, 4, 5, 5.5, 6, 8, 10, 12] * 1e6;      % W
    faults = {'F-SZR', 'F-OLE'};
    cfgs   = {'C', 'B'};
    ctrls  = {'reserve', 'support'};
    for f = 1:numel(faults)
        for c = 1:numel(cfgs)
            for e = 1:numel(ctrls)
                for b = 1:numel(headways_min)
                    for p = 1:numel(P_grid)
                        id = id + 1;
                        tr = mkTraffic(headways_min(b), 200, 2000, 'ICONST');
                        W(id) = makeVariant(id, 'sizing', 'c', faults{f}, ...
                                            cfgs{c}, tr);
                        W(id).storage_preset  = 'sizing';
                        W(id).storage_control = ctrls{e};
                        W(id).storage_override.P_dis_max = P_grid(p);
                        W(id).storage_override.P_chg_max = P_grid(p);
                    end
                end
            end
        end
    end
end

% ---------------------------------------------------------------
% Warianty kontrolne z pociagiem ETR470
% ---------------------------------------------------------------
if want('etr470')
    for a = 1:4                     % przypadki a i b
        for b = 1:numel(headways_min)
            for c = 1:numel(speeds_kmh)
                id = id + 1;
                tr = mkTraffic(headways_min(b), speeds_kmh(c), NaN, ...
                               'ETR470');
                W(id) = makeVariant(id, 'etr470', combos{a, :}, tr);
            end
        end
    end
end

% ---------------------------------------------------------------
% Badanie wplywu dyskretyzacji
% ---------------------------------------------------------------
if want('discret')
    dl_grid = [2000, 1000, 500, 250, 125, 62.5];
    dt_grid = [4, 2, 1, 0.5];
    tr = mkTraffic(5, 200, 2000, 'ICONST');

    for a = 1:numel(dl_grid)
        id = id + 1;
        W(id) = makeVariant(id, 'discret', 'b', 'F-SZR', 'A', tr);
        W(id).dl = dl_grid(a);
    end
    for b = 1:numel(dt_grid)
        id = id + 1;
        W(id) = makeVariant(id, 'discret', 'b', 'F-SZR', 'A', tr);
        W(id).dt = dt_grid(b);
        W(id).dl = max(250, 60 * dt_grid(b));
    end
end

% ---------------------------------------------------------------
% Warianty porownawcze z odbiornikiem mocy stalej
% ---------------------------------------------------------------
% Odpowiednik macierzy glownej: te same stany, konfiguracje zasobnika
% i przypadki ruchu, lecz pociag pobiera stala moc P = I*Un zamiast
% stalego pradu I, z ograniczeniem pradu wg PN-EN 50388-1 (TRAINCURRENTS).
% Kazdy wariant ma w grupie 'main' odpowiednik o tej samej etykiecie
% ruchu; pary zestawia COMPARELOADMODELS. Grupa dopisana na koncu,
% aby numeracja wariantow pozostalych grup nie ulegla zmianie.
if want('cpower')
    for a = 1:size(combos, 1)
        for b = 1:numel(headways_min)
            for c = 1:numel(speeds_kmh)
                for d = 1:numel(currents_A)
                    id = id + 1;
                    tr = mkTraffic(headways_min(b), speeds_kmh(c), ...
                                   currents_A(d), 'ICONST');
                    W(id) = makeVariant(id, 'cpower', combos{a, :}, tr);
                    W(id).load_model = 'power';
                end
            end
        end
    end
end

% ---------------------------------------------------------------
% Jeden pociag w jednym kierunku
% ---------------------------------------------------------------
% Przy ruchu w obu kierunkach oba tory obciazone sa podobnie, wiec
% polaczenia poprzeczne torow (kabina sekcyjna, szyny zbiorcze
% wylaczonej podstacji w pracy kabinowej) przewodza maly prad i ich
% wplyw jest slabo widoczny. Pojedynczy pociag na torze 1 obciaza tor 2
% wylacznie przez te polaczenia. Prad i predkosc jak w ruchu
% odniesienia. Nastepstwo 60 min oznacza jedno okno oceny rowne
% horyzontowi obliczen (RUNVARIANT). Grupa dopisana na koncu, aby
% numeracja wariantow pozostalych grup nie ulegla zmianie.
if want('single')
    for a = 1:size(combos, 1)
        id = id + 1;
        tr = mkTraffic(60, 200, 2000, 'ICONST');
        tr.mode = 'single';
        W(id) = makeVariant(id, 'single', combos{a, :}, tr);
    end
end

end

% ===============================================================
function tr = mkTraffic(h_min, v_kmh, I_A, type)
%MKTRAFFIC Opis przypadku ruchu.
tr.headway_s = h_min * 60;
tr.v_kmh     = v_kmh;
tr.I_A       = I_A;
tr.type      = type;
tr.phase     = 'worst';
tr.mode      = 'periodic';
end

% ===============================================================
function W = emptyVariant()
%EMPTYVARIANT Pusta tablica struktur o wlasciwym zestawie pol.
W = struct('id', {}, 'group', {}, 'case_id', {}, 'state', {}, ...
           'config', {}, 'fault', {}, 'traffic', {}, 'scenario', {}, ...
           'storage_preset', {}, 'storage_control', {}, ...
           'storage_override', {}, 'dl', {}, 'dt', {}, 'load_model', {});
end

% ===============================================================
function w = makeVariant(id, group, case_id, state, config, tr)
%MAKEVARIANT Utworzenie pojedynczego rekordu wariantu.
w.id      = id;
w.group   = group;
w.case_id = case_id;
w.state   = state;
w.config  = config;
if strncmpi(state, 'F-', 2) || strncmpi(state, 'U-', 2)
    w.fault = state(3:end);
else
    w.fault = '';
end
w.traffic  = tr;
w.scenario = trafficLabel(tr);

w.storage_preset   = 'ref';
w.storage_control  = 'reserve';
w.storage_override = struct();

w.dl = [];
w.dt = [];
w.load_model = '';
end

% ===============================================================
function s = trafficLabel(tr)
%TRAFFICLABEL Etykieta przypadku ruchu, np. h05_v200_I1500.
if isfield(tr, 'mode') && strcmpi(tr.mode, 'single')
    s = sprintf('single_v%03d_I%04d', round(tr.v_kmh), round(tr.I_A));
elseif strcmpi(tr.type, 'ICONST')
    s = sprintf('h%02d_v%03d_I%04d', round(tr.headway_s/60), ...
                round(tr.v_kmh), round(tr.I_A));
else
    s = sprintf('h%02d_v%03d_%s', round(tr.headway_s/60), ...
                round(tr.v_kmh), tr.type);
end
end
