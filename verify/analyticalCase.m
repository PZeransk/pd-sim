function V = analyticalCase(O, verbose)
%ANALYTICALCASE Porownanie modelu z rozwiazaniem analitycznym.
%
%   V = ANALYTICALCASE(O, verbose) przeprowadza probe sprawdzajaca
%   opisana w sek:weryfikacja_analityczna, polegajaca na porownaniu
%   wyniku modelu z rozwiazaniem zamknietym \eqref{wz:rozplyw_analityczny}
%   oraz \eqref{wz:spadek_analityczny} dla pojedynczego odbiornika
%   zasilanego dwustronnie.
%
%   Obliczenia wykonywane sa na wydzielonym obwodzie odniesienia,
%   a nie na pelnej topologii odcinka. Powodem jest zakres
%   waznosci wzoru zamknietego: opisuje on pojedynczy przewod pomiedzy
%   dwoma zrodlami, natomiast w ukladzie dwutorowym kabina sekcyjna
%   laczy oba tory w punkcie posrednim, tworzac rownolegla droge pradu.
%   Przy odbiorniku umieszczonym w poblizu kabiny zastepcza rezystancja
%   obwodu maleje niemal dwukrotnie i wzor zamkniety przestaje
%   obowiazywac. Obwod odniesienia buduje sie z tych samych funkcji
%   co topologie wlasciwa, wobec czego proba obejmuje budowe macierzy
%   konduktancji, rozwiazanie ukladu oraz rozdzial pradu pomiedzy wezly.
%   Obwod odniesienia zawiera - tak jak model wlasciwy - jawny lancuch
%   wezlow szyn obwodu powrotnego; zrodla i odbiornik przylaczone sa
%   pomiedzy siec jezdna a szyny. Przy jednym torze spadek napiecia na
%   odbiorniku wynosi I*(R'_sj + R'_s)*a*b/l, tj. obejmuje oba lancuchy.
%
%   Rozdzielono dwie proby o odmiennym przeznaczeniu:
%
%   PROBA A weryfikuje poprawnosc implementacji. Odbiornik umieszczany
%   jest dokladnie w wezle siatki, a polaczenia zrodel przyjeto jako
%   bezrezystancyjne, wobec czego model powinien odtworzyc rozwiazanie
%   analityczne z dokladnoscia arytmetyki zmiennoprzecinkowej. Wynik
%   niezgodny swiadczy o bledzie w kodzie.
%
%   PROBA B kwantyfikuje blad modelu. Odbiornik umieszczany jest pomiedzy
%   wezlami, wobec czego ujawnia sie blad wynikajacy z rozdzialu pradu
%   pomiedzy dwa sasiednie wezly. Blad ten nie jest bledem implementacji,
%   lecz nastepstwem przyjetego sposobu odwzorowania odbiornika
%   ruchomego (sek:dobor_krokow). Proba wyznacza jego rzad zbieznosci
%   wzgledem kroku dyskretyzacji.
%
%   Zobacz tez: DISCRETISATIONSTUDY, RUNVERIFICATION

if nargin < 1 || isempty(O)
    O = sim_options();
end
if nargin < 2
    verbose = true;
end

TOL_A = 1e-4;      % tolerancja proby weryfikujacej implementacje

I_LOAD  = 1000;    % A
SPACING = 16.9;    % km, PT Szreniawa - PT Oleszno
U0      = 3475;    % V

L    = norm_limits();
C    = catenary_types('2C120-2C');
Nref = net_params();
R_cat  = C.R_km;
R_rail = Nref.R_rail;
R_km   = R_cat + R_rail;

veh = rolling_stock('ICONST');

V.I_load  = I_LOAD;
V.spacing = SPACING;
V.R_km    = R_km;

% ===============================================================
% PROBA A: odbiornik w wezle, polaczenia bezrezystancyjne
% ===============================================================
dl_list = [1000, 500, 250, 125];
A_dl = []; A_req = []; A_x = []; A_ana = []; A_num = []; A_err = [];

for dl = dl_list
    [net, fac] = benchCircuit(SPACING, dl, R_cat, R_rail, U0, O);
    n_seg = net.n_x - 1;

    for kk = [round(n_seg/4), round(n_seg/2), round(3*n_seg/4)]
        x_load = kk * net.dl;

        u_pant = solveBench(net, fac, x_load, I_LOAD, veh, L, O, U0);

        a = x_load / 1000;
        b = SPACING - a;
        dU_ana = I_LOAD * R_km * a * b / SPACING;
        dU_num = U0 - u_pant;

        A_dl(end+1)  = net.dl;              %#ok<AGROW>
        A_req(end+1) = dl;                  %#ok<AGROW>
        A_x(end+1)   = a;                   %#ok<AGROW>
        A_ana(end+1) = dU_ana;              %#ok<AGROW>
        A_num(end+1) = dU_num;              %#ok<AGROW>
        A_err(end+1) = abs(dU_num - dU_ana) / dU_ana;   %#ok<AGROW>
    end
end

V.A.dl      = A_dl;
V.A.dl_req  = A_req;
V.A.x_km    = A_x;
V.A.dU_ana  = A_ana;
V.A.dU_num  = A_num;
V.A.err_rel = A_err;
V.A.err_max = max(A_err);
V.A.tol     = TOL_A;
V.A.ok      = V.A.err_max < TOL_A;

% ===============================================================
% PROBA B: odbiornik pomiedzy wezlami
% ===============================================================
dl_list_b = [2000, 1000, 500, 250, 125, 62.5];
B_dl = zeros(1, numel(dl_list_b));
B_err = zeros(1, numel(dl_list_b));

B_ana = zeros(1, numel(dl_list_b));

% Odbiornik umieszczany jest w tym samym polozeniu wzglednym wewnatrz
% odcinka siatki (1/3 dlugosci odcinka srodkowego). Blad rozdzialu pradu
% jest proporcjonalny do w*(1-w)*dl, wiec przy stalym w rzad zbieznosci
% wyznaczany jest jednoznacznie; przy stalym polozeniu bezwzglednym w
% zmienialoby sie z krokiem siatki i zaburzalo wynik.
for k = 1:numel(dl_list_b)
    [net, fac] = benchCircuit(SPACING, dl_list_b(k), R_cat, R_rail, U0, O);
    n_seg  = net.n_x - 1;
    x_load = (floor(n_seg / 2) + 1/3) * net.dl;
    a = x_load / 1000;
    b = SPACING - a;
    B_ana(k) = I_LOAD * R_km * a * b / SPACING;

    u_pant = solveBench(net, fac, x_load, I_LOAD, veh, L, O, U0);
    B_dl(k)  = net.dl;
    B_err(k) = abs((U0 - u_pant) - B_ana(k)) / B_ana(k);
end

% Rzad zbieznosci wzgledem kroku dyskretyzacji
order = nan(1, numel(B_err));
for k = 2:numel(B_err)
    order(k) = log(B_err(k-1) / B_err(k)) / log(B_dl(k-1) / B_dl(k));
end

V.B.dl      = B_dl;
V.B.dU_ana  = B_ana;
V.B.err_rel = B_err;
V.B.order   = order;
V.B.order_mean = mean(order(~isnan(order)));

% ===============================================================
% PROBA C: rozplyw pradow i warunki brzegowe
% ===============================================================
[net, fac] = benchCircuit(SPACING, 250, R_cat, R_rail, U0, O);
n_seg = net.n_x - 1;
kk = round(n_seg / 2);
x_load = kk * net.dl;

[u_pant, out] = solveBench(net, fac, x_load, I_LOAD, veh, L, O, U0);

V.C.I_A_ana = I_LOAD * (SPACING - x_load/1000) / SPACING;
V.C.I_A_num = out.i_sub(1);
V.C.err_I   = abs(V.C.I_A_num - V.C.I_A_ana) / V.C.I_A_ana;
V.C.sym_err = abs(out.i_sub(1) - out.i_sub(2)) / I_LOAD;

% Stan jalowy: bez odbiornika wszystkie wezly powinny miec potencjal U0
tr0 = struct('k_lo', {}, 'k_hi', {}, 'w_lo', {}, 'w_hi', {}, ...
             'r_lo', {}, 'r_hi', {}, 'P_mech', {}, 'veh', {}, 'I_const', {});
u_idle = solveTimestep(net, fac, tr0, [], initialU(net, U0), L, O);
u_cat  = u_idle(net.idx.track1) - u_idle(net.idx.rail(net.railmap));
V.C.idle_err = max(abs(u_cat - U0)) / U0;

V.C.ok = V.C.err_I < TOL_A && V.C.sym_err < TOL_A && V.C.idle_err < TOL_A;

% ===============================================================
V.ok = V.A.ok && V.C.ok;

if verbose
    printReport(V);
end

end

% ===============================================================
function [net, fac] = benchCircuit(spacing_km, dl_target, R_cat, R_rail, U0, O)
%BENCHCIRCUIT Obwod odniesienia: jeden tor, szyny, dwa zrodla idealne.
%
%   Struktura zwracana jest zgodna z formatem wymaganym przez
%   ASSEMBLEG, FACTORTOPOLOGY, SOLVETIMESTEP oraz NODESPLIT, dzieki
%   czemu proba obejmuje te same sciezki kodu co obliczenia wlasciwe.
%   Zrodla przylaczone sa bezposrednio pomiedzy skrajne wezly sieci
%   jezdnej i szyn, bez galezi o rezystancji zasilacza.

n_seg = max(1, round(spacing_km * 1000 / dl_target));
dl    = spacing_km * 1000 / n_seg;
n_x   = n_seg + 1;

net.dl      = dl;
net.n_x     = n_x;
net.n_r     = n_x;
net.L_total = spacing_km * 1000;
net.x       = (0:n_seg)' * dl;
net.x_rail  = net.x;
net.railmap = (1:n_x)';

net.idx.track1 = (1:n_x)';
net.idx.track2 = (1:n_x)';     % obwod jednotorowy
net.idx.rail   = n_x + (1:n_x)';
net.n_nodes    = 2 * n_x;
net.is_rail    = false(net.n_nodes, 1);
net.is_rail(net.idx.rail) = true;

g_c = 1 / (R_cat  * dl / 1000);
g_r = 1 / (R_rail * dl / 1000);
bi = [(1:n_seg)'; n_x + (1:n_seg)'];
bj = [(2:n_x)';   n_x + (2:n_x)'];
bg = [g_c * ones(n_seg, 1); g_r * ones(n_seg, 1)];
net.branch = [bi, bj, bg];
net.n_cat_branch = n_seg;
net.ground_node  = net.idx.rail(1);

RZ_IDEAL = 1e-9;
net.sub(1) = struct('name', 'A', 'node', 1, 'rail', net.idx.rail(1), ...
                    'U0', U0, 'Rz', RZ_IDEAL, 'I_rated', 1e6, ...
                    'present', true);
net.sub(2) = struct('name', 'B', 'node', n_x, 'rail', net.idx.rail(n_x), ...
                    'U0', U0, 'Rz', RZ_IDEAL, 'I_rated', 1e6, ...
                    'present', true);

net.state   = 'BENCH';
net.config  = 'A';

G0  = assembleG(net, O);
fac = factorTopology(net, G0);

end

% ===============================================================
function u = initialU(net, U0)
%INITIALU Przyblizenie poczatkowe: U0 w wezlach sieci, 0 w wezlach szyn.
u = zeros(net.n_nodes, 1);
u(~net.is_rail) = U0;
end

% ===============================================================
function [u_pant, out] = solveBench(net, fac, x_load, I_load, veh, L, O, U0)
%SOLVEBENCH Rozwiazanie obwodu odniesienia z odbiornikiem pradu stalego.

[kl, kh, wl, wh, rl, rh] = nodeSplit(net, x_load, 1);

tr(1).k_lo    = kl;
tr(1).k_hi    = kh;
tr(1).w_lo    = wl;
tr(1).w_hi    = wh;
tr(1).r_lo    = rl;
tr(1).r_hi    = rh;
tr(1).P_mech  = 0;
tr(1).veh     = veh;
tr(1).I_const = I_load;

u0 = initialU(net, U0);
[~, out, ~] = solveTimestep(net, fac, tr, [], u0, L, O);

u_pant = out.u_pant(1);

end

% ===============================================================
function printReport(V)
%PRINTREPORT Wydruk wynikow proby.

fprintf('\n=== analyticalCase ===\n');
fprintf('Obwod odniesienia: dwustronne zasilanie, odbiornik %d A,\n', ...
        V.I_load);
fprintf('odleglosc %.1f km, rezystancja jednostkowa petli %.4f Ohm/km\n', ...
        V.spacing, V.R_km);

fprintf('\n--- PROBA A: odbiornik w wezle (weryfikacja implementacji) ---\n');
fprintf('%8s %8s %11s %11s %11s\n', ...
        'dl, m', 'x, km', 'dU ana, V', 'dU num, V', 'blad wzgl.');
for k = 1:numel(V.A.dl)
    fprintf('%8.1f %8.3f %11.4f %11.4f %11.2e\n', ...
            V.A.dl(k), V.A.x_km(k), V.A.dU_ana(k), V.A.dU_num(k), ...
            V.A.err_rel(k));
end
fprintf('Najwiekszy blad: %.2e (tolerancja %.0e) -- %s\n', ...
        V.A.err_max, V.A.tol, verdict(V.A.ok));

fprintf('\n--- PROBA B: odbiornik pomiedzy wezlami (blad modelu) ---\n');
fprintf('%10s %14s %12s %16s\n', 'dl, m', 'dU ana, V', 'blad wzgl.', ...
        'rzad zbieznosci');
for k = 1:numel(V.B.dl)
    if isnan(V.B.order(k))
        ord = '---';
    else
        ord = sprintf('%.2f', V.B.order(k));
    end
    fprintf('%10.1f %14.4f %12.2e %16s\n', V.B.dl(k), V.B.dU_ana(k), ...
            V.B.err_rel(k), ord);
end
fprintf('Sredni rzad zbieznosci: %.2f\n', V.B.order_mean);
fprintf(['Blad ten wynika z rozdzialu pradu odbiornika pomiedzy dwa\n' ...
         'sasiednie wezly i stanowi nastepstwo przyjetego sposobu\n' ...
         'odwzorowania odbiornika ruchomego, nie zas bledu ' ...
         'implementacji.\n']);

fprintf('\n--- PROBA C: rozplyw pradow i warunki brzegowe ---\n');
fprintf('Prad podstacji A: analitycznie %.2f A, numerycznie %.2f A\n', ...
        V.C.I_A_ana, V.C.I_A_num);
fprintf('Blad rozplywu:      %.2e\n', V.C.err_I);
fprintf('Blad symetrii:      %.2e\n', V.C.sym_err);
fprintf('Blad stanu jalowego:%.2e\n', V.C.idle_err);
fprintf('Wynik: %s\n', verdict(V.C.ok));

fprintf('\nWynik zbiorczy proby analitycznej: %s\n\n', verdict(V.ok));

end

% ===============================================================
function s = verdict(ok)
if ok
    s = 'ZGODNY';
else
    s = 'NIEZGODNY';
end
end
