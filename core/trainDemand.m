function [P_mech, info] = trainDemand(veh, v_ms, grade_permille)
%TRAINDEMAND Moc mechaniczna pociagu jadacego ze stala predkoscia.
%
%   [P_mech, info] = TRAINDEMAND(veh, v_ms, grade_permille) wyznacza moc
%   na obwodzie kol pociagu o parametrach veh (ROLLING_STOCK, typ
%   'ETR470') jadacego ze stala predkoscia v_ms po odcinku o pochyleniu
%   grade_permille.
%
%   Przy jezdzie ze stala predkoscia sila pociagowa rowna jest sumie
%   oporu ruchu R0(v) i skladowej od pochylenia m*g*i. Sila ta nie moze
%   przekroczyc charakterystyki trakcyjnej Ftr(v); w razie przekroczenia
%   pociag nie utrzymalby zadanej predkosci, co jest sygnalizowane
%   w info.feasible.
%
%   Model sluzy do wariantow kontrolnych porownujacych prad pociagu
%   ETR470 z zakresem pradow przyjetym w briefie; ruch nie jest
%   calkowany, poniewaz brief zaklada ruch rownomierny.
%
%   Zobacz tez: ROLLING_STOCK, TRAINCURRENTS, RUNVARIANT

if nargin < 3
    grade_permille = 0;
end

G_ACC = 9.81;
v_kmh = v_ms * 3.6;

R0  = interp1(veh.v_tab, veh.R0_tab,  v_kmh, 'linear', 'extrap');
Ftr = interp1(veh.v_tab, veh.Ftr_tab, v_kmh, 'linear', 'extrap');

F = R0 + veh.m * G_ACC * grade_permille / 1000;

info.F_req    = F;
info.F_max    = Ftr;
info.feasible = F <= Ftr;

F = min(F, Ftr);
P_mech = F * v_ms;

end
