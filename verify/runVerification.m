function V = runVerification(T, O, out_dir)
%RUNVERIFICATION Przeprowadzenie pelnej weryfikacji modelu.
%
%   V = RUNVERIFICATION(T, O, out_dir) wykonuje cztery proby sprawdzajace
%   opisane w sek:weryfikacja_modelu i zestawia ich wyniki.
%
%   Uklad prob odpowiada zasadzie przyjetej w normie PN-EN 50641, zgodnie
%   z ktora narzedzie obliczeniowe powinno zostac sprawdzone zarowno pod
%   wzgledem poprawnosci implementacji przyjetego modelu, jak i pod
%   wzgledem zgodnosci wynikow z wielkosciami odniesienia.
%
%   Proby:
%     1. Porownanie z rozwiazaniem analitycznym (ANALYTICALCASE)
%     2. Sprawdzenie bilansu energii (ENERGYBALANCE)
%     3. Badanie wplywu dyskretyzacji (DISCRETISATIONSTUDY)
%     4. Porownanie z wynikami publikowanymi (LITERATURECHECK)
%
%   Proby 1 i 2 maja charakter rozstrzygajacy: ich niepowodzenie oznacza
%   blad implementacji i uniemozliwia wykorzystanie wynikow. Proba 3 nie
%   jest rozstrzygajaca, lecz sluzy doborowi krokow dyskretyzacji. Proba
%   4 wymaga uprzedniego uzupelnienia wartosci odniesienia i do tego czasu
%   pozostaje nieprzeprowadzona.
%
%   Argument T jest tablica wynikow z COLLECTRESULTS; przy wartosci pustej
%   proby 2 i 4 sa pomijane.
%
%   Zobacz tez: ANALYTICALCASE, ENERGYBALANCE, DISCRETISATIONSTUDY,
%   LITERATURECHECK

if nargin < 1
    T = [];
end
if nargin < 2 || isempty(O)
    O = sim_options();
end
if nargin < 3 || isempty(out_dir)
    out_dir = O.out_dir;
end
if ~exist(out_dir, 'dir')
    mkdir(out_dir);
end

fprintf('\n');
fprintf('================================================\n');
fprintf(' WERYFIKACJA MODELU OBLICZENIOWEGO\n');
fprintf('================================================\n');

V.timestamp = datestr(now, 'yyyy-mm-dd HH:MM:SS'); %#ok<TNOW1,DATST>

% ---------------------------------------------------------------
% Proba 0: wrazliwosc R_p na dane niepewne (informacyjnie)
% ---------------------------------------------------------------
V.sensitivityRp = sensitivityRp(O, true);

% ---------------------------------------------------------------
% Proba 1: rozwiazanie analityczne
% ---------------------------------------------------------------
V.analytical = analyticalCase(O, true);

% ---------------------------------------------------------------
% Proba 2: bilans energii
% ---------------------------------------------------------------
if ~isempty(T)
    % energyBalance operuje na tablicy struktur wynikow; przy podanej
    % tabeli odtwarzany jest minimalny zestaw wymaganych pol.
    V.balance = balanceFromTable(T, O.tol_balance);
else
    V.balance = [];
    fprintf(['\n=== energyBalance ===\nPominieto: brak tablicy ' ...
             'wynikow.\n\n']);
end

% ---------------------------------------------------------------
% Proba 3: dyskretyzacja
% ---------------------------------------------------------------
V.discret = discretisationStudy(O, true);

% ---------------------------------------------------------------
% Proba 4: porownanie z literatura
% ---------------------------------------------------------------
V.literature = literatureCheck(T, true);

% ---------------------------------------------------------------
% Zestawienie zbiorcze
% ---------------------------------------------------------------
fprintf('================================================\n');
fprintf(' ZESTAWIENIE ZBIORCZE\n');
fprintf('================================================\n');

fprintf('Proba 1 (analityczna, rozstrzygajaca): %s\n', ...
        stat(V.analytical.ok));

if isempty(V.balance)
    fprintf('Proba 2 (bilans energii, rozstrzygajaca): POMINIETA\n');
else
    fprintf('Proba 2 (bilans energii, rozstrzygajaca): %s\n', ...
            stat(V.balance.ok));
end

fprintf('Proba 3 (dyskretyzacja): zalecane dl = %.1f m, dt = %.2f s\n', ...
        V.discret.dl_rec, V.discret.dt_rec);

if isempty(V.literature.ok)
    fprintf('Proba 4 (literatura): NIEPRZEPROWADZONA\n');
else
    fprintf('Proba 4 (literatura): %s\n', stat(V.literature.ok));
end

decisive = V.analytical.ok;
if ~isempty(V.balance)
    decisive = decisive && V.balance.ok;
end
V.ok = decisive;

fprintf('\n');
if V.ok
    fprintf('Proby rozstrzygajace zakonczone wynikiem pozytywnym.\n');
else
    fprintf(['UWAGA: proba rozstrzygajaca zakonczona wynikiem ' ...
             'negatywnym.\nWynikow modelu nie nalezy wykorzystywac do ' ...
             'czasu usuniecia przyczyny.\n']);
end

if isempty(V.literature.ok)
    fprintf(['\nWeryfikacja jest niepelna: nie przeprowadzono ' ...
             'porownania z wynikami\npublikowanymi. Nie wykonano ' ...
             'rowniez walidacji w oparciu o dane pomiarowe,\nwymaganej ' ...
             'przez norme PN-EN 50641 dla pelnej walidacji narzedzia.\n']);
end
fprintf('================================================\n\n');

% ---------------------------------------------------------------
% Zapis raportu
% ---------------------------------------------------------------
fpath = fullfile(out_dir, 'raport_weryfikacji.txt');
writeReport(fpath, V);
fprintf('Raport zapisano w pliku %s\n\n', fpath);
V.report_file = fpath;

% ---------------------------------------------------------------
% Tabele i rysunki dla rozdzialu
% ---------------------------------------------------------------
V.table_file = writeAnalyticalTable(out_dir, V.analytical);
V.table_file_lit = writeLiteratureTable(out_dir, V.literature);
V.table_file_rp = writeSensitivityTable(out_dir, V.sensitivityRp);

try
    V.fig_discret = plotDiscretisation(V.discret, out_dir);
catch ME
    warning('runVerification:figureFailed', ...
            'Nie utworzono rysunku zbieznosci: %s', ME.message);
    V.fig_discret = '';
end

try
    V.fig_rp = plotSensitivityRp(V.sensitivityRp, out_dir);
catch ME
    warning('runVerification:figureFailed', ...
            'Nie utworzono rysunku wrazliwosci R_p: %s', ME.message);
    V.fig_rp = '';
end

end

% ===============================================================
function fpath = writeLiteratureTable(out_dir, Lit)
%WRITELITERATURETABLE Eksport tabeli tab:weryfikacja_literatura.
%
%   Kolumna funkcji zasobnika wynika z zasady doboru wielkosci
%   porownawczych opisanej w sek:weryfikacja_literatura: kazde
%   odniesienie zestawiane jest wylacznie z wielkosciami dotyczacymi
%   funkcji, ktora realizuje uklad opisany w tym odniesieniu.
%
%   Pozycje nieuzupelnione zapisywane sa jako kreski, aby tabela dala
%   sie zlozyc przed zakonczeniem weryfikacji zrodel, a jednoczesnie
%   brak danych byl widoczny.

fpath = fullfile(out_dir, 'tab_weryfikacja_literatura.tex');
fid = fopen(fpath, 'w', 'n', 'UTF-8');
if fid < 0
    warning('runVerification:cannotWrite', ...
            'Nie mozna zapisac pliku %s.', fpath);
    fpath = '';
    return
end

fprintf(fid, '%% Plik wygenerowany automatycznie przez runVerification.m\n');
fprintf(fid, '\\begin{table}[htbp]\n  \\centering\n');
fprintf(fid, ['  \\caption{Porównanie wyników modelu z~danymi ' ...
              'publikowanymi}\n']);
fprintf(fid, '  \\label{tab:weryfikacja_literatura}\n');
fprintf(fid, '  \\small\n  \\setlength{\\tabcolsep}{4pt}\n');
fprintf(fid, ['  \\begin{tabular}{>{\\raggedright\\arraybackslash}p{0.34\\textwidth}' ...
              '>{\\raggedright\\arraybackslash}p{0.17\\textwidth}' ...
              '>{\\centering\\arraybackslash}p{0.08\\textwidth}' ...
              '>{\\centering\\arraybackslash}p{0.13\\textwidth}' ...
              '>{\\centering\\arraybackslash}p{0.08\\textwidth}}\n' ...
              '    \\hline\n']);
fprintf(fid, ['    Wielkość & Funkcja zasobnika & Model & ' ...
              'Dane publikowane & Źródło \\\\\n    \\hline\n']);

for k = 1:numel(Lit.ref)
    r = Lit.ref(k);

    j = find(strcmp({Lit.model.name}, r.name), 1);
    if isempty(j)
        v_model = '---';
    else
        v_model = pl(Lit.model(j).value, 3);
    end

    if any(isnan(r.range))
        v_ref = '---';
    else
        if r.range(1) == r.range(2)
            v_ref = pl(r.range(1), 2);
        else
            v_ref = sprintf('%s--%s', pl(r.range(1), 2), pl(r.range(2), 2));
        end
    end

    if isfield(r, 'label') && ~isempty(r.label)
        name_tex = r.label;
    else
        name_tex = r.name;
    end
    if isfield(r, 'func_pl') && ~isempty(r.func_pl)
        func_tex = r.func_pl;
    else
        func_tex = r.func;
    end

    fprintf(fid, '    %s & %s & %s & %s & \\cite{%s} \\\\\n', ...
            name_tex, func_tex, v_model, v_ref, r.src);
    % Linia pomiedzy wierszami: nazwy wielkosci lamia sie na kilka linii
    if k < numel(Lit.ref)
        fprintf(fid, '    \\hline\n');
    end
end

fprintf(fid, '    \\hline\n  \\end{tabular}\n\\end{table}\n');
fclose(fid);
end

% ===============================================================
function fpath = writeSensitivityTable(out_dir, S)
%WRITESENSITIVITYTABLE Eksport tabeli tab:wrazliwosc_rp.
%
%   Tabela zawiera R_p przyjeta kazdej podstacji oraz zmiane wzgledna R_p
%   w procentach dla kazdego odstepstwa danych wejsciowych badanego przez
%   SENSITIVITYRP. Wariant nie dotyczacy danej podstacji zapisywany jest
%   jako kreska. Postac wzoru (4) dotyczy wylacznie transformacji
%   dwustopniowej, a moc zwarciowa 110 kV wylacznie jednostopniowej;
%   podstacje jednostopniowe rozpoznawane sa po wyznaczonej wartosci
%   Rp_szw_lo.

fpath = fullfile(out_dir, 'tab_wrazliwosc_rp.tex');
if isempty(S)
    fpath = '';
    return
end
fid = fopen(fpath, 'w', 'n', 'UTF-8');
if fid < 0
    warning('runVerification:cannotWrite', ...
            'Nie mozna zapisac pliku %s.', fpath);
    fpath = '';
    return
end

n = numel(S);
fprintf(fid, '%% Plik wygenerowany automatycznie przez runVerification.m\n');
fprintf(fid, '\\begin{table}[htbp]\n  \\centering\n');
fprintf(fid, ['  \\caption{Rezystancja wewnętrzna podstacji i~jej ' ...
              'zmiana w~próbie wrażliwości}\n']);
fprintf(fid, '  \\label{tab:wrazliwosc_rp}\n  \\small\n');
fprintf(fid, '  \\begin{tabular}{l%s}\n    \\hline\n', repmat('c', 1, n));

fprintf(fid, '    Wariant');
for k = 1:n
    fprintf(fid, ' & %s', stackName(ptName(S(k).name)));
end
fprintf(fid, ' \\\\\n    \\hline\n');

fprintf(fid, '    $R_{\\mathrm{p}}$ przyjęta');
for k = 1:n
    fprintf(fid, ' & %s~$\\Omega$', pl(S(k).Rp_ref, 4));
end
fprintf(fid, ' \\\\\n    \\hline\n');
fprintf(fid, ['    \\multicolumn{%d}{l}{\\textit{Zmiana $R_{\\mathrm{p}}$ ' ...
              'względem wartości przyjętej}} \\\\\n'], n + 1);

rows = { ...
    'kabel SN i~linia 110~kV $\times 0{,}5$', 'Rp_line_lo', false; ...
    'kabel SN i~linia 110~kV $\times 2$',     'Rp_line_hi', false; ...
    '$S_{\mathrm{zw}}$ sieci 110~kV 300~MVA', 'Rp_szw_lo',  false; ...
    '$S_{\mathrm{zw}}$ sieci 110~kV 3000~MVA','Rp_szw_hi',  false; ...
    'alternatywna postać $U_{\mathrm{d0}}$',  'Rp_f4alt',   true;  ...
    'prostownik 6-pulsowy',                   'Rp_6p',      false};

for r = 1:size(rows, 1)
    fprintf(fid, '    %s', rows{r, 1});
    for k = 1:n
        v = S(k).(rows{r, 2});
        if rows{r, 3} && ~isnan(S(k).Rp_szw_lo)
            v = NaN;    % wzor (4) nie dotyczy transformacji jednostopniowej
        end
        fprintf(fid, ' & %s', pctCell(v, S(k).Rp_ref));
    end
    fprintf(fid, ' \\\\\n');
end

fprintf(fid, '    \\hline\n  \\end{tabular}\n\n');
fprintf(fid, ['  \\vspace{1mm}\n  {\\footnotesize Kreska oznacza ' ...
              'wariant nie dotyczący danej podstacji.}\n']);
fprintf(fid, '\\end{table}\n');
fclose(fid);
end

% ===============================================================
function s = pctCell(a, b)
%PCTCELL Zmiana wzgledna w procentach do komorki tabeli LaTeX.
if isnan(a)
    s = '---';
    return
end
d = 100 * (a - b) / b;
if abs(d) < 0.05
    s = '$<0{,}1$~\%';
else
    s = ['$' strrep(sprintf('%+.1f', d), '.', '{,}') '$~\%'];
end
end

% ===============================================================
function s = ptName(code)
%PTNAME Pelna nazwa podstacji na podstawie skrotu uzywanego w modelu.
names = struct('PLA', 'PT Pląskowice', 'SZR', 'PT Szreniawa', ...
               'OLE', 'PT Oleszno',    'LAC', 'PT Łachów');
c = upper(strtrim(code));
if isfield(names, c)
    s = names.(c);
else
    s = code;
end
end

% ===============================================================
function s = stackName(name)
%STACKNAME Nazwa obiektu w naglowku tabeli, lamana po pierwszej spacji.
k = find(name == ' ', 1);
if isempty(k)
    s = name;
else
    s = ['\shortstack{' name(1:k-1) '\\' name(k+1:end) '}'];
end
end

% ===============================================================
function bal = balanceFromTable(T, tol)
%BALANCEFROMTABLE Kontrola bilansu na podstawie tabeli wynikow.

err = T.balance_err;
bal.err = err;
bal.ids = T.id;
bal.tol = tol;

[bal.err_max, k] = max(err);
if isempty(k) || isnan(bal.err_max)
    bal.err_max  = NaN;
    bal.id_worst = NaN;
else
    bal.id_worst = T.id(k);
end

fail = err > tol;
bal.n_fail  = sum(fail);
bal.id_fail = T.id(fail);
bal.ok      = bal.n_fail == 0;

fprintf('\n=== energyBalance ===\n');
fprintf('Wariantow sprawdzonych:      %d\n', height(T));
fprintf('Tolerancja:                  %.1e\n', tol);
fprintf('Najwiekszy blad wzgledny:    %.2e (wariant %d)\n', ...
        bal.err_max, bal.id_worst);
fprintf('Wariantow przekraczajacych:  %d\n', bal.n_fail);
if ~bal.ok
    fprintf('Numery wariantow: %s\n', mat2str(bal.id_fail(:)'));
end
fprintf('\n');
end

% ===============================================================
function fpath = writeAnalyticalTable(out_dir, A)
%WRITEANALYTICALTABLE Eksport tabeli tab:weryfikacja_analityczna.

fpath = fullfile(out_dir, 'tab_weryfikacja_analityczna.tex');
fid = fopen(fpath, 'w', 'n', 'UTF-8');
if fid < 0
    warning('runVerification:cannotWrite', ...
            'Nie mozna zapisac pliku %s.', fpath);
    fpath = '';
    return
end

fprintf(fid, '%% Plik wygenerowany automatycznie przez runVerification.m\n');
fprintf(fid, '\\begin{table}[htbp]\n  \\centering\n');
fprintf(fid, ['  \\caption{Porównanie wyników modelu z~rozwiązaniem ' ...
              'analitycznym}\n']);
fprintf(fid, '  \\label{tab:weryfikacja_analityczna}\n');
fprintf(fid, '  \\begin{tabular}{ccccc}\n    \\hline\n');
fprintf(fid, ['    $x$, km & $\\Delta U$ analit., V & ' ...
              '$\\Delta U$ model, V & Błąd bezwzgl., V & ' ...
              'Błąd wzgl. \\\\\n    \\hline\n']);

for k = 1:numel(A.A.dl)
    if abs(A.A.dl_req(k) - 250) > 1e-6
        continue    % w tabeli zamieszczono wyniki dla kroku docelowego
    end
    ea = A.A.dU_num(k) - A.A.dU_ana(k);
    fprintf(fid, '    %s & %s & %s & %s & %s \\\\\n', ...
        pl(A.A.x_km(k), 2), pl(A.A.dU_ana(k), 3), ...
        pl(A.A.dU_num(k), 3), pl(ea, 4), sci(A.A.err_rel(k)));
end

fprintf(fid, '    \\hline\n  \\end{tabular}\n\\end{table}\n');
fclose(fid);
end

% ===============================================================
function writeReport(fpath, V)
%WRITEREPORT Zapis raportu weryfikacji w postaci tekstowej.

fid = fopen(fpath, 'w', 'n', 'UTF-8');
if fid < 0
    warning('runVerification:cannotWriteReport', ...
            'Nie mozna zapisac raportu %s.', fpath);
    return
end

fprintf(fid, 'RAPORT WERYFIKACJI MODELU\n');
fprintf(fid, 'Data: %s\n\n', V.timestamp);

writeSensitivity(fid, V.sensitivityRp);

fprintf(fid, 'PROBA 1: porownanie z rozwiazaniem analitycznym\n');
fprintf(fid, '  najwiekszy blad wzgledny: %.3e\n', V.analytical.A.err_max);
fprintf(fid, '  tolerancja:               %.1e\n', V.analytical.A.tol);
fprintf(fid, '  rzad zbieznosci (proba B):%.2f\n', ...
        V.analytical.B.order_mean);
fprintf(fid, '  wynik: %s\n\n', stat(V.analytical.ok));

fprintf(fid, 'PROBA 2: bilans energii\n');
if isempty(V.balance)
    fprintf(fid, '  pominieta (brak tablicy wynikow)\n\n');
else
    fprintf(fid, '  najwiekszy blad wzgledny: %.3e\n', V.balance.err_max);
    fprintf(fid, '  wariantow niezgodnych:    %d\n', V.balance.n_fail);
    fprintf(fid, '  wynik: %s\n\n', stat(V.balance.ok));
end

fprintf(fid, 'PROBA 3: wplyw dyskretyzacji\n');
fprintf(fid, '  rzad zbieznosci U_min:  %.2f\n', V.discret.order_U);
fprintf(fid, '  rzad zbieznosci strat:  %.2f\n', V.discret.order_E);
fprintf(fid, '  zalecany krok dl:       %.1f m\n', V.discret.dl_rec);
fprintf(fid, '  zalecany krok dt:       %.2f s\n\n', V.discret.dt_rec);

fprintf(fid, 'PROBA 4: porownanie z literatura\n');
if isempty(V.literature.ok)
    fprintf(fid, '  NIEPRZEPROWADZONA - brak wartosci odniesienia\n');
    fprintf(fid, '  uzupelnic funkcje referenceValues w literatureCheck.m\n\n');
else
    fprintf(fid, '  uzupelnionych pozycji: %d\n', V.literature.n_filled);
    fprintf(fid, '  wynik: %s\n\n', stat(V.literature.ok));
end

fprintf(fid, 'OGRANICZENIA WERYFIKACJI\n');
fprintf(fid, ['  Nie wykonano walidacji w oparciu o dane pomiarowe ' ...
              'z rzeczywistego\n  ukladu zasilania. Pelna walidacja ' ...
              'narzedzia w rozumieniu normy\n  PN-EN 50641 wymagalaby ' ...
              'porownania z zarejestrowanymi przebiegami\n  pradow ' ...
              'podstacji na odcinku o znanym rozkladzie jazdy.\n']);

fclose(fid);
end

% ===============================================================
function writeSensitivity(fid, S)
%WRITESENSITIVITY Zapis wynikow proby wrazliwosci R_p do raportu.
%   Te same wielkosci, ktore SENSITIVITYRP wypisuje w oknie polecen:
%   R_p przyjeta oraz zmiana wzgledna R_p w procentach dla kazdego
%   z rozpatrywanych odstepstw danych wejsciowych.

fprintf(fid, 'PROBA 0: wrazliwosc R_p na dane niepewne (informacyjnie)\n');
if isempty(S)
    fprintf(fid, '  brak wynikow\n\n');
    return
end

fprintf(fid, '  %-12s %9s %11s %11s %11s %11s %10s %9s\n', 'PT', ...
        'R_p, Ohm', 'linie x0,5', 'linie x2', 'Szw 300', 'Szw 3000', ...
        'wzor (4)', '6-puls.');
d_max = 0;
for k = 1:numel(S)
    d = [relPct(S(k).Rp_line_lo, S(k).Rp_ref), ...
         relPct(S(k).Rp_line_hi, S(k).Rp_ref), ...
         relPct(S(k).Rp_szw_lo,  S(k).Rp_ref), ...
         relPct(S(k).Rp_szw_hi,  S(k).Rp_ref), ...
         relPct(S(k).Rp_f4alt,   S(k).Rp_ref), ...
         relPct(S(k).Rp_6p,      S(k).Rp_ref)];
    fprintf(fid, ['  %-12s %9.4f %+10.1f%% %+10.1f%% %+10.1f%% ' ...
                  '%+10.1f%% %+9.1f%% %+8.1f%%\n'], ...
            S(k).name, S(k).Rp_ref, d(1), d(2), d(3), d(4), d(5), d(6));
    d_max = max(d_max, max(abs(d(~isnan(d)))));
end
fprintf(fid, '  (zmiana wzgledem R_p przyjetej; NaN - nie dotyczy)\n');
fprintf(fid, '  najwieksza zmiana bezwzgledna: %.1f%%\n\n', d_max);
end

% ===============================================================
function r = relPct(a, b)
%RELPCT Zmiana wzgledna a wzgledem b w procentach.
r = 100 * (a - b) / b;
end

% ===============================================================
function s = stat(ok)
if isempty(ok)
    s = 'NIEPRZEPROWADZONA';
elseif ok
    s = 'ZGODNY';
else
    s = 'NIEZGODNY';
end
end

% ===============================================================
function s = pl(v, nd)
%PL Liczba z przecinkiem jako separatorem dziesietnym.
s = strrep(sprintf('%.*f', nd, v), '.', ',');
end

% ===============================================================
function s = sci(v)
%SCI Zapis wykladniczy w notacji LaTeX.
if v == 0
    s = '0';
    return
end
e = floor(log10(abs(v)));
m = v / 10^e;
s = sprintf('$%s \\cdot 10^{%d}$', strrep(sprintf('%.2f', m), '.', ','), e);
end
