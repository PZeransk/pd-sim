function M = findMaxCurrent(T)
%FINDMAXCURRENT Najwiekszy dopuszczalny prad pociagu dla stanow i ruchu.
%
%   M = FINDMAXCURRENT(T) wyznacza, dla kazdej kombinacji stanu pracy,
%   konfiguracji zasobnika, nastepstwa i predkosci pociagow z macierzy
%   glownej, najwiekszy prad pociagu z siatki briefu (800-2000 A), przy
%   ktorym spelnione sa wszystkie kryteria (K1-K5), pod warunkiem ze sa
%   one spelnione rowniez dla wszystkich mniejszych pradow.
%
%   Wynik ma charakter kryterium projektowego: okresla obciazalnosc
%   odcinka w danym stanie, w odroznieniu od zestawienia pojedynczych
%   wynikow. Wartosc NaN oznacza, ze kryteria nie sa spelnione nawet
%   przy najmniejszym pradzie siatki.
%
%   Kolumny tabeli M: case_id, state, config, headway_min, v_kmh,
%   I_max (A), I_first_fail (A), failed_at (kryteria naruszone przy
%   I_first_fail).
%
%   Zobacz tez: COLLECTRESULTS, EXPORTTABLES

M = table();
if isempty(T) || ~any(T.group == "main")
    return
end

sub = T(T.group == "main" & ~isnan(T.I_train), :);
keys = unique(sub(:, {'case_id', 'state', 'config', 'headway_min', 'v_kmh'}), ...
              'rows');

n = height(keys);
I_max = nan(n, 1);
I_fail = nan(n, 1);
failed_at = strings(n, 1);

for k = 1:n
    sel = sub.case_id == keys.case_id(k) & sub.state == keys.state(k) & ...
          sub.config == keys.config(k) & ...
          sub.headway_min == keys.headway_min(k) & sub.v_kmh == keys.v_kmh(k);
    s = sortrows(sub(sel, :), 'I_train');
    kf = find(~s.pass, 1);
    if isempty(kf)
        I_max(k) = s.I_train(end);
    else
        if kf > 1
            I_max(k) = s.I_train(kf - 1);
        end
        I_fail(k) = s.I_train(kf);
        failed_at(k) = s.failed(kf);
    end
end

M = keys;
M.I_max = I_max;
M.I_first_fail = I_fail;
M.failed_at = failed_at;

end
