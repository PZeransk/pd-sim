function [p_line, p_int, p_req] = storageControl(u, soc, S)
%STORAGECONTROL Charakterystyka sterowania zasobnika energii.
%
%   [p_line, p_int, p_req] = STORAGECONTROL(u, soc, S) wyznacza moc
%   zasobnika przy napieciu u na zaciskach (szyny zbiorcze - szyny
%   obwodu powrotnego), stanie naladowania soc i parametrach S.
%
%   Znak p_line: wartosc dodatnia - oddawanie mocy do sieci
%   (rozladowanie), ujemna - pobor mocy z sieci (ladowanie). p_int jest
%   moca po stronie ogniw (z uwzglednieniem sprawnosci przeksztaltnika),
%   p_req - moca wynikajaca z charakterystyki napieciowej przed
%   ograniczeniem wynikajacym ze stanu naladowania; roznica p_req
%   i p_line sluzy do wykrycia wyczerpania zasobnika (kryterium K6).
%
%   Statyczna charakterystyka napieciowa z pasmem nieczulosci
%   \eqref{wz:sterowanie_zasobnika}:
%     u > U_chg  - ladowanie, moc rosnaca liniowo do P_chg_max przy
%                  nastawie U_chg_full,
%     u < U_dis  - rozladowanie, moc rosnaca liniowo do P_dis_max przy
%                  nastawie U_dis_full,
%     w pasmie   - moc zerowa.
%
%   W studium przypadku prog U_chg lezy ponizej napiecia jalowego
%   podstacji sasiednich (STORAGE_PARAMS), wobec czego ta sama
%   charakterystyka realizuje doladowanie z sieci trakcyjnej w okresach
%   braku obciazenia w poblizu punktu przylaczenia.
%
%   W strefie o szerokosci S.soc_derate przy granicach zakresu SOC moc
%   ograniczana jest proporcjonalnie, co zapobiega skokowemu odlaczeniu
%   zasobnika i oscylacjom petli iteracyjnej.
%
%   Zobacz tez: UPDATESOC, SOLVETIMESTEP, STORAGE_PARAMS

U_FLOOR = 100;
u = max(u, U_FLOOR);

if u > S.U_chg
    span = max(S.U_chg_full - S.U_chg, 1);
    k    = min((u - S.U_chg) / span, 1);
    p_line = -S.P_chg_max * k;
elseif u < S.U_dis
    span = max(S.U_dis - S.U_dis_full, 1);
    k    = min((S.U_dis - u) / span, 1);
    p_line = S.P_dis_max * k;
else
    p_line = 0;
end

p_req = p_line;

d = max(S.soc_derate, 1e-9);
if p_line > 0
    k_soc = (soc - S.soc_min) / d;
else
    k_soc = (S.soc_max - soc) / d;
end
k_soc  = min(max(k_soc, 0), 1);
p_line = p_line * k_soc;

if p_line > 0
    p_int = p_line / S.eta_conv;
else
    p_int = p_line * S.eta_conv;
end

end
