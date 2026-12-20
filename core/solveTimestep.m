function [u, out, info] = solveTimestep(net, fac, tr, st, u0, L, O)
%SOLVETIMESTEP Rozwiazanie rozplywu pradow w pojedynczym kroku czasowym.
%
%   [u, out, info] = SOLVETIMESTEP(net, fac, tr, st, u0, L, O) wyznacza
%   rozklad potencjalow wezlowych przy zadanym polozeniu i poborze
%   pojazdow tr oraz stanie zasobnika st, startujac z przyblizenia u0.
%
%   Algorytm dwupetlowy (sek:algorytm_iteracyjny):
%
%   Petla zewnetrzna wyznacza stan przewodzenia podstacji. Podstacja
%   przewodzi, dopoki oddaje prad dodatni; przy probie przeplywu
%   w kierunku przeciwnym zostaje zablokowana zgodnie z warunkiem
%   \eqref{wz:warunek_jednokierunkowosci}.
%
%   Petla wewnetrzna rozwiazuje uklad metoda Newtona z nawrotem kroku.
%   Elementy nieliniowe (odbiornik mocy stalej, odbiornik pradu
%   z ograniczeniem wg PN-EN 50388-1, zasobnik) zastepowane sa zrodlem
%   Nortona o konduktancji przyrostowej di/du. Przy odbiornikach pradu
%   stalego bez ograniczenia (model 'current') uklad jest liniowy
%   i petla wewnetrzna konczy sie po jednym kroku. Charakterystyka
%   z ograniczeniem jest odcinkami liniowa, wiec Newton zbiega w kilku
%   krokach (zmiana przedzialu pracy pojazdu).
%
%   Wszystkie elementy aktywne przylaczone sa pomiedzy wezel sieci
%   (siec jezdna albo szyny zbiorcze) a wezel szyn obwodu powrotnego.
%   Napiecie elementu jest roznica potencjalow tych wezlow:
%     u_p = w_lo*(u(k_lo) - u(r_lo)) + w_hi*(u(k_hi) - u(r_hi)).
%
%   Struktura tr (po jednym elemencie na pojazd):
%     k_lo, k_hi, w_lo, w_hi, r_lo, r_hi - wezly i wagi (NODESPLIT)
%     P_mech  - zapotrzebowanie na moc mechaniczna, W (model mocy)
%     veh     - parametry pojazdu
%     I_const - prad zadany, A (modele 'current' i 'current_lim';
%               [] gdy nie dotyczy); ograniczenie wlacza pole L.i_limit
%
%   Struktura st ([] gdy brak zasobnika): node, rail, soc, S.
%
%   Zobacz tez: FACTORTOPOLOGY, TRAINCURRENTS, STORAGECONTROL

n_sub = numel(net.sub);

cond = false(1, n_sub);
for k = 1:n_sub
    cond(k) = net.sub(k).present;
end

u = u0;
info.iter_in  = 0;
info.iter_out = 0;
info.converged = false;
info.osc = false;

seen = false(fac.n_pat, 1);

live = ~net.is_rail;
rail = net.is_rail;

for it_out = 1:O.max_iter_out

    p_idx = patternIndex(cond);
    if ~fac.built(p_idx)
        for k = 1:n_sub
            cond(k) = net.sub(k).present;
        end
        p_idx = patternIndex(cond);
    end

    if seen(p_idx)
        info.osc = true;
    end
    seen(p_idx) = true;

    G_pat = fac.G{p_idx};

    % Stala czesc wektora wymuszen: zrodla przewodzacych podstacji
    i_fixed = zeros(net.n_nodes, 1);
    for k = 1:n_sub
        if cond(k)
            i0 = net.sub(k).U0 / net.sub(k).Rz;
            i_fixed(net.sub(k).node) = i_fixed(net.sub(k).node) + i0;
            i_fixed(net.sub(k).rail) = i_fixed(net.sub(k).rail) - i0;
        end
    end

    % ---------------------------------------------------------------
    % Petla wewnetrzna (Newton)
    % ---------------------------------------------------------------
    u_used  = u;
    conv_in = false;

    for it_in = 1:O.max_iter_in

        f_res = residualVec(net, G_pat, i_fixed, tr, st, u_used, L);
        nf = norm(f_res);

        J  = jacobianMat(net, G_pat, tr, st, u_used, L, O);
        du = -(J \ f_res);

        if ~all(isfinite(du))
            break
        end

        alpha = 1;
        ok    = false;
        for bt = 1:O.max_backtrack
            u_try = u_used + alpha * du;
            if inBounds(u_try, live, rail, O)
                f_try = residualVec(net, G_pat, i_fixed, tr, st, u_try, L);
                if norm(f_try) <= nf || norm(f_try) < 1e-6
                    ok = true;
                    break
                end
            end
            alpha = alpha / 2;
        end

        if ~ok
            u_try = u_used + alpha * du;
            u_try(live) = min(max(u_try(live), O.u_lo), O.u_hi);
            u_try(rail) = min(max(u_try(rail), -O.u_rail_max), O.u_rail_max);
        end

        err    = max(abs(u_try - u_used));
        u_used = u_try;

        if err < O.tol_u
            conv_in = true;
            info.iter_in = it_in;
            break
        end
    end

    if ~conv_in
        info.iter_in = O.max_iter_in;
    end

    u = u_used;
    [~, dat] = residualVec(net, G_pat, i_fixed, tr, st, u, L);

    % ---------------------------------------------------------------
    % Aktualizacja stanu przewodzenia
    % ---------------------------------------------------------------
    cond_new = cond;
    for k = 1:n_sub
        if ~net.sub(k).present
            cond_new(k) = false;
            continue
        end
        up = u(net.sub(k).node) - u(net.sub(k).rail);
        if cond(k)
            if (net.sub(k).U0 - up) / net.sub(k).Rz < 0
                cond_new(k) = false;
            end
        else
            if up < net.sub(k).U0
                cond_new(k) = true;
            end
        end
    end

    info.iter_out = it_out;

    if isequal(cond_new, cond)
        info.converged = conv_in;
        break
    end
    cond = cond_new;
end

out = packOutput(net, cond, u, dat);

end

% ===============================================================
function ok = inBounds(u, live, rail, O)
ok = all(u(live) >= O.u_lo) && all(u(live) <= O.u_hi) && ...
     all(abs(u(rail)) <= O.u_rail_max);
end

% ===============================================================
function p = patternIndex(cond)
%PATTERNINDEX Numer wzorca przewodzenia z wektora logicznego.
p = 1;
for k = 1:numel(cond)
    if cond(k)
        p = p + 2^(k - 1);
    end
end
end

% ===============================================================
function out = packOutput(net, cond, u, dat)
%PACKOUTPUT Zebranie wielkosci wynikowych kroku czasowego.

n_sub = numel(net.sub);
out.i_sub = zeros(1, n_sub);
out.u_sub = zeros(1, n_sub);
out.p_sub = zeros(1, n_sub);

for k = 1:n_sub
    out.u_sub(k) = u(net.sub(k).node) - u(net.sub(k).rail);
    if cond(k)
        out.i_sub(k) = max((net.sub(k).U0 - out.u_sub(k)) / net.sub(k).Rz, 0);
    end
    out.p_sub(k) = out.u_sub(k) * out.i_sub(k);
end

out.cond      = cond;
out.i_train   = dat.i_train;
out.P_line    = dat.P_line;
out.P_rheo    = dat.P_rheo;
out.P_req     = dat.P_req;
out.u_pant    = dat.u_pant;
out.p_st_line = dat.p_st_line;
out.p_st_int  = dat.p_st_int;
out.i_st      = dat.i_st;
out.u_st      = dat.u_st;

% Straty w galeziach pasywnych (siec jezdna, szyny, zasilacze)
du = u(net.branch(:, 1)) - u(net.branch(:, 2));
out.p_loss = sum(net.branch(:, 3) .* du.^2);

% Prady galezi sieci jezdnej (ze znakiem), do oceny obciazalnosci
nc = net.n_cat_branch;
out.i_cat = net.branch(1:nc, 3) .* du(1:nc);
out.i_cat_max = max(abs(out.i_cat));

end

% ===============================================================
function [f_res, dat] = residualVec(net, G_pat, i_fixed, tr, st, u, L)
%RESIDUALVEC Residuum rownania wezlowego f(u) = G*u - i(u).

n_tr = numel(tr);

dat.i_train = zeros(n_tr, 1);
dat.P_line  = zeros(n_tr, 1);
dat.P_rheo  = zeros(n_tr, 1);
dat.u_pant  = zeros(n_tr, 1);
dat.P_req   = zeros(n_tr, 1);

i_vec = i_fixed;

for j = 1:n_tr
    up = tr(j).w_lo * (u(tr(j).k_lo) - u(tr(j).r_lo)) + ...
         tr(j).w_hi * (u(tr(j).k_hi) - u(tr(j).r_hi));
    dat.u_pant(j) = up;

    [ip, pl, pr, preq] = trainCurrents(up, tr(j).P_mech, tr(j).veh, L, ...
                                       tr(j).I_const);
    dat.i_train(j) = ip;
    dat.P_line(j)  = pl;
    dat.P_rheo(j)  = pr;
    dat.P_req(j)   = preq;

    i_vec(tr(j).k_lo) = i_vec(tr(j).k_lo) - ip * tr(j).w_lo;
    i_vec(tr(j).k_hi) = i_vec(tr(j).k_hi) - ip * tr(j).w_hi;
    i_vec(tr(j).r_lo) = i_vec(tr(j).r_lo) + ip * tr(j).w_lo;
    i_vec(tr(j).r_hi) = i_vec(tr(j).r_hi) + ip * tr(j).w_hi;
end

dat.p_st_line = 0;
dat.p_st_int  = 0;
dat.i_st      = 0;
dat.u_st      = 0;

if ~isempty(st)
    dat.u_st = u(st.node) - u(st.rail);
    [dat.p_st_line, dat.p_st_int] = storageControl(dat.u_st, st.soc, st.S);
    dat.i_st = dat.p_st_line / max(dat.u_st, 100);
    i_vec(st.node) = i_vec(st.node) + dat.i_st;
    i_vec(st.rail) = i_vec(st.rail) - dat.i_st;
end

f_res = G_pat * u - i_vec;
end

% ===============================================================
function J = jacobianMat(net, G_pat, tr, st, u, L, O)
%JACOBIANMAT Jakobian residuum rownania wezlowego.
%
%   Konduktancje przyrostowe wyznaczane sa numerycznie. Wklad elementu
%   przylaczonego przez wektor incydencji a ma postac g*a*a', gdzie
%   a zawiera wagi rozdzialu ze znakiem dodatnim w wezlach sieci
%   i ujemnym w wezlach szyn.

n  = net.n_nodes;
h  = O.newton_h;
nt = numel(tr);

Ii = zeros(16 * nt + 4, 1);
Jj = zeros(16 * nt + 4, 1);
Vv = zeros(16 * nt + 4, 1);
m  = 0;

i_limit = isfield(L, 'i_limit') && L.i_limit;
for j = 1:nt
    if ~isempty(tr(j).I_const) && ~i_limit
        continue    % odbiornik pradu stalego bez ograniczenia: di/du = 0
    end
    up = tr(j).w_lo * (u(tr(j).k_lo) - u(tr(j).r_lo)) + ...
         tr(j).w_hi * (u(tr(j).k_hi) - u(tr(j).r_hi));
    ip   = trainCurrents(up,     tr(j).P_mech, tr(j).veh, L, tr(j).I_const);
    ip_h = trainCurrents(up + h, tr(j).P_mech, tr(j).veh, L, tr(j).I_const);
    g = (ip_h - ip) / h;
    if g == 0
        continue
    end

    nodes = [tr(j).k_lo, tr(j).k_hi, tr(j).r_lo, tr(j).r_hi];
    a     = [tr(j).w_lo, tr(j).w_hi, -tr(j).w_lo, -tr(j).w_hi];
    for p = 1:4
        for q = 1:4
            m = m + 1;
            Ii(m) = nodes(p);
            Jj(m) = nodes(q);
            Vv(m) = g * a(p) * a(q);
        end
    end
end

if ~isempty(st)
    us = u(st.node) - u(st.rail);
    i0 = storageControl(us,     st.soc, st.S) / max(us,     100);
    i1 = storageControl(us + h, st.soc, st.S) / max(us + h, 100);
    g  = -(i1 - i0) / h;
    nodes = [st.node, st.rail];
    b     = [1, -1];
    for p = 1:2
        for q = 1:2
            m = m + 1;
            Ii(m) = nodes(p);
            Jj(m) = nodes(q);
            Vv(m) = g * b(p) * b(q);
        end
    end
end

if m > 0
    J = G_pat + sparse(Ii(1:m), Jj(1:m), Vv(1:m), n, n);
else
    J = G_pat;
end
end
