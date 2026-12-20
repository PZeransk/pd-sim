function L = norm_limits(line_category)
%NORM_LIMITS Wartosci graniczne wg PN-EN 50163 i PN-EN 50388-1.
%
%   L = NORM_LIMITS() zwraca wartosci graniczne dla linii duzych
%   predkosci (kategoria domyslna dla linii CMK).
%   L = NORM_LIMITS(line_category) przyjmuje 'HS' (linia duzych
%   predkosci) albo 'conventional' (linia konwencjonalna).
%
%   Pola struktury:
%     Un         - napiecie znamionowe systemu, V
%     Umin2      - najnizsze napiecie nietrwale, V
%     Umin1      - najnizsze napiecie trwale, V
%     Umax1      - najwyzsze napiecie trwale, V
%     Umax2      - najwyzsze napiecie nietrwale, V
%     Uuse_train - min. napiecie uzyteczne srednie dla pociagu, V
%     Uuse_zone  - min. napiecie uzyteczne srednie dla strefy, V
%     t_min2     - dopuszczalny czas trwania Umin2 <= U < Umin1, s
%     t_max2     - dopuszczalny czas trwania Umax1 < U <= Umax2, s
%     Ugr        - napiecie, przy ktorym prad pojazdu spada do zera, V
%     U_lim_lo   - dolny kraniec ograniczenia pradu (= Ugr), V
%     U_lim_hi   - gorny kraniec ograniczenia pradu (0,9 Un), V
%     category   - kategoria linii
%
%   Napiecie uzyteczne srednie: dla 3 kV DC 2700 V dla v <= 200 km/h
%   i 2800 V dla v > 200 km/h, jednakowo dla pociagu i strefy.
%   Kategoria 'HS' przyjeta ze wzgledu na predkosc linii CMK (250 km/h),
%   a nie predkosc pociagow w obliczeniach (160 i 200 km/h). Wartosci napiec i czasow potwierdzono w tekscie
%   PN-EN 50163 i PN-EN 50388-1 (29.10.2026). Otwarte pozostaje
%   zaliczenie odcinka CMK do linii duzych predkosci (PN-EN 50388-1,
%   TSI ENE) - pole verified.line_category = false.
%
%   Zobacz tez: CHECKPARAMS, NORMCHECK

if nargin < 1 || isempty(line_category)
    line_category = 'HS';
end

% --- PN-EN 50163, tablica 1, system 3 kV DC ---
L.Un    = 3000;   % V
L.Umin2 = 2000;   % V
L.Umin1 = 2000;   % V
L.Umax1 = 3600;   % V
L.Umax2 = 3900;   % V

% --- PN-EN 50388-1, napiecie uzyteczne srednie ---
switch lower(line_category)
    case {'hs', 'high-speed', 'duze_predkosci'}
        L.Uuse_train = 2800;   % V
        L.Uuse_zone  = 2800;   % V
        L.category   = 'HS';
    case {'conventional', 'konwencjonalna'}
        L.Uuse_train = 2700;   % V
        L.Uuse_zone  = 2700;   % V
        L.category   = 'conventional';
    otherwise
        error('norm_limits:category', ...
              'Nieznana kategoria linii: %s.', line_category);
end

% --- Dopuszczalne czasy trwania odchylen (PN-EN 50163) ---
L.t_min2 = 120;   % s
L.t_max2 = 300;   % s

% --- Ograniczenie poboru pradu przez pojazd (PN-EN 50388-1) ---
% Pojazd pobiera pelny prad przy U >= U_lim_hi = 0,9*Un. Ponizej tej
% wartosci prad maleje liniowo do zera przy U_lim_lo = Ugr = 2000 V
% (uwagi promotora, 12.2026). Charakterystyka obowiazuje w modelach
% 'current_lim' (macierz glowna) i 'power' (grupa 'cpower', pociag
% ETR470), patrz TRAINCURRENTS. Model 'current' jej nie stosuje.
% Wartosci nie sprawdzone w tekscie PN-EN 50388-1 - verified.Ugr = false.
L.Ugr      = 2000;          % V, napiecie, przy ktorym prad spada do zera
L.U_lim_lo = L.Ugr;         % V
L.U_lim_hi = 0.9 * L.Un;    % V, 2700 V - poczatek ograniczania

% --- Metadane zrodlowe ---
L.src.standard_voltage = 'PN-EN 50163, tabl. 1';
L.src.useful_voltage   = 'PN-EN 50388-1:2023';
L.src.durations        = 'PN-EN 50163';
L.src.Ugr              = ['PN-EN 50388-1: pelny prad powyzej 0,9 Un, ' ...
                          'liniowo do zera przy 2000 V [DO WERYFIKACJI]'];
L.src.line_category    = ['zaliczenie odcinka CMK do kategorii ' ...
                          L.category ' (PN-EN 50388-1, TSI ENE) ' ...
                          '[DO WERYFIKACJI]'];

% Wartosci liczbowe potwierdzone w tekscie norm (29.10.2026).
L.verified.standard_voltage = true;
L.verified.useful_voltage   = true;
L.verified.durations        = true;
L.verified.Ugr              = false;
% Kwestia interpretacyjna - do uzgodnienia z promotorem.
L.verified.line_category    = false;

end
