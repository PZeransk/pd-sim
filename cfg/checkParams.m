function report = checkParams(verbose, O)
%CHECKPARAMS Kontrola spojnosci parametrow i wykaz wartosci niezweryfikowanych.
%
%   report = CHECKPARAMS() sprawdza pliki konfiguracyjne i zwraca
%   strukture z wykazem stwierdzonych problemow.
%   report = CHECKPARAMS(verbose, O) przy verbose = true wypisuje raport;
%   O to opcje obliczen (SIM_OPTIONS), od ktorych zalezy interpretacja
%   danych sieci.
%
%   Funkcja realizuje dwa zadania:
%     1. kontrole spojnosci wymiarow i zakresow parametrow;
%     2. wykaz wartosci oznaczonych jako niezweryfikowane, ktore nalezy
%        potwierdzic przed wykorzystaniem wynikow w pracy.
%
%   Dodatkowo wypisywane sa wyznaczone rezystancje wewnetrzne podstacji,
%   poniewaz sa one wielkoscia posrednia, ktorej poprawnosc warto
%   sprawdzic przed uruchomieniem pelnej macierzy wariantow.
%
%   Zobacz tez: NET_PARAMS, SUBSTATION_RP, STORAGE_PARAMS

if nargin < 1
    verbose = true;
end
if nargin < 2 || isempty(O)
    O = sim_options();
end

report.errors      = {};
report.warnings    = {};
report.unverified  = {};

N = net_params(O.net);
L = norm_limits(O.line_category);
S = storage_params();
C = catenary_types();

% ---------------------------------------------------------------
% Wartosci niezweryfikowane
% ---------------------------------------------------------------
report = scanUnverified(report, L, 'norm_limits');
report = scanUnverified(report, N, 'net_params');
report = scanUnverified(report, S, 'storage_params');
for k = 1:numel(C)
    report = scanUnverified(report, C(k), sprintf('catenary_types(%s)', C(k).name));
end
Ty = substation_types();
report = scanUnverified(report, Ty(1), 'substation_types (wszystkie typy)');
V = rolling_stock();
for k = 1:numel(V)
    report = scanUnverified(report, V(k), sprintf('rolling_stock(%s)', V(k).name));
end
% Klasy przeciazalnosci zespolow faktycznie wystepujacych na odcinku
used_types = unique({N.pt.type});
for k = 1:numel(used_types)
    Tk = Ty(strcmp({Ty.name}, used_types{k}));
    [~, oc] = overload_classes(Tk.cls);
    if ~oc.verified
        report.unverified{end+1} = sprintf('overload_classes(%s, %s) -- %s', ...
            Tk.cls, used_types{k}, oc.src);
    end
end

% ---------------------------------------------------------------
% Rezystancje wewnetrzne podstacji
% ---------------------------------------------------------------
report.Rp = struct('name', {}, 'Rp', {}, 'U0p', {}, 'Szw', {});
U0p_all = zeros(1, numel(N.pt));
for k = 1:numel(N.pt)
    try
        r = substation_Rp(N.pt(k), N.pt(k).n_units, O.net);
    catch ME
        report.errors{end+1} = sprintf('substation_Rp(%s): %s', ...
                                       N.pt(k).name, ME.message);
        continue
    end
    report.Rp(end+1) = struct('name', N.pt(k).name, 'Rp', r.Rp, ...
                              'U0p', r.U0p, 'Szw', r.Szw);
    U0p_all(k) = r.U0p;
    if r.Rp <= 0 || r.Rp > 0.5
        report.warnings{end+1} = sprintf( ...
            'Podstacja %s: R_p = %.4f Ohm poza zakresem typowym.', ...
            N.pt(k).name, r.Rp);
    end
end

% ---------------------------------------------------------------
% Kontrole spojnosci
% ---------------------------------------------------------------
if any(U0p_all > L.Umax1)
    report.warnings{end+1} = sprintf( ...
        ['Napiecie jalowe podstacji przekracza Umax1 = %.0f V; ' ...
         'sprawdz zgodnosc z PN-EN 50163.'], L.Umax1);
end

if strcmpi(O.net.U0_source, 'table')
    report.warnings{end+1} = ['U0 wg tabeli 1 (PD-17: 3560 V, PD-16: ' ...
        '3475 V) - rozne napiecia jalowe sasiednich podstacji powoduja ' ...
        'przeplyw wyrownawczy i blokowanie podstacji o nizszym U0.'];
end

U0_nb = min(U0p_all(U0p_all > 0));
if ~isempty(U0_nb) && S.U_chg >= U0_nb
    report.errors{end+1} = sprintf( ...
        ['storage_params.U_chg = %.0f V >= najnizsze U0'' = %.0f V; ' ...
         'zasobnik nie bedzie doladowywany z sieci.'], S.U_chg, U0_nb);
elseif ~isempty(U0_nb) && S.U_chg_full > U0_nb
    report.warnings{end+1} = sprintf( ...
        ['storage_params.U_chg_full = %.0f V > U0'' = %.0f V; pelna ' ...
         'moc ladowania nie zostanie osiagnieta.'], S.U_chg_full, U0_nb);
end

if S.U_dis <= L.Umin1
    report.warnings{end+1} = sprintf( ...
        ['storage_params.U_dis = %.0f V <= Umin1 = %.0f V; ' ...
         'zasobnik zacznie dzialac dopiero po naruszeniu normy.'], ...
        S.U_dis, L.Umin1);
end

if S.soc_init < S.soc_min || S.soc_init > S.soc_max
    report.errors{end+1} = 'storage_params.soc_init poza zakresem roboczym.';
end

if ~any(strcmp({N.ks.name}, O.ks_host))
    report.errors{end+1} = sprintf('sim_options.ks_host = %s nie jest kabina.', ...
                                   O.ks_host);
end

if any(O.fault_durations_min * 60 > O.t_horizon + 1e-9)
    report.warnings{end+1} = ['Czesc czasow fault_durations_min ' ...
        'przekracza horyzont t_horizon; wymagana energia zostanie dla ' ...
        'nich ekstrapolowana z bilansu ostatniego okresu ruchu.'];
end

v_max = 200 / 3.6;
if O.dl < v_max * O.dt
    report.errors{end+1} = sprintf( ...
        ['sim_options: naruszony warunek dyskretyzacji ' ...
         'dl >= v_max*dt (%.0f < %.0f m).'], O.dl, v_max * O.dt);
end

% ---------------------------------------------------------------
% Raport
% ---------------------------------------------------------------
report.ok = isempty(report.errors);

if verbose
    fprintf('\n=== checkParams ===\n');
    fprintf('Rezystancje wewnetrzne podstacji (N = liczba zespolow wg danych):\n');
    for k = 1:numel(report.Rp)
        fprintf('  %-4s  R_p = %.4f Ohm   U0'' = %.1f V   S_zw = %.0f MVA\n', ...
                report.Rp(k).name, report.Rp(k).Rp, report.Rp(k).U0p, ...
                report.Rp(k).Szw / 1e6);
    end
    fprintf('\n');

    if isempty(report.errors)
        fprintf('Bledy:              brak\n');
    else
        fprintf('Bledy (%d):\n', numel(report.errors));
        for k = 1:numel(report.errors)
            fprintf('  [BLAD] %s\n', report.errors{k});
        end
    end

    if ~isempty(report.warnings)
        fprintf('Ostrzezenia (%d):\n', numel(report.warnings));
        for k = 1:numel(report.warnings)
            fprintf('  [OSTRZ] %s\n', report.warnings{k});
        end
    end

    fprintf('\nWartosci niezweryfikowane (%d):\n', numel(report.unverified));
    for k = 1:numel(report.unverified)
        fprintf('  [!] %s\n', report.unverified{k});
    end
    fprintf(['\nWyniki uzyskane przy wartosciach niezweryfikowanych nie ' ...
             'moga byc\nwykorzystane w pracy bez potwierdzenia tych ' ...
             'wartosci w zrodle.\n\n']);
end

end

% ===============================================================
function report = scanUnverified(report, S, name)
%SCANUNVERIFIED Zebranie pol oznaczonych jako niezweryfikowane.
if ~isfield(S, 'verified') || isempty(S.verified)
    return
end

flds = fieldnames(S.verified);
for k = 1:numel(flds)
    if ~S.verified.(flds{k})
        src = '(brak opisu zrodla)';
        if isfield(S, 'src') && isfield(S.src, flds{k})
            src = S.src.(flds{k});
        end
        report.unverified{end+1} = sprintf('%s.%s -- %s', ...
            name, flds{k}, src);
    end
end
end
