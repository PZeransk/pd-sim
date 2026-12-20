function [soc_new, e_chg, e_dis, dE] = updateSOC(soc, p_int, dt, S)
%UPDATESOC Calkowanie stanu naladowania zasobnika energii.
%
%   [soc_new, e_chg, e_dis, dE] = UPDATESOC(soc, p_int, dt, S) wyznacza
%   stan naladowania po kroku dt przy mocy po stronie ogniw p_int.
%
%   Realizowana jest zaleznosc \eqref{wz:soc} w postaci przyrostowej:
%   przy ladowaniu do ogniw trafia energia pomniejszona o sprawnosc
%   ladowania, przy rozladowaniu pobierana jest energia powiekszona
%   o straty rozladowania.
%
%   Znak p_int: dodatni - rozladowanie, ujemny - ladowanie.
%
%   Wyniki:
%     e_chg, e_dis - energie w kroku po stronie ogniw (przed sprawnoscia
%                    ladowania/rozladowania, za przeksztaltnikiem), J;
%                    do bilansu obwodu \eqref{wz:bilans_energii} RUNVARIANT
%                    uzywa energii po stronie sieci, wyznaczanej z p_st_line
%     dE           - zmiana energii zgromadzonej w ogniwach, J; jej suma
%                    narastajaca sluzy RUNVARIANT do wyznaczenia
%                    energii wymaganej dla zadanego czasu trwania awarii
%
%   Zobacz tez: STORAGECONTROL, RUNVARIANT

if p_int >= 0
    dE = -(p_int / S.eta_dis) * dt;
    e_dis = p_int * dt;
    e_chg = 0;
else
    dE = (-p_int * S.eta_chg) * dt;
    e_chg = -p_int * dt;
    e_dis = 0;
end

soc_new = soc + dE / S.E_n;
soc_new = min(max(soc_new, S.soc_min), S.soc_max);

end
