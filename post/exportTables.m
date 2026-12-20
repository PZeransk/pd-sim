function files = exportTables(T, R, O)
%EXPORTTABLES Eksport wynikow studium przypadku do tabel LaTeX.
%
%   files = EXPORTTABLES(T, R, O) zapisuje w katalogu O.out_dir tabele
%   wynikow gotowe do dolaczenia w rozdziale symulacyjnym:
%
%     tab:wyniki_ruch_odniesienia - wszystkie stany i konfiguracje przy
%                                   przypadku ruchu odniesienia
%                                   (O.ref_traffic)
%     tab:wyniki_zbiorcze         - wartosci skrajne w calej macierzy
%                                   ruchu dla kazdego stanu/konfiguracji
%     tab:obciazalnosc_odcinka    - najwiekszy dopuszczalny prad pociagu
%                                   (FINDMAXCURRENT)
%     tab:bilans_energii          - bilans energii przy ruchu odniesienia
%     tab:dobor_zasobnika         - moc i energia zasobnika (SIZINGBOUNDARY)
%     tab:ocena_tsi               - zestawienie kryteriow briefu (rozdz. 6)
%                                   i ich odwzorowania w modelu
%     tab:czasy_obliczen          - naklad obliczeniowy (zapisywana
%                                   tylko po wykonaniu wszystkich grup)
%     tab:porownanie_odbiornika   - odbiornik pradu stalego a odbiornik
%                                   mocy stalej (COMPARELOADMODELS),
%                                   wraz z szablonem akapitu
%                                   txt_porownanie_odbiornika.tex
%
%   Tabele danych wejsciowych generuje EXPORTINPUTTABLES. Wartosci
%   liczbowe zapisywane sa z przecinkiem dziesietnym.
%
%   Zobacz tez: COLLECTRESULTS, FINDMAXCURRENT, SIZINGBOUNDARY

out_dir = O.out_dir;
if ~exist(out_dir, 'dir')
    mkdir(out_dir);
end

files = {};
L = norm_limits(O.line_category);

combos = { ...
    'a', 'N',     'A'; ...
    'b', 'F-SZR', 'A'; ...
    'b', 'F-MLA', 'A'; ...
    'b', 'F-OLE', 'A'; ...
    'c', 'F-SZR', 'C'; ...
    'c', 'F-SZR', 'B'; ...
    'c', 'F-OLE', 'C'; ...
    'c', 'F-OLE', 'B'};

main = T(T.group == "main", :);

% ===============================================================
% Tabela: ruch odniesienia
% ===============================================================
if height(main) > 0
    rows = {};
    for a = 1:size(combos, 1)
        k = find(main.case_id == combos{a, 1} & main.state == combos{a, 2} & ...
                 main.config == combos{a, 3} & main.scenario == O.ref_traffic, 1);
        if isempty(k)
            continue
        end
        lbl = variantLabel(combos{a, :});
        rows{end+1} = sprintf('%s & %s & %s & %s & %s (%s) & %s & %s \\\\', ...
            lbl, num2tex(main.U_min(k), 0), num2tex(main.U_use_train(k), 0), ...
            num2tex(main.U_use_zone(k), 0), num2tex(main.k_sub_max(k), 2), ...
            char(main.sub_worst(k)), num2tex(main.I_cat_rms(k), 0), ...
            verdictTex(main(k, :)));  %#ok<AGROW>
    end
    note = sprintf(['Ruch odniesienia: %s. Wartości graniczne: ' ...
        '$U_{\\mathrm{min2}} = %s$~V, $U_{\\mathrm{u,śr}} \\geq %s$~V ' ...
        '(pociąg i~strefa). $k$ -- krotność prądu najbardziej obciążonej ' ...
        'podstacji względem znamionowego. $U_{\\mathrm{u,śr}}$ poc. ' ...
        'i~strefy -- najmniejsza wartość spośród pociągów i~stref ' ...
        'zasilania w~całym horyzoncie obliczeń.'], ...
        trafficTex(O.ref_traffic), num2tex(L.Umin2, 0), num2tex(L.Uuse_train, 0));
    files{end+1} = writeTable(out_dir, 'tab_wyniki_ruch_odniesienia.tex', ...
        ['Wyniki dla stanu normalnego oraz wyłączeń obiektów bez ' ...
         'zasobnika i~z~zasobnikiem przy ruchu odniesienia'], ...
        'tab:wyniki_ruch_odniesienia', ...
        ['>{\raggedright\arraybackslash}p{0.28\textwidth}' ...
         repmat('>{\centering\arraybackslash}p{0.075\textwidth}', 1, 3) ...
         '>{\centering\arraybackslash}p{0.12\textwidth}' ...
         '>{\centering\arraybackslash}p{0.07\textwidth}' ...
         '>{\raggedright\arraybackslash}p{0.14\textwidth}'], ...
        ['Przypadek & $U_{\mathrm{min}}$, V & $U_{\mathrm{u,śr}}$ ' ...
         'poc., V & $U_{\mathrm{u,śr}}$ strefy, V & $k$ & ' ...
         '$I_{\mathrm{sj,sk}}$, A & Ocena \\'], rows, note);
end

% ===============================================================
% Tabela: wartosci skrajne w calej macierzy ruchu
% ===============================================================
if height(main) > 0
    rows = {};
    for a = 1:size(combos, 1)
        sel = main.case_id == combos{a, 1} & main.state == combos{a, 2} & ...
              main.config == combos{a, 3};
        if ~any(sel)
            continue
        end
        s = main(sel, :);
        lbl = variantLabel(combos{a, :});
        rows{end+1} = sprintf('%s & %s & %s & %s & %d/%d \\\\', ...
            lbl, num2tex(min(s.U_min), 0), num2tex(min(s.U_use_train), 0), ...
            num2tex(max(s.k_sub_max), 2), sum(s.pass), height(s)); %#ok<AGROW>
    end
    files{end+1} = writeTable(out_dir, 'tab_wyniki_zbiorcze.tex', ...
        ['Wartości skrajne wielkości ocenianych w~całej macierzy ' ...
         'przypadków ruchu'], ...
        'tab:wyniki_zbiorcze', ...
        '>{\raggedright\arraybackslash}p{0.42\textwidth}cccc', ...
        ['Przypadek & min $U_{\mathrm{min}}$, V & min $U_{\mathrm{u,śr}}$, V ' ...
         '& max $k$ & Zgodnych \\'], rows, ...
        ['Macierz ruchu: następstwo 5, 10, 15~min, prędkość 160 ' ...
         'i~200~km/h, prąd pociągu 800, 1000, 1500, 2000~A.']);
end

% ===============================================================
% Tabela i akapit: porownanie modeli odbiornika
% ===============================================================
Pc = compareLoadModels(T);
if height(Pc) > 0
    files{end+1} = writeLoadModelTable(out_dir, Pc, combos, L);
    files{end+1} = writeLoadModelText(out_dir, Pc, L);
end

% ===============================================================
% Tabela: obciazalnosc odcinka
% ===============================================================
M = findMaxCurrent(T);
if height(M) > 0
    hv = unique(M(:, {'headway_min', 'v_kmh'}), 'rows');
    hdr_parts = {'Przypadek'};
    for q = 1:height(hv)
        hdr_parts{end+1} = sprintf('%g~min\\newline %g~km/h', ...
                                   hv.headway_min(q), hv.v_kmh(q)); %#ok<AGROW>
    end
    rows = {};
    for a = 1:size(combos, 1)
        parts = {variantLabel(combos{a, :})};
        any_row = false;
        for q = 1:height(hv)
            k = find(M.case_id == combos{a, 1} & M.state == combos{a, 2} & ...
                     M.config == combos{a, 3} & ...
                     M.headway_min == hv.headway_min(q) & ...
                     M.v_kmh == hv.v_kmh(q), 1);
            if isempty(k)
                parts{end+1} = '---'; %#ok<AGROW>
            else
                any_row = true;
                if isnan(M.I_max(k))
                    parts{end+1} = '$<$800'; %#ok<AGROW>
                else
                    parts{end+1} = num2tex(M.I_max(k), 0); %#ok<AGROW>
                end
            end
        end
        if any_row
            rows{end+1} = [strjoin(parts, ' & '), ' \\']; %#ok<AGROW>
        end
    end
    files{end+1} = writeTable(out_dir, 'tab_obciazalnosc_odcinka.tex', ...
        ['Największy prąd pociągu, A, przy którym spełnione są ' ...
         'wszystkie kryteria'], ...
        'tab:obciazalnosc_odcinka', ...
        ['>{\raggedright\arraybackslash}p{0.25\textwidth}' ...
         repmat('>{\centering\arraybackslash}p{0.10\textwidth}', 1, height(hv))], ...
        [strjoin(hdr_parts, ' & ') ' \\'], rows, ...
        ['Wartość 2000~A oznacza spełnienie kryteriów w~całym zakresie ' ...
         'prądów przyjętym w~założeniach.']);
end

% ===============================================================
% Tabela: bilans energii przy ruchu odniesienia
% ===============================================================
cols = {'a', 'N', 'A'; 'b', 'F-SZR', 'A'; 'c', 'F-SZR', 'C'; 'c', 'F-SZR', 'B'};
kc = zeros(1, size(cols, 1));
for b = 1:size(cols, 1)
    k = find(main.case_id == cols{b, 1} & main.state == cols{b, 2} & ...
             main.config == cols{b, 3} & main.scenario == O.ref_traffic, 1);
    if ~isempty(k)
        kc(b) = k;
    end
end
if any(kc > 0)
    labels = { ...
        'Energia dostarczona przez podstacje', 'E_sub', 1; ...
        'Energia pobrana przez pociągi',        'E_traction', 1; ...
        'Straty w~sieci i~obwodzie powrotnym',   'E_loss', 1; ...
        'Energia oddana przez zasobnik',         'E_st_dis', 1; ...
        'Energia pobrana przez zasobnik',        'E_st_chg', 1; ...
        'Udział strat, \%',                      'loss_ratio', -1; ...
        'Moc szczytowa podstacji łącznie, MW',   'P_sub_peak', 2};
    rows = cell(size(labels, 1), 1);
    for a = 1:size(labels, 1)
        parts = {labels{a, 1}};
        for b = 1:numel(kc)
            if kc(b) == 0
                parts{end+1} = '---'; %#ok<AGROW>
                continue
            end
            val = main.(labels{a, 2})(kc(b));
            if labels{a, 3} < 0
                parts{end+1} = num2tex(100 * val, 2); %#ok<AGROW>
            else
                parts{end+1} = num2tex(val, labels{a, 3}); %#ok<AGROW>
            end
        end
        rows{a} = [strjoin(parts, ' & '), ' \\'];
    end
    files{end+1} = writeTable(out_dir, 'tab_bilans_energii.tex', ...
        sprintf(['Bilans energii w~horyzoncie %s~min przy ruchu ' ...
                 'odniesienia, kWh (o~ile nie podano inaczej)'], ...
                num2tex(O.t_horizon / 60, 0)), ...
        'tab:bilans_energii', ...
        ['l' repmat('>{\centering\arraybackslash}p{0.11\textwidth}', 1, 4)], ...
        ['Składnik & Stan normalny & Wył. PT Szreniawa & ' ...
         'Zasobnik w~PT & Zasobnik w~KS \\'], rows, ...
        ['Pociągi poruszają się ze stałą prędkością, wobec czego ' ...
         'energia hamowania odzyskowego nie występuje. Zasobnik w~PT ' ...
         'i~w~KS: wyłączenie PT Szreniawa z~zasobnikiem w~miejscu ' ...
         'podstacji albo w~KS Mokry Las.'], false);
end

% ===============================================================
% Tabela: dobor zasobnika
% ===============================================================
B = sizingBoundary(T);
if ~isempty(B)
    durs = B(1).durs;
    rows = {};
    for k = 1:numel(B)
        parts = {stateTex(B(k).state), configTex(B(k).config), ...
                 ctrlTex(B(k).control), sprintf('%g', B(k).headway_min)};
        if ~B(k).required
            % Kreska w kazdej kolumnie zamiast komorki laczonej, aby
            % zachowac ciaglosc wiersza
            parts = [parts, repmat({'---'}, 1, numel(durs) + 2)];
            rows{end+1} = [strjoin(parts, ' & '), ' \\']; %#ok<AGROW>
            continue
        elseif isnan(B(k).P_min)
            parts{end+1} = sprintf('$>$%s', num2tex(max(B(k).P_grid), 1));
        else
            parts{end+1} = num2tex(B(k).P_min, 1);
        end
        for q = 1:numel(durs)
            parts{end+1} = num2tex(B(k).E_n_req_kWh(q), 0); %#ok<AGROW>
        end
        parts{end+1} = num2tex(B(k).dE_period_kWh, 1); %#ok<AGROW>
        rows{end+1} = [strjoin(parts, ' & '), ' \\']; %#ok<AGROW>
    end
    hdr = {'Wyłączona PT', 'Zasobnik', 'Sterowanie', ...
           '$h$, min', '$P_{\mathrm{min}}$, MW'};
    for q = 1:numel(durs)
        hdr{end+1} = sprintf('$E_{\\mathrm{n}}$\\newline %d~min, kWh', durs(q)); %#ok<AGROW>
    end
    hdr{end+1} = '$\Delta E_{\mathrm{okr}}$, kWh';
    S = storage_params('ref', 'reserve');
    Ssup = storage_params('ref', 'support');
    note = sprintf(['Ruch: prąd pociągu 2000~A, prędkość 200~km/h. ' ...
        'Zasobnik: KS -- w~KS Mokry Las, PT -- w~miejscu wyłączonej ' ...
        'podstacji. ' ...
        '$P_{\\mathrm{min}}$ -- najmniejsza moc z~siatki przywracająca ' ...
        'zgodność z~kryteriami K1--K5; $E_{\\mathrm{n}}$ -- pojemność ' ...
        'znamionowa wymagana przy $P_{\\mathrm{min}}$ dla podanego czasu ' ...
        'trwania awarii, przy zakresie SOC %s--%s; ' ...
        '$\\Delta E_{\\mathrm{okr}}$ -- zmiana energii ogniw w~jednym ' ...
        'okresie ruchu (wartość ujemna: doładowanie z~sieci nie ' ...
        'równoważy rozładowania); kreska -- zasobnik niewymagany, ' ...
        'ponieważ stan bez zasobnika przy tym ruchu spełnia kryteria. ' ...
        'Sterowanie ' ...
        'rezerwowe: rozładowanie ' ...
        'od %s~V, pełna moc przy %s~V; wspierające: od %s~V, pełna moc ' ...
        'przy %s~V.'], num2tex(S.soc_min, 2), num2tex(S.soc_max, 2), ...
        num2tex(S.U_dis, 0), num2tex(S.U_dis_full, 0), ...
        num2tex(Ssup.U_dis, 0), num2tex(Ssup.U_dis_full, 0));
    files{end+1} = writeTable(out_dir, 'tab_dobor_zasobnika.tex', ...
        'Dobór mocy i~pojemności zasobnika pełniącego funkcję rezerwową', ...
        'tab:dobor_zasobnika', ...
        ['>{\raggedright\arraybackslash}p{0.13\textwidth}' ...
         '>{\centering\arraybackslash}p{0.10\textwidth}' ...
         '>{\raggedright\arraybackslash}p{0.13\textwidth}' ...
         '>{\centering\arraybackslash}p{0.05\textwidth}' ...
         '>{\centering\arraybackslash}p{0.07\textwidth}' ...
         repmat('>{\centering\arraybackslash}p{0.075\textwidth}', 1, numel(durs)) ...
         '>{\centering\arraybackslash}p{0.08\textwidth}'], ...
        [strjoin(hdr, ' & ') ' \\'], rows, note, false);
end

% ===============================================================
% Tabela: zestawienie kryteriow (brief, rozdz. 6)
% ===============================================================
files{end+1} = writeCriteriaTable(out_dir, main, L);

% ===============================================================
% Tabela: czasy obliczen
% ===============================================================
% Tabela opisuje caly przebieg, wiec zapisywana jest tylko wtedy, gdy
% wykonano wszystkie grupy; przebieg czesciowy nie zastepuje jej.
grp_all = ["main", "sizing", "etr470", "discret", "cpower"];
if all(ismember(grp_all, unique(T.group)))
    f = writeTimingTable(T, out_dir);
else
    f = '';
    fprintf(['Tabeli tab:czasy_obliczen nie zapisano: przebieg nie ' ...
             'obejmuje wszystkich grup wariantow.\n']);
end
if ~isempty(f)
    files{end+1} = f;
end

fprintf('Zapisano %d plikow tabel wynikowych w katalogu %s\n', ...
        numel(files), out_dir);

end

% ===============================================================
function fpath = writeCriteriaTable(out_dir, main, L)
%WRITECRITERIATABLE Tabela tab:ocena_tsi.
%
%   Zestawia wymagania z rozdz. 6 briefu, sposob ich odwzorowania
%   w modelu oraz liczbe wariantow macierzy glownej spelniajacych dane
%   kryterium. Wiersze PN-EN 50160 i PN-EN 50122-3 maja charakter opisowy.

n = height(main);
cnt = @(c) sprintf('%d/%d', sum(main.(c)), n);
if n == 0
    cnt = @(c) '---';
end

pcc = '---';
if n > 0
    pcc = sprintf('maks. %s~\\%%', num2tex(100 * max(main.pcc_max), 2));
end

rows = { ...
 sprintf(['PN-EN 50163 & 4.2.3 & $U_{\\mathrm{min2}} = %s$~V, ' ...
          '$U_{\\mathrm{max2}} = %s$~V na pantografie (K1) & %s \\\\'], ...
         num2tex(L.Umin2, 0), num2tex(L.Umax2, 0), cnt('K1')); ...
 sprintf(['PN-EN 50388-1 & 4.2.4 & $U_{\\mathrm{u,śr}} \\geq %s$~V ' ...
          'dla pociągu i~strefy (K2) & %s \\\\'], ...
         num2tex(L.Uuse_train, 0), cnt('K2')); ...
 sprintf(['IEC 60146-1-1 & -- & klasa przeciążalności III zespołów ' ...
          'prostownikowych, krotność i~czas (K3) & %s \\\\'], cnt('K3')); ...
 sprintf(['EN 50329 & -- & obciążenie trwałe (wartość skuteczna) ' ...
          'i~przeciążenia transformatorów (K4) & %s \\\\'], cnt('K4')); ...
 sprintf(['PN-EN 50160 & -- & obciążenie symetryczne (12-pulsowe); ' ...
          'wskaźnik $P_{\\mathrm{max}}/S_{\\mathrm{zw,KSE}}$ (moc ' ...
          'zwarciowa sieci 110~kV) & %s \\\\'], pcc); ...
 ['PN-EN 50122-3 & -- & brak systemu trakcji AC na odcinku; ' ...
  'ocena opisowa & nie dotyczy \\']; ...
 sprintf(['-- & -- & obciążalność długotrwała sieci jezdnej ' ...
          '(K5) & %s \\\\'], cnt('K5')); ...
 sprintf(['-- & -- & zasobnik niewyczerpany w~horyzoncie obliczeń ' ...
          '(K6, informacyjnie) & %s \\\\'], cnt('K6'))};

fpath = writeTable(out_dir, 'tab_ocena_tsi.tex', ...
    ['Wymagania normatywne i~TSI ENE oraz ich ocena ' ...
     'w~macierzy głównej wariantów'], ...
    'tab:ocena_tsi', 'llp{0.42\textwidth}c', ...
    'Norma & TSI ENE & Odwzorowanie w~modelu & Zgodnych \\', rows, ...
    ['Punkt 4.2.2 TSI ENE wymienia parametry podstawowe podsystemu; ' ...
     'kryteria K1 i~K2 przyporządkowano do punktów 4.2.3 i~4.2.4 ' ...
     'rozporządzenia 1301/2014. Kryteria K3--K6 nie mają odpowiednika wśród ' ...
     'parametrów TSI. Klasę przeciążalności III dla K3 przyjęto ' ...
     'według IEC 60146-1-1, ponieważ EN 50328 wskazana w~założeniach ' ...
     'określa wyłącznie klasę VI. Ocena zbiorcza obejmuje K1--K5.']);
end

% ===============================================================
function fpath = writeTimingTable(T, out_dir)
%WRITETIMINGTABLE Eksport tabeli tab:czasy_obliczen.
sel = T.group == "main";
if ~any(sel)
    sel = true(height(T), 1);
end
sub = T(sel, :);

% Sredni czas liczony jest z tych samych wariantow co suma, aby iloczyn
% liczby wariantow i sredniej byl rowny sumie. Liczba krokow dotyczy
% wariantow macierzy glownej (warianty dyskretyzacji maja inny krok).
rows = { ...
    sprintf('Liczba węzłów obwodu & %s \\\\', num2tex(median(sub.n_nodes), 0)); ...
    sprintf(['Liczba kroków czasowych na wariant macierzy głównej ' ...
             '& %s \\\\'], num2tex(median(sub.n_steps), 0)); ...
    sprintf('Liczba wariantów & %s \\\\', num2tex(height(T), 0)); ...
    sprintf('Średni czas obliczeń wariantu, s & %s \\\\', ...
            num2tex(sum(T.t_cpu) / height(T), 2)); ...
    sprintf('Suma czasów obliczeń wariantów, s & %s \\\\', ...
            num2tex(sum(T.t_cpu), 1))};

fpath = writeTable(out_dir, 'tab_czasy_obliczen.tex', ...
    'Czasy obliczeń modelu', 'tab:czasy_obliczen', 'lc', ...
    'Wielkość & Wartość \\', rows, '');
end

% ===============================================================
function fpath = writeLoadModelTable(out_dir, Pc, combos, L)
%WRITELOADMODELTABLE Tabela tab:porownanie_odbiornika.
%
%   Dla kazdego stanu i konfiguracji macierzy glownej zestawia wartosci
%   skrajne w calej macierzy przypadkow ruchu przy odbiorniku pradu
%   stalego (I) i mocy stalej (P) oraz liczbe wariantow zgodnych.

rows = {};
n_row = 0;
for a = 1:size(combos, 1)
    sel = Pc.case_id == combos{a, 1} & Pc.state == combos{a, 2} & ...
          Pc.config == combos{a, 3};
    if ~any(sel)
        continue
    end
    s = Pc(sel, :);
    n_row = max(n_row, height(s));
    rows{end+1} = sprintf( ...
        '%s & %s & %s & %s & %s & %s & %s & %d/%d & %d/%d \\\\', ...
        variantLabel(combos{a, :}), ...
        num2tex(min(s.U_min_I), 0), num2tex(min(s.U_min_P), 0), ...
        num2tex(min(s.U_train_I), 0), num2tex(min(s.U_train_P), 0), ...
        num2tex(max(s.k_I), 2), num2tex(max(s.k_P), 2), ...
        sum(s.pass_I), height(s), sum(s.pass_P), height(s)); %#ok<AGROW>
end

header = ['Przypadek & \multicolumn{2}{c}{min $U_{\mathrm{min}}$, V} & ' ...
          '\multicolumn{2}{c}{min $U_{\mathrm{u,śr}}$ poc., V} & ' ...
          '\multicolumn{2}{c}{max $k$} & \multicolumn{2}{c}{Zgodnych} \\' ...
          newline '    & $I$ & $P$ & $I$ & $P$ & $I$ & $P$ & $I$ & $P$ \\'];

note = sprintf(['$I$: odbiornik prądu stałego (macierz główna). ' ...
    '$P$: odbiornik mocy stałej $P = I\\,U_{\\mathrm{n}}$ ' ...
    'z~ograniczeniem prądu poniżej $U_{\\mathrm{gr}} = %s$~V. ' ...
    'Wartości skrajne w~całej macierzy przypadków ruchu (%d przypadków ' ...
    'w~wierszu). Ocena zbiorcza zmieniła się w~%d z~%d wariantów.'], ...
    num2tex(L.Ugr, 0), n_row, sum(Pc.changed), height(Pc));

fpath = writeTable(out_dir, 'tab_porownanie_odbiornika.tex', ...
    ['Wyniki obliczeń przy odbiorniku prądu stałego i~odbiorniku ' ...
     'mocy stałej'], ...
    'tab:porownanie_odbiornika', ...
    ['>{\raggedright\arraybackslash}p{0.27\textwidth}' ...
     repmat('c', 1, 8)], header, rows, note);
end

% ===============================================================
function fpath = writeLoadModelText(out_dir, Pc, L)
%WRITELOADMODELTEXT Szablon akapitu porownania modeli odbiornika.
%
%   Zapisuje txt_porownanie_odbiornika.tex z akapitem do podrozdzialu
%   wynikow, w ktorym liczby pochodza z obliczen. Zdania zalezne od
%   wyniku (zmiana oceny, kierunek roznicy napiec) dobierane sa
%   warunkowo. Liste wariantow ze zmiana oceny oraz diagnostyke solwera
%   zapisano jako komentarze LaTeX dla autora.

pick = @(st, cf) Pc(Pc.state == st & Pc.config == cf, :);
sN = pick("N", "A");
sS = pick("F-SZR", "A");
sO = pick("F-OLE", "A");

n     = height(Pc);
nI    = sum(Pc.pass_I);
nP    = sum(Pc.pass_P);
down  = sum(Pc.pass_I & ~Pc.pass_P);
up    = sum(~Pc.pass_I & Pc.pass_P);
[d_lo, k_lo] = min(Pc.dU_min);
d_hi  = max(Pc.dU_min);

par = {};

% --- Opis wariantow ---
par{end+1} = sprintf(['W~wariantach porównawczych pociągi odwzorowano ' ...
    'jako odbiorniki mocy stałej równej iloczynowi prądu pociągu ' ...
    'i~napięcia znamionowego, z~ograniczeniem prądu poniżej napięcia ' ...
    '$U_{\\mathrm{gr}} = %s$~V zgodnie z~zależnościami ' ...
    '\\eqref{wz:prad_pojazdu} i~\\eqref{wz:ograniczenie_pradu}. ' ...
    'Obliczenia wykonano dla tych samych stanów pracy, konfiguracji ' ...
    'zasobnika i~przypadków ruchu co w~macierzy głównej, a~ich wyniki ' ...
    'zestawiono w~tabeli~\\ref{tab:porownanie_odbiornika}.'], ...
    num2tex(L.Ugr, 0));

% --- Najmniejsze napiecie w stanach bez zasobnika ---
if height(sN) > 0 && height(sS) > 0 && height(sO) > 0
    par{end+1} = sprintf(['W~stanie normalnym najmniejsze napięcie ' ...
        'na pantografie w~całej macierzy ruchu wyniosło %s~V przy ' ...
        'odbiorniku mocy stałej wobec %s~V przy odbiorniku prądu ' ...
        'stałego. Po wyłączeniu PT Szreniawa bez zasobnika wartości te ' ...
        'wyniosły odpowiednio %s i~%s~V, a~po wyłączeniu PT Oleszno ' ...
        '%s i~%s~V.'], ...
        num2tex(min(sN.U_min_P), 0), num2tex(min(sN.U_min_I), 0), ...
        num2tex(min(sS.U_min_P), 0), num2tex(min(sS.U_min_I), 0), ...
        num2tex(min(sO.U_min_P), 0), num2tex(min(sO.U_min_I), 0));
end

% --- Roznica napiec ---
par{end+1} = sprintf(['Różnica najmniejszego napięcia na pantografie ' ...
    'przy odbiorniku mocy stałej względem odbiornika prądu stałego ' ...
    'mieści się w~przedziale od %s do %s~V.'], ...
    sgnTex(d_lo), sgnTex(d_hi));
if d_lo < 0
    lbl = variantLabel(Pc.case_id(k_lo), Pc.state(k_lo), Pc.config(k_lo));
    lbl(1) = lower(lbl(1));
    par{end+1} = sprintf(['Największe obniżenie, o~%s~V, uzyskano ' ...
        'dla stanu opisanego jako „%s” przy ruchu o~parametrach: %s.'], ...
        num2tex(-d_lo, 0), lbl, trafficTex(char(Pc.scenario(k_lo))));
end
if d_hi > 0
    par{end+1} = ['Wartości dodatnie wynikają z~tego, że przy napięciu ' ...
        'wyższym od znamionowego odbiornik mocy stałej pobiera prąd ' ...
        'mniejszy od prądu zadanego.'];
end

% --- Prad pociagu ---
ratio = Pc.I_mean_P ./ Pc.I_mean_I;
ratio = ratio(isfinite(ratio));
if ~isempty(ratio) && max(ratio) > 1
    par{end+1} = sprintf(['Średni prąd pociągu przy odbiorniku mocy ' ...
        'stałej był większy od prądu zadanego o~co najwyżej %s~\\%%.'], ...
        num2tex(100 * (max(ratio) - 1), 1));
end

% --- Ocena zbiorcza ---
if down == 0 && up == 0
    par{end+1} = sprintf(['W~żadnym z~%d wariantów ocena zbiorcza ' ...
        'według kryteriów od K1 do K5 nie uległa zmianie.'], n);
else
    if down > 0 && up > 0
        chg = sprintf(['ze zgodnej na niezgodną w~%d, a~z~niezgodnej ' ...
                       'na zgodną w~%d z~%d wariantów'], down, up, n);
    elseif down > 0
        chg = sprintf('ze zgodnej na niezgodną w~%d z~%d wariantów', ...
                      down, n);
    else
        chg = sprintf('z~niezgodnej na zgodną w~%d z~%d wariantów', ...
                      up, n);
    end
    par{end+1} = sprintf(['Ocena zbiorcza według kryteriów od K1 do K5 ' ...
        'zmieniła się %s. Liczba wariantów spełniających wszystkie ' ...
        'kryteria wynosi %d wobec %d przy odbiorniku prądu stałego.'], ...
        chg, nP, nI);
end

if down == 0
    par{end+1} = ['Przyjęcie odbiornika prądu stałego nie zmienia zatem ' ...
        'oceny zgodności żadnego z~rozpatrywanych wariantów.'];
else
    par{end+1} = sprintf(['Przyjęcie odbiornika prądu stałego prowadzi ' ...
        'zatem do zawyżonej oceny zgodności w~%d wariantach.'], down);
end

% --- Zapis ---
fpath = fullfile(out_dir, 'txt_porownanie_odbiornika.tex');
fid = fopen(fpath, 'w', 'n', 'UTF-8');
if fid < 0
    error('exportTables:cannotWrite', 'Nie mozna zapisac pliku %s.', fpath);
end
fprintf(fid, '%% Plik wygenerowany automatycznie (EXPORTTABLES).\n');
fprintf(fid, ['%% Szablon akapitu do podrozdzialu wynikow. Liczby ' ...
              'pochodza z obliczen,\n%% tresc nalezy sprawdzic przed ' ...
              'wlaczeniem do pracy.\n']);

n_unc = sum(Pc.n_unconv_P > 0);
if n_unc > 0
    fprintf(fid, ['%% UWAGA: %d wariantow z odbiornikiem mocy stalej ' ...
                  'ma kroki bez zbieznosci\n%% solwera (kolumna ' ...
                  'n_unconverged). Sprawdzic przed uzyciem wynikow.\n'], ...
            n_unc);
    warning('exportTables:cpowerConvergence', ...
            ['%d wariantow z odbiornikiem mocy stalej ma kroki bez ' ...
             'zbieznosci solwera.'], n_unc);
end

kc = find(Pc.changed);
if ~isempty(kc)
    fprintf(fid, '%% Warianty ze zmiana oceny zbiorczej (I -> P):\n');
    for j = 1:numel(kc)
        k = kc(j);
        fprintf(fid, '%%   %s %s %s %s: %s -> %s (%s)\n', ...
                char(Pc.case_id(k)), char(Pc.state(k)), char(Pc.config(k)), ...
                char(Pc.scenario(k)), passTxt(Pc.pass_I(k)), ...
                passTxt(Pc.pass_P(k)), char(Pc.failed_P(k)));
    end
end
fprintf(fid, '\n%s\n', wrapTex(strjoin(par, ' '), 75));
fclose(fid);
end

% ===============================================================
function s = passTxt(p)
%PASSTXT Opis wyniku zbiorczego w komentarzu.
if p
    s = 'zgodny';
else
    s = 'niezgodny';
end
end

% ===============================================================
function s = sgnTex(v)
%SGNTEX Liczba ze znakiem w trybie matematycznym LaTeX.
s = ['$' num2tex(v, 0) '$'];
end

% ===============================================================
function s = wrapTex(txt, w)
%WRAPTEX Lamanie akapitu na wiersze o dlugosci co najwyzej w znakow.
%
%   Lamanie nastepuje wylacznie w miejscu spacji, wobec czego spacje
%   nierozdzielajace (~) pozostaja nienaruszone.
words = strsplit(strtrim(txt), ' ');
lines = {};
cur = '';
for k = 1:numel(words)
    if isempty(cur)
        cur = words{k};
    elseif numel(cur) + 1 + numel(words{k}) <= w
        cur = [cur ' ' words{k}]; %#ok<AGROW>
    else
        lines{end+1} = cur; %#ok<AGROW>
        cur = words{k};
    end
end
if ~isempty(cur)
    lines{end+1} = cur;
end
s = strjoin(lines, newline);
end

% ===============================================================
function s = ctrlTex(c)
%CTRLTEX Nazwa sposobu sterowania zasobnika.
switch lower(c)
    case 'reserve'
        s = 'rezerwowe';
    case 'support'
        s = 'wspierające';
    otherwise
        s = c;
end
end

% ===============================================================
function s = stateTex(st)
%STATETEX Nazwa wylaczonej podstacji w tabeli doboru zasobnika.
switch char(st)
    case 'F-SZR'
        s = 'Szreniawa';
    case 'F-OLE'
        s = 'Oleszno';
    otherwise
        s = char(st);
end
end

% ===============================================================
function s = configTex(cfg)
%CONFIGTEX Lokalizacja zasobnika w tabeli doboru zasobnika.
switch char(cfg)
    case 'B'
        s = 'KS';
    case 'C'
        s = 'PT';
    otherwise
        s = char(cfg);
end
end

% ===============================================================
function s = verdictTex(row)
%VERDICTTEX Ocena wraz z naruszonymi kryteriami.
s = char(row.verdict);
if ~row.pass
    f = regexp(char(row.failed), 'K\d', 'match');
    s = sprintf('%s (%s)', s, strjoin(f, ', '));
end
end

% ===============================================================
function s = trafficTex(lbl)
%TRAFFICTEX Opis przypadku ruchu z etykiety hHH_vVVV_IIIII.
tok = regexp(lbl, 'h(\d+)_v(\d+)_I(\d+)', 'tokens', 'once');
if isempty(tok)
    s = lbl;
    return
end
s = sprintf(['następstwo %d~min, prędkość %d~km/h, prąd pociągu ' ...
             '%d~A'], str2double(tok{1}), str2double(tok{2}), ...
             str2double(tok{3}));
end

% ===============================================================
function fpath = writeTable(out_dir, fname, caption, label, colspec, ...
                            header, rows, note, row_rules)
%WRITETABLE Zapis pojedynczej tabeli w formacie LaTeX.
if nargin < 8
    note = '';
end
if nargin < 9 || isempty(row_rules)
    % Linie pomiedzy wierszami w tabelach z kolumnami akapitowymi p{},
    % w ktorych tekst komorki moze zostac przelamany na kilka linii
    row_rules = contains(colspec, 'p{');
end

fpath = fullfile(out_dir, fname);
fid = fopen(fpath, 'w', 'n', 'UTF-8');
if fid < 0
    error('exportTables:cannotWrite', 'Nie mozna zapisac pliku %s.', fpath);
end

fprintf(fid, '%% Plik wygenerowany automatycznie - nie edytowac recznie.\n');
fprintf(fid, '\\begin{table}[htbp]\n');
fprintf(fid, '  \\centering\n');
fprintf(fid, '  \\caption{%s}\n', caption);
fprintf(fid, '  \\label{%s}\n', label);
fprintf(fid, '  \\small\n');
fprintf(fid, '  \\setlength{\\tabcolsep}{4pt}\n');
fprintf(fid, '  \\begin{tabular}{%s}\n', colspec);
fprintf(fid, '    \\hline\n');
fprintf(fid, '    %s\n', header);
fprintf(fid, '    \\hline\n');
for k = 1:numel(rows)
    fprintf(fid, '    %s\n', rows{k});
    if row_rules && k < numel(rows)
        fprintf(fid, '    \\hline\n');
    end
end
fprintf(fid, '    \\hline\n');
fprintf(fid, '  \\end{tabular}\n');
if ~isempty(note)
    fprintf(fid, '\n  \\vspace{2mm}\n');
    fprintf(fid, '  \\begin{minipage}{0.95\\textwidth}\n');
    fprintf(fid, '    \\footnotesize %s\n', note);
    fprintf(fid, '  \\end{minipage}\n');
end
fprintf(fid, '\\end{table}\n');
fclose(fid);
end

% ===============================================================
function s = num2tex(v, nd)
%NUM2TEX Zapis liczby z przecinkiem jako separatorem dziesietnym.
if isempty(v) || isnan(v) || isinf(v)
    s = '---';
    return
end
s = sprintf('%.*f', nd, v);
s = strrep(s, '.', ',');
end
