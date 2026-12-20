function P = compareLoadModels(T)
%COMPARELOADMODELS Pary wariantow z odbiornikiem pradu i mocy stalej.
%
%   P = COMPARELOADMODELS(T) laczy kazdy wariant grupy 'cpower'
%   (odbiornik mocy stalej P = I*Un) z wariantem grupy 'main' (odbiornik
%   pradu stalego I) o tym samym przypadku, stanie pracy, konfiguracji
%   zasobnika i przypadku ruchu. Zwraca pusta tabele, gdy w T brak
%   ktorejkolwiek z grup.
%
%   Kolumny tabeli P (przyrostek _I: odbiornik pradu stalego, _P:
%   odbiornik mocy stalej):
%     case_id, state, config, scenario, headway_min, v_kmh, I_train
%     U_min_I, U_min_P, dU_min        - najmniejsze napiecie na
%                                       pantografie i roznica P - I, V
%     U_train_I, U_train_P, dU_train  - najmniejsze napiecie uzyteczne
%                                       srednie pociagu, V
%     U_zone_I, U_zone_P              - najmniejsze napiecie uzyteczne
%                                       srednie strefy, V
%     k_I, k_P                        - krotnosc pradu najbardziej
%                                       obciazonej podstacji
%     I_mean_I, I_mean_P              - sredni prad pociagu, A
%     E_sub_I, E_sub_P                - energia podstacji, kWh
%     pass_I, pass_P                  - wynik zbiorczy K1-K5
%     failed_P                        - kryteria naruszone przy P
%     changed                         - zmiana wyniku zbiorczego
%     n_unconv_P                      - kroki bez zbieznosci solwera (P)
%
%   Wartosc dodatnia dU_min oznacza napiecie wyzsze przy odbiorniku mocy
%   stalej. Wystepuje ona, gdy napiecie przekracza Un: odbiornik mocy
%   stalej pobiera wtedy prad mniejszy od zadanego.
%
%   Zobacz tez: VARIANT_MATRIX, EXPORTTABLES, TRAINCURRENTS

P = table();
if isempty(T) || ~any(T.group == "cpower") || ~any(T.group == "main")
    return
end

A = T(T.group == "main", :);
B = T(T.group == "cpower", :);

keyA = A.case_id + "|" + A.state + "|" + A.config + "|" + A.scenario;
keyB = B.case_id + "|" + B.state + "|" + B.config + "|" + B.scenario;
[tf, loc] = ismember(keyB, keyA);

if any(~tf)
    warning('compareLoadModels:unpaired', ...
            ['%d wariantow grupy ''cpower'' nie ma odpowiednika ' ...
             'w grupie ''main'' i pominieto je.'], sum(~tf));
end
if ~any(tf)
    return
end

B = B(tf, :);
A = A(loc(tf), :);

P = B(:, {'case_id', 'state', 'config', 'scenario', ...
          'headway_min', 'v_kmh', 'I_train'});

P.U_min_I   = A.U_min;
P.U_min_P   = B.U_min;
P.dU_min    = B.U_min - A.U_min;
P.U_train_I = A.U_use_train;
P.U_train_P = B.U_use_train;
P.dU_train  = B.U_use_train - A.U_use_train;
P.U_zone_I  = A.U_use_zone;
P.U_zone_P  = B.U_use_zone;
P.k_I       = A.k_sub_max;
P.k_P       = B.k_sub_max;
P.I_mean_I  = A.I_train_mean;
P.I_mean_P  = B.I_train_mean;
P.E_sub_I   = A.E_sub;
P.E_sub_P   = B.E_sub;
P.pass_I    = A.pass;
P.pass_P    = B.pass;
P.failed_P  = B.failed;
P.changed   = A.pass ~= B.pass;
P.n_unconv_P = B.n_unconverged;

end
