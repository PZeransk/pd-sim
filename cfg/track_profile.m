function P = track_profile()
%TRACK_PROFILE Profil podluzny linii (pochylenia) na odcinku studium.
%
%   P = TRACK_PROFILE() zwraca profil podluzny linii nr 4 (CMK) na
%   odcinku PT Plaskowice - PT Lachow (km 119,38 - 155,50). Profil
%   wplywa wylacznie na pociag ETR470 (grupa 'etr470') i jest stosowany,
%   gdy opcja O.use_grade = true (SIM_OPTIONS): sila pociagowa
%   przy stalej predkosci rowna jest oporowi ruchu R0(v) powiekszonemu
%   o skladowa od pochylenia m*g*i (TRAINDEMAND). W macierzy glownej
%   pociagi pobieraja staly prad 800-2000 A (brief, rozdz. 1), wiec
%   profil nie ma na nia wplywu.
%
%   GDZIE WPISAC DANE. Wypelnic JEDNA z dwoch tablic ponizej (druga
%   pozostaje pusta). Obie puste - profil plaski (pochylenie 0).
%
%     P.km_elev  - punkty wysokosciowe [km linii, wysokosc m n.p.m.];
%                  pochylenie na odcinku miedzy kolejnymi punktami
%                  wyznaczane jest jako roznica wysokosci / dlugosc.
%                  Wystarczaja np. wysokosci kolejnych stacji
%                  i posterunkow (pochylenie srednie), dokladniejsze
%                  sa punkty zalamania niwelety z profilu podluznego.
%
%     P.km_grade - odcinki [km od, km do, pochylenie promile].
%                  Znak: wartosc dodatnia - wzniesienie w kierunku
%                  rosnacego kilometrazu (tor 1, kierunek Zawiercie),
%                  ujemna - spadek. Dla toru 2 znak odwracany jest
%                  automatycznie (TRACKGRADE).
%
%   Poza zakresem danych przyjmowane jest pochylenie 0.
%
%   ZRODLA DANYCH (brief ich nie podaje):
%     - profil podluzny linii z dokumentacji PKP PLK (projekt
%       "Dostosowanie CMK do predkosci 250 km/h") - przez promotora
%       albo PKP PLK; zrodlo najdokladniejsze,
%     - wysokosci terenu z Numerycznego Modelu Terenu (Geoportal,
%       GUGiK, dane otwarte) odczytane wzdluz osi toru co 0,5-1 km;
%       nasypy i wykopy sa w NMT widoczne jako powierzchnia terenu,
%       blad pochylenia sredniego na odcinku kilku km jest maly,
%     - wysokosci stacji i posterunkow (np. opisy stacji) - wylacznie
%       pochylenie srednie miedzy punktami.
%
%   Przyklad (wartosci FIKCYJNE, tylko format):
%       P.km_elev  = [119.38 250; 127.40 262; 136.40 255; 155.50 270];
%       P.km_grade = [119.38 127.40 1.5; 127.40 136.40 -0.8];
%
%   Pola wyniku:
%     km_elev, km_grade - dane wejsciowe jak wyzej
%     seg               - odcinki [km od, km do, pochylenie promile]
%                         po przeliczeniu (pusta tablica - profil plaski)
%     flat              - true, gdy brak danych
%     src               - opis zrodla danych
%
%   Zobacz tez: TRACKGRADE, TRAINDEMAND, NET_PARAMS

% ---------------------------------------------------------------
% DANE - wpisac tutaj
% ---------------------------------------------------------------
% Wysokosci toru w poblizu obiektow zasilania, pomiar wlasny (12.2026),
% kilometraz obiektow wg briefu (rozdz. 3.1). Pochylenia srednie:
% PLA-SZR +2,27, SZR-MLA -1,40, MLA-OLE +0,19, OLE-LAC +1,75 promile
% (w kierunku rosnacego kilometrazu).
P.km_elev  = [119.38 220.26     % PT Plaskowice
              127.40 238.49     % PT Szreniawa
              136.40 225.91     % KS Mokry Las
              144.30 227.39     % PT Oleszno
              155.50 246.94];   % PT Lachow
P.km_grade = zeros(0, 3);     % [km od, km do, promile]
P.src      = ['wysokosci toru przy obiektach zasilania, pomiar wlasny; ' ...
              'pochylenia srednie miedzy obiektami'];

% ---------------------------------------------------------------
% Przeliczenie na odcinki o stalym pochyleniu
% ---------------------------------------------------------------
if ~isempty(P.km_elev) && ~isempty(P.km_grade)
    error('track_profile:twoSources', ...
          'Nalezy wypelnic km_elev ALBO km_grade, nie obie tablice.');
end

if ~isempty(P.km_elev)
    E = sortrows(P.km_elev, 1);
    dkm = diff(E(:, 1));
    if any(dkm <= 0)
        error('track_profile:badKm', ...
              'Kilometraz punktow wysokosciowych musi byc rosnacy.');
    end
    grade = diff(E(:, 2)) ./ (dkm * 1000) * 1000;      % promile
    P.seg = [E(1:end-1, 1), E(2:end, 1), grade];
elseif ~isempty(P.km_grade)
    P.seg = sortrows(P.km_grade, 1);
    if any(P.seg(:, 2) <= P.seg(:, 1)) || ...
       any(P.seg(2:end, 1) < P.seg(1:end-1, 2) - 1e-9)
        error('track_profile:badSegments', ...
              'Odcinki musza miec km do > km od i nie moga sie nakladac.');
    end
else
    P.seg = zeros(0, 3);
end

P.flat = isempty(P.seg);

if any(abs(P.seg(:, 3)) > 40)
    warning('track_profile:steep', ...
            ['Pochylenie powyzej 40 promili - sprawdz jednostki ' ...
             '(oczekiwane promile, wysokosci w m, kilometraz w km).']);
end

end
