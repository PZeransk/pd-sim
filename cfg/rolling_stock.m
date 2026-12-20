function V = rolling_stock(name)
%ROLLING_STOCK Pociag obliczeniowy ETR470 (brief, rozdz. 5).
%
%   V = ROLLING_STOCK() zwraca tablice struktur z typami pociagow.
%   V = ROLLING_STOCK(name) zwraca strukture dla typu o zadanej nazwie.
%
%   W studium przypadku obliczenia glowne wykonywane sa przy stalych
%   pradach pociagow 800, 1000, 1500 i 2000 A (brief, rozdz. 1) -
%   odbiornik pradu stalego, typ 'ICONST'. Typ 'ETR470' sluzy do
%   wariantow kontrolnych (grupa 'etr470'): pociag jedzie ze stala
%   predkoscia po odcinku poziomym, wiec sila pociagowa rowna jest
%   oporowi ruchu R(0 promili), a moc pobierana z sieci wynika z tej
%   sily, sprawnosci i potrzeb wlasnych.
%
%   Krzywe ETR470 ODCZYTANO RECZNIE z wykresow briefu (zeskanowane
%   materialy, rozdz. 5) z dokladnoscia ok. 2-3 kN; sprawnosc ukladu
%   napedowego i moc potrzeb wlasnych nie sa podane i przyjeto je
%   zastepczo. Wszystkie te pola maja verified = false.
%
%   Pola struktury ETR470:
%     m, k_rot     - masa (kg) i wspolczynnik mas wirujacych (brief)
%     v_tab        - wezly predkosci tablic, km/h
%     R0_tab       - opor ruchu przy pochyleniu 0 promili, N
%     Ftr_tab      - sila pociagowa maksymalna, N
%     Fed_tab      - sila hamowania elektrodynamicznego, N
%     eta_trac     - sprawnosc ukladu napedowego, -
%     P_aux        - moc potrzeb wlasnych, W
%     v_max        - predkosc maksymalna, m/s
%
%   Zobacz tez: TIMETABLE_DEFS, TRAINDEMAND

V = struct('name', {}, 'label', {}, 'm', {}, 'k_rot', {}, ...
           'v_tab', {}, 'R0_tab', {}, 'Ftr_tab', {}, 'Fed_tab', {}, ...
           'eta_trac', {}, 'P_aux', {}, 'v_max', {}, ...
           'src', {}, 'verified', {});

% --- Odbiornik pradu stalego ---
V(1).name  = 'ICONST';
V(1).label = 'pociag o stalym pradzie (brief, rozdz. 1)';
V(1).v_max = 200 / 3.6;
V(1).src.all = 'brief, rozdz. 1: 800/1000/1500/2000 A, 160 i 200 km/h';
V(1).verified.all = true;

% --- ETR470 ---
v_tab = 0:25:250;                                         % km/h
% R(0 promili), kN - odczyt z wykresu "Sily w funkcji predkosci"
% (sprawdzenie: R(5 promili) - R(0 promili) = m*g*0,005 = 21 kN)
R0  = [ 4.0,  5.0,  6.5,  8.0, 10.0, 12.5, 15.0, 18.5, 22.0, 26.0, 30.5];
% Sila pociagowa, kN - "caratteristica di trazione" (krzywa obwiedni);
% wartosci dla 225 i 250 km/h ekstrapolowane
Ftr = [258, 257, 256, 255, 205, 165, 135, 112,  98,  88,  80];
% Hamowanie ED, kN - "curva di frenatura elettrodinamica"; zero ponizej
% ok. 42 km/h; wartosci dla 225 i 250 km/h ekstrapolowane
Fed = [  0,   0, 178, 178, 178, 146, 125, 107,  90,  80,  72];

V(2).name     = 'ETR470';
V(2).label    = 'Pendolino ETR470 (brief, rozdz. 5)';
V(2).m        = 430e3;
V(2).k_rot    = 1.08;
V(2).v_tab    = v_tab;
V(2).R0_tab   = R0 * 1e3;
V(2).Ftr_tab  = Ftr * 1e3;
V(2).Fed_tab  = Fed * 1e3;
V(2).eta_trac = 0.85;
V(2).P_aux    = 150e3;
V(2).v_max    = 250 / 3.6;
V(2).src.mass   = 'brief, rozdz. 5';
V(2).src.curves = ['odczyt z wykresow briefu, dokladnosc ok. 2-3 kN; ' ...
                   'wartosci powyzej 200 km/h ekstrapolowane ' ...
                   '[DO WERYFIKACJI]'];
V(2).src.eta    = 'zalozenie wlasne';
V(2).src.P_aux  = 'zalozenie wlasne';
V(2).verified.mass   = true;
V(2).verified.curves = false;
V(2).verified.eta    = false;
V(2).verified.P_aux  = false;

if nargin > 0 && ~isempty(name)
    idx = find(strcmp({V.name}, name), 1);
    if isempty(idx)
        error('rolling_stock:unknownType', ...
              'Nieznany typ pociagu: %s. Dostepne: %s.', ...
              name, strjoin({V.name}, ', '));
    end
    V = V(idx);
end

end
