function S = sensitivityRp(O, verbose)
%SENSITIVITYRP Wrazliwosc rezystancji wewnetrznej podstacji na dane niepewne.
%
%   S = SENSITIVITYRP(O, verbose) wyznacza R_p kazdej podstacji przy
%   zmianie tych danych wejsciowych wzorow (1)-(12), ktore nie wynikaja
%   wprost z briefu albo budza watpliwosci:
%
%     - parametry jednostkowe kabli SN i linii 110 kV: 0,5x i 2x wartosci
%       przyjetej,
%     - moc zwarciowa 110 kV dla PT zasilanych z WN: 300 i 3000 MVA,
%     - postac wzoru (4): z i bez skladnika X_L(Uz),
%     - konfiguracja prostownika: 6-pulsowy zamiast 12-pulsowego.
%
%   Wynik pozwala ocenic, czy wyjasnienie tych danych z promotorem jest
%   konieczne przed wykonaniem obliczen wlasciwych: zmiana R_p o mniej
%   niz kilka procent ma pomijalny wplyw na rozplyw pradow, poniewaz
%   R_p jest kilkukrotnie mniejsza od rezystancji przesla sieci.
%
%   Pola wyniku (dla kazdej podstacji): name, Rp_ref, Rp_line_lo,
%   Rp_line_hi, Rp_szw_lo, Rp_szw_hi, Rp_f4alt, Rp_6p.
%
%   Zobacz tez: SUBSTATION_RP, NET_PARAMS, CHECKPARAMS

if nargin < 1 || isempty(O)
    O = sim_options();
end
if nargin < 2
    verbose = true;
end

N = net_params(O.net);
S = struct('name', {}, 'Rp_ref', {}, 'Rp_line_lo', {}, 'Rp_line_hi', {}, ...
           'Rp_szw_lo', {}, 'Rp_szw_hi', {}, 'Rp_f4alt', {}, 'Rp_6p', {});

for k = 1:numel(N.pt)
    P  = N.pt(k);
    nu = P.n_units;
    r0 = substation_Rp(P, nu, O.net);

    Plo = scaleLines(P, 0.5);
    Phi = scaleLines(P, 2.0);

    s.name       = P.name;
    s.Rp_ref     = r0.Rp;
    s.Rp_line_lo = substation_Rp(Plo, nu, O.net).Rp;
    s.Rp_line_hi = substation_Rp(Phi, nu, O.net).Rp;

    if P.stage == 1
        Pa = P;  Pa.SzwKSE = 300e6;
        Pb = P;  Pb.SzwKSE = 3000e6;
        s.Rp_szw_lo = substation_Rp(Pa, nu, O.net).Rp;
        s.Rp_szw_hi = substation_Rp(Pb, nu, O.net).Rp;
    else
        s.Rp_szw_lo = NaN;
        s.Rp_szw_hi = NaN;
    end

    s.Rp_f4alt = r0.Rp_f4alt;

    o6 = O.net;
    o6.k_table.p12 = [0.50, 0.50];     % wspolczynniki 6-pulsowe
    o6.k_table.p6  = [0.50, 0.50];
    s.Rp_6p = substation_Rp(P, nu, o6).Rp;

    S(end+1) = s; %#ok<AGROW>
end

if verbose
    fprintf('\n=== sensitivityRp ===\n');
    fprintf('%-5s %9s %11s %11s %11s %11s %10s %9s\n', 'PT', 'R_p', ...
            'linie x0,5', 'linie x2', 'Szw 300', 'Szw 3000', 'wzor (4)', '6-puls.');
    for k = 1:numel(S)
        fprintf('%-5s %9.4f %+10.1f%% %+10.1f%% %+10.1f%% %+10.1f%% %+9.1f%% %+8.1f%%\n', ...
            S(k).name, S(k).Rp_ref, rel(S(k).Rp_line_lo, S(k).Rp_ref), ...
            rel(S(k).Rp_line_hi, S(k).Rp_ref), rel(S(k).Rp_szw_lo, S(k).Rp_ref), ...
            rel(S(k).Rp_szw_hi, S(k).Rp_ref), rel(S(k).Rp_f4alt, S(k).Rp_ref), ...
            rel(S(k).Rp_6p, S(k).Rp_ref));
    end
    fprintf('(zmiana wzgledem R_p przyjetej; NaN - nie dotyczy)\n\n');
end

end

% ===============================================================
function P = scaleLines(P, f)
P.hv_line.R = P.hv_line.R * f;
P.hv_line.X = P.hv_line.X * f;
P.mv_line.R = P.mv_line.R * f;
P.mv_line.X = P.mv_line.X * f;
end

% ===============================================================
function r = rel(a, b)
r = 100 * (a - b) / b;
end
