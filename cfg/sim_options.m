function O = sim_options(varargin)
%SIM_OPTIONS Opcje solwera, dyskretyzacji i interpretacji danych.
%
%   O = SIM_OPTIONS() zwraca opcje domyslne.
%   O = SIM_OPTIONS('pole', wartosc, ...) nadpisuje wybrane pola.
%
%   Najwazniejsze pola:
%     dl, dt         - kroki dyskretyzacji przestrzennej (m) i czasowej (s)
%     t_horizon      - horyzont obliczen, s; dla przypadku c rowny
%                      zalozonemu czasowi trwania awarii
%     line_category  - kategoria linii do PN-EN 50388-1 ('HS'/'conventional')
%     net            - opcje interpretacji danych przekazywane do
%                      NET_PARAMS i SUBSTATION_RP (geometry_source,
%                      U0_source, f4_include_XL)
%     pt_outage_mode - interpretacja wylaczenia podstacji
%     ks_outage_mode - interpretacja wylaczenia kabiny sekcyjnej
%     ks_host        - kabina, w ktorej zabudowany jest zasobnik (konf. B)
%     fault_durations_min - czasy trwania awarii, dla ktorych wyznaczana
%                      jest wymagana energia zasobnika, min
%     ref_traffic    - przypadek ruchu odniesienia dla tabel i rysunkow
%
%   INTERPRETACJA STANOW AWARYJNYCH. Siec jezdna kazdego toru jest
%   sekcjonowana przy kazdej podstacji i kabinie; sekcje sasiednie
%   lacza sie wylacznie przez szyny zbiorcze obiektu (zasilacze
%   z wylacznikami). Wobec tego:
%     pt_outage_mode = 'rectifier' - wylaczone zespoly prostownikowe,
%                      szyny zbiorcze i zasilacze w ruchu; podstacja
%                      dziala jak kabina sekcyjna (ciaglosc zasilania
%                      dwustronnego). Wymagane dla konfiguracji C.
%     pt_outage_mode = 'full'      - zasilacze otwarte; sekcje po obu
%                      stronach podstacji rozdzielone.
%     ks_outage_mode = 'bypass'    - utrata wylacznie polaczenia
%                      poprzecznego torow; ciaglosc wzdluzna kazdego
%                      toru zachowana, kazdy tor zasilany dwustronnie
%                      z sasiednich podstacji (domyslnie; uwagi
%                      promotora, 12.2026).
%     ks_outage_mode = 'full'      - zasilacze kabiny otwarte; sekcje
%                      po obu stronach kabiny zasilane jednostronnie
%                      (interpretacja stosowana do 12.2026).
%
%   Zobacz tez: NET_PARAMS, BUILDTOPOLOGY, VARIANT_MATRIX

% --- Dyskretyzacja ---
O.dl = 250;      % m
O.dt = 1.0;      % s

% --- Horyzont obliczen ---
% Brief nie podaje czasu trwania awarii. Przyjeto 1 h; wymagana energia
% zasobnika wyznaczana jest dodatkowo dla krotszych czasow trwania.
O.t_horizon = 3600;                 % s  [ZALOZENIE - do uzgodnienia]
O.fault_durations_min = [15, 30, 60];

% --- Kryteria ---
O.line_category = 'HS';

% Okno oceny wielkosci usrednianych (K2 strefy, K4):
%   'period'  - jeden okres nastepstwa pociagow, decyduje okres najmniej
%               korzystny (domyslnie);
%   'horizon' - caly horyzont obliczen (sposob stosowany do 14.11.2026;
%               po wyczerpaniu zasobnika zawyza wynik, bo laczy stan
%               z zasobnikiem i stan po jego wyczerpaniu).
O.eval_window = 'period';

% --- Interpretacja danych wejsciowych ---
O.net.geometry_source = 'distances';
O.net.U0_source       = 'uniform';
O.net.f4_include_XL   = false;

% --- Solwer ---
O.tol_u        = 0.1;    % V
O.max_iter_in  = 30;
O.max_iter_out = 8;
O.warm_start   = true;
O.G_leak       = 1e-8;   % S, konduktancja upliwu (regularyzacja)
O.G_ground     = 1e3;    % S, uziemienie odniesienia szyn w jednym punkcie

% Przyrost napiecia przy numerycznym wyznaczaniu konduktancji
% przyrostowej elementow nieliniowych w petli Newtona, V.
O.newton_h     = 1e-3;

% Nawrot kroku Newtona (patrz SOLVETIMESTEP).
O.max_backtrack = 20;
O.u_lo         = 0;      % V, dolna granica potencjalu wezlow sieci jezdnej
O.u_hi         = 4500;   % V, gorna granica potencjalu wezlow sieci jezdnej
O.u_rail_max   = 1000;   % V, granica modulu potencjalu wezlow szyn

% --- Interpretacja stanow awaryjnych ---
O.pt_outage_mode = 'rectifier';
O.ks_outage_mode = 'bypass';

% --- Lokalizacja zasobnika ---
O.ks_host = 'MLA';       % konfiguracja B

% --- Model odbiornika ---
%   'current_lim' - odbiornik pradu zadanego (brief, rozdz. 1)
%                   z ograniczeniem wg PN-EN 50388-1: pelny prad przy
%                   U >= 0,9 Un, ponizej liniowo do zera przy 2000 V
%                   (NORM_LIMITS, TRAINCURRENTS); model podstawowy
%   'current'     - odbiornik pradu stalego bez ograniczenia; przypadek
%                   odniesienia (model podstawowy do 12.2026)
%   'power'       - odbiornik mocy stalej P = I * Un z tym samym
%                   ograniczeniem pradu; wariant porownawczy
% Grupa 'cpower' (VARIANT_MATRIX) ustawia 'power' w rekordzie wariantu
% (pole load_model), wiec opcji globalnej nie trzeba zmieniac.
O.load_model = 'current_lim';

% --- Napiecie uzyteczne srednie pociagu (K2) ---
%   'zone'  - wyznaczane dla kazdego pociagu w poszczegolnych strefach
%             zasilania PT-PT (pelny przejazd strefy); decyduje
%             najmniejsza wartosc pociag-strefa (domyslnie; uwaga
%             promotora 12.2026)
%   'route' - srednia z przejazdu calego odcinka (sposob do 12.2026)
% Wartosc dla calego przejazdu zapisywana jest zawsze jako wielkosc
% informacyjna (kolumna U_use_train_route).
O.useful_train = 'zone';

% --- Profil podluzny linii ---
%   true  - moc pociagu ETR470 (grupa 'etr470') wyznaczana w kazdym
%           kroku z pochylenia w miejscu pociagu i w kierunku jazdy
%           (TRACK_PROFILE, TRACKGRADE); domyslnie
%   false - odcinek poziomy (pochylenie 0), jak do 12.2026
% Opcja nie wplywa na pociagi o pradzie zadanym (macierz glowna).
O.use_grade = true;

% --- Przypadek ruchu odniesienia dla tabel i rysunkow ---
O.ref_traffic = 'h05_v200_I2000';

% --- Kontrola wynikow ---
O.tol_balance = 1e-3;
O.save_traces = false;

% --- Wykonanie ---
O.verbose      = 1;
O.use_parallel = true;
O.n_workers    = 0;
O.out_dir      = fullfile(fileparts(fileparts(mfilename('fullpath'))), 'out');

% --- Nadpisanie pol z listy argumentow ---
if mod(numel(varargin), 2) ~= 0
    error('sim_options:badArgs', ...
          'Argumenty musza tworzyc pary ''pole'', wartosc.');
end

for k = 1:2:numel(varargin)
    fld = varargin{k};
    if ~ischar(fld) && ~isstring(fld)
        error('sim_options:badFieldName', ...
              'Nazwa pola musi byc lancuchem znakow.');
    end
    fld = char(fld);
    if ~isfield(O, fld)
        error('sim_options:unknownField', 'Nieznane pole opcji: %s.', fld);
    end
    if isstruct(O.(fld)) && isstruct(varargin{k + 1})
        % Nadpisanie wybranych pol struktury zagniezdzonej (np. net)
        src = varargin{k + 1};
        f2 = fieldnames(src);
        for j = 1:numel(f2)
            O.(fld).(f2{j}) = src.(f2{j});
        end
    else
        O.(fld) = varargin{k + 1};
    end
end

% --- Kontrola warunku dyskretyzacji: dl >= v_max * dt ---
v_max = 200 / 3.6;
if O.dl < v_max * O.dt
    warning('sim_options:discretisation', ...
        ['Naruszony warunek dyskretyzacji: dl = %.0f m < v_max*dt = ' ...
         '%.0f m. Zwieksz dl albo zmniejsz dt.'], O.dl, v_max * O.dt);
end

end
