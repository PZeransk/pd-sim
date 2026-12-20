function C = catenary_types(name)
%CATENARY_TYPES Katalog typow sieci trakcyjnej.
%
%   C = CATENARY_TYPES() zwraca tablice struktur z typami sieci.
%   C = CATENARY_TYPES(name) zwraca strukture dla typu o zadanej nazwie.
%
%   W studium przypadku linii CMK wystepuje jeden typ sieci:
%   2C120-2C, 440 mm2 Cu, przy 15 % zuzyciu przewodow jezdnych.
%   Rezystancje jednostkowa jednego toru przyjeto wprost z briefu
%   "Dane do studium przypadku", rozdz. 3. Wartosc ta obejmuje wylacznie
%   siec jezdna; obwod powrotny (szyny) modelowany jest oddzielnie
%   w BUILDTOPOLOGY.
%
%   Pola struktury:
%     name     - oznaczenie typu sieci
%     A_cu     - laczny przekroj miedzi, mm^2
%     wear     - zuzycie przewodow jezdnych przyjete w R_km, -
%     R_km     - rezystancja jednostkowa sieci jezdnej jednego toru, Ohm/km
%     I_rated  - obciazalnosc sieci jezdnej, A
%                (I_rated_new * k_I); kryterium K5 (NORMCHECK)
%     I_rated_new - obciazalnosc wg wykazu zarzadcy, A
%     k_I      - wspolczynnik obciazalnosci, - (1,00: bez redukcji)
%     usage    - opis
%
%   Obciazalnosc nie wystepuje w briefie. Przyjeto ja wg wykazu
%   parametrow sieci trakcyjnej PKP PLK (Regulamin sieci 2026/2027,
%   zalacznik 2.12, v.27 z 19.11.2026): linia 4, tor N km 5,081-220,358
%   i tor P km 5,081-222,407, siec 2C120-2C-3, 200 km/h, 2540 A.
%   Wykaz podaje jedna wartosc dla typu sieci, bez rozroznienia stanu
%   zuzycia, dlatego k_I = 1,00 (wczesniej 0,91, czyli 2311 A).
%   Pola I_rated_new i k_I pozostawiono dla zgodnosci struktury.
%
%   Zobacz tez: NET_PARAMS, BUILDTOPOLOGY

%        name        A_cu  wear  R_km    I_rated_new  k_I   usage
defs = { ...
    '2C120-2C', 440, 0.15, 0.0457, 2540, 1.00, 'linia CMK, studium przypadku'};

n = size(defs, 1);
C = struct('name', {}, 'A_cu', {}, 'wear', {}, 'R_km', {}, ...
           'I_rated', {}, 'I_rated_new', {}, 'k_I', {}, ...
           'usage', {}, 'src', {}, 'verified', {});

for k = 1:n
    C(k).name    = defs{k, 1};
    C(k).A_cu    = defs{k, 2};
    C(k).wear    = defs{k, 3};
    C(k).R_km    = defs{k, 4};
    C(k).I_rated_new = defs{k, 5};
    C(k).k_I     = defs{k, 6};
    C(k).I_rated = C(k).I_rated_new * C(k).k_I;
    C(k).usage   = defs{k, 7};

    C(k).src.R_km    = 'brief, rozdz. 3 (440 mm2 Cu, 15 % zuzycia)';
    % Zrodlo: wykaz PKP PLK (uwagi promotora, 12.2026). Opis zamieniany
    % na tekst tabeli w PLSRC (EXPORTINPUTTABLES); po dodaniu pozycji
    % do bibliografii zamienic tam opis na \cite{...}.
    C(k).src.I_rated = 'PKP PLK, Regulamin sieci 2026/2027, zalacznik 2.12';

    C(k).verified.R_km    = true;
    C(k).verified.I_rated = true;
end

if nargin > 0 && ~isempty(name)
    idx = find(strcmp({C.name}, name), 1);
    if isempty(idx)
        error('catenary_types:unknownType', ...
              'Nieznany typ sieci trakcyjnej: %s. Dostepne: %s.', ...
              name, strjoin({C.name}, ', '));
    end
    C = C(idx);
end

end
