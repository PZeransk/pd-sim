function [i_pant, P_line, P_rheo, P_req] = trainCurrents(u, P_mech, veh, L, I_const)
%TRAINCURRENTS Prad pojazdu z uwzglednieniem ograniczen napieciowych.
%
%   [i_pant, P_line, P_rheo] = TRAINCURRENTS(u, P_mech, veh, L)
%   wyznacza prad pobierany albo oddawany przez pojazd przy napieciu
%   na pantografie u, zapotrzebowaniu na moc mechaniczna P_mech,
%   parametrach pojazdu veh i wartosciach granicznych L.
%
%   [...] = TRAINCURRENTS(u, P_mech, veh, L, I_const) odwzorowuje
%   odbiornik pradu zadanego I_const zamiast odbiornika mocy stalej.
%   Brief "Dane do studium przypadku" (rozdz. 1) dopuszcza przyjecie
%   stalych pradow pociagow 800-2000 A jako rozwiazanie zastepcze
%   wobec symulacji ruchu.
%     - Gdy L.i_limit = true (model 'current_lim', macierz glowna),
%       prad zadany ograniczany jest wedlug PN-EN 50388-1: pelny prad
%       przy u >= L.U_lim_hi, ponizej liniowo do zera przy L.U_lim_lo
%       (\eqref{wz:ograniczenie_pradu}).
%     - Gdy pole L.i_limit nie istnieje albo jest false (model
%       'current'), prad jest staly niezaleznie od napiecia. Ten tryb
%       wykorzystywany jest w porownaniu z rozwiazaniem analitycznym
%       \eqref{wz:spadek_analityczny} i jako przypadek odniesienia bez
%       ograniczenia.
%   Odbiornik mocy stalej stosowany jest w wariantach porownawczych
%   (grupa 'cpower', VARIANT_MATRIX) oraz dla pociagu ETR470.
%
%   P_req - moc, ktora pojazd pobralby przy napieciu u bez ograniczenia
%   pradu, W. Roznica P_req - P_line jest moca niedostarczona pojazdowi
%   wskutek ograniczenia (zero przy hamowaniu).
%
%   Znak i_pant: wartosc dodatnia oznacza pobor pradu z sieci, wartosc
%   ujemna oznacza oddawanie pradu do sieci.
%
%   Odwzorowano trzy mechanizmy:
%
%   1. Charakterystyka mocy stalej \eqref{wz:prad_pojazdu}, obowiazujaca
%      w zakresie napiec, w ktorym pojazd nie ogranicza poboru pradu.
%
%   2. Ograniczenie poboru pradu przy obnizonym napieciu
%      \eqref{wz:ograniczenie_pradu}, wymagane norma PN-EN 50388-1.
%      Ponizej L.U_lim_hi = 0,9 Un prad maleje liniowo i osiaga zero
%      przy L.U_lim_lo = 2000 V. Charakterystyka jest ciagla w punkcie
%      U_lim_hi: prad ograniczenia startuje od P_line/U_lim_hi.
%
%   3. Warunek odbiorczosci sieci \eqref{wz:warunek_odbiorczosci}.
%      W odroznieniu od zapisu skokowego przyjeto liniowe wygaszanie
%      mocy zwracanej w przedziale od Umax1 do Umax2. Zmiana ta ma
%      dwojakie uzasadnienie: odpowiada rzeczywistemu zachowaniu ukladu
%      regulacji pojazdu, ktory ogranicza moc zwracana w sposob ciagly,
%      oraz usuwa nieciaglosc powodujaca oscylacje petli iteracyjnej
%      solwera. Roznica wzgledem zapisu skokowego dotyczy waskiego
%      przedzialu napiec i nie wplywa na bilans energii w istotny sposob.
%
%   Moc niemozliwa do zwrocenia do sieci rozpraszana jest w rezystorze
%   hamowania pojazdu i zwracana jako P_rheo.
%
%   Zobacz tez: TRAINMOTION, SOLVETIMESTEP, ANALYTICALCASE

U_FLOOR = 100;      % V, dolne ograniczenie numeryczne napiecia
u = max(u, U_FLOOR);

P_rheo = 0;

% --- Odbiornik pradu zadanego ---
if nargin >= 5 && ~isempty(I_const)
    P_req = I_const * u;
    if isfield(L, 'i_limit') && L.i_limit
        i_pant = I_const * limitFactor(u, L);       % model 'current_lim'
    else
        i_pant = I_const;                           % model 'current'
    end
    P_line = i_pant * u;
    return
end

if P_mech >= 0
    % ----------------------------------------------------------
    % Jazda: moc pobierana z sieci
    % ----------------------------------------------------------
    P_line = P_mech / veh.eta_trac + veh.P_aux;
    P_req  = P_line;

    if u >= L.U_lim_hi
        % Charakterystyka mocy stalej (wz:prad_pojazdu)
        i_pant = P_line / u;
    else
        % Ograniczenie poboru pradu (wz:ograniczenie_pradu)
        i_pant = (P_line / L.U_lim_hi) * limitFactor(u, L);
        P_line = i_pant * u;
    end

else
    % ----------------------------------------------------------
    % Hamowanie odzyskowe: moc oddawana do sieci
    % ----------------------------------------------------------
    P_avail = -P_mech * veh.eta_brake - veh.P_aux;
    P_avail = max(P_avail, 0);

    % Wspolczynnik odbiorczosci (wz:warunek_odbiorczosci, wersja ciagla)
    if u <= L.Umax1
        k_rec = 1;
    elseif u >= L.Umax2
        k_rec = 0;
    else
        k_rec = (L.Umax2 - u) / (L.Umax2 - L.Umax1);
    end

    P_regen = P_avail * k_rec;
    P_rheo  = P_avail - P_regen;

    P_line = -P_regen;
    P_req  = P_line;
    i_pant = P_line / u;
end

end

% ===============================================================
function k = limitFactor(u, L)
%LIMITFACTOR Wspolczynnik ograniczenia pradu wg PN-EN 50388-1.
%   k = 1 przy u >= U_lim_hi, k = 0 przy u <= U_lim_lo, liniowo pomiedzy.
k = (u - L.U_lim_lo) / (L.U_lim_hi - L.U_lim_lo);
k = min(max(k, 0), 1);
end
