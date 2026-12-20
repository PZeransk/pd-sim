function R = substation_Rp(P, N_units, opts)
%SUBSTATION_RP Rezystancja wewnetrzna i napiecie jalowe podstacji.
%
%   R = SUBSTATION_RP(P, N_units, opts) wyznacza rezystancje wewnetrzna
%   R_p podstacji trakcyjnej opisanej struktura P (element N.pt z
%   NET_PARAMS) przy N_units czynnych zespolach prostownikowych, wedlug
%   wzorow (1)-(12) briefu "Dane do studium przypadku", rozdz. 4.
%
%   Transformacja jednostopniowa (P.stage = 1, zasilanie z 110 kV):
%     wzory (1)-(3), U_Z = 115 kV.
%   Transformacja dwustopniowa (P.stage = 2, zasilanie z GPZ 110/15 kV):
%     wzory (4)-(9), U_Z = 15,75 kV.
%   Wplyw odbiorow nietrakcyjnych: wzory (10)-(12).
%
%   Struktura opts:
%     f4_include_XL - true: pod pierwiastkiem we wzorze (4) uwzgledniany
%                     jest skladnik X_L(Uz), jak we wzorze (5); false:
%                     wzor (4) w postaci z briefu (bez tego skladnika).
%     k_table       - wspolczynniki [k1 k2] dla prostownika 12- i 6-
%                     pulsowego, struktura z polami p12 i p6.
%     ud            - spadek napiecia na diodzie, V (brief: 2,5 V).
%     ntr_single    - true: oblicz dU_NTR takze dla transformacji
%                     jednostopniowej (brief: wartosc pomijalna, kP
%                     "bez zastosowania w obliczeniach").
%
%   Linia zasilajaca dzielona jest na dwie czesci:
%     P.hv_line - linia WN pomiedzy punktem o mocy zwarciowej S_zwKSE
%                 a transformatorem (R, X w Ohm po stronie WN); we
%                 wzorach (7) i (9) przeliczana na poziom U_Z,
%     P.mv_line - kabel SN pomiedzy GPZ a podstacja (R, X w Ohm na
%                 poziomie U_Z), dodawany bez przeliczania.
%   Brief podaje wzory (7) i (9) wylacznie dla linii po stronie WN;
%   kabel SN 15 kV zostal dodany do reaktancji i rezystancji na
%   poziomie U_Z, poniewaz przeliczanie go przekladnia (U2TM/U1TM)^2
%   zanizaloby jego impedancje okolo 53-krotnie. Jest to interpretacja
%   wymagajaca potwierdzenia.
%
%   Pola wyniku:
%     Szw      - moc zwarciowa w punkcie zasilania zespolow, VA
%     Zs       - impedancja systemu zasilania na wejsciu PT, Ohm
%     Ud0      - wartosc pomocnicza napiecia jalowego, V
%     Rp       - rezystancja wewnetrzna podstacji, Ohm
%     dU_NTR   - obnizenie napiecia jalowego od odbiorow nietrakcyjnych, V
%     dU_NTR_calc - wartosc obliczona niezaleznie od opcji, V (informacyjnie)
%     U0       - napiecie jalowe przed korekta (wg opts.U0_source), V
%     U0p      - napiecie jalowe po korekcie U0' = U0 - dU_NTR, V
%     Ud0_f4alt- Ud0 przy przeciwnym ustawieniu f4_include_XL, V
%     Rp_f4alt - Rp przy przeciwnym ustawieniu f4_include_XL, Ohm
%
%   Zobacz tez: NET_PARAMS, SUBSTATION_TYPES, BUILDTOPOLOGY

if nargin < 3 || isempty(opts)
    opts = struct();
end
opts = setdef(opts, 'f4_include_XL', false);
opts = setdef(opts, 'ud', 2.5);
opts = setdef(opts, 'ntr_single', false);
opts = setdef(opts, 'U0_source', 'uniform');
opts = setdef(opts, 'U0_uniform', 3475);
if ~isfield(opts, 'k_table')
    opts.k_table.p12 = [0.50, 0.26];
    opts.k_table.p6  = [0.50, 0.50];
end

Ty = substation_types(P.type);
N  = N_units;

if N < 1
    error('substation_Rp:noUnits', ...
          'Podstacja %s: liczba czynnych zespolow musi byc >= 1.', P.name);
end

switch Ty.pulses
    case 12
        k = opts.k_table.p12;
    case 6
        k = opts.k_table.p6;
    otherwise
        error('substation_Rp:pulses', 'Nieobslugiwana liczba pulsow.');
end
k1 = k(1);
k2 = k(2);

% Licznik wzorow (1) i (4)
num = Ty.UdN + (Ty.dPCu / Ty.IdN) * (Ty.Pd / Ty.St)^2 + Ty.ns * opts.ud;

switch P.stage
    case 1
        % ---------------------------------------------------------
        % Transformacja jednostopniowa, wzory (1)-(3)
        % ---------------------------------------------------------
        Uz = 115e3;
        XL = P.hv_line.X;
        RL = P.hv_line.R;
        Zs = hypot(Uz^2 / P.SzwKSE + XL, RL);        % mianownik (3)
        Szw = Uz^2 / Zs;                              % (3)
        X_sq = XL;   R_sq = RL;                       % pod pierwiastkiem (1)
        X_alt = XL;                                   % brak roznicy
        kP = Ty.kP_115;

    case 2
        % ---------------------------------------------------------
        % Transformacja dwustopniowa, wzory (4)-(9)
        % ---------------------------------------------------------
        Uz  = 15.75e3;
        U1  = P.tm.U1 * 1e3;
        U2  = P.tm.U2 * 1e3;
        r   = (U2 / U1)^2;
        Xkse = P.tm.U_KSE^2 / P.SzwKSE * r;           % (6)
        XLz  = P.hv_line.X * r;                       % (7)
        Xtm  = P.tm.uz * U2^2 / P.tm.S / P.tm.N;      % (8)
        RLz  = P.hv_line.R * r;                       % (9)

        % Kabel SN na poziomie U_Z (interpretacja - patrz naglowek)
        Xc = P.mv_line.X;
        Rc = P.mv_line.R;

        X5 = Xkse + XLz + Xtm + Xc;
        R5 = RLz + Rc;
        Zs  = hypot(X5, R5);                          % mianownik (5)
        Szw = Uz^2 / Zs;                              % (5)

        X4 = Xkse + Xtm + Xc;                         % (4) wg briefu
        if opts.f4_include_XL
            X_sq  = X4 + XLz;
            X_alt = X4;
        else
            X_sq  = X4;
            X_alt = X4 + XLz;
        end
        R_sq = R5;

        if abs(Uz - 15.75e3) < 1
            kP = Ty.kP_15;
        else
            kP = Ty.kP_21;
        end

    otherwise
        error('substation_Rp:stage', 'Nieznany rodzaj transformacji.');
end

den = 1 - (k1 * Ty.uz * Ty.Pd / Ty.St + k2 * N * Ty.St / Szw);
if den <= 0
    error('substation_Rp:denominator', ...
          'Podstacja %s: mianownik wzoru (1)/(4) niedodatni.', P.name);
end

Ud0 = num / den * (1 + Ty.Pd * hypot(X_sq, R_sq) / (Uz^2 * 0.95));
Rp  = (Ud0 - Ty.UdN) / (Ty.IdN * N) + Ty.RD / N;              % (2)

Ud0_alt = num / den * (1 + Ty.Pd * hypot(X_alt, R_sq) / (Uz^2 * 0.95));
Rp_alt  = (Ud0_alt - Ty.UdN) / (Ty.IdN * N) + Ty.RD / N;

% ---------------------------------------------------------------
% Odbiory nietrakcyjne, wzory (10)-(12)
% ---------------------------------------------------------------
if isnan(kP)
    kP = 0;
end
dU_calc = P.P_NTR / (sqrt(3) * Uz) * Zs * kP;

if P.stage == 1 && ~opts.ntr_single
    dU = 0;     % brief: dla zasilania z WN wartosc pomijalna
else
    dU = dU_calc;
end

switch lower(opts.U0_source)
    case 'uniform'
        U0 = opts.U0_uniform;     % brief, rozdz. 3
    case 'table'
        U0 = Ty.U0;               % brief, tabela 1
    otherwise
        error('substation_Rp:U0source', ...
              'Nieznane zrodlo napiecia jalowego: %s.', opts.U0_source);
end

R.Szw    = Szw;
R.Zs     = Zs;
R.Ud0    = Ud0;
R.Rp     = Rp;
R.dU_NTR = dU;
R.dU_NTR_calc = dU_calc;
R.kP     = kP;
R.U0     = U0;
R.U0p    = U0 - dU;
R.Uz     = Uz;
R.k1     = k1;
R.k2     = k2;
R.Ud0_f4alt = Ud0_alt;
R.Rp_f4alt  = Rp_alt;
R.I_rated   = Ty.IdN * N;
R.P_rated   = Ty.Pd * N;
R.cls       = Ty.cls;

end

% ===============================================================
function s = setdef(s, f, v)
if ~isfield(s, f) || isempty(s.(f))
    s.(f) = v;
end
end
