function [R, D] = computeDelay(R)
%COMPUTEDELAY Odchylka od rozkladu jazdy wzgledem wariantu odniesienia.
%
%   [R, D] = COMPUTEDELAY(R) uzupelnia tablice wynikow R o odchylke
%   czasu przejazdu wzgledem wariantu odniesienia i zwraca zestawienie D.
%
%   Wariantem odniesienia dla danego wariantu jest wariant o tym samym
%   scenariuszu ruchowym, tej samej odleglosci miedzypodstacyjnej i tym
%   samym typie sieci trakcyjnej, lecz w stanie normalnym S0
%   i konfiguracji A. Odchylka wyznaczana jest jako roznica czasow
%   opuszczenia odcinka przez poszczegolne pojazdy.
%
%   Wielkosc ta ma znaczenie wykraczajace poza ocene napieciowa. Norma
%   PN-EN 50388-1 wiaze ocene ukladu zasilania z mozliwoscia realizacji
%   zadanego rozkladu jazdy, a nie wylacznie z dotrzymaniem wartosci
%   chwilowych napiecia. Odchylka czasu przejazdu stanowi bezposrednia
%   miare tej zdolnosci i jest dostepna wylacznie przy wlaczonym
%   sprzezeniu ruchu z napieciem sieci (O.coupled_motion = true).
%
%   Przy wylaczonym sprzezeniu trajektorie pojazdow sa identyczne we
%   wszystkich wariantach, wobec czego odchylka jest tozsamosciowo rowna
%   zeru i nie niesie informacji. Funkcja sygnalizuje taka sytuacje.
%
%   Zobacz tez: RUNVARIANT, COLLECTRESULTS

n = numel(R);
for k = 1:n
    R(k).delay_max  = NaN;
    R(k).delay_mean = NaN;
end

if n == 0
    D = table();
    return
end

% --- Budowa klucza grupujacego ---
key = strings(n, 1);
for k = 1:n
    key(k) = sprintf('%s|%g|%s', R(k).scenario, R(k).spacing_km, ...
                     R(k).catenary);
end

is_ref = false(n, 1);
for k = 1:n
    is_ref(k) = strcmpi(R(k).state, 'S0') && strcmpi(R(k).config, 'A');
end

ref_idx = find(is_ref);
n_matched = 0;

for k = 1:n
    % Odszukanie wariantu odniesienia o zgodnym kluczu
    j = ref_idx(key(ref_idx) == key(k));
    if isempty(j)
        continue
    end
    j = j(1);

    t_ref = R(j).t_exit;
    t_var = R(k).t_exit;

    m = min(numel(t_ref), numel(t_var));
    if m == 0
        continue
    end

    d = t_var(1:m) - t_ref(1:m);
    d = d(~isnan(d));

    if isempty(d)
        continue
    end

    R(k).delay_max  = max(d);
    R(k).delay_mean = mean(d);
    n_matched = n_matched + 1;
end

% --- Zestawienie ---
id      = [R.id]';
state   = string({R.state}');
config  = string({R.config}');
spacing = [R.spacing_km]';
cat     = string({R.catenary}');
dmax    = [R.delay_max]';
dmean   = [R.delay_mean]';

D = table(id, state, config, spacing, cat, dmax, dmean);
D.Properties.VariableNames{6} = 'delay_max_s';
D.Properties.VariableNames{7} = 'delay_mean_s';

% --- Kontrola sensownosci wyniku ---
valid = dmax(~isnan(dmax));
if ~isempty(valid) && all(abs(valid) < 1e-6)
    warning('computeDelay:noCoupling', ...
        ['Wszystkie odchylki sa zerowe. Prawdopodobnie obliczenia ' ...
         'wykonano\nprzy O.coupled_motion = false, przy ktorym ' ...
         'trajektorie pojazdow sa\nidentyczne we wszystkich wariantach.']);
end

if n_matched == 0
    warning('computeDelay:noReference', ...
        ['Nie odnaleziono wariantow odniesienia (S0, konfiguracja A). ' ...
         'Odchylki\npozostaja niewyznaczone.']);
end

end
