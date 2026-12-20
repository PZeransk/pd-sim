function fac = factorTopology(net, G0)
%FACTORTOPOLOGY Macierze konduktancji dla wszystkich stanow przewodzenia.
%
%   fac = FACTORTOPOLOGY(net, G0) wyznacza macierz konduktancji wezlowych
%   dla kazdego mozliwego wzorca przewodzenia podstacji trakcyjnych.
%
%   Warunek jednokierunkowosci \eqref{wz:warunek_jednokierunkowosci}
%   powoduje, ze zbior czynnych zrodel nie jest znany przed rozwiazaniem
%   ukladu. Podstacja przewodzaca wnosi konduktancje 1/R_p pomiedzy
%   wezlem szyn zbiorczych a wezlem szyn (obwodu powrotnego) w swoim
%   polozeniu; podstacja zablokowana nie wnosi nic. Przy n podstacjach
%   daje to co najwyzej 2^n macierzy (16 dla czterech podstacji
%   studium przypadku), wyznaczanych jednorazowo przed petla czasowa.
%
%   Macierz kroku Newtona rozni sie od macierzy wzorca o konduktancje
%   przyrostowe elementow nieliniowych, wobec czego rozklad LU nie jest
%   przechowywany; przy odbiornikach pradu stalego (brief) jakobian jest
%   rowny macierzy wzorca, a rozwiazanie uzyskiwane jest w jednym kroku.
%
%   Pola struktury wynikowej:
%     G      - tablica komorkowa macierzy, indeksowana numerem wzorca
%     n_sub  - liczba podstacji
%     n_pat  - liczba wzorcow
%     built  - wektor logiczny wzorcow osiagalnych
%
%   Zobacz tez: ASSEMBLEG, SOLVETIMESTEP

n_sub = numel(net.sub);
n_pat = 2^n_sub;

fac.n_sub = n_sub;
fac.n_pat = n_pat;
fac.G     = cell(n_pat, 1);
fac.built = false(n_pat, 1);
fac.G0    = G0;

for p = 1:n_pat
    s = patternBits(p, n_sub);

    reachable = true;
    for k = 1:n_sub
        if s(k) && ~net.sub(k).present
            reachable = false;
            break
        end
    end
    if ~reachable
        continue
    end

    G = G0;
    for k = 1:n_sub
        if s(k)
            a = net.sub(k).node;
            b = net.sub(k).rail;
            g = 1 / net.sub(k).Rz;
            G(a, a) = G(a, a) + g;
            G(b, b) = G(b, b) + g;
            G(a, b) = G(a, b) - g;
            G(b, a) = G(b, a) - g;
        end
    end

    fac.G{p}     = G;
    fac.built(p) = true;
end

end

% ===============================================================
function s = patternBits(p, n)
%PATTERNBITS Zamiana numeru wzorca na wektor logiczny stanow.
s = false(1, n);
q = p - 1;
for k = 1:n
    s(k) = bitand(q, 1) == 1;
    q = bitshift(q, -1);
end
end
