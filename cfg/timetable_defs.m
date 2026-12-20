function T = timetable_defs(traffic, N, t_end, x_crit)
%TIMETABLE_DEFS Ruch pociagow w studium przypadku: rownomierny, staly.
%
%   T = TIMETABLE_DEFS(traffic, N, t_end, x_crit) zwraca wykaz pociagow
%   poruszajacych sie rownomiernie po odcinku o geometrii N (NET_PARAMS)
%   w horyzoncie [0, t_end] s.
%
%   Brief, rozdz. 1: "Przyjac rownomiernie przemieszczajace sie pociagi
%   z nastepstwem 5, 10, 15 min w kazdym kierunku, pobierajace prad
%   [...] stale wartosci pradow pociagow: 800, 1000, 1500, 2000 A
%   z predkosciami 160 i 200 km/h."
%
%   Struktura traffic:
%     headway_s - nastepstwo pociagow w kazdym kierunku, s
%     v_kmh     - predkosc pociagow, km/h
%     I_A       - prad pociagu, A (typ 'ICONST')
%     type      - 'ICONST' albo 'ETR470'
%     phase     - przesuniecie ruchu toru 2 wzgledem toru 1 jako ulamek
%                 nastepstwa (0..1) albo 'worst'
%     mode      - 'periodic' (domyslnie) - ruch okresowy w obu
%                 kierunkach jak wyzej; 'single' - jeden pociag na torze 1
%                 (kierunek rosnacego kilometrazu), wjezdzajacy na odcinek
%                 w chwili t = 0; tor 2 bez obciazenia. Tryb 'single'
%                 sluzy pokazaniu wplywu polaczen poprzecznych torow
%                 (kabina sekcyjna, praca kabinowa wylaczonej podstacji),
%                 ktory przy jednakowym obciazeniu obu torow jest slabo
%                 widoczny (uwagi promotora, 12.2026). Pola headway_s
%                 i phase nie wplywaja wtedy na ruch.
%
%   Tor 1 - kierunek rosnacego kilometrazu (dir = +1), tor 2 - kierunek
%   przeciwny (dir = -1).
%
%   PRZESUNIECIE FAZOWE. Przy jednakowym nastepstwie i predkosci w obu
%   kierunkach pociagi przeciwnych kierunkow mijaja sie zawsze w tych
%   samych punktach, oddalonych od siebie o v*h/2. Polozenie tych punktow
%   zalezy od przesuniecia phase i decyduje o najwiekszym spadku
%   napiecia. Wartosc 'worst' wybiera przesuniecie, przy ktorym jeden
%   z punktow mijania pokrywa sie z polozeniem x_crit (obiekt wylaczony,
%   a w stanie normalnym srodek najdluzszego przesla miedzy podstacjami).
%   Wyprowadzenie: x_mijania = L/2 + v*h*(k + phase)/2, k calkowite.
%
%   Ruch jest okresowy z okresem rownym nastepstwu. Pociagi rozmieszczone
%   sa na odcinku juz w chwili t = 0 (t_entry < 0), aby obliczenia nie
%   wymagaly okresu rozbiegowego.
%
%   Pola wyniku:
%     trains  - tablica struktur: type, track, dir, t_entry, v, I
%     t_end   - horyzont obliczen, s
%     period  - okres ruchu, s
%     phase   - przyjete przesuniecie fazowe, -
%     transit - czas przejazdu odcinka, s
%
%   Zobacz tez: NET_PARAMS, RUNVARIANT, VARIANT_MATRIX

if nargin < 4
    x_crit = NaN;
end

L = N.L_total;
h = traffic.headway_s;
v = traffic.v_kmh / 3.6;

if ~(h > 0 && v > 0)
    error('timetable_defs:badTraffic', ...
          'Nastepstwo i predkosc musza byc dodatnie.');
end

mode = 'periodic';
if isfield(traffic, 'mode') && ~isempty(traffic.mode)
    mode = lower(char(traffic.mode));
end

% --- Jeden pociag w jednym kierunku ---
if strcmp(mode, 'single')
    T.phase   = NaN;
    T.period  = h;
    T.t_end   = t_end;
    T.transit = L / v;
    T.x_crit  = x_crit;
    T.mode    = mode;
    T.trains  = struct('type', traffic.type, 'track', 1, 'dir', +1, ...
                       't_entry', 0, 'v', v, 'I', traffic.I_A);
    T.src.timetable = 'jeden pociag na torze 1 (uwagi promotora)';
    T.verified.timetable = true;
    return
elseif ~strcmp(mode, 'periodic')
    error('timetable_defs:mode', 'Nieznany tryb ruchu: %s.', mode);
end

% --- Przesuniecie fazowe ---
if ischar(traffic.phase) || isstring(traffic.phase)
    if ~strcmpi(traffic.phase, 'worst')
        error('timetable_defs:phase', 'Nieznany tryb przesuniecia: %s.', ...
              traffic.phase);
    end
    if isnan(x_crit)
        x_crit = L / 2;
    end
    phase = mod(2 * (x_crit - L/2) / (v * h), 1);
else
    phase = mod(traffic.phase, 1);
end

T.phase   = phase;
T.period  = h;
T.t_end   = t_end;
T.transit = L / v;
T.x_crit  = x_crit;

% --- Wykaz pociagow ---
n_lo = -ceil(L / (v * h)) - 1;
n_hi = ceil(t_end / h) + 1;

trains = struct('type', {}, 'track', {}, 'dir', {}, 't_entry', {}, ...
                'v', {}, 'I', {});
k = 0;
for trk = 1:2
    if trk == 1
        dirn = +1;
        off  = 0;
    else
        dirn = -1;
        off  = phase * h;
    end
    for n = n_lo:n_hi
        t0 = n * h + off;
        % Pociag obecny na odcinku w czesci horyzontu
        if t0 + L / v < 0 || t0 > t_end
            continue
        end
        k = k + 1;
        trains(k).type    = traffic.type;
        trains(k).track   = trk;
        trains(k).dir     = dirn;
        trains(k).t_entry = t0;
        trains(k).v       = v;
        trains(k).I       = traffic.I_A;
    end
end

T.trains = trains;
T.mode   = mode;

T.src.timetable = 'brief, rozdz. 1';
T.verified.timetable = true;

end
