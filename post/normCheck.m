function chk = normCheck(res, L)
%NORMCHECK Ocena wyniku wzgledem wymagan normatywnych briefu.
%
%   chk = NORMCHECK(res, L) klasyfikuje wynik pojedynczego wariantu
%   wzgledem wartosci granicznych L (NORM_LIMITS) i klas przeciazalnosci
%   zespolow prostownikowych zapisanych w res.
%
%   Kryteria (brief "Dane do studium przypadku", rozdz. 6):
%
%     K1 - PN-EN 50163: napiecie na pantografie nie nizsze od Umin2 oraz
%          nie wyzsze od Umax2, a laczny czas U > Umax1 nie dluzszy od
%          t_max2. Poniewaz dla 3 kV DC Umin1 = Umin2, warunek czasowy
%          dla obnizenia napiecia nie wnosi dodatkowego ograniczenia.
%     K2 - PN-EN 50388-1: napiecie uzyteczne srednie kazdego pociagu
%          oraz kazdej strefy zasilania nie nizsze od wartosci granicznej.
%          Napiecie strefy: srednia w jednym okresie nastepstwa pociagow,
%          okres najmniej korzystny (RUNVARIANT, O.eval_window).
%     K3 - zespoly prostownikowe: obciazenie zespolow czynnych podstacji
%          w granicach ich klasy przeciazalnosci (krotnosc i najdluzszy
%          nieprzerwany czas przekroczenia). Ocena wedlug klasy urzadzen
%          (PD-16, PD-17: klasa III wg IEC 60146-1-1). Brief przywoluje
%          EN 50328, ktora zawiera wylacznie klase VI, dlatego zrodlem
%          klasy III jest IEC 60146-1-1 (decyzja autora, 14.11.2026,
%          OVERLOAD_CLASSES).
%     K4 - EN 50329: obciazenie transformatorow prostownikowych -
%          wartosc skuteczna pradu w najmniej korzystnym okresie
%          nastepstwa pociagow nie wieksza od znamionowej (obciazenie
%          trwale; RUNVARIANT, O.eval_window) oraz te same poziomy
%          przeciazenia co K3. Prad transformatora przyjeto jako
%          proporcjonalny do pradu wyprostowanego zespolu.
%     K5 - obciazalnosc sieci jezdnej: wartosc skuteczna pradu
%          najbardziej obciazonej galezi nie wieksza od obciazalnosci
%          dlugotrwalej (kryterium uzupelniajace, spoza listy briefu).
%     K6 - zasobnik (INFORMACYJNIE, poza wynikiem zbiorczym): moc
%          zasobnika nie zostala ograniczona z powodu wyczerpania
%          w horyzoncie obliczen. Wyczerpanie samo w sobie nie narusza
%          wymagan: uklad wraca wtedy do stanu b, a ewentualne naruszenie
%          napiecia lub obciazenia po wyczerpaniu ujmuja K1-K5. Wielkosci
%          usredniane (K2 strefy, K4) oceniane sa w kolejnych okresach
%          ruchu, wiec stan po wyczerpaniu nie jest usredniany ze stanem
%          z pracujacym zasobnikiem. Zdolnosc ukladu do dostarczenia wymaganej
%          energii (brief, rozdz. 1) opisuja czas autonomii i energia
%          wymagana (RUNVARIANT, SIZINGBOUNDARY). W wariantach bez
%          zasobnika K6 = true.
%
%   Wielkosci informacyjne (bez rozstrzygniecia):
%     PN-EN 50160 - stosunek mocy szczytowej podstacji do mocy zwarciowej
%                   w punkcie przylaczenia; zespoly 12-pulsowe stanowia
%                   obciazenie symetryczne, wiec asymetria nie jest
%                   wyznaczana z modelu DC.
%     PN-EN 50122-3 - na odcinku nie wystepuje system trakcji AC; ocena
%                   opisowa.
%
%   Pola struktury wynikowej:
%     K1..K6   - wyniki logiczne
%     margin   - zapasy wzgledne (dodatni = spelnione)
%     pass     - koniunkcja K1..K5
%     verdict  - 'zgodny', 'graniczny' albo 'niezgodny'
%     failed   - wykaz naruszonych kryteriow
%     sub_worst - podstacja o najwiekszej krotnosci pradu
%
%   Zobacz tez: OVERLOAD_CLASSES, COLLECTRESULTS

MARGIN_TOL = 0.02;

% --- K1: PN-EN 50163 ---
K1a = res.U_min >= L.Umin2;
K1b = res.U_max <= L.Umax2 && res.t_above_Umax1 <= L.t_max2;
chk.K1 = K1a && K1b;
chk.margin.U_min = (res.U_min - L.Umin2) / L.Umin2;

% --- K2: PN-EN 50388-1 ---
u_train = getfielddef(res, 'U_useful_train', NaN);
u_zone  = getfielddef(res, 'U_useful_zone',  NaN);
if isnan(u_train)
    K2a = true;  chk.margin.U_train = NaN;
else
    K2a = u_train >= L.Uuse_train;
    chk.margin.U_train = (u_train - L.Uuse_train) / L.Uuse_train;
end
if isnan(u_zone)
    K2b = true;  chk.margin.U_zone = NaN;
else
    K2b = u_zone >= L.Uuse_zone;
    chk.margin.U_zone = (u_zone - L.Uuse_zone) / L.Uuse_zone;
end
chk.K2 = K2a && K2b;

% --- K3 / K4: podstacje ---
present = logical(res.sub_present);
n_sub = numel(res.I_sub_max);
ok_rect = true(1, n_sub);
ok_rms  = true(1, n_sub);
mrg     = nan(1, n_sub);

for q = 1:n_sub
    if ~present(q)
        continue
    end
    tab = res.overload{q};
    [ok_rect(q), mrg(q)] = overloadAllowed(res.k_sub(q), ...
                                           res.run_max(q, :), tab);
    ok_rms(q) = res.k_sub_rms(q) <= 1;
end

chk.K3 = all(ok_rect);
chk.K4 = all(ok_rect) && all(ok_rms);
chk.margin.I_sub = min(mrg(present));
if isempty(chk.margin.I_sub)
    chk.margin.I_sub = NaN;
end
chk.margin.I_sub_rms = 1 - max(res.k_sub_rms(present));

ks = res.k_sub;
ks(~present) = -inf;
[chk.k_sub_max, kw] = max(ks);
chk.sub_worst = res.sub_names{kw};
chk.run_over_rated = res.run_max(kw, 1);

% --- K5: siec jezdna ---
if res.I_cat_rated > 0 && ~isnan(res.I_cat_rms)
    r = res.I_cat_rms / res.I_cat_rated;
    chk.K5 = r <= 1;
    chk.margin.I_cat = 1 - r;
else
    chk.K5 = true;
    chk.margin.I_cat = NaN;
end

% --- K6: zasobnik ---
if getfielddef(res, 'has_storage', false)
    chk.K6 = res.t_soc_limited <= 0;
else
    chk.K6 = true;
end

% --- Wielkosci informacyjne ---
chk.info.pcc_ratio_max = max(res.pcc_ratio(present));

% --- Wynik zbiorczy ---
K = [chk.K1, chk.K2, chk.K3, chk.K4, chk.K5];
chk.pass = all(K);

names = {'K1 (EN 50163)', 'K2 (EN 50388-1)', 'K3 (IEC 60146-1-1)', ...
         'K4 (EN 50329)', 'K5 (siec jezdna)'};
chk.failed = names(~K);

m = [chk.margin.U_min, chk.margin.U_train, chk.margin.U_zone, ...
     chk.margin.I_sub, chk.margin.I_cat];
m = m(~isnan(m));

if ~chk.pass
    chk.verdict = 'niezgodny';
elseif ~isempty(m) && min(m) < MARGIN_TOL
    chk.verdict = 'graniczny';
else
    chk.verdict = 'zgodny';
end

end

% ===============================================================
function [ok, margin] = overloadAllowed(k_ratio, run_max, tab)
%OVERLOADALLOWED Dopuszczalnosc obciazenia wedlug klasy przeciazalnosci.
%
%   tab: [krotnosc, czas dopuszczalny], wiersz 1 - obciazenie trwale.
%   run_max(j): najdluzszy nieprzerwany czas, w ktorym prad przekraczal
%   krotnosc tab(j, 1). Warunki:
%     - k_ratio <= tab(end, 1),
%     - run_max(j-1) <= tab(j, 2) dla j = 2..end
%       (przekroczenie poziomu j-1 nie dluzsze niz czas poziomu j).
%   margin: zapas wzgledem najwyzszej krotnosci, 1 - k/k_max.

mult = tab(:, 1);
tmax = tab(:, 2);

margin = 1 - k_ratio / max(mult);
ok = k_ratio <= max(mult);

for j = 2:numel(mult)
    if j - 1 <= numel(run_max) && ~isnan(run_max(j - 1))
        ok = ok && run_max(j - 1) <= tmax(j);
    end
end
end

% ===============================================================
function v = getfielddef(s, fld, def)
if isfield(s, fld) && ~isempty(s.(fld))
    v = s.(fld);
else
    v = def;
end
end
