function T = substation_types(name)
%SUBSTATION_TYPES Katalog typow zespolow prostownikowych.
%
%   T = SUBSTATION_TYPES() zwraca tablice struktur ze wszystkimi typami
%   zespolow prostownikowych wymienionymi w materiale "Dane do studium
%   przypadku" (dalej: brief), tabele 1, 2 i 4.
%
%   T = SUBSTATION_TYPES(name) zwraca pojedyncza strukture dla typu
%   o zadanej nazwie, np. 'PD-16'.
%
%   Pola struktury (oznaczenia jak we wzorach (1)-(12) briefu):
%     name     - oznaczenie typu
%     U0       - napiecie jalowe podstacji wg tabeli 1, V
%     UdN      - napiecie znamionowe wyprostowane, V
%     IdN      - prad znamionowy zespolu, A
%     dPCu     - straty obciazeniowe transformatora prostownikowego, W
%     Pd       - moc znamionowa zespolu, W
%     St       - moc znamionowa transformatora prostownikowego odniesiona
%                do uzwojen zasilajacych zespoly prostownikowe, VA
%     ns       - liczba diod prostownika w szeregu
%     uz       - napiecie zwarcia transformatora prostownikowego, p.u.
%     cls      - klasa przeciazalnosci pradowej (tabela 1)
%     RD       - rezystancja dlawika wygladzajacego, Ohm (tabela 2)
%     kP_15    - wspolczynnik kP przy napieciu gornym 15,75 kV (tabela 4)
%     kP_21    - wspolczynnik kP przy napieciu gornym 21,0 kV (tabela 4)
%     kP_115   - wspolczynnik kP przy napieciu gornym 115 kV (tabela 4)
%     pulses   - liczba pulsow prostownika (decyduje o k1, k2)
%
%   Liczba pulsow nie wynika z briefu. Przyjeto prostowniki 12-pulsowe
%   szeregowe dla wszystkich typow, co wymaga potwierdzenia - pole
%   verified.pulses = false.
%
%   Zobacz tez: SUBSTATION_RP, NET_PARAMS, OVERLOAD_CLASSES

% Kolumny: nazwa, U0, UdN, IdN, dPCu[kW], Pd[kW], St[kVA], ns, uz[%],
%          klasa, RD[mOhm], kP(15,75), kP(21,0), kP(115)
defs = { ...
  'PD-12',  3480, 3300, 1200, 36, 3960, 4400, 3,  8.0, 'III',  5.85, 0.214, 0.161, NaN; ...
  'PD-16',  3475, 3300, 1600, 46, 5280, 6300, 3,  8.0, 'III',  4.30, 0.214, 0.161, NaN; ...
  'PK-17',  3440, 3300,  750, 36, 2475, 4400, 8, 11.0, 'VIb', 11.80, 0.220, 0.165, NaN; ...
  'PD-17S', 3520, 3360, 1700, 44, 5712, 6300, 3,  5.2, 'III',  5.20, 0.214, 0.161, NaN; ...
  'PD-17',  3560, 3400, 1700, 45, 5780, 6400, 3, 10.0, 'III',  5.20, NaN,   NaN,   0.030};

n = size(defs, 1);
T = struct('name', {}, 'U0', {}, 'UdN', {}, 'IdN', {}, 'dPCu', {}, ...
           'Pd', {}, 'St', {}, 'ns', {}, 'uz', {}, 'cls', {}, 'RD', {}, ...
           'kP_15', {}, 'kP_21', {}, 'kP_115', {}, 'pulses', {}, ...
           'src', {}, 'verified', {});

for k = 1:n
    T(k).name   = defs{k, 1};
    T(k).U0     = defs{k, 2};
    T(k).UdN    = defs{k, 3};
    T(k).IdN    = defs{k, 4};
    T(k).dPCu   = defs{k, 5} * 1e3;
    T(k).Pd     = defs{k, 6} * 1e3;
    T(k).St     = defs{k, 7} * 1e3;
    T(k).ns     = defs{k, 8};
    T(k).uz     = defs{k, 9} / 100;
    T(k).cls    = defs{k, 10};
    T(k).RD     = defs{k, 11} * 1e-3;
    T(k).kP_15  = defs{k, 12};
    T(k).kP_21  = defs{k, 13};
    T(k).kP_115 = defs{k, 14};
    T(k).pulses = 12;

    T(k).src.data   = 'brief, tabele 1, 2, 4';
    T(k).src.pulses = 'zalozenie: 12-pulsowy szeregowy [DO WERYFIKACJI]';
    T(k).verified.data   = true;
    T(k).verified.pulses = false;
end

if nargin > 0 && ~isempty(name)
    idx = find(strcmp({T.name}, name), 1);
    if isempty(idx)
        error('substation_types:unknownType', ...
              'Nieznany typ zespolu prostownikowego: %s. Dostepne: %s.', ...
              name, strjoin({T.name}, ', '));
    end
    T = T(idx);
end

end
