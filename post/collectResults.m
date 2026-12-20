function [T, R] = collectResults(R, L)
%COLLECTRESULTS Zestawienie wynikow w postaci tabeli.
%
%   [T, R] = COLLECTRESULTS(R, L) laczy tablice struktur wynikow R
%   w tabele T oraz uzupelnia R o wyniki oceny normatywnej (pole chk).
%
%   Kolumny tabeli: opis wariantu (grupa, przypadek a/b/c, stan,
%   konfiguracja, przypadek ruchu, model odbiornika), wielkosci oceniane wedlug kryteriow
%   K1-K6 (NORMCHECK), bilans energii, parametry i bilans zasobnika,
%   diagnostyka solwera oraz wynik oceny.
%
%   Skutki ograniczenia pradu pociagow (PN-EN 50388-1): E_deficit
%   (energia niedostarczona, kWh), deficit_ratio (jej udzial w energii
%   zadanej), t_limited (laczny czas pracy z ograniczeniem, s),
%   share_limited (udzial tego czasu) i P_ratio_min (najmniejszy
%   stosunek mocy pobranej do zadanej).
%
%   Kolumny *_act (t_act, U_min_act, U_use_train_act, U_use_zone_act,
%   k_sub_max_act, I_cat_rms_act, pass_act, verdict_act, failed_act)
%   opisuja okres pracy zasobnika, tj. czas do pierwszego ograniczenia
%   jego mocy przez stan naladowania (RUNVARIANT, pole act).
%
%   Energia wymagana zasobnika podawana jest w kolumnach E_req_<T>min
%   dla czasow trwania awarii z O.fault_durations_min.
%
%   Zobacz tez: NORMCHECK, EXPORTTABLES, SIZINGBOUNDARY

if nargin < 2 || isempty(L)
    L = norm_limits();
end

n = numel(R);
if n == 0
    T = table();
    return
end

for k = 1:n
    R(k).chk = normCheck(R(k), L);
end
chk = [R.chk];

col = @(f) reshape([R.(f)], [], 1);
str = @(f) string(reshape({R.(f)}, [], 1));
% Pola dodane w 12.2026; wyniki zapisane wczesniej ich nie maja.
colDef = @(f) arrayfun(@(r) getNum(r, f), R(:));
strDef = @(f) string(arrayfun(@(r) getStr(r, f), R(:), 'UniformOutput', false));

id         = col('id');
group      = str('group');
case_id    = str('case_id');
state      = str('state');
config     = str('config');
scenario   = str('scenario');
load_model = str('load_model');
storage    = str('storage_loc');
control    = str('storage_control');
headway_min = col('headway_min');
v_kmh      = col('v_kmh');
I_train    = col('I_train');
phase      = col('phase');

U_min       = col('U_min');
U_max       = col('U_max');
U_use_train = col('U_useful_train');
U_use_zone  = col('U_useful_zone');
U_use_train_route = colDef('U_useful_train_route');  % caly przejazd
train_zone_worst  = strDef('train_zone_worst');      % strefa pociagu
zone_worst  = str('zone_worst');
t_below1    = col('t_below_Umin1');
t_above1    = col('t_above_Umax1');

k_sub_max = [chk.k_sub_max]';
sub_worst = string({chk.sub_worst}');
t_run_over = [chk.run_over_rated]';
k_sub_rms_max = zeros(n, 1);
I_sub_max = zeros(n, 1);
for k = 1:n
    p = logical(R(k).sub_present);
    k_sub_rms_max(k) = max(R(k).k_sub_rms(p));
    I_sub_max(k) = max(R(k).I_sub_max);
end
I_cat_rms  = col('I_cat_rms');
I_cat_max  = col('I_cat_max');
pcc_max    = zeros(n, 1);
for k = 1:n
    pcc_max(k) = R(k).chk.info.pcc_ratio_max;
end

P_sub_peak = col('P_sub_peak') / 1e6;
P_sub_mean = col('P_sub_mean') / 1e6;
E_sub      = col('E_sub_tot')  / 3.6e6;
E_traction = col('E_traction') / 3.6e6;
E_loss     = col('E_loss')     / 3.6e6;
E_st_dis   = col('E_st_dis')   / 3.6e6;
E_st_chg   = col('E_st_chg')   / 3.6e6;
loss_ratio = col('loss_ratio');

E_n_kWh    = col('E_n_kWh');
P_st_rated = col('P_st_rated') / 1e6;
p_st_dis_max = col('p_st_dis_max') / 1e6;
soc_min    = col('soc_min');
soc_final  = col('soc_final');
t_soc_limited = col('t_soc_limited');
t_autonomy_min = col('t_autonomy_min');
dE_period_kWh = col('dE_period_kWh');
P_net_mean = col('P_net_mean') / 1e6;

balance_err   = col('balance_err');
n_unconverged = col('n_unconverged');
n_oscillation = col('n_oscillation');
iter_mean     = col('iter_mean');
n_nodes       = col('n_nodes');
n_steps       = col('n_steps');
t_cpu         = col('t_cpu');
I_train_mean  = col('I_train_mean');

K1 = [chk.K1]';  K2 = [chk.K2]';  K3 = [chk.K3]';
K4 = [chk.K4]';  K5 = [chk.K5]';  K6 = [chk.K6]';
pass    = [chk.pass]';
verdict = string({chk.verdict}');
failed  = strings(n, 1);
for k = 1:n
    failed(k) = strjoin(R(k).chk.failed, ', ');
end

T = table(id, group, case_id, state, config, scenario, load_model, ...
          storage, control, ...
          headway_min, v_kmh, I_train, phase, ...
          U_min, U_max, U_use_train, U_use_zone, zone_worst, ...
          U_use_train_route, train_zone_worst, ...
          t_below1, t_above1, ...
          I_sub_max, k_sub_max, k_sub_rms_max, t_run_over, sub_worst, ...
          I_cat_rms, I_cat_max, pcc_max, ...
          P_sub_peak, P_sub_mean, E_sub, E_traction, E_loss, ...
          E_st_dis, E_st_chg, loss_ratio, ...
          E_n_kWh, P_st_rated, p_st_dis_max, soc_min, soc_final, ...
          t_soc_limited, t_autonomy_min, dE_period_kWh, P_net_mean, ...
          I_train_mean, ...
          balance_err, n_unconverged, n_oscillation, iter_mean, ...
          n_nodes, n_steps, t_cpu, ...
          K1, K2, K3, K4, K5, K6, pass, verdict, failed);

units = {'', '', '', '', '', '', '', '', '', ...
         'min', 'km/h', 'A', '', ...
         'V', 'V', 'V', 'V', '', ...
         'V', '', ...                  % U_use_train_route, train_zone_worst
         's', 's', ...
         'A', '', '', 's', '', ...
         'A', 'A', '', ...
         'MW', 'MW', 'kWh', 'kWh', 'kWh', 'kWh', 'kWh', '', ...
         'kWh', 'MW', 'MW', '', '', 's', 'min', 'kWh', 'MW', ...
         'A', ...
         '', '', '', '', '', '', 's', ...
         '', '', '', '', '', '', '', '', ''};
T.Properties.VariableUnits = units;

% --- Ograniczenie pradu pociagow (PN-EN 50388-1) ---
% Pola nieobecne w wynikach sprzed 12.2026 zapisywane sa jako NaN.
E_deficit     = nan(n, 1);
deficit_ratio = nan(n, 1);
t_limited     = nan(n, 1);
share_limited = nan(n, 1);
P_ratio_min   = nan(n, 1);
if isfield(R, 'E_deficit')
    E_deficit     = col('E_deficit') / 3.6e6;
    deficit_ratio = col('deficit_ratio');
    t_limited     = col('t_limited');
    share_limited = col('share_limited');
    P_ratio_min   = col('P_ratio_min');
end
T.E_deficit     = E_deficit;
T.deficit_ratio = deficit_ratio;
T.t_limited     = t_limited;
T.share_limited = share_limited;
T.P_ratio_min   = P_ratio_min;
% Profil podluzny (pociag ETR470)
use_grade    = false(n, 1);
n_infeasible = nan(n, 1);
if isfield(R, 'use_grade')
    use_grade    = logical(col('use_grade'));
    n_infeasible = col('n_infeasible');
end
T.use_grade    = use_grade;
T.n_infeasible = n_infeasible;

% --- Okres pracy zasobnika (RUNVARIANT, pole act) ---
% Wielkosci i ocena kryteriow K1-K5 wyznaczone wylacznie do chwili
% pierwszego ograniczenia mocy zasobnika przez stan naladowania.
% W wariantach bez zasobnika i bez wyczerpania rowne wartosciom
% z calego horyzontu.
t_act           = nan(n, 1);
U_min_act       = nan(n, 1);
U_use_train_act = nan(n, 1);
U_use_zone_act  = nan(n, 1);
k_sub_max_act   = nan(n, 1);
I_cat_rms_act   = nan(n, 1);
pass_act        = false(n, 1);
verdict_act     = strings(n, 1);
failed_act      = strings(n, 1);
if isfield(R, 'act')
    f_act = {'U_min', 'U_max', 't_above_Umax1', 'U_useful_train', ...
             'U_useful_zone', 'I_sub_max', 'k_sub', 'k_sub_rms', ...
             'run_max', 'I_cat_rms'};
    for k = 1:n
        a = R(k).act;
        Ra = R(k);
        for q = 1:numel(f_act)
            Ra.(f_act{q}) = a.(f_act{q});
        end
        Ra.has_storage = false;          % K6 nie dotyczy tego okresu
        ca = normCheck(Ra, L);
        t_act(k)           = a.t_act;
        U_min_act(k)       = a.U_min;
        U_use_train_act(k) = a.U_useful_train;
        U_use_zone_act(k)  = a.U_useful_zone;
        k_sub_max_act(k)   = a.k_sub_max;
        I_cat_rms_act(k)   = a.I_cat_rms;
        pass_act(k)        = ca.pass;
        verdict_act(k)     = string(ca.verdict);
        failed_act(k)      = strjoin(ca.failed, ', ');
    end
end
T.t_act           = t_act;
T.U_min_act       = U_min_act;
T.U_use_train_act = U_use_train_act;
T.U_use_zone_act  = U_use_zone_act;
T.k_sub_max_act   = k_sub_max_act;
T.I_cat_rms_act   = I_cat_rms_act;
T.pass_act        = pass_act;
T.verdict_act     = verdict_act;
T.failed_act      = failed_act;

u = T.Properties.VariableUnits;
u(end-15:end) = {'kWh', '', 's', '', '', '', '', ...
                 's', 'V', 'V', 'V', '', 'A', '', '', ''};
T.Properties.VariableUnits = u;

% --- Energia wymagana zasobnika dla czasow trwania awarii ---
durs = R(1).fault_durations_min;
for q = 1:numel(durs)
    vE  = nan(n, 1);
    vEn = nan(n, 1);
    for k = 1:n
        if numel(R(k).E_req_kWh) >= q
            vE(k)  = R(k).E_req_kWh(q);
            vEn(k) = R(k).E_n_req_kWh(q);
        end
    end
    T.(sprintf('E_req_%dmin', durs(q)))   = vE;
    T.(sprintf('E_n_req_%dmin', durs(q))) = vEn;
end

T = sortrows(T, {'group', 'case_id', 'state', 'config', ...
                 'headway_min', 'v_kmh', 'I_train'});

end

function v = getNum(r, f)
if isfield(r, f) && ~isempty(r.(f))
    v = r.(f);
else
    v = NaN;
end
end

function s = getStr(r, f)
if isfield(r, f) && ~isempty(r.(f))
    s = char(r.(f));
else
    s = '';
end
end
