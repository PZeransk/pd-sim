function D = discretisationStudy(O, verbose)
%DISCRETISATIONSTUDY Badanie wplywu kroku dyskretyzacji na wyniki.
%
%   D = DISCRETISATIONSTUDY(O, verbose) przeprowadza probe sprawdzajaca
%   opisana w sek:weryfikacja_dyskretyzacji, polegajaca na wykonaniu
%   obliczen dla malejacych wartosci kroku przestrzennego oraz kroku
%   czasowego przy niezmienionych pozostalych parametrach.
%
%   W odroznieniu od proby B w ANALYTICALCASE, ktora bada obwod
%   odniesienia o znanym rozwiazaniu, niniejsza proba wykonywana jest
%   na pelnym modelu z ruchomymi pojazdami i zasobnikiem. Pozwala to
%   uchwycic skladniki bledu nieobecne w obwodzie odniesienia,
%   w szczegolnosci wplyw kroku czasowego na calkowanie rownania ruchu
%   oraz na stan naladowania zasobnika.
%
%   Jako wielkosci kontrolne przyjeto minimalne napiecie na pantografie
%   oraz laczne straty energii w obwodzie zasilania. Wielkosci te
%   reprezentuja dwa odmienne typy zaleznosci: pierwsza jest wartoscia
%   ekstremalna, wrazliwa na polozenie pojedynczego punktu, druga zas
%   wielkoscia calkowa, uśredniajaca bledy lokalne.
%
%   Poniewaz rozwiazanie dokladne nie jest znane, blad odnoszony jest do
%   wyniku uzyskanego przy najdrobniejszej siatce, traktowanego jako
%   rozwiazanie odniesienia. Wynik taki nalezy interpretowac jako miare
%   zbieznosci, nie zas dokladnosci bezwzglednej.
%
%   Pola struktury wynikowej:
%     dl, dt            - badane wartosci krokow
%     U_min, E_loss     - wielkosci kontrolne
%     err_U, err_E      - bledy wzgledem rozwiazania odniesienia
%     order_U, order_E  - rzedy zbieznosci
%     dl_rec, dt_rec    - zalecane wartosci krokow
%
%   Zobacz tez: ANALYTICALCASE, RUNVERIFICATION

if nargin < 1 || isempty(O)
    O = sim_options();
end
if nargin < 2
    verbose = true;
end

TOL_CONV = 0.01;   % zalozony dopuszczalny blad wzgledny doboru kroku

% Wariant odniesienia dla badania: przypadek b (wylaczenie PT
% Szreniawa) przy najwiekszym pradzie i najkrotszym nastepstwie, poniewaz
% w nim spadki napiecia, a wiec i blad dyskretyzacji, sa najwieksze.
W = variant_matrix('discret');
Vref = W(1);
Vref.id = 0;
Vref.dl = [];
Vref.dt = [];

% Horyzont skrocony do dwoch okresow ruchu: wielkosci kontrolne sa
% okresowe, a pelny horyzont nie wnosi informacji o zbieznosci.
O.t_horizon = 2 * Vref.traffic.headway_s;
V_MAX = 200 / 3.6;

% ===============================================================
% Przemiatanie kroku przestrzennego
% ===============================================================
dl_grid = [2000, 1000, 500, 250, 125, 62.5];
n = numel(dl_grid);

D.dl     = dl_grid;
D.U_min  = nan(1, n);
D.E_loss = nan(1, n);
D.t_run  = nan(1, n);

Odl = O;
Odl.dt = 1.0;

for k = 1:n
    V = Vref;
    V.id = k;
    V.dl = dl_grid(k);

    % Warunek dyskretyzacji (wz:warunek_dyskretyzacji)
    if dl_grid(k) < V_MAX * Odl.dt
        Odl.dt = dl_grid(k) / V_MAX;
    end

    t0 = tic;
    res = runVariant(V, Odl);
    D.t_run(k) = toc(t0);

    D.U_min(k)  = res.U_min;
    D.E_loss(k) = res.E_loss;
end

% Blad wzgledem najdrobniejszej siatki
D.err_U = abs(D.U_min - D.U_min(end)) / abs(D.U_min(end));
D.err_E = abs(D.E_loss - D.E_loss(end)) / abs(D.E_loss(end));

D.order_U = convOrder(D.dl, D.err_U);
D.order_E = convOrder(D.dl, D.err_E);

% Zalecany krok: najwiekszy spelniajacy zalozona tolerancje
k_ok = find(D.err_U(1:end-1) < TOL_CONV, 1);
if isempty(k_ok)
    D.dl_rec = D.dl(end);
else
    D.dl_rec = D.dl(k_ok);
end

% ===============================================================
% Przemiatanie kroku czasowego
% ===============================================================
dt_grid = [4, 2, 1, 0.5, 0.25];
m = numel(dt_grid);

D.dt      = dt_grid;
D.U_min_t = nan(1, m);
D.E_loss_t = nan(1, m);

Odt = O;
Odt.dl = 250;

for k = 1:m
    V = Vref;
    V.id = 100 + k;
    V.dt = dt_grid(k);
    V.dl = max(250, 60 * dt_grid(k));

    res = runVariant(V, Odt);
    D.U_min_t(k)  = res.U_min;
    D.E_loss_t(k) = res.E_loss;
end

D.err_U_t = abs(D.U_min_t - D.U_min_t(end)) / abs(D.U_min_t(end));
D.err_E_t = abs(D.E_loss_t - D.E_loss_t(end)) / abs(D.E_loss_t(end));

k_ok = find(D.err_U_t(1:end-1) < TOL_CONV, 1);
if isempty(k_ok)
    D.dt_rec = D.dt(end);
else
    D.dt_rec = D.dt(k_ok);
end

D.tol = TOL_CONV;

if verbose
    fprintf('\n=== discretisationStudy ===\n');
    fprintf('Wariant badawczy: %s, konfiguracja %s, ruch %s\n\n', ...
            Vref.state, Vref.config, Vref.scenario);

    fprintf('--- Krok przestrzenny (dt = 1 s) ---\n');
    fprintf('%10s %11s %13s %11s %11s %9s\n', ...
            'dl, m', 'U_min, V', 'E_str, kWh', 'blad U', 'blad E', 'czas, s');
    for k = 1:n
        fprintf('%10.1f %11.1f %13.2f %11.2e %11.2e %9.2f\n', ...
                D.dl(k), D.U_min(k), D.E_loss(k)/3.6e6, ...
                D.err_U(k), D.err_E(k), D.t_run(k));
    end
    fprintf('Rzad zbieznosci: U_min %.2f, straty %.2f\n', ...
            D.order_U, D.order_E);
    fprintf('Zalecany krok przestrzenny: %.1f m\n\n', D.dl_rec);

    fprintf('--- Krok czasowy ---\n');
    fprintf('%10s %11s %13s %11s %11s\n', ...
            'dt, s', 'U_min, V', 'E_str, kWh', 'blad U', 'blad E');
    for k = 1:m
        fprintf('%10.2f %11.1f %13.2f %11.2e %11.2e\n', ...
                D.dt(k), D.U_min_t(k), D.E_loss_t(k)/3.6e6, ...
                D.err_U_t(k), D.err_E_t(k));
    end
    fprintf('Zalecany krok czasowy: %.2f s\n\n', D.dt_rec);

    fprintf(['Bledy odnoszone sa do wyniku uzyskanego przy ' ...
             'najdrobniejszej siatce,\nnie zas do rozwiazania ' ...
             'dokladnego, ktore nie jest znane. Stanowia\nzatem miare ' ...
             'zbieznosci, a nie dokladnosci bezwzglednej.\n\n']);
end

end

% ===============================================================
function p = convOrder(h, err)
%CONVORDER Rzad zbieznosci wyznaczony metoda najmniejszych kwadratow.
%
%   Pomijany jest ostatni punkt, wzgledem ktorego odnoszone sa bledy,
%   oraz punkty o bledzie zerowym.

h = h(1:end-1);
e = err(1:end-1);

ok = e > 0 & isfinite(e);
if sum(ok) < 2
    p = NaN;
    return
end

c = polyfit(log(h(ok)), log(e(ok)), 1);
p = c(1);
end
