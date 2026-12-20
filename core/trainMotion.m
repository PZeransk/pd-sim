function [mode, F_dem, P_dem] = trainMotion(v, v_tgt, veh, grade_permille)
%TRAINMOTION Wyznaczenie zapotrzebowania na sile pociagowa i moc.
%
%   [mode, F_dem, P_dem] = TRAINMOTION(v, v_tgt, veh, grade_permille)
%   wyznacza rezim pracy pojazdu oraz zadana sile pociagowa i moc
%   mechaniczna na obwodzie kol, dla predkosci biezacej v, predkosci
%   zadanej v_tgt, parametrow pojazdu veh oraz pochylenia podluznego
%   toru wyrazonego w promilach.
%
%   Rezimy pracy:
%     'trac'  - rozruch albo jazda z przyspieszaniem
%     'cruise'- jazda ustalona, sila pociagowa rowna oporom ruchu
%     'brake' - hamowanie z odzyskiem energii
%     'coast' - wybieg
%
%   Opor ruchu wyznaczany jest z zaleznosci \eqref{wz:opor_ruchu}.
%   Sila pociagowa ograniczona jest wartoscia rozruchowa oraz
%   charakterystyka mocy stalej, zgodnie z rownaniem ruchu
%   \eqref{wz:rownanie_ruchu}.
%
%   Znak P_dem: wartosc dodatnia oznacza pobor mocy, wartosc ujemna
%   oznacza moc dostepna z hamowania odzyskowego.
%
%   Zobacz tez: TRAINCURRENTS, RUNVARIANT

G_ACC = 9.81;
V_EPS = 0.3;        % m/s, prog ponizej ktorego stosuje sie sile rozruchowa
V_TOL = 0.5;        % m/s, szerokosc pasma jazdy ustalonej

% --- Opor ruchu (wz:opor_ruchu) ---
W = veh.davis(1) + veh.davis(2) * v + veh.davis(3) * v^2;

% --- Skladowa od pochylenia podluznego ---
F_grade = veh.m * G_ACC * grade_permille / 1000;

% --- Ograniczenie sily pociagowej charakterystyka trakcyjna ---
if v < V_EPS
    F_max = veh.F_start;
else
    F_max = min(veh.F_start, veh.P_max / v);
end

if v < V_EPS
    F_brk_max = veh.F_start;
else
    F_brk_max = min(veh.F_start, veh.P_brake / v);
end

% --- Wybor rezimu ---
if v < v_tgt - V_TOL
    mode  = 'trac';
    F_dem = F_max;

elseif v > v_tgt + V_TOL
    mode  = 'brake';
    F_dem = -F_brk_max;

else
    % Jazda ustalona: sila rowna sumie oporow
    F_bal = W + F_grade;
    if F_bal > 0
        mode  = 'cruise';
        F_dem = min(F_bal, F_max);
    else
        % Opory ujemne (spadek) - wybieg albo hamowanie podtrzymujace
        mode  = 'coast';
        F_dem = max(F_bal, -F_brk_max);
    end
end

% --- Moc mechaniczna na obwodzie kol ---
P_dem = F_dem * max(v, V_EPS);

% Ograniczenie moca znamionowa pojazdu
if P_dem > 0
    P_dem = min(P_dem, veh.P_max);
else
    P_dem = max(P_dem, -veh.P_brake);
end

end
