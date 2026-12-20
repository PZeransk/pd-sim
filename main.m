function [T, R, V] = main(which, varargin)
%MAIN Sterownik obliczen symulacyjnych.
%
%   [T, R, V] = MAIN() wykonuje pelna macierz wariantow obliczeniowych
%   studium przypadku linii CMK (odcinek PT Szreniawa - KS Mokry Las -
%   PT Oleszno wraz z podstacjami sasiednimi).
%   [T, R, V] = MAIN(which) wykonuje wybrana grupe wariantow:
%       'main'    - macierz glowna: przypadki a, b, c x 24 przypadki ruchu
%                   (192 warianty)
%       'sizing'  - dobor mocy i sposobu sterowania zasobnika oraz energia
%                   wymagana (240 wariantow)
%       'etr470'  - warianty kontrolne z pociagiem ETR470 (24 warianty)
%       'discret' - badanie wplywu dyskretyzacji (10 wariantow)
%       'cpower'  - warianty porownawcze z odbiornikiem mocy stalej,
%                   odpowiednik macierzy glownej (192 warianty)
%       'single'  - jeden pociag na torze 1, 8 stanow i konfiguracji
%                   (8 wariantow; rysunek fig_jeden_pociag)
%       'all'     - wszystkie powyzsze (666 wariantow)
%       'quick'   - podzbior kontrolny: 8 stanow/konfiguracji przy ruchu
%                   odniesienia O.ref_traffic (uruchomienie probne)
%
%   [T, R, V] = MAIN(which, 'pole', wartosc, ...) nadpisuje wybrane opcje
%   obliczen przekazywane do SIM_OPTIONS.
%
%   OPCJE WPROWADZONE PO UWAGACH PROMOTORA (12.2026). Wartosci domyslne
%   ustawia SIM_OPTIONS; kazda mozna zmienic dla jednego przebiegu.
%
%     'load_model' - model odbiornika pociagow o pradzie zadanym:
%         'current_lim' (domyslnie) - prad z zalozen (800-2000 A)
%             ograniczany wg PN-EN 50388-1: pelny przy U >= 0,9 Un
%             = 2700 V, ponizej liniowo do zera przy 2000 V. Rejestrowana
%             jest energia niedostarczona pociagom (kolumny E_deficit,
%             deficit_ratio, t_limited, share_limited, P_ratio_min).
%         'current' - prad staly bez ograniczenia (model podstawowy do
%             12.2026); przypadek odniesienia.
%         'power' - moc stala P = I*Un z tym samym ograniczeniem pradu;
%             grupa 'cpower' ustawia go sama.
%       Progi ograniczenia: NORM_LIMITS, pola U_lim_hi i U_lim_lo.
%
%     'ks_outage_mode' - skutek wylaczenia kabiny sekcyjnej:
%         'bypass' (domyslnie) - traci sie wylacznie polaczenie poprzeczne
%             torow; kazdy tor pozostaje ciagly i zasilany dwustronnie.
%         'full' - zasilacze kabiny otwarte, sekcje po obu stronach
%             zasilane jednostronnie (interpretacja do 12.2026).
%
%     'useful_train' - sposob wyznaczania napiecia uzytecznego
%         sredniego pociagu (kryterium K2):
%         'zone' (domyslnie) - dla kazdego pociagu w kazdej strefie
%             zasilania PT-PT, decyduje najmniejsza wartosc.
%         'route' - srednia z przejazdu calego odcinka (do 12.2026).
%
%     'use_grade' - profil podluzny linii dla pociagu ETR470 (grupa
%         'etr470'; na pozostale grupy nie wplywa):
%         true (domyslnie) - moc pociagu wyznaczana w kazdym kroku
%             z pochylenia w miejscu pociagu i w kierunku jazdy
%             (TRACK_PROFILE: wysokosci toru przy obiektach zasilania).
%         false - odcinek poziomy.
%
%   ZMIANY W DANYCH (bez nowych opcji):
%     - obciazalnosc sieci jezdnej (K5): 2540 A wg wykazu PKP PLK
%       (CATENARY_TYPES, wczesniej 0,91 x 2540 A = 2311 A, a przedtem
%       2100 A),
%     - opor ruchu ETR470 R(0 promili) odczytany ponownie z wykresu
%       briefu w calym zakresie 0-250 km/h (ROLLING_STOCK).
%
%   NOWE WYNIKI:
%     - kolumny *_act tabeli T: wielkosci i ocena K1-K5 wyznaczone
%       wylacznie do chwili wyczerpania zasobnika; tabela
%       tab_wyniki_praca_zasobnika. Wielkosci z calego horyzontu
%       w wariantach z wyczerpanym zasobnikiem pochodza z okresu po
%       wyczerpaniu, w ktorym uklad nie rozni sie od ukladu bez zasobnika.
%     - grupa 'single': jeden pociag na torze 1; tabela
%       tab_wyniki_jeden_pociag, rysunki fig_jeden_pociag
%       i fig_jeden_pociag_zasobnik.
%
%   KRZYWA ODNIESIENIA NA RYSUNKACH. Rysunki stanow awaryjnych
%   (fig_napiecie_zasobnik, fig_jeden_pociag, fig_jeden_pociag_zasobnik)
%   zawieraja linie przerywana stanu normalnego bez zasobnika. Jest ona
%   rysowana z wariantu stanu normalnego tej samej grupy, wiec wymaga
%   jego wykonania w tym samym przebiegu (grupa 'main' albo 'quick' dla
%   fig_napiecie_zasobnik, grupa 'single' dla rysunkow jednego
%   pociagu). Brak tego wariantu sygnalizowany jest komunikatem.
%
%   Argument which moze byc tablica nazw grup, np. {'main', 'cpower'}.
%   Zestawienie porownawcze modeli odbiornika (tab:porownanie_odbiornika)
%   powstaje, gdy w jednym przebiegu wykonano grupy 'main' i 'cpower'.
%
%   Wyniki zapisywane sa w out/wyniki.mat i out/wyniki.csv dla 'all',
%   a dla innych grup w plikach z przyrostkiem nazwy grupy, np.
%   out/wyniki_main_cpower.mat, aby przebieg czesciowy nie zastepowal
%   wynikow pelnej macierzy. 
%
%   Wielkosci zwracane:
%     T - tabela wynikow z ocena normatywna (COLLECTRESULTS)
%     R - tablica struktur wynikow poszczegolnych wariantow
%     V - wyniki weryfikacji modelu (RUNVERIFICATION)
%
%   Rownoleglosc realizowana jest po wariantach, nie po krokach czasowych.
%   Petla czasowa zawiera zaleznosc sekwencyjna wynikajaca z calkowania
%   stanu naladowania zasobnika \eqref{wz:soc}: krok k-ty wymaga wyniku
%   kroku poprzedniego. Warianty sa natomiast wzajemnie niezalezne, wobec
%   czego stanowia naturalna jednostke zrownoleglenia; ich liczba jest
%   przy tym znacznie wieksza od liczby dostepnych rdzeni, co zapewnia
%   rownomierne obciazenie.
%
%   Przetwarzanie koncowe wykonywane jest wewnatrz procesu roboczego,
%   ktory zwraca wylacznie zestaw wielkosci ocenianych. Pelne przebiegi
%   zapisywane sa bezposrednio do plikow, wylacznie dla wariantow
%   wskazanych na liscie. Rozwiazanie to wynika z rozmiaru danych:
%   przebieg napiec wszystkich wezlow dla jednego wariantu zajmuje
%   kilka megabajtow, wobec czego przekazywanie ich dla wszystkich
%   wariantow prowadziloby do wyczerpania pamieci.
%
%   Przyklady:
%     T = main('quick');
%     T = main('main', 'line_category', 'conventional');
%     T = main('main', 'dl', 125, 'use_parallel', false);
%     T = main('quick', 't_horizon', 900);
%     T = main({'main', 'cpower'});
%     T = main({'main', 'single'});              % z rysunkami jednego pociagu
%     T = main('main', 'load_model', 'current'); % bez ograniczenia pradu
%     T = main('main', 'ks_outage_mode', 'full');
%     T = main('etr470', 'use_grade', false);    % ETR470 po odcinku poziomym
%
%   Przebieg z opcjami innymi niz domyslne zapisuje wyniki pod tymi samymi
%   nazwami plikow co przebieg domyslny tej samej grupy. Przed takim
%   przebiegiem nalezy skopiowac katalog out, jesli wyniki domyslne maja
%   zostac zachowane.
%
%   Zobacz tez: VARIANT_MATRIX, RUNVARIANT, COLLECTRESULTS, RUNVERIFICATION,
%   SIZINGBOUNDARY

if nargin < 1 || isempty(which)
    which = 'all';
end
which     = cellstr(which);
which_txt = strjoin(which, ', ');

close all;
t_start = tic;
root = setupPaths();

O = sim_options(varargin{:});
O.out_dir = fullfile(root, 'out');

fprintf('\n');
fprintf('================================================\n');
fprintf(' SYMULACJA ODCINKA LINII CMK 3 kV DC (studium przypadku)\n');
fprintf(' Grupa wariantow: %s\n', which_txt);
fprintf('================================================\n');

% ---------------------------------------------------------------
% Kontrola parametrow wejsciowych
% ---------------------------------------------------------------
rep = checkParams(true, O);
if ~rep.ok
    error('main:invalidParams', ...
          ['Kontrola parametrow wykryla %d blad(ow). Obliczenia ' ...
           'przerwano.'], numel(rep.errors));
end

if ~isempty(rep.unverified)
    fprintf(['UWAGA: %d parametrow pozostaje niezweryfikowanych. ' ...
             'Wyniki maja\ncharakter wstepny do czasu potwierdzenia ' ...
             'tych wartosci w zrodle.\n\n'], numel(rep.unverified));
end

% ---------------------------------------------------------------
% Macierz wariantow
% ---------------------------------------------------------------
if any(strcmpi(which, 'quick'))
    W = quickSubset(O);
else
    W = variant_matrix(which);
end

nW = numel(W);
if nW == 0
    error('main:noVariants', 'Macierz wariantow jest pusta.');
end

fprintf('Wariantow do wykonania: %d\n', nW);

% ---------------------------------------------------------------
% Lista wariantow z zapisem pelnych przebiegow
% ---------------------------------------------------------------
trace_ids = selectTraceVariants(W, O);
fprintf('Wariantow z zapisem przebiegow: %d\n', numel(trace_ids));

trace_dir = fullfile(O.out_dir, 'traces');
if ~exist(trace_dir, 'dir')
    mkdir(trace_dir);
end

% ---------------------------------------------------------------
% Pula procesow roboczych
% ---------------------------------------------------------------
n_workers = setupPool(O);
if n_workers > 0
    fprintf('Procesow roboczych: %d\n', n_workers);
else
    fprintf('Obliczenia sekwencyjne.\n');
end
fprintf('\n');

% ---------------------------------------------------------------
% Petla po wariantach
% ---------------------------------------------------------------
res_cell = cell(nW, 1);
err_cell = cell(nW, 1);

t_loop = tic;

if n_workers > 0
    parfor k = 1:nW
        % Ograniczenie watkow BLAS w procesie roboczym. Bez tego
        % wielowatkowe operacje macierzowe konkuruja z parfor o te same
        % rdzenie fizyczne, co obniza wydajnosc.
        maxNumCompThreads(1);

        [res_cell{k}, err_cell{k}] = runOne(W(k), O, trace_ids, trace_dir);
    end
else
    for k = 1:nW
        [res_cell{k}, err_cell{k}] = runOne(W(k), O, trace_ids, trace_dir);
        if mod(k, 10) == 0 || k == nW
            fprintf('  wykonano %d z %d\n', k, nW);
        end
    end
end

t_elapsed = toc(t_loop);

% ---------------------------------------------------------------
% Zebranie wynikow
% ---------------------------------------------------------------
ok = ~cellfun(@isempty, res_cell);
n_err = sum(~ok);

if n_err > 0
    fprintf('\nWariantow zakonczonych bledem: %d\n', n_err);
    idx_err = find(~ok);
    for j = 1:min(n_err, 5)
        k = idx_err(j);
        fprintf('  wariant %d (%s, %s, %s): %s\n', W(k).id, W(k).state, ...
                W(k).config, W(k).scenario, err_cell{k});
    end
    if n_err > 5
        fprintf('  ... oraz %d dalszych\n', n_err - 5);
    end
end

if ~any(ok)
    error('main:allFailed', ...
          'Wszystkie warianty zakonczyly sie bledem. Sprawdz komunikaty.');
end

R = [res_cell{ok}];

fprintf('\nCzas obliczen: %.1f s (%.2f s na wariant)\n', ...
        t_elapsed, t_elapsed / max(sum(ok), 1));

% ---------------------------------------------------------------
% Przetwarzanie koncowe
% ---------------------------------------------------------------
fprintf('\nPrzetwarzanie koncowe...\n');

[T, R] = collectResults(R, norm_limits(O.line_category));

bal = energyBalance(R, O.tol_balance, true);
if ~bal.ok
    warning('main:balanceFailed', ...
        ['Bilans energii nie domyka sie dla %d wariantow. Wynikow ' ...
         'tych\nwariantow nie nalezy wykorzystywac.'], bal.n_fail);
end

% Diagnostyka solwera
n_unconv = sum(T.n_unconverged > 0);
if n_unconv > 0
    warning('main:solverConvergence', ...
        ['W %d wariantach wystapily kroki bez zbieznosci solwera. ' ...
         'Sprawdz\nkolumne n_unconverged w tabeli wynikow.'], n_unconv);
end

% ---------------------------------------------------------------
% Zestawienia i rysunki
% ---------------------------------------------------------------
if any(T.group == "main") || any(T.group == "sizing") || ...
   any(T.group == "single")
    exportTables(T, R, O);
end

if any(T.group == "cpower") && ~any(T.group == "main")
    fprintf(['\nZestawienie porownawcze modeli odbiornika wymaga wynikow ' ...
             'grupy ''main''\nw tym samym przebiegu: uruchom ' ...
             'main({''main'', ''cpower''}) albo main(''all'').\n']);
end

% Tabele danych wejsciowych nie zaleza od wyniku obliczen, sa jednak
% zapisywane w tym samym przebiegu, aby zestaw plikow w katalogu out
% pozostawal spojny z uzyta konfiguracja.
try
    exportInputTables(O.out_dir, O);
catch ME
    warning('main:inputTablesFailed', ...
            'Nie utworzono tabel danych wejsciowych: %s', ME.message);
end

traces = loadTraces(trace_dir, trace_ids);
try
    makeFigures(T, R, traces, O);
catch ME
    warning('main:figuresFailed', ...
            'Nie utworzono rysunkow: %s', ME.message);
end

% ---------------------------------------------------------------
% Weryfikacja modelu
% ---------------------------------------------------------------
if nargout > 2 || any(T.group == "discret")
    V = runVerification(T, O, O.out_dir);
else
    V = [];
    fprintf(['\nWeryfikacji nie przeprowadzono. Aby ja wykonac, ' ...
             'uruchom\nrunVerification(T) albo main z trzema ' ...
             'wielkosciami wyjsciowymi.\n']);
end

% ---------------------------------------------------------------
% Zapis wynikow
% ---------------------------------------------------------------
if isequal(lower(which), {'all'})
    tag = '';
else
    tag = ['_' strjoin(lower(which), '_')];
end

fres = fullfile(O.out_dir, ['wyniki' tag '.mat']);
save(fres, 'T', 'R', 'O', '-v7.3');

fcsv = fullfile(O.out_dir, ['wyniki' tag '.csv']);
writetable(T, fcsv);

fprintf('\n================================================\n');
fprintf(' ZAKONCZONO\n');
fprintf('================================================\n');
fprintf('Wariantow wykonanych:   %d z %d\n', sum(ok), nW);
fprintf('Zgodnych z kryteriami:  %d\n', sum(T.pass));
fprintf('Niezgodnych:            %d\n', sum(~T.pass));
fprintf('Czas calkowity:         %.1f s\n', toc(t_start));
fprintf('Wyniki:                 %s\n', fres);
fprintf('Zestawienie CSV:        %s\n', fcsv);
fprintf('================================================\n\n');

end

% ===============================================================
function [res, err] = runOne(V, O, trace_ids, trace_dir)
%RUNONE Wykonanie pojedynczego wariantu z obsluga bledow.
%
%   Bledy pojedynczego wariantu nie moga przerywac calej petli,
%   poniewaz przy kilkuset wariantach oznaczaloby to utrate wynikow
%   juz obliczonych.

res = [];
err = '';

Ok = O;
Ok.save_traces = ismember(V.id, trace_ids);

try
    if Ok.save_traces
        [res, tr] = runVariant(V, Ok);
        tr.label = sprintf('%s, konfiguracja %s, %s', ...
                           V.state, V.config, V.scenario);
        tr.group = V.group;
        tr.id    = V.id;
        fname = fullfile(trace_dir, sprintf('trace_%04d.mat', V.id));
        parsave(fname, tr);
    else
        res = runVariant(V, Ok);
    end
catch ME
    err = ME.message;
    res = [];
end

end

% ===============================================================
function parsave(fname, tr) %#ok<INUSD>
%PARSAVE Zapis w procesie roboczym.
%
%   Polecenie save nie moze byc wywolane bezposrednio w petli parfor,
%   poniewaz odwoluje sie do przestrzeni nazw wywolujacej.
save(fname, 'tr', '-v7.3');
end

% ===============================================================
function n = setupPool(O)
%SETUPPOOL Przygotowanie puli procesow roboczych.

n = 0;

if ~O.use_parallel
    return
end

if isempty(ver('parallel'))
    fprintf(['Brak Parallel Computing Toolbox. Obliczenia zostana ' ...
             'wykonane sekwencyjnie.\n']);
    return
end

try
    p = gcp('nocreate');

    if isempty(p)
        if O.n_workers > 0
            p = parpool('local', O.n_workers);
        else
            % Domyslnie liczba rdzeni fizycznych. Watki logiczne
            % nie zwiekszaja wydajnosci przy obliczeniach ograniczonych
            % przepustowoscia pamieci.
            p = parpool('local');
        end
    end

    n = p.NumWorkers;

catch ME
    warning('main:poolFailed', ...
            'Nie utworzono puli procesow (%s). Obliczenia sekwencyjne.', ...
            ME.message);
    n = 0;
end

end

% ===============================================================
function ids = selectTraceVariants(W, O)
%SELECTTRACEVARIANTS Wybor wariantow z zapisem pelnych przebiegow.
%
%   Przebiegi zapisywane sa dla wszystkich stanow i konfiguracji macierzy
%   glownej przy przypadku ruchu odniesienia O.ref_traffic, ktore
%   stanowia podstawe rysunkow przebiegow czasowych (prady podstacji,
%   stan naladowania zasobnika).

ids = [];
for k = 1:numel(W)
    if strcmp(W(k).group, 'main') && strcmp(W(k).scenario, O.ref_traffic)
        ids(end+1) = W(k).id;  %#ok<AGROW>
    end
end

end

% ===============================================================
function traces = loadTraces(trace_dir, ids)
%LOADTRACES Wczytanie zapisanych przebiegow.

traces = [];
for k = 1:numel(ids)
    fname = fullfile(trace_dir, sprintf('trace_%04d.mat', ids(k)));
    if ~exist(fname, 'file')
        continue
    end
    S = load(fname, 'tr');
    if isempty(traces)
        traces = S.tr;
    else
        traces(end+1) = S.tr;  %#ok<AGROW>
    end
end

end

% ===============================================================
function W = quickSubset(O)
%QUICKSUBSET Podzbior kontrolny do uruchomienia probnego.
%
%   Obejmuje wszystkie stany i konfiguracje macierzy glownej przy
%   przypadku ruchu odniesienia, co pozwala sprawdzic caly lancuch
%   obliczeniowy wraz z tabelami i rysunkami bez wykonywania pelnej
%   macierzy.

Wall = variant_matrix('main');
W = Wall(strcmp({Wall.scenario}, O.ref_traffic));

if isempty(W)
    error('main:quickEmpty', ...
          'Brak wariantow dla przypadku ruchu odniesienia %s.', O.ref_traffic);
end

end
