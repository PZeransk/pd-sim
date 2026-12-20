function [res, tr_log] = runVariant(V, O)
%RUNVARIANT Wykonanie obliczen dla pojedynczego wariantu.
%
%   [res, tr_log] = RUNVARIANT(V, O) przeprowadza symulacje dla wariantu
%   opisanego rekordem V (VARIANT_MATRIX) przy opcjach O (SIM_OPTIONS)
%   i zwraca strukture wynikow res oraz opcjonalnie pelne przebiegi.
%
%   Pociagi poruszaja sie rownomiernie ze stala predkoscia (brief,
%   rozdz. 1), wobec czego ich polozenia wyznaczane sa wprost z czasu,
%   bez calkowania rownania ruchu. W kazdym kroku czasowym:
%     1. wyznaczane sa polozenia i pobor pradu (mocy) pociagow obecnych
%        na odcinku,
%     2. rozwiazywany jest rozplyw pradow (SOLVETIMESTEP),
%     3. aktualizowany jest stan naladowania zasobnika (UPDATESOC)
%        i rejestry wielkosci ocenianych.
%
%   Wielkosci oceniane (sek:wielkosci_oceniane):
%     - napiecie na pantografach: minimum, maksimum, czasy przekroczen
%       (PN-EN 50163),
%     - napiecie uzyteczne srednie dla kazdego pociagu i kazdej strefy
%       zasilania (PN-EN 50388-1),
%     - prady podstacji: maksimum, wartosc skuteczna, najdluzsze
%       nieprzerwane przekroczenie kazdego poziomu klasy przeciazalnosci
%       (IEC 60146-1-1, klasa III / EN 50329),
%     - prady sieci jezdnej: wartosc skuteczna kazdej galezi,
%     - bilans energii i - przy zasobniku - przebieg energii ogniw,
%       z ktorego wyznaczana jest energia wymagana dla zadanych czasow
%       trwania awarii oraz bilans okresowy (zdolnosc ukladu do
%       dostarczenia wymaganej energii, brief rozdz. 1).
%
%   Pelne przebiegi zwracane sa przy O.save_traces = true.
%
%   Model odbiornika okresla pole V.load_model (grupa 'cpower'), a gdy
%   jest puste, opcja O.load_model ('current_lim' - prad zadany
%   z ograniczeniem wg PN-EN 50388-1, 'current' - prad staly bez
%   ograniczenia, 'power' - moc stala z ograniczeniem).
%
%   Przy modelach z ograniczeniem rejestrowana jest energia
%   niedostarczona pociagom (moc, ktora pobralyby bez ograniczenia,
%   pomniejszona o moc pobrana) oraz czas pracy z ograniczeniem.
%
%   Zobacz tez: BUILDTOPOLOGY, SOLVETIMESTEP, TIMETABLE_DEFS, NORMCHECK

tr_log = struct();

% ---------------------------------------------------------------
% Przygotowanie danych wariantu
% ---------------------------------------------------------------
dt = O.dt;
if isfield(V, 'dt') && ~isempty(V.dt)
    dt = V.dt;
end

N = net_params(O.net);
C = catenary_types('2C120-2C');
L = norm_limits(O.line_category);

net = buildTopology(V, N, C, O);
G0  = assembleG(net, O);
fac = factorTopology(net, G0);

% --- Zasobnik energii ---
S = storage_params(V.storage_preset, V.storage_control);
if isfield(V, 'storage_override') && ~isempty(fieldnames(V.storage_override))
    S = applyOverride(S, V.storage_override);
end

if isempty(net.storage_node)
    st = [];
else
    st.node = net.storage_node;
    st.rail = net.storage_rail;
    st.soc  = S.soc_init;
    st.S    = S;
end

% --- Ruch pociagow ---
T = timetable_defs(V.traffic, N, O.t_horizon, net.x_crit);

n_tr    = numel(T.trains);
t_in    = [T.trains.t_entry]';
dirn    = [T.trains.dir]';
trk     = [T.trains.track]';
v_tr    = [T.trains.v]';
I_tr    = [T.trains.I]';
L_sec   = net.L_total;

% Pociagi przejezdzajace caly odcinek w horyzoncie obliczen; dla nich
% wyznaczane jest napiecie uzyteczne srednie pociagu.
full_transit = t_in >= 0 & (t_in + L_sec ./ v_tr) <= O.t_horizon;

% Chwile wjazdu do strefy zasilania i wyjazdu z niej (pociag x strefa).
% Napiecie uzyteczne srednie pociagu wyznaczane jest wg PN-EN 50388-1
% w poszczegolnych strefach PT-PT (O.useful_train = 'zone', uwaga
% promotora 12.2026) albo dla calego przejazdu ('route').
n_zone_tr = size(net.zones, 1);
t_zin  = zeros(n_tr, n_zone_tr);
t_zout = zeros(n_tr, n_zone_tr);
for z = 1:n_zone_tr
    za = net.zones(z, 1);  zb = net.zones(z, 2);
    up_dir = dirn > 0;
    t_zin(up_dir, z)   = t_in(up_dir)  + za ./ v_tr(up_dir);
    t_zout(up_dir, z)  = t_in(up_dir)  + zb ./ v_tr(up_dir);
    t_zin(~up_dir, z)  = t_in(~up_dir) + (L_sec - zb) ./ v_tr(~up_dir);
    t_zout(~up_dir, z) = t_in(~up_dir) + (L_sec - za) ./ v_tr(~up_dir);
end
full_zone = t_zin >= 0 & t_zout <= O.t_horizon;   % pelny przejazd strefy

% --- Model odbiornika ---
% Model zapisany w rekordzie wariantu ma pierwszenstwo przed opcja
% globalna. O jest kopia lokalna, wiec zmiana nie dotyczy innych
% wariantow.
if isfield(V, 'load_model') && ~isempty(V.load_model)
    O.load_model = V.load_model;
end
[veh, P_mech_tr, I_const_tr] = loadModel(V.traffic, O, L, n_tr, v_tr, I_tr);
% Ograniczenie pradu odbiornika pradu zadanego (TRAINCURRENTS)
L.i_limit = strcmpi(V.traffic.type, 'ICONST') && ...
            strcmpi(O.load_model, 'current_lim');

% --- Profil podluzny (wylacznie pociag ETR470) ---
% Przy O.use_grade = true moc pociagu ETR470 wyznaczana jest w kazdym
% kroku z pochylenia w miejscu pociagu i w kierunku jego jazdy
% (TRACK_PROFILE, TRACKGRADE). Polozenie w modelu przeliczane jest na
% kilometraz linii odcinkami pomiedzy obiektami, wiec wysokosci
% przypisane sa obiektom niezaleznie od opcji geometry_source.
use_grade = strcmpi(V.traffic.type, 'ETR470') && ...
            isfield(O, 'use_grade') && O.use_grade;
if use_grade
    prof = track_profile();
    use_grade = ~prof.flat;
    x_obj  = [N.obj.x];
    km_obj = [N.obj.km];
end
n_infeasible = 0;    % kroki, w ktorych ETR470 nie utrzymalby predkosci

% ---------------------------------------------------------------
% Rejestry
% ---------------------------------------------------------------
n_steps = round(O.t_horizon / dt);
n_sub   = numel(net.sub);
n_zone  = size(net.zones, 1);
nc      = net.n_cat_branch;

E.sub      = zeros(1, n_sub);
E.traction = 0;
E.regen    = 0;
E.loss     = 0;
E.st_dis   = 0;
E.st_chg   = 0;
E.rheo     = 0;
E.deficit  = 0;     % energia niedostarczona pociagom wskutek ograniczenia

t_limited   = 0;    % laczny czas pracy pociagow z ograniczeniem, s
p_ratio_min = 1;    % najmniejszy stosunek mocy pobranej do zadanej

u_pant_min   = inf;
u_pant_max   = -inf;
t_below_min1 = 0;
t_above_max1 = 0;
n_train_steps = 0;
i_train_sum   = 0;

u_train_sum = zeros(n_tr, 1);
u_train_cnt = zeros(n_tr, 1);
u_tz_sum    = zeros(n_tr, n_zone_tr);   % pociag x strefa
u_tz_cnt    = zeros(n_tr, n_zone_tr);
u_zone_sum  = zeros(n_zone, 1);
u_zone_cnt  = zeros(n_zone, 1);

i_sub_max  = zeros(1, n_sub);
i_sub_sq   = zeros(1, n_sub);

% Okno oceny wielkosci usrednianych (napiecie uzyteczne srednie strefy,
% wartosc skuteczna pradu podstacji). Ruch powtarza sie co okres
% nastepstwa, wiec oknem jest jeden okres ruchu, a o wyniku decyduje
% okres najmniej korzystny. W ukladzie o niezmiennym stanie (bez
% zasobnika albo z zasobnikiem o nieograniczonej pojemnosci) wynik jest
% taki sam jak dla sredniej z calego horyzontu. Po wyczerpaniu zasobnika
% uklad zmienia stan w trakcie horyzontu i srednia z calego horyzontu
% laczylaby dwa rozne stany.
if ~isfield(O, 'eval_window') || isempty(O.eval_window)
    O.eval_window = 'period';
end
h_win = V.traffic.headway_s;
n_win = 0;
if strcmpi(O.eval_window, 'period')
    n_win = floor(O.t_horizon / h_win + 1e-9);   % tylko okresy pelne
end
u_zone_sum_w = zeros(n_zone, max(n_win, 1));
u_zone_cnt_w = zeros(n_zone, max(n_win, 1));
i_sub_sq_w   = zeros(max(n_win, 1), n_sub);
t_sub_over = zeros(1, n_sub);
p_sub_peak   = zeros(1, n_sub);
p_sub_peak_t = 0;

% Najdluzsze nieprzerwane przekroczenie kolejnych poziomow klasy
% przeciazalnosci. Poziom j odpowiada krotnosci overload(j, 1).
n_lev = 0;
for k = 1:n_sub
    n_lev = max(n_lev, size(net.sub(k).overload, 1));
end
lev_mult = nan(n_sub, n_lev);
for k = 1:n_sub
    m = net.sub(k).overload(:, 1)';
    lev_mult(k, 1:numel(m)) = m;
end
run_cur = zeros(n_sub, n_lev);
run_max = zeros(n_sub, n_lev);

i_cat_sq  = zeros(nc, 1);
i_cat_max = 0;

% Rejestry okresu pracy zasobnika - od poczatku obliczen do chwili
% pierwszego ograniczenia jego mocy z powodu stanu naladowania
% (t_soc_first_limit). Wielkosci z calego horyzontu obejmuja w wariantach
% z wyczerpanym zasobnikiem rowniez okres po wyczerpaniu, w ktorym uklad
% nie rozni sie od ukladu bez zasobnika; o wyniku decyduje wtedy ten
% okres, a wyniki wariantow z zasobnikiem i bez niego sa jednakowe.
% Rejestry ponizej pokazuja dzialanie zasobnika, dopoki pracuje.
% W wariantach bez zasobnika i bez wyczerpania obejmuja caly horyzont.
u_pant_min_act   = inf;
u_pant_max_act   = -inf;
t_above_max1_act = 0;
i_sub_max_act    = zeros(1, n_sub);
run_max_act      = zeros(n_sub, n_lev);
i_cat_sq_act     = zeros(nc, 1);
t_act_acc        = 0;

u_env_min  = inf(net.n_x, 2);
% Obwiednia do chwili pierwszego ograniczenia mocy zasobnika (SOC).
% Obwiednia z calego horyzontu po wyczerpaniu zasobnika pokrywa sie
% z przypadkiem b i nie pokazuje dzialania zasobnika. W wariantach bez
% zasobnika obie obwiednie sa jednakowe.
u_env_min_act = inf(net.n_x, 2);
u_env_sum  = zeros(net.n_x, 2);
u_env_cnt  = 0;

I_rated_vec = [net.sub.I_rated];

% Zasobnik
e_cell     = zeros(n_steps, 1);   % narastajaca zmiana energii ogniw, J
soc_trace  = nan(n_steps, 1);
p_st_trace = zeros(n_steps, 1);
t_soc_limited = 0;
t_soc_first_limit = NaN;
e_cell_acc = 0;

n_unconv = 0;
n_osc    = 0;
iter_sum = 0;

if O.save_traces
    tr_log.t          = (0:n_steps-1)' * dt;
    tr_log.u_pant_min = nan(n_steps, 1);
    tr_log.u_sub      = zeros(n_steps, n_sub);
    tr_log.i_sub      = zeros(n_steps, n_sub);
    tr_log.p_st       = zeros(n_steps, 1);
    tr_log.soc        = nan(n_steps, 1);
    tr_log.e_cell     = zeros(n_steps, 1);
    tr_log.n_trains   = zeros(n_steps, 1);
end

u = zeros(net.n_nodes, 1);
u(~net.is_rail) = max([net.sub.U0]);

t_cpu0 = tic;

% ===============================================================
% Petla czasowa
% ===============================================================
for k = 1:n_steps
    t = (k - 1) * dt;
    w = floor(t / h_win + 1e-9) + 1;        % numer okresu ruchu
    in_win = w <= n_win;

    % --- Polozenia pociagow (ruch rownomierny) ---
    s = v_tr .* (t - t_in);
    act = find(s >= 0 & s <= L_sec);
    n_act = numel(act);

    x_act = zeros(n_act, 1);
    trs = struct('k_lo', {}, 'k_hi', {}, 'w_lo', {}, 'w_hi', {}, ...
                 'r_lo', {}, 'r_hi', {}, 'P_mech', {}, 'veh', {}, ...
                 'I_const', {});
    for a = 1:n_act
        j = act(a);
        if dirn(j) > 0
            x_act(a) = s(j);
        else
            x_act(a) = L_sec - s(j);
        end
        [kl, kh, wl, wh, rl, rh] = nodeSplit(net, x_act(a), trk(j));
        trs(a).k_lo    = kl;
        trs(a).k_hi    = kh;
        trs(a).w_lo    = wl;
        trs(a).w_hi    = wh;
        trs(a).r_lo    = rl;
        trs(a).r_hi    = rh;
        if use_grade
            km_a = interp1(x_obj, km_obj, x_act(a), 'linear', 'extrap');
            g_a  = trackGrade(prof, km_a, dirn(j));
            [trs(a).P_mech, dinfo] = trainDemand(veh, v_tr(j), g_a);
            n_infeasible = n_infeasible + ~dinfo.feasible;
        else
            trs(a).P_mech = P_mech_tr(j);
        end
        trs(a).veh     = veh;
        trs(a).I_const = I_const_tr{j};
    end

    % --- Rozplyw pradow ---
    if ~O.warm_start
        u = zeros(net.n_nodes, 1);
        u(~net.is_rail) = max([net.sub.U0]);
    end

    [u, out, info] = solveTimestep(net, fac, trs, st, u, L, O);

    if ~info.converged
        n_unconv = n_unconv + 1;
    end
    if info.osc
        n_osc = n_osc + 1;
    end
    iter_sum = iter_sum + info.iter_in * info.iter_out;

    % --- Bilans energii ---
    E.sub  = E.sub + out.p_sub * dt;
    E.loss = E.loss + out.p_loss * dt;
    for a = 1:n_act
        if out.P_line(a) >= 0
            E.traction = E.traction + out.P_line(a) * dt;
        else
            E.regen = E.regen - out.P_line(a) * dt;
        end
        E.rheo = E.rheo + out.P_rheo(a) * dt;
        % Moc niedostarczona wskutek ograniczenia pradu (PN-EN 50388-1)
        if out.P_req(a) > 0
            d = out.P_req(a) - max(out.P_line(a), 0);
            if d > 1e-6 * out.P_req(a)
                E.deficit   = E.deficit + d * dt;
                t_limited   = t_limited + dt;
                p_ratio_min = min(p_ratio_min, ...
                                  max(out.P_line(a), 0) / out.P_req(a));
            end
        end
    end

    % --- Zasobnik ---
    if ~isempty(st)
        [~, ~, p_req] = storageControl(out.u_st, st.soc, st.S);
        if p_req > 0 && out.p_st_line < 0.99 * p_req
            t_soc_limited = t_soc_limited + dt;
            if isnan(t_soc_first_limit)
                t_soc_first_limit = t;
            end
        end
        [st.soc, ~, ~, dE] = updateSOC(st.soc, out.p_st_int, dt, st.S);
        % Energia wymieniona z siecia liczona po stronie sieci (p_st_line).
        % Wielkosci zwracane przez UPDATESOC odnosza sie do strony ogniw
        % i roznia sie o straty przeksztaltnika; ich uzycie w bilansie
        % obwodu powodowaloby pozorne niezbilansowanie rzedu 2 % energii
        % zasobnika.
        E.st_dis = E.st_dis + max(out.p_st_line, 0) * dt;
        E.st_chg = E.st_chg + max(-out.p_st_line, 0) * dt;
        e_cell_acc    = e_cell_acc + dE;
        e_cell(k)     = e_cell_acc;
        soc_trace(k)  = st.soc;
        p_st_trace(k) = out.p_st_line;
    end

    % --- Napiecia na pantografach ---
    if n_act > 0
        up = out.u_pant;
        u_pant_min = min(u_pant_min, min(up));
        u_pant_max = max(u_pant_max, max(up));
        n_train_steps = n_train_steps + n_act;
        i_train_sum   = i_train_sum + sum(out.i_train);

        u_train_sum(act) = u_train_sum(act) + up(:);
        u_train_cnt(act) = u_train_cnt(act) + 1;

        for z = 1:n_zone
            inz = x_act >= net.zones(z, 1) & x_act < net.zones(z, 2);
            if z == n_zone
                inz = inz | x_act == net.zones(z, 2);
            end
            u_zone_sum(z) = u_zone_sum(z) + sum(up(inz));
            u_zone_cnt(z) = u_zone_cnt(z) + sum(inz);
            upz = up(inz);
            u_tz_sum(act(inz), z) = u_tz_sum(act(inz), z) + upz(:);
            u_tz_cnt(act(inz), z) = u_tz_cnt(act(inz), z) + 1;
            if in_win
                u_zone_sum_w(z, w) = u_zone_sum_w(z, w) + sum(up(inz));
                u_zone_cnt_w(z, w) = u_zone_cnt_w(z, w) + sum(inz);
            end
        end

        t_below_min1 = t_below_min1 + sum(up < L.Umin1) * dt;
        t_above_max1 = t_above_max1 + sum(up > L.Umax1) * dt;
        if isnan(t_soc_first_limit)
            u_pant_min_act   = min(u_pant_min_act, min(up));
            u_pant_max_act   = max(u_pant_max_act, max(up));
            t_above_max1_act = t_above_max1_act + sum(up > L.Umax1) * dt;
        end
    end

    % --- Podstacje ---
    isub = out.i_sub;
    i_sub_max  = max(i_sub_max, isub);
    i_sub_sq   = i_sub_sq + isub.^2 * dt;
    if in_win
        i_sub_sq_w(w, :) = i_sub_sq_w(w, :) + isub.^2 * dt;
    end
    t_sub_over = t_sub_over + (isub > I_rated_vec) * dt;

    for q = 1:n_sub
        over = isub(q) > lev_mult(q, :) * I_rated_vec(q);
        over(isnan(lev_mult(q, :))) = false;
        run_cur(q, over)  = run_cur(q, over) + dt;
        run_cur(q, ~over) = 0;
    end
    run_max = max(run_max, run_cur);
    if isnan(t_soc_first_limit)
        i_sub_max_act = max(i_sub_max_act, isub);
        run_max_act   = max(run_max_act, run_cur);
    end

    p_sub_peak   = max(p_sub_peak, out.p_sub);
    p_sub_peak_t = max(p_sub_peak_t, sum(out.p_sub));

    % --- Siec jezdna ---
    i_cat_sq  = i_cat_sq + out.i_cat.^2 * dt;
    i_cat_max = max(i_cat_max, out.i_cat_max);
    if isnan(t_soc_first_limit)
        i_cat_sq_act = i_cat_sq_act + out.i_cat.^2 * dt;
        t_act_acc    = t_act_acc + dt;
    end

    % --- Obwiednia napiecia wzdluz odcinka ---
    ur = u(net.idx.rail(net.railmap));
    u1 = u(net.idx.track1) - ur;
    u2 = u(net.idx.track2) - ur;
    u_env_min(:, 1) = min(u_env_min(:, 1), u1);
    u_env_min(:, 2) = min(u_env_min(:, 2), u2);
    if isnan(t_soc_first_limit)
        u_env_min_act(:, 1) = min(u_env_min_act(:, 1), u1);
        u_env_min_act(:, 2) = min(u_env_min_act(:, 2), u2);
    end
    u_env_sum = u_env_sum + [u1, u2];
    u_env_cnt = u_env_cnt + 1;

    if O.save_traces
        if n_act > 0
            tr_log.u_pant_min(k) = min(out.u_pant);
        end
        tr_log.u_sub(k, :) = out.u_sub;
        tr_log.i_sub(k, :) = isub;
        tr_log.p_st(k)     = out.p_st_line;
        tr_log.n_trains(k) = n_act;
        if ~isempty(st)
            tr_log.soc(k)    = st.soc;
            tr_log.e_cell(k) = e_cell_acc;
        end
    end
end

% ===============================================================
% Zestawienie wynikow
% ===============================================================
t_end = n_steps * dt;

res.id       = V.id;
res.group    = V.group;
res.case_id  = V.case_id;
res.state    = V.state;
res.config   = V.config;
res.fault    = V.fault;
res.scenario = V.scenario;
res.headway_min = V.traffic.headway_s / 60;
res.v_kmh    = V.traffic.v_kmh;
res.I_train  = V.traffic.I_A;
res.train_type = V.traffic.type;
% Pociag ETR470 odwzorowany jest zawsze jako odbiornik mocy
% (LOADMODEL), niezaleznie od opcji O.load_model.
if strcmpi(V.traffic.type, 'ETR470')
    res.load_model = 'power';
else
    res.load_model = lower(O.load_model);
end
res.phase    = T.phase;
res.storage_loc = net.storage_loc;
res.storage_control = V.storage_control;

res.dl      = net.dl;
res.dt      = dt;
res.n_nodes = net.n_nodes;
res.n_steps = n_steps;
res.t_end   = t_end;

% --- PN-EN 50163 ---
res.U_min = u_pant_min;
res.U_max = u_pant_max;
res.t_below_Umin1 = t_below_min1;
res.t_above_Umax1 = t_above_max1;
if isfinite(u_pant_min) && isfinite(u_pant_max)
    res.U_range_rel = (u_pant_max - u_pant_min) / L.Un;
else
    res.U_range_rel = NaN;
end

% --- PN-EN 50388-1: napiecie uzyteczne srednie ---
% Wartosc dla calego przejazdu (wielkosc informacyjna, sposob do 12.2026)
sel = full_transit & u_train_cnt > 0;
if ~any(sel)
    sel = u_train_cnt > 0;      % horyzont krotszy od czasu przejazdu
end
if any(sel)
    u_tr = u_train_sum(sel) ./ u_train_cnt(sel);
    res.U_useful_trains_route = u_tr(:)';
    res.U_useful_train_route  = min(u_tr);
else
    res.U_useful_trains_route = [];
    res.U_useful_train_route  = NaN;
end
% Wartosc w strefach PT-PT: srednia dla kazdej pary pociag-strefa
% z pelnym przejazdem strefy; decyduje najmniejsza.
ok_tz = full_zone & u_tz_cnt > 0;
if ~any(ok_tz(:))
    ok_tz = u_tz_cnt > 0;
end
u_tz = nan(n_tr, n_zone_tr);
u_tz(ok_tz) = u_tz_sum(ok_tz) ./ u_tz_cnt(ok_tz);
res.U_useful_train_zones = min(u_tz, [], 1);    % najmniejsza w strefie
if any(ok_tz(:))
    [res.U_useful_train_zone, kz_tr] = min(res.U_useful_train_zones);
    res.train_zone_worst = net.zone_names{kz_tr};
else
    res.U_useful_train_zone = NaN;
    res.train_zone_worst = '';
end
switch lower(O.useful_train)
    case 'zone'
        res.U_useful_train  = res.U_useful_train_zone;
        res.U_useful_trains = u_tz(ok_tz)';
    case 'route'
        res.U_useful_train  = res.U_useful_train_route;
        res.U_useful_trains = res.U_useful_trains_route;
    otherwise
        error('runVariant:useful_train', ...
              'Nieznana wartosc O.useful_train: %s', O.useful_train);
end

% Srednia z calego horyzontu (wielkosc informacyjna)
u_zone_hor = nan(1, n_zone);
ok_z = u_zone_cnt > 0;
u_zone_hor(ok_z) = (u_zone_sum(ok_z) ./ u_zone_cnt(ok_z))';
res.U_useful_zones_horizon = u_zone_hor;
res.U_useful_zone_horizon  = min(u_zone_hor);    % NaN, gdy brak pociagow

% Srednia w kolejnych okresach ruchu; o ocenie decyduje okres najmniej
% korzystny. Strefa bez pociagu w danym okresie nie jest w nim oceniana.
if n_win >= 1
    u_zone_w = u_zone_sum_w ./ u_zone_cnt_w;     % n_zone x n_win
    u_zone_w(u_zone_cnt_w == 0) = NaN;
    [u_zone, w_zone] = min(u_zone_w, [], 2);     % min pomija NaN
    u_zone = u_zone';
    w_zone = w_zone';
    res.eval_window = 'period';
else
    u_zone_w = u_zone_hor';
    u_zone   = u_zone_hor;
    w_zone   = ones(1, n_zone);
    res.eval_window = 'horizon';
end
res.eval_window_s          = h_win;
res.eval_window_n          = n_win;
res.U_useful_zone_periods  = u_zone_w;           % strefa x okres
res.U_useful_zones         = u_zone;
res.zone_names             = net.zone_names;
if any(~isnan(u_zone))
    [res.U_useful_zone, kz] = min(u_zone);
    res.zone_worst        = net.zone_names{kz};
    res.zone_worst_period = w_zone(kz);
else
    res.U_useful_zone = NaN;
    res.zone_worst = '';
    res.zone_worst_period = NaN;
end
res.U_mean_useful = res.U_useful_zone;      % zgodnosc wsteczna

% --- Podstacje (IEC 60146-1-1 / EN 50329) ---
res.sub_names   = {net.sub.name};
res.sub_present = [net.sub.present];
res.I_sub_max   = i_sub_max;
% Wartosc skuteczna: najwieksza z okresow ruchu (zob. opis okna oceny).
res.I_sub_rms_horizon = sqrt(i_sub_sq / t_end);
if n_win >= 1
    res.I_sub_rms_periods = sqrt(i_sub_sq_w / h_win);     % okres x podstacja
    res.I_sub_rms = max(res.I_sub_rms_periods, [], 1);
else
    res.I_sub_rms_periods = res.I_sub_rms_horizon;
    res.I_sub_rms = res.I_sub_rms_horizon;
end
res.I_sub_rated = I_rated_vec;
res.k_sub       = i_sub_max ./ I_rated_vec;
res.k_sub_rms   = res.I_sub_rms ./ I_rated_vec;
res.k_sub_max   = max(res.k_sub .* res.sub_present);
res.t_sub_over  = t_sub_over;
res.t_over_rated = max(t_sub_over);
res.run_max     = run_max;
res.lev_mult    = lev_mult;
res.overload    = {net.sub.overload};
res.sub_cls     = {net.sub.cls};
res.Rp          = [net.sub.Rz];
res.U0p         = [net.sub.U0];

% Wskaznik pomocniczy do oceny wg PN-EN 50160: stosunek mocy
% szczytowej podstacji do mocy zwarciowej w punkcie przylaczenia,
% przyblizajacy wzgledna zmiane napiecia w tym punkcie.
res.pcc_ratio = p_sub_peak ./ [net.sub.SzwKSE];

% --- Siec jezdna ---
i_cat_rms = sqrt(i_cat_sq / t_end);
[res.I_cat_rms, kb] = max(i_cat_rms);
res.I_cat_rms_x     = net.cat_xmid(kb);
res.I_cat_rms_track = net.cat_track(kb);
res.I_cat_max   = i_cat_max;
res.I_cat_rated = net.I_rated_catenary;

% --- Okres pracy zasobnika (do pierwszego ograniczenia mocy przez SOC) ---
% Te same wielkosci co wyzej, wyznaczone wylacznie w okresie pracy
% zasobnika. Napiecie uzyteczne srednie: strefy - okresy ruchu
% zakonczone przed wyczerpaniem, pociagu - pociagi, ktore przejechaly
% caly odcinek przed wyczerpaniem (NaN, gdy takich nie ma). Ocene
% kryteriow w tym okresie wyznacza COLLECTRESULTS (NORMCHECK).
st_act.t_act = t_act_acc;
st_act.U_min = u_pant_min_act;
st_act.U_max = u_pant_max_act;
st_act.t_above_Umax1 = t_above_max1_act;
t_exit = t_in + L_sec ./ v_tr;
if strcmpi(O.useful_train, 'zone')
    sel_a = full_zone & u_tz_cnt > 0 & t_zout <= t_act_acc + 1e-9;
    if any(sel_a(:))
        st_act.U_useful_train = min(u_tz_sum(sel_a) ./ u_tz_cnt(sel_a));
    else
        st_act.U_useful_train = NaN;
    end
else
    sel_a = full_transit & u_train_cnt > 0 & t_exit <= t_act_acc + 1e-9;
    if any(sel_a)
        st_act.U_useful_train = min(u_train_sum(sel_a) ./ u_train_cnt(sel_a));
    else
        st_act.U_useful_train = NaN;
    end
end
if n_win >= 1
    w_ok = (1:n_win) * h_win <= t_act_acc + 1e-9;
    if any(w_ok)
        st_act.U_useful_zone = min(min(u_zone_w(:, w_ok), [], 2));
        st_act.I_sub_rms = max(res.I_sub_rms_periods(w_ok, :), [], 1);
    else
        st_act.U_useful_zone = NaN;
        st_act.I_sub_rms = sqrt(i_sub_sq / t_end);
    end
    st_act.n_win = sum(w_ok);
else
    st_act.U_useful_zone = res.U_useful_zone;
    st_act.I_sub_rms = res.I_sub_rms;
    st_act.n_win = 0;
end
st_act.I_sub_max = i_sub_max_act;
st_act.k_sub     = i_sub_max_act ./ I_rated_vec;
st_act.k_sub_rms = st_act.I_sub_rms ./ I_rated_vec;
st_act.k_sub_max = max(st_act.k_sub .* res.sub_present);
st_act.run_max   = run_max_act;
if t_act_acc > 0
    st_act.I_cat_rms = max(sqrt(i_cat_sq_act / t_act_acc));
else
    st_act.I_cat_rms = NaN;
end
res.act = st_act;

% --- Bilans energii (wz:bilans_energii_obwod) ---
res.E_sub      = E.sub;
res.E_sub_tot  = sum(E.sub);
res.E_traction = E.traction;
res.E_regen    = E.regen;
res.E_loss     = E.loss;
res.E_st_dis   = E.st_dis;
res.E_st_chg   = E.st_chg;
res.E_rheo     = E.rheo;

% --- Ograniczenie pradu pociagow (PN-EN 50388-1) ---
% E_deficit: energia, ktora pociagi pobralyby bez ograniczenia, ponad
% energie faktycznie pobrana. t_limited: laczny czas pracy pociagow
% z ograniczeniem (suma po pociagach), share_limited: jego udzial
% w lacznym czasie obecnosci pociagow na odcinku. P_ratio_min:
% najmniejszy chwilowy stosunek mocy pobranej do zadanej.
res.E_deficit     = E.deficit;
res.use_grade     = use_grade;      % profil podluzny uwzgledniony (ETR470)
res.n_infeasible  = n_infeasible;   % kroki z sila ponad charakterystyke
res.t_limited     = t_limited;
res.share_limited = t_limited / max(n_train_steps * dt, eps);
res.P_ratio_min   = p_ratio_min;
if E.traction + E.deficit > 0
    res.deficit_ratio = E.deficit / (E.traction + E.deficit);
else
    res.deficit_ratio = 0;
end

lhs = res.E_sub_tot + res.E_st_dis + res.E_regen;
rhs = res.E_traction + res.E_loss + res.E_st_chg;
res.balance_lhs = lhs;
res.balance_rhs = rhs;
if lhs > 0
    res.balance_err = abs(lhs - rhs) / lhs;
else
    res.balance_err = NaN;
end

if res.E_sub_tot > 0
    res.loss_ratio = res.E_loss / res.E_sub_tot;
else
    res.loss_ratio = NaN;
end

res.P_sub_peak_each = p_sub_peak;
res.P_sub_peak = p_sub_peak_t;
res.P_sub_mean = res.E_sub_tot / t_end;
res.P_sub_mean_each = E.sub / t_end;

% --- Zasobnik: funkcja rezerwowa i bilans energii ---
res = storageResults(res, st, S, e_cell, soc_trace, p_st_trace, ...
                     t_soc_limited, t_soc_first_limit, T, dt, O);

% --- Obwiednia napiecia ---
res.x_env      = net.x;
res.km_env     = net.km0 + net.x / 1000;
res.u_env_min  = u_env_min;
res.u_env_min_act = u_env_min_act;
if u_env_cnt > 0
    res.u_env_mean = u_env_sum / u_env_cnt;
else
    res.u_env_mean = nan(net.n_x, 2);
end
res.x_obj   = net.x_obj;
res.obj_names = {net.obj.name};
res.obj_kinds = {net.obj.kind};
res.km0     = net.km0;

% --- Ruch ---
res.n_trains_total = n_tr;
res.n_trains_mean  = n_train_steps / max(n_steps, 1);
% Sredni prad pociagu; przy pociagu ETR470 i odbiorniku mocy stalej
% pozwala porownac prad z zakresem 800-2000 A przyjetym w briefie.
res.I_train_mean   = i_train_sum / max(n_train_steps, 1);

% --- Diagnostyka ---
res.n_unconverged = n_unconv;
res.n_oscillation = n_osc;
res.iter_mean     = iter_sum / max(n_steps, 1);
res.t_cpu         = toc(t_cpu0);

if O.save_traces
    tr_log.x_env      = res.x_env;
    tr_log.km_env     = res.km_env;
    tr_log.u_env_min  = res.u_env_min;
    tr_log.u_env_mean = res.u_env_mean;
    tr_log.x_obj      = net.x_obj;
    tr_log.obj_names  = res.obj_names;
    tr_log.sub_names  = res.sub_names;
    tr_log.I_rated    = I_rated_vec;
    tr_log.state      = V.state;
    tr_log.config     = V.config;
    tr_log.scenario   = V.scenario;
end

end

% ===============================================================
function [veh, P_mech, I_const] = loadModel(traffic, O, L, n_tr, v_tr, I_tr)
%LOADMODEL Parametry odbiornika dla poszczegolnych pociagow.
%
%   Typ 'ICONST' przy O.load_model = 'current': odbiornik pradu stalego.
%   Typ 'ICONST' przy O.load_model = 'current_lim': odbiornik pradu
%   zadanego z ograniczeniem wg PN-EN 50388-1 (pole L.i_limit,
%   ustawiane w RUNVARIANT).
%   Typ 'ICONST' przy O.load_model = 'power': odbiornik mocy stalej
%   P = I*Un (moc odpowiadajaca pradowi przy napieciu znamionowym).
%   Typ 'ETR470': moc wynikajaca z oporu ruchu przy stalej predkosci.

P_mech  = zeros(n_tr, 1);
I_const = cell(n_tr, 1);

switch upper(traffic.type)
    case 'ICONST'
        veh = rolling_stock('ICONST');
        veh.eta_trac = 1;
        veh.P_aux    = 0;
        switch lower(O.load_model)
            case {'current', 'current_lim'}
                for j = 1:n_tr
                    I_const{j} = I_tr(j);
                end
            case 'power'
                P_mech = I_tr * L.Un;
            otherwise
                error('runVariant:loadModel', ...
                      'Nieznany model odbiornika: %s.', O.load_model);
        end

    case 'ETR470'
        veh = rolling_stock('ETR470');
        for j = 1:n_tr
            [P_mech(j), info] = trainDemand(veh, v_tr(j), 0);
            if ~info.feasible
                warning('runVariant:etr470', ...
                        'ETR470 nie utrzymuje predkosci %.0f km/h.', ...
                        v_tr(j) * 3.6);
            end
        end

    otherwise
        error('runVariant:trainType', 'Nieznany typ pociagu: %s.', ...
              traffic.type);
end
end

% ===============================================================
function res = storageResults(res, st, S, e_cell, soc_trace, p_st_trace, ...
                              t_lim, t_first, T, dt, O)
%STORAGERESULTS Wielkosci opisujace prace zasobnika.
%
%   Energia wymagana dla czasu trwania awarii T_f (E_req): najwiekszy
%   ubytek energii ogniw w przedziale [0, T_f] przy starcie ze stanu
%   pelnego naladowania, E_req(T_f) = max_{t <= T_f} (-e_cell(t)).
%   Pojemnosc znamionowa wymagana: E_req / (soc_max - soc_min).
%
%   Bilans okresowy: zmiana energii ogniw w ostatnim pelnym okresie
%   ruchu. Wartosc ujemna oznacza, ze doladowanie z sieci nie pokrywa
%   rozladowania i zasobnik wyczerpie sie po skonczonym czasie; dla
%   czasow trwania awarii dluzszych od horyzontu wymagana energia
%   ekstrapolowana jest liniowo z tego bilansu.

n_steps = numel(e_cell);
durs = O.fault_durations_min(:)' * 60;

res.fault_durations_min = O.fault_durations_min(:)';

if isempty(st)
    res.soc_final = NaN;
    res.soc_min   = NaN;
    res.soc_max   = NaN;
    res.p_st_max  = 0;
    res.p_st_dis_max = 0;
    res.E_n_kWh   = 0;
    res.P_st_rated = 0;
    res.n_cycles  = 0;
    res.t_soc_limited = 0;
    res.t_soc_first_limit = NaN;
    res.dE_period_kWh = NaN;
    res.P_net_mean = NaN;
    res.E_req_kWh  = nan(1, numel(durs));
    res.E_n_req_kWh = nan(1, numel(durs));
    res.t_autonomy_min = NaN;
    res.has_storage = false;
    return
end

res.soc_final = st.soc;
res.soc_min   = min(soc_trace);
res.soc_max   = max(soc_trace);
res.p_st_max  = max(abs(p_st_trace));
res.p_st_dis_max = max([p_st_trace; 0]);
res.E_n_kWh   = S.E_n / 3.6e6;
res.P_st_rated = S.P_dis_max;
res.n_cycles  = (res.E_st_dis + res.E_st_chg) / (2 * S.E_n);
res.t_soc_limited = t_lim;
res.t_soc_first_limit = t_first;

% --- Bilans okresowy ---
n_per = round(T.period / dt);
if n_per >= 1 && n_per < n_steps
    dE = e_cell(end) - e_cell(end - n_per);
else
    dE = e_cell(end);
    n_per = n_steps;
end
res.dE_period_kWh = dE / 3.6e6;
rate = dE / (n_per * dt);                % W, ujemna = rozladowanie netto
res.P_net_mean = -rate;

% --- Energia wymagana dla czasow trwania awarii ---
deficit = cummax(max(-e_cell, 0));       % J
t_vec = (1:n_steps)' * dt;
E_req = zeros(1, numel(durs));
for q = 1:numel(durs)
    if durs(q) <= t_vec(end) + 1e-9
        k = find(t_vec <= durs(q) + 1e-9, 1, 'last');
        E_req(q) = deficit(k);
    else
        E_req(q) = deficit(end) + max(-rate, 0) * (durs(q) - t_vec(end));
    end
end
% Po wyczerpaniu zasobnika (ograniczenie mocy przez SOC) przebieg energii
% ogniw nie odzwierciedla juz zapotrzebowania, wobec czego energia
% wymagana dla dluzszych czasow trwania awarii jest niewyznaczalna
% z tego wariantu; nalezy ja wyznaczyc w grupie 'sizing'.
if ~isnan(t_first)
    E_req(durs >= t_first) = NaN;
end
res.E_req_kWh   = E_req / 3.6e6;
res.E_n_req_kWh = res.E_req_kWh / (S.soc_max - S.soc_min);

% --- Czas autonomii zasobnika o zadanej pojemnosci ---
if ~isnan(t_first)
    res.t_autonomy_min = t_first / 60;
elseif rate < 0
    E_left = (st.soc - S.soc_min - S.soc_derate) * S.E_n;
    res.t_autonomy_min = (n_steps * dt + max(E_left, 0) / (-rate)) / 60;
else
    res.t_autonomy_min = Inf;
end
res.has_storage = true;
end

% ===============================================================
function S = applyOverride(S, ovr)
%APPLYOVERRIDE Nadpisanie wybranych parametrow zasobnika.
flds = fieldnames(ovr);
for k = 1:numel(flds)
    f = flds{k};
    if strcmp(f, 'E_n_kWh')
        S.E_n     = ovr.(f) * 3.6e6;
        S.E_n_kWh = ovr.(f);
    elseif isfield(S, f)
        S.(f) = ovr.(f);
    else
        warning('runVariant:unknownOverride', ...
                'Nieznane pole nadpisania parametrow zasobnika: %s.', f);
    end
end
% Szerokosc strefy ograniczania mocy zalezy od pojemnosci
S.soc_derate = min(0.05, S.derate_E_kWh / S.E_n_kWh);
end
