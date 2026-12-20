function [v_tgt, k_next, t_dwell] = targetSpeed(x, v, dirn, v_line, ...
                                                stops, k_next, t_dwell, ...
                                                veh, T, dt)
%TARGETSPEED Predkosc zadana pojazdu wynikajaca z rozkladu postojow.
%
%   [v_tgt, k_next, t_dwell] = TARGETSPEED(x, v, dirn, v_line, stops,
%   k_next, t_dwell, veh, T, dt) wyznacza predkosc zadana pojazdu
%   znajdujacego sie w polozeniu x i poruszajacego sie z predkoscia v
%   w kierunku dirn, przy zadanym wykazie polozen postojow.
%
%   Argumenty stanu:
%     k_next  - numer najblizszego postoju przed pojazdem
%     t_dwell - pozostaly czas postoju, s
%
%   Funkcja zwraca zaktualizowane wartosci obu wielkosci stanu, wobec
%   czego wywolujacy przechowuje je pomiedzy krokami czasowymi.
%
%   DROGA HAMOWANIA. Pojazd rozpoczyna hamowanie, gdy odleglosc do
%   postoju maleje do drogi potrzebnej na zatrzymanie. Przy hamowaniu
%   o stalej mocy P_brake sila hamowania wynosi P/v, skad
%
%       m*v*dv/dx = -P/v   =>   s_h = m*v^3 / (3*P)
%
%   Zaleznosc ta obowiazuje w zakresie ograniczenia mocowego. Przy malej
%   predkosci sila ograniczona jest wartoscia F_start, co skraca droge
%   hamowania; pominiecie tego ograniczenia dziala na korzysc
%   bezpieczenstwa obliczen, poniewaz prowadzi do wczesniejszego
%   rozpoczecia hamowania. Wynik powiekszany jest o zapas T.k_brake
%   uwzgledniajacy skonczony krok calkowania.
%
%   Model nie odwzorowuje hamowania nagleego ani ograniczen predkosci
%   wynikajacych z profilu linii; sluzy wylacznie wytworzeniu powtarzalnych
%   cykli rozruchu i hamowania, stanowiacych zrodlo energii odzysku
%   (sek:scenariusze_ruchowe).
%
%   Zobacz tez: TRAINMOTION, TIMETABLE_DEFS, RUNVARIANT

V_STOP = 0.5;       % m/s, predkosc uznawana za zatrzymanie
S_STOP = 150;       % m, tolerancja polozenia zatrzymania

% --- Postoj w toku ---
if t_dwell > 0
    t_dwell = t_dwell - dt;
    v_tgt = 0;
    if t_dwell <= 0
        t_dwell = 0;
        k_next  = k_next + 1;    % zwolnienie do nastepnego postoju
    end
    return
end

% --- Brak dalszych postojow ---
if isempty(stops) || k_next > numel(stops)
    v_tgt = v_line;
    return
end

% --- Odleglosc do najblizszego postoju ---
s = (stops(k_next) - x) * dirn;

if s <= 0 && v < V_STOP
    % Pojazd zatrzymany w okolicy postoju
    t_dwell = T.t_dwell;
    v_tgt   = 0;
    return
end

if s <= 0
    % Postoj miniety bez zatrzymania - pominiecie go zapobiega
    % zablokowaniu pojazdu na postoju lezacym za nim
    k_next = k_next + 1;
    v_tgt  = v_line;
    return
end

% --- Droga hamowania ---
if veh.P_brake > 0
    s_brake = veh.m * v^3 / (3 * veh.P_brake);
else
    s_brake = 0;
end
s_brake = s_brake * T.k_brake;

if s <= max(s_brake, S_STOP) && v >= V_STOP
    v_tgt = 0;
elseif s <= S_STOP && v < V_STOP
    t_dwell = T.t_dwell;
    v_tgt   = 0;
else
    v_tgt = v_line;
end

end
