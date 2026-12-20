function [tab, info] = overload_classes(cls)
%OVERLOAD_CLASSES Klasy przeciazalnosci pradowej zespolow prostownikowych.
%
%   [tab, info] = OVERLOAD_CLASSES(cls) zwraca tablice obciazen
%   dopuszczalnych dla klasy cls ('I'...'VI'). Kazdy wiersz tablicy ma
%   postac [krotnosc pradu znamionowego (p.u. I_dN), dopuszczalny czas
%   trwania w s]:
%
%     pierwszy wiersz  - obciazenie trwale (czas Inf),
%     kolejne wiersze  - poziomy przeciazenia w porzadku rosnacym.
%
%   Interpretacja przyjeta w NORMCHECK: prad wiekszy od krotnosci
%   z wiersza j-1 moze plynac nieprzerwanie co najwyzej przez czas
%   podany w wierszu j; prad wiekszy od najwyzszej krotnosci jest
%   niedopuszczalny. Sprawdzany jest najdluzszy nieprzerwany przedzial
%   przekroczenia, wyznaczany w RUNVARIANT.
%
%   ZRODLA KLAS. Klasy obciazenia I-VI definiuje IEC 60146-1-1 (w
%   poprzednich wersjach kodu oznaczana jako PN-EN 60146-1-1).
%   EN 50328 (przeksztaltniki podstacji trakcyjnych) zawiera wylacznie
%   klase VI. Wartosci klasy III (PD-16, PD-17 wg tabeli 1 briefu) oraz
%   klasy VI potwierdzono w tekscie norm (29.10.2026). Klas I, II, IV i V
%   nie sprawdzano - info.verified = false. Klasy VIa i VIb (PK-17) nie
%   wystepuja ani w EN 50328, ani w IEC 60146-1-1.
%
%   Brief przywoluje EN 50328, a urzadzenia odcinka sa klasy III, ktorej
%   EN 50328 nie definiuje. Decyzja autora (14.11.2026): kryterium K3
%   oceniane jest wedlug klasy urzadzen podanej w SUBSTATION_TYPES,
%   a zrodlem wartosci klasy III jest IEC 60146-1-1.
%
%   Model nie zawiera modelu cieplnego ani warunku poprzedzajacego
%   obciazenia znamionowego; ocena obejmuje wartosc pradu i czas jego
%   trwania.
%
%   Zobacz tez: NORMCHECK, SUBSTATION_TYPES

if nargin < 1 || isempty(cls)
    cls = 'III';
end

SRC_IEC = 'IEC 60146-1-1';

switch upper(cls)
    case 'I'
        tab = [1.00, Inf];
        src = sprintf('%s, klasa I [DO WERYFIKACJI]', SRC_IEC);
        ver = false;
    case 'II'
        tab = [1.00, Inf; 1.50,   60];
        src = sprintf('%s, klasa II [DO WERYFIKACJI]', SRC_IEC);
        ver = false;
    case 'III'
        tab = [1.00, Inf; 1.50,  120; 2.00,  10];
        src = sprintf('%s, klasa III', SRC_IEC);
        ver = true;
    case 'IV'
        tab = [1.00, Inf; 1.25, 7200; 2.00,  10];
        src = sprintf('%s, klasa IV [DO WERYFIKACJI]', SRC_IEC);
        ver = false;
    case 'V'
        tab = [1.00, Inf; 1.50, 7200; 2.00,  60];
        src = sprintf('%s, klasa V [DO WERYFIKACJI]', SRC_IEC);
        ver = false;
    case 'VI'
        tab = [1.00, Inf; 1.50, 7200; 3.00,  60];
        src = sprintf('EN 50328, klasa VI (zgodna z %s)', SRC_IEC);
        ver = true;
    otherwise
        error('overload_classes:unknownClass', ...
              ['Brak definicji klasy przeciazalnosci %s. Klasy VIa/VIb ' ...
               'nie wystepuja w EN 50328 ani w IEC 60146-1-1 - ' ...
               'wymagaja danych producenta zespolu.'], cls);
end

info.cls      = upper(cls);
info.src      = src;
info.verified = ver;

end
