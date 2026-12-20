function files = makeFigures(T, R, traces, O)
%MAKEFIGURES Rysunki rozdzialu symulacyjnego dla studium przypadku CMK.
%
%   files = MAKEFIGURES(T, R, traces, O) tworzy rysunki, wyswietla je
%   (figure(1)...figure(8), figure(10), figure(11); pozostaja otwarte
%   po zakonczeniu obliczen)
%   i zapisuje kazdy w O.out_dir w formatach PDF i SVG:
%
%     fig_napiecie_odcinek   - obwiednia napiecia minimalnego wzdluz
%                              odcinka w przypadkach a i b (ruch
%                              odniesienia); przypadek a (stan normalny)
%                              linia przerywana jako odniesienie
%     fig_napiecie_zasobnik  - jw. dla wylaczenia PT Szreniawa i PT Oleszno:
%                              przypadek b (caly horyzont) oraz c (zasobnik
%                              w PT i w KS) do chwili wyczerpania zasobnika;
%                              po wyczerpaniu przypadek c pokrywa sie z b;
%                              linia przerywana: stan normalny bez
%                              zasobnika (przypadek a) jako odniesienie
%     fig_napiecie_uzyteczne - napiecie uzyteczne srednie pociagu w funkcji
%                              pradu pociagu (nastepstwo i predkosc ruchu
%                              odniesienia)
%     fig_obciazalnosc       - najwiekszy dopuszczalny prad pociagu
%                              w funkcji nastepstwa
%     fig_prady_podstacji    - krotnosc pradow podstacji w czasie
%                              (przypadek b, wylaczenie PT Szreniawa)
%     fig_zasobnik_soc       - stan naladowania i moc zasobnika (przypadek c)
%     fig_dobor_mocy         - napiecie uzyteczne srednie w funkcji mocy
%                              zasobnika (grupa 'sizing')
%     fig_energia_czas       - wymagana pojemnosc zasobnika w funkcji czasu
%                              trwania awarii
%     fig_jeden_pociag       - obwiednia napiecia minimalnego toru 1
%                              (z pociagiem) i toru 2 (bez obciazenia)
%                              przy jednym pociagu (grupa 'single'),
%                              wylaczenia obiektow bez zasobnika; linia
%                              przerywana: stan normalny (odniesienie)
%     fig_jeden_pociag_zasobnik - jw., tor 1, wylaczenie PT Szreniawa
%                              i PT Oleszno bez zasobnika i z zasobnikiem;
%                              linia przerywana: stan normalny
%
%   Rysunek fig_zbieznosc_dyskretyzacji tworzy PLOTDISCRETISATION.
%
%   Zobacz tez: EXPORTTABLES, SIZINGBOUNDARY, FINDMAXCURRENT

if nargin < 3
    traces = [];
end
if nargin < 4 || isempty(O)
    O = sim_options();
end
out_dir = O.out_dir;
if ~exist(out_dir, 'dir')
    mkdir(out_dir);
end

L = norm_limits(O.line_category);
files = {};
ref = O.ref_traffic;

% ===============================================================
% Obwiednia napiecia: przypadki a i b
% ===============================================================
% Stan normalny rysowany jest linia przerywana jako odniesienie dla
% stanow awaryjnych, tak jak na rysunku fig_napiecie_zasobnik.
combos = {'b', 'F-SZR', 'A'; 'b', 'F-MLA', 'A'; 'b', 'F-OLE', 'A'};
fh = figure(1); clf(fh);
set(fh, 'Color', 'w', 'Name', 'fig_napiecie_odcinek', 'NumberTitle', 'off');
hold on; grid on;
plotted = false;
k0 = findRes(R, 'main', 'a', 'N', 'A', ref);
if ~isempty(k0)
    [~, sh0] = variantLabel('a', 'N', 'A');
    plot(R(k0).km_env, min(R(k0).u_env_min, [], 2), '--', ...
         'Color', [0.45 0.45 0.45], 'LineWidth', 1.0, 'DisplayName', sh0);
    set(gca, 'ColorOrderIndex', 1);
    plotted = true;
end
for a = 1:size(combos, 1)
    k = findRes(R, 'main', combos{a, :}, ref);
    if isempty(k)
        continue
    end
    [~, sh] = variantLabel(combos{a, :});
    plot(R(k).km_env, min(R(k).u_env_min, [], 2), 'LineWidth', 1.3, ...
         'DisplayName', sh);
    plotted = true;
end
if plotted
    decorateEnvelope(R, L);
    title(sprintf('Napięcie minimalne wzdłuż odcinka, %s', refDesc(ref)));
    files{end+1} = savePlot(fh, out_dir, 'fig_napiecie_odcinek');
else
    close(fh);
end

% ===============================================================
% Obwiednia napiecia: przypadki b i c
% ===============================================================
faults = {'F-SZR', 'F-OLE'};
fh = figure(2); clf(fh);
set(fh, 'Color', 'w', 'Name', 'fig_napiecie_zasobnik', 'NumberTitle', 'off');
plotted = false;
for f = 1:numel(faults)
    subplot(1, 2, f);
    hold on; grid on;
    % Odniesienie: stan normalny bez zasobnika (przypadek a), caly horyzont.
    % Pokazuje, w jakim stopniu zasobnik przywraca napiecie sprzed awarii.
    % Kolejnosc barw pozostalych krzywych pozostaje bez zmian.
    k0 = findRes(R, 'main', 'a', 'N', 'A', ref);
    if ~isempty(k0)
        [~, sh0] = variantLabel('a', 'N', 'A');
        plot(R(k0).km_env, min(R(k0).u_env_min, [], 2), '--', ...
             'Color', [0.45 0.45 0.45], 'LineWidth', 1.0, ...
             'DisplayName', sh0);
        set(gca, 'ColorOrderIndex', 1);
    elseif f == 1
        fprintf(['fig_napiecie_zasobnik: brak wariantu stanu normalnego ' ...
                 '(grupa main, %s) w wynikach - rysunek bez krzywej ' ...
                 'odniesienia.\n'], ref);
    end
    cc = {'b', faults{f}, 'A'; 'c', faults{f}, 'C'; 'c', faults{f}, 'B'};
    for a = 1:size(cc, 1)
        k = findRes(R, 'main', cc{a, :}, ref);
        if isempty(k)
            continue
        end
        [~, sh] = variantLabel(cc{a, :});
        u_plot = R(k).u_env_min;
        if strcmp(cc{a, 1}, 'c') && isfield(R(k), 'u_env_min_act') && ...
           all(isfinite(R(k).u_env_min_act(:)))
            u_plot = R(k).u_env_min_act;
            if isfinite(R(k).t_autonomy_min)
                sh = sprintf('%s, do wyczerpania: %s min', sh, ...
                             dec(R(k).t_autonomy_min, '%.1f'));
            end
        end
        plot(R(k).km_env, min(u_plot, [], 2), 'LineWidth', 1.2, ...
             'DisplayName', sh);
        plotted = true;
    end
    decorateEnvelope(R, L);
    title(['wyłączenie ' objLabel(faults{f}(3:end))]);
end
if plotted
    files{end+1} = savePlot(fh, out_dir, 'fig_napiecie_zasobnik', [18 9]);
else
    close(fh);
end

% ===============================================================
% Napiecie uzyteczne srednie pociagu w funkcji pradu pociagu
% ===============================================================
tok = regexp(ref, 'h(\d+)_v(\d+)_I(\d+)', 'tokens', 'once');
main = T(T.group == "main", :);
if ~isempty(tok) && height(main) > 0
    h_ref = str2double(tok{1});
    v_ref = str2double(tok{2});
    allc = {'a', 'N', 'A'; 'b', 'F-SZR', 'A'; 'b', 'F-MLA', 'A'; ...
            'b', 'F-OLE', 'A'; 'c', 'F-SZR', 'C'; 'c', 'F-SZR', 'B'; ...
            'c', 'F-OLE', 'C'; 'c', 'F-OLE', 'B'};
    styles = {'-o', '-s', '-^', '-d', '--s', ':s', '--d', ':d'};
    fh = figure(3); clf(fh);
    set(fh, 'Color', 'w', 'Name', 'fig_napiecie_uzyteczne', 'NumberTitle', 'off');
    hold on; grid on;
    for a = 1:size(allc, 1)
        sel = main.case_id == allc{a, 1} & main.state == allc{a, 2} & ...
              main.config == allc{a, 3} & main.headway_min == h_ref & ...
              main.v_kmh == v_ref;
        s = sortrows(main(sel, :), 'I_train');
        if height(s) == 0
            continue
        end
        [~, sh] = variantLabel(allc{a, :});
        plot(s.I_train, s.U_use_train, styles{a}, 'LineWidth', 1.1, ...
             'DisplayName', sh);
    end
    yline(L.Uuse_train, 'r-', 'U_{u,śr}', 'LineWidth', 1.2, ...
          'HandleVisibility', 'off');
    xlabel('Prąd pociągu, A');
    ylabel('Napięcie użyteczne średnie pociągu, V');
    legend('Location', 'southwest', 'Box', 'off', 'FontSize', 7);
    title(sprintf('Następstwo pociągów %d min, prędkość %d km/h', h_ref, v_ref));
    files{end+1} = savePlot(fh, out_dir, 'fig_napiecie_uzyteczne');
end

% ===============================================================
% Obciazalnosc odcinka
% ===============================================================
M = findMaxCurrent(T);
if height(M) > 0
    allc = {'a', 'N', 'A'; 'b', 'F-SZR', 'A'; 'b', 'F-MLA', 'A'; ...
            'b', 'F-OLE', 'A'; 'c', 'F-SZR', 'C'; 'c', 'F-SZR', 'B'; ...
            'c', 'F-OLE', 'C'; 'c', 'F-OLE', 'B'};
    vv = unique(M.v_kmh);
    fh = figure(4); clf(fh);
    set(fh, 'Color', 'w', 'Name', 'fig_obciazalnosc', 'NumberTitle', 'off');
    for q = 1:numel(vv)
        subplot(1, numel(vv), q);
        hold on; grid on;
        for a = 1:size(allc, 1)
            sel = M.case_id == allc{a, 1} & M.state == allc{a, 2} & ...
                  M.config == allc{a, 3} & M.v_kmh == vv(q);
            s = sortrows(M(sel, :), 'headway_min');
            if height(s) == 0
                continue
            end
            y = s.I_max;
            y(isnan(y)) = 0;
            [~, sh] = variantLabel(allc{a, :});
            plot(s.headway_min, y, '-o', 'LineWidth', 1.1, 'DisplayName', sh);
        end
        xlabel('Następstwo pociągów, min');
        ylabel('Największy dopuszczalny prąd pociągu, A');
        title(sprintf('%g km/h', vv(q)));
        ylim([0 2200]);
        if q == numel(vv)
            legend('Location', 'southeast', 'Box', 'off', 'FontSize', 6);
        end
    end
    files{end+1} = savePlot(fh, out_dir, 'fig_obciazalnosc', [18 9]);
end

% ===============================================================
% Prady podstacji w czasie (przypadek b, wylaczenie PT Szreniawa)
% ===============================================================
tr = findTrace(traces, 'F-SZR', 'A', ref);
if ~isempty(tr)
    fh = figure(5); clf(fh);
    set(fh, 'Color', 'w', 'Name', 'fig_prady_podstacji', 'NumberTitle', 'off');
    hold on; grid on;
    for k = 1:size(tr.i_sub, 2)
        if all(tr.i_sub(:, k) == 0)
            continue
        end
        plot(tr.t / 60, tr.i_sub(:, k) / tr.I_rated(k), 'LineWidth', 1.0, ...
             'DisplayName', objLabel(tr.sub_names{k}));
    end
    % Wiersz j tablicy klasy przeciazalnosci okresla czas, przez jaki
    % prad moze nieprzerwanie przekraczac krotnosc z wiersza j-1
    % (interpretacja jak w NORMCHECK). Linie opisano progiem
    % przekroczenia, aby opis rysunku byl zgodny z opisem klasy III
    % w tekscie pracy.
    tab = overload_classes('III');
    for j = 2:size(tab, 1)
        yline(tab(j - 1, 1), 'r--', sprintf('powyżej %s I_{dN}: maks. %g s', ...
              dec(tab(j - 1, 1), '%.1f'), tab(j, 2)), ...
              'HandleVisibility', 'off', 'LabelHorizontalAlignment', 'left');
    end
    yline(tab(end, 1), 'r-', sprintf('powyżej %s I_{dN}: niedopuszczalne', ...
          dec(tab(end, 1), '%.1f')), ...
          'HandleVisibility', 'off', 'LabelHorizontalAlignment', 'left');
    xlabel('Czas, min');
    ylabel('Krotność prądu znamionowego I_d / I_{dN}');
    legend('Location', 'best', 'Box', 'off');
    title('Prądy podstacji, wyłączenie PT Szreniawa, bez zasobnika');
    files{end+1} = savePlot(fh, out_dir, 'fig_prady_podstacji');
end

% ===============================================================
% Stan naladowania i moc zasobnika (przypadek c)
% ===============================================================
cc = {'F-SZR', 'C'; 'F-SZR', 'B'; 'F-OLE', 'C'; 'F-OLE', 'B'};
fh = figure(6); clf(fh);
set(fh, 'Color', 'w', 'Name', 'fig_zasobnik_soc', 'NumberTitle', 'off');
plotted = false;
for a = 1:size(cc, 1)
    tr = findTrace(traces, cc{a, 1}, cc{a, 2}, ref);
    if isempty(tr) || all(isnan(tr.soc))
        continue
    end
    [~, sh] = variantLabel('c', cc{a, :});
    subplot(2, 1, 1); hold on; grid on;
    plot(tr.t / 60, 100 * tr.soc, 'LineWidth', 1.1, 'DisplayName', sh);
    subplot(2, 1, 2); hold on; grid on;
    plot(tr.t / 60, tr.p_st / 1e6, 'LineWidth', 0.8, 'DisplayName', sh);
    plotted = true;
end
if plotted
    subplot(2, 1, 1);
    ylabel('Stopień naładowania, %');
    legend('Location', 'best', 'Box', 'off', 'FontSize', 7);
    title('Zasobnik odniesienia w stanie awaryjnym');
    subplot(2, 1, 2);
    ylabel('Moc zasobnika (+ rozładowanie), MW');
    xlabel('Czas, min');
    files{end+1} = savePlot(fh, out_dir, 'fig_zasobnik_soc', [14 12]);
else
    close(fh);
end

% ===============================================================
% Dobor mocy i energii zasobnika
% ===============================================================
B = sizingBoundary(T);
if ~isempty(B)
    fh = figure(7); clf(fh);
    set(fh, 'Color', 'w', 'Name', 'fig_dobor_mocy', 'NumberTitle', 'off');
    hold on; grid on;
    for k = 1:numel(B)
        [~, sh] = variantLabel('c', B(k).state, B(k).config);
        plot(B(k).P_grid, B(k).U_use_train, '-o', 'LineWidth', 1.1, ...
             'DisplayName', sprintf('%s, %s, następstwo %g min', sh, ...
                                    controlLabel(B(k).control), B(k).headway_min));
    end
    yline(L.Uuse_train, 'r-', 'U_{u,śr}', 'HandleVisibility', 'off');
    xlabel('Moc zasobnika, MW');
    ylabel('Napięcie użyteczne średnie pociągu, V');
    % 24 serie: legenda pod osiami, w dwoch kolumnach, aby nie
    % przeslaniala danych
    legend('Location', 'southoutside', 'NumColumns', 2, 'Box', 'off', ...
           'FontSize', 6);
    title('Dobór mocy zasobnika, prąd pociągu 2000 A, 200 km/h');
    files{end+1} = savePlot(fh, out_dir, 'fig_dobor_mocy', [16 18]);

    fh = figure(8); clf(fh);
    set(fh, 'Color', 'w', 'Name', 'fig_energia_czas', 'NumberTitle', 'off');
    hold on; grid on;
    any_line = false;
    for k = 1:numel(B)
        if isnan(B(k).P_min) || ~B(k).required
            continue
        end
        [~, sh] = variantLabel('c', B(k).state, B(k).config);
        plot(B(k).durs, B(k).E_n_req_kWh, '-o', 'LineWidth', 1.1, ...
             'DisplayName', sprintf('%s, %s, następstwo %g min, P = %s MW', ...
                                    sh, controlLabel(B(k).control), ...
                                    B(k).headway_min, dec(B(k).P_min, '%.1f')));
        any_line = true;
    end
    if any_line
        xlabel('Czas trwania awarii, min');
        ylabel('Wymagana pojemność znamionowa, kWh');
        legend('Location', 'northwest', 'Box', 'off', 'FontSize', 6);
        title('Pojemność zasobnika w funkcji czasu trwania awarii');
        files{end+1} = savePlot(fh, out_dir, 'fig_energia_czas');
    else
        close(fh);
    end
end

% ===============================================================
% Jeden pociag w jednym kierunku (grupa 'single')
% ===============================================================
% Pociag jedzie torem 1, wiec obwiednia napiecia minimalnego toru 1
% odpowiada napieciu pod pociagiem w kolejnych polozeniach. Tor 2 jest
% nieobciazony; jego napiecie obniza sie wylacznie przez polaczenia
% poprzeczne torow w podstacjach, w kabinie sekcyjnej i na szynach
% zbiorczych wylaczonej podstacji (praca kabinowa), co pokazuje wplyw
% tych polaczen.
if any(strcmp({R.group}, 'single'))
    sgl_ref = '';
    for j = 1:numel(R)
        if strcmp(R(j).group, 'single')
            sgl_ref = R(j).scenario;
            break
        end
    end
    trk_lbl = {'tor 1 (z pociągiem)', 'tor 2 (bez obciążenia)'};

    % --- Stan normalny i wylaczenia bez zasobnika ---
    % Stan normalny rysowany jest linia przerywana jako odniesienie, tak
    % jak na rysunku fig_napiecie_zasobnik.
    k0s = findRes(R, 'single', 'a', 'N', 'A', sgl_ref);
    if isempty(k0s)
        fprintf(['fig_jeden_pociag: brak wariantu stanu normalnego ' ...
                 '(grupa single) w wynikach - rysunki bez krzywej ' ...
                 'odniesienia.\n']);
    else
        [~, sh0s] = variantLabel('a', 'N', 'A');
    end
    combos1 = {'b', 'F-SZR', 'A'; 'b', 'F-MLA', 'A'; 'b', 'F-OLE', 'A'};
    fh = figure(10); clf(fh);
    set(fh, 'Color', 'w', 'Name', 'fig_jeden_pociag', 'NumberTitle', 'off');
    plotted = false;
    for tk = 1:2
        subplot(1, 2, tk);
        hold on; grid on;
        if ~isempty(k0s)
            plot(R(k0s).km_env, R(k0s).u_env_min(:, tk), '--', ...
                 'Color', [0.45 0.45 0.45], 'LineWidth', 1.0, ...
                 'DisplayName', sh0s);
            set(gca, 'ColorOrderIndex', 1);
        end
        for a = 1:size(combos1, 1)
            k = findRes(R, 'single', combos1{a, :}, sgl_ref);
            if isempty(k)
                continue
            end
            [~, sh] = variantLabel(combos1{a, :});
            plot(R(k).km_env, R(k).u_env_min(:, tk), 'LineWidth', 1.2, ...
                 'DisplayName', sh);
            plotted = true;
        end
        decorateEnvelope(R, L);
        title(trk_lbl{tk});
    end
    if plotted
        sgtitle(sprintf(['Jeden pociąg w kierunku rosnącego ' ...
                         'kilometrażu, %s'], singleDesc(sgl_ref)), ...
                'FontSize', 9);
        files{end+1} = savePlot(fh, out_dir, 'fig_jeden_pociag', [18 9]);
    else
        close(fh);
    end

    % --- Wylaczenia podstacji z zasobnikiem (tor 1) ---
    fh = figure(11); clf(fh);
    set(fh, 'Color', 'w', 'Name', 'fig_jeden_pociag_zasobnik', ...
        'NumberTitle', 'off');
    plotted = false;
    for f = 1:numel(faults)
        subplot(1, 2, f);
        hold on; grid on;
        if ~isempty(k0s)
            plot(R(k0s).km_env, R(k0s).u_env_min(:, 1), '--', ...
                 'Color', [0.45 0.45 0.45], 'LineWidth', 1.0, ...
                 'DisplayName', sh0s);
            set(gca, 'ColorOrderIndex', 1);
        end
        cc = {'b', faults{f}, 'A'; 'c', faults{f}, 'C'; 'c', faults{f}, 'B'};
        for a = 1:size(cc, 1)
            k = findRes(R, 'single', cc{a, :}, sgl_ref);
            if isempty(k)
                continue
            end
            [~, sh] = variantLabel(cc{a, :});
            plot(R(k).km_env, R(k).u_env_min(:, 1), 'LineWidth', 1.2, ...
                 'DisplayName', sh);
            plotted = true;
        end
        decorateEnvelope(R, L);
        title(['wyłączenie ' objLabel(faults{f}(3:end)) ', tor 1']);
    end
    if plotted
        files{end+1} = savePlot(fh, out_dir, 'fig_jeden_pociag_zasobnik', ...
                                [18 9]);
    else
        close(fh);
    end
end

fprintf('Zapisano %d plikow rysunkow w katalogu %s\n', numel(files), out_dir);

end

% ===============================================================
function s = singleDesc(lbl)
%SINGLEDESC Opis przypadku jednego pociagu, np. 'single_v200_I2000' ->
%   '200 km/h, 2000 A'.
tok = regexp(lbl, 'single_v(\d+)_I(\d+)', 'tokens', 'once');
if isempty(tok)
    s = strrep(lbl, '_', ' ');
    return
end
s = sprintf('%d km/h, %d A', str2double(tok{1}), str2double(tok{2}));
end

% ===============================================================
function decorateEnvelope(R, L)
%DECORATEENVELOPE Polozenia obiektow i wartosc graniczna Umin2.
for j = 1:numel(R)
    if isfield(R(j), 'x_obj') && ~isempty(R(j).x_obj)
        km = R(j).km0 + R(j).x_obj / 1000;
        for q = 1:numel(km)
            if strcmp(R(j).obj_kinds{q}, 'PT')
                ls = 'k:';
            else
                ls = 'k-.';
            end
            xline(km(q), ls, objLabel(R(j).obj_names{q}), 'HandleVisibility', 'off', ...
                  'FontSize', 7);
        end
        break
    end
end
yline(L.Umin2, 'r-', 'U_{min2}', 'LineWidth', 1.2, 'HandleVisibility', 'off');
xlabel('Kilometraż linii, km');
ylabel('Napięcie minimalne, V');
legend('Location', 'best', 'Box', 'off', 'FontSize', 7);
end

% ===============================================================
function k = findRes(R, group, case_id, state, config, scenario)
k = [];
for j = 1:numel(R)
    if strcmp(R(j).group, group) && strcmp(R(j).case_id, case_id) && ...
       strcmp(R(j).state, state) && strcmp(R(j).config, config) && ...
       strcmp(R(j).scenario, scenario)
        k = j;
        return
    end
end
end

% ===============================================================
function tr = findTrace(traces, state, config, scenario)
tr = [];
if isempty(traces) || ~isstruct(traces)
    return
end
for j = 1:numel(traces)
    t = traces(j);
    if ~isfield(t, 'state')
        continue
    end
    if strcmp(t.state, state) && strcmp(t.config, config) && ...
       strcmp(t.scenario, scenario)
        tr = t;
        return
    end
end
end

% ===============================================================
function fpath = savePlot(fh, out_dir, name, size_cm)
%SAVEPLOT Zapis rysunku do plikow PDF i SVG.
%   Rysunek pozostaje otwarty i widoczny po zapisie.
if nargin < 4
    size_cm = [14 9];
end
set(fh, 'Units', 'centimeters', 'Position', [2 2 size_cm]);
set(fh, 'PaperUnits', 'centimeters', 'PaperSize', size_cm, ...
        'PaperPosition', [0 0 size_cm]);
fpath = fullfile(out_dir, [name '.pdf']);
print(fh, fpath, '-dpdf', '-r300');
print(fh, fullfile(out_dir, [name '.svg']), '-dsvg');
figure(fh);
drawnow;
end

% ===============================================================
function s = objLabel(code)
%OBJLABEL Pelna nazwa obiektu (z polskimi znakami) na podstawie skrotu.
persistent names labels
if isempty(names)
    N = net_params();
    names  = {N.obj.name};
    labels = {N.obj.label};
end
j = find(strcmp(names, code), 1);
if isempty(j)
    s = code;
    return
end
s = labels{j};
s = strrep(s, 'Plaskowice', 'Pląskowice');
s = strrep(s, 'Lachow', 'Łachów');
end

% ===============================================================
function s = controlLabel(control)
%CONTROLLABEL Polska nazwa sposobu sterowania zasobnika.
switch lower(char(control))
    case 'reserve'
        s = 'sterowanie rezerwowe';
    case 'support'
        s = 'sterowanie wspierające';
    otherwise
        s = char(control);
end
end

% ===============================================================
function s = refDesc(ref)
%REFDESC Opis przypadku ruchu, np. 'h05_v200_I2000' ->
%   'następstwo 5 min, 200 km/h, 2000 A'.
tok = regexp(ref, 'h(\d+)_v(\d+)_I(\d+)', 'tokens', 'once');
if isempty(tok)
    s = strrep(ref, '_', ' ');
    return
end
s = sprintf('następstwo %d min, %d km/h, %d A', str2double(tok{1}), ...
            str2double(tok{2}), str2double(tok{3}));
end

% ===============================================================
function s = dec(x, fmt)
%DEC Liczba z przecinkiem dziesietnym.
s = strrep(sprintf(fmt, x), '.', ',');
end
