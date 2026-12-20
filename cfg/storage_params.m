function S = storage_params(preset, control)
%STORAGE_PARAMS Parametry zasobnika energii i nastawy sterowania.
%
%   S = STORAGE_PARAMS() zwraca parametry zasobnika odniesienia.
%   S = STORAGE_PARAMS(preset, control) zwraca parametry dla zadanego
%   wariantu pojemnosci i mocy (preset) oraz sposobu sterowania (control).
%
%   Warianty pojemnosci i mocy (preset):
%       'ref'    - zasobnik odniesienia o rzedzie wielkosci instalacji
%                  w Garbcach (5,5 MW / 1,8 MWh)
%       'sizing' - zasobnik o pojemnosci praktycznie nieograniczonej,
%                  wykorzystywany w przemiataniu mocy (grupa 'sizing');
%                  wymagana energia wyznaczana jest z przebiegu energii
%                  ogniw, a nie z siatki pojemnosci
%
%   Sposoby sterowania (control) - brief wymaga doboru parametrow
%   zasobnika ORAZ sposobu sterowania:
%       'reserve' - (domyslny) zasobnik zastepuje podstacje: rozladowanie
%                   rozpoczyna sie tuz ponizej napiecia jalowego podstacji
%                   sasiednich (3400 V), pelna moc przy 3150 V; ladowanie
%                   tylko przy niemal pelnym odciazeniu (powyzej 3420 V)
%       'support' - zasobnik wspiera napiecie przy glebokich obnizeniach:
%                   rozladowanie ponizej 3250 V, pelna moc przy 2850 V;
%                   ladowanie powyzej 3350 V; mniejsza energia kosztem
%                   slabszego podparcia napiecia
%
%   ZMIANA FUNKCJI ZASOBNIKA. W studium przypadku zasobnik zastepuje
%   podstacje w stanie awaryjnym (funkcja rezerwowa) i jest doladowywany
%   z sieci trakcyjnej przez podstacje sasiednie (brief, rozdz. 1).
%   Pociagi poruszaja sie ze stala predkoscia, wiec energia hamowania
%   odzyskowego nie wystepuje. Prog ladowania U_chg lezy zatem PONIZEJ
%   napiecia jalowego podstacji sasiednich: zasobnik laduje sie, gdy
%   w poblizu punktu przylaczenia nie ma obciazenia, a rozladowuje, gdy
%   napiecie spada pod przejezdzajacym pociagiem.
%
%   Charakterystyka (wz:sterowanie_zasobnika) pozostaje bez zmian:
%     u < U_dis           - rozladowanie, pelna moc przy U_dis_full,
%     U_dis <= u <= U_chg - pasmo nieczulosci,
%     u > U_chg           - ladowanie, pelna moc przy U_chg_full.
%   Nachylenie czesci ladowania ogranicza moc ladowania w miare spadku
%   napiecia, dzieki czemu ladowanie nie obniza napiecia ponizej U_chg.
%
%   Pola struktury:
%     E_n, E_n_kWh   - pojemnosc energetyczna, J oraz kWh
%     P_dis_max      - moc rozladowania, W
%     P_chg_max      - moc ladowania, W
%     eta_dis, eta_chg, eta_conv - sprawnosci, -
%     soc_min, soc_max, soc_init - zakres i stan poczatkowy SOC, -
%     U_dis, U_chg, U_dis_full, U_chg_full - nastawy, V
%     derate_E_kWh   - szerokosc strefy ograniczania mocy przy granicy
%                      SOC wyrazona w energii, kWh
%     soc_derate     - ta sama szerokosc wyrazona w SOC, -
%
%   Szerokosc strefy ograniczania zadawana jest w energii, aby przy
%   bardzo duzej pojemnosci (wariant 'sizing') nie obejmowala ona
%   znacznej czesci zakresu pracy.
%
%   Zobacz tez: STORAGECONTROL, UPDATESOC, SIZINGBOUNDARY

if nargin < 1 || isempty(preset)
    preset = 'ref';
end
if nargin < 2 || isempty(control)
    control = 'reserve';
end

kWh = 3.6e6;   % J

switch lower(preset)
    case 'ref'
        S.name      = 'ref';
        S.E_n_kWh   = 1800;
        S.P_dis_max = 5.5e6;
        S.P_chg_max = 5.5e6;
        S.label     = 'litowo-jonowy, rzad wielkosci instalacji w Garbcach';

    case 'sizing'
        S.name      = 'sizing';
        S.E_n_kWh   = 50000;     % praktycznie nieograniczona
        S.P_dis_max = 5.5e6;     % nadpisywana w przemiataniu
        S.P_chg_max = 5.5e6;
        S.label     = 'pojemnosc nieograniczona (dobor mocy)';

    otherwise
        error('storage_params:unknownPreset', ...
              'Nieznany wariant zasobnika: %s.', preset);
end

S.E_n = S.E_n_kWh * kWh;

% --- Sprawnosci ---
S.eta_dis  = 0.96;
S.eta_chg  = 0.96;
S.eta_conv = 0.98;

% --- Zakres roboczy stanu naladowania ---
% Zasobnik pelniacy funkcje rezerwowa oczekuje na zdarzenie w stanie
% naladowanym, wobec czego stan poczatkowy rowny jest gornej granicy.
S.soc_min  = 0.20;
S.soc_max  = 0.90;
S.soc_init = 0.90;

% --- Nastawy charakterystyki sterowania ---
% Napiecie jalowe podstacji sasiednich wynosi ok. 3462-3475 V
% (U0' po uwzglednieniu odbiorow nietrakcyjnych, SUBSTATION_RP).
S.control = lower(control);
switch S.control
    case 'reserve'
        S.U_dis      = 3400;   % V, U_r
        S.U_chg      = 3420;   % V, U_l
        S.U_dis_full = 3150;   % V, U_r,g
        S.U_chg_full = 3460;   % V, U_l,g
    case 'support'
        S.U_dis      = 3250;
        S.U_chg      = 3350;
        S.U_dis_full = 2850;
        S.U_chg_full = 3450;
    otherwise
        error('storage_params:unknownControl', ...
              'Nieznany sposob sterowania: %s.', control);
end

% --- Strefa ograniczania mocy przy granicach SOC ---
S.derate_E_kWh = 50;
S.soc_derate   = min(0.05, S.derate_E_kWh / S.E_n_kWh);

S = validateStorage(S);

% --- Metadane zrodlowe ---
S.src.E_n_P    = 'rzad wielkosci wg Artyszak2022MagazynGarbce';
S.src.eta      = 'zalozenie wlasne';
S.src.U_thresh = 'nastawy ukladu sterowania, zalozenie projektowe';

S.verified.E_n_P = false;
S.verified.eta   = false;

end

% ===============================================================
function S = validateStorage(S)
%VALIDATESTORAGE Kontrola uporzadkowania nastaw.
L = norm_limits();

if ~(S.U_dis_full < S.U_dis && S.U_dis <= S.U_chg && S.U_chg < S.U_chg_full)
    error('storage_params:badSetpoints', ...
          ['Naruszone uporzadkowanie nastaw charakterystyki: wymagane ' ...
           'U_dis_full < U_dis <= U_chg < U_chg_full.']);
end

if S.U_chg_full > L.Umax2
    error('storage_params:chargeSetpointAboveUmax2', ...
          ['Nastawa U_chg_full = %.0f V przekracza Umax2 = %.0f V. ' ...
           'Pelna moc ladowania bylaby nieosiagalna.'], ...
          S.U_chg_full, L.Umax2);
end
end
