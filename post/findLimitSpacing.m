function S = findLimitSpacing(T, state, config, catenary, scenario)
%FINDLIMITSPACING Graniczna odleglosc miedzypodstacyjna.
%
%   S = FINDLIMITSPACING(T, state, config, catenary, scenario) wyznacza
%   najwieksza odleglosc miedzypodstacyjna, przy ktorej rozpatrywany stan
%   pozostaje zgodny z kryteriami normatywnymi.
%
%   Wynik sformulowany w tej postaci ma charakter kryterium projektowego,
%   w odroznieniu od samego zestawienia napiec dla trzech rozpatrzonych
%   odleglosci. Jest to wielkosc wynikowa wskazana
%   w sek:wyniki_odleglosc.
%
%   Wyznaczenie polega na interpolacji liniowej zapasu napieciowego
%   wzgledem odleglosci miedzypodstacyjnej i odszukaniu miejsca zerowego.
%   Poniewaz obliczenia wykonano dla trzech odleglosci, wynik ma charakter
%   przyblizony; przy potrzebie wiekszej dokladnosci nalezy zageszczic
%   siatke odleglosci w macierzy wariantow.
%
%   Pola struktury wynikowej:
%     d_limit    - graniczna odleglosc, km ([] gdy nieokreslona)
%     d_tested   - odleglosci objete obliczeniami, km
%     margin     - zapasy napieciowe dla tych odleglosci
%     extrapolated - wynik uzyskany przez ekstrapolacje poza siatke
%     note       - opis slowny wyniku
%
%   Zobacz tez: NORMCHECK, COLLECTRESULTS

sel = T.state == string(state) & T.config == string(config) & ...
      T.catenary == string(catenary) & T.scenario == string(scenario);

sub = T(sel, :);
sub = sortrows(sub, 'spacing_km');

S.d_tested = sub.spacing_km(:)';
S.d_limit  = [];
S.extrapolated = false;

if height(sub) < 2
    S.margin = [];
    S.note = 'Za malo punktow do wyznaczenia odleglosci granicznej.';
    return
end

% --- Zapas wzgledem kryterium wiazacego ---
% Jako miare zapasu przyjeto mniejsza z dwoch wielkosci wzglednych:
% zapasu napiecia minimalnego wzgledem Umin2 oraz zapasu napiecia
% uzytecznego sredniego dla pociagu wzgledem wartosci granicznej.
L = norm_limits();
m1 = (sub.U_min - L.Umin2) / L.Umin2;
m2 = (sub.U_use_train - L.Uuse_train) / L.Uuse_train;
m2(isnan(m2)) = inf;

margin = min(m1, m2);
S.margin = margin(:)';

d = sub.spacing_km(:);

if all(margin > 0)
    % Wszystkie punkty zgodne - ekstrapolacja poza najwieksza odleglosc
    if numel(d) >= 2 && margin(end) < margin(end-1)
        slope = (margin(end) - margin(end-1)) / (d(end) - d(end-1));
        S.d_limit = d(end) - margin(end) / slope;
        S.extrapolated = true;
        S.note = sprintf( ...
            ['Wszystkie odleglosci zgodne. Odleglosc graniczna ' ...
             'oszacowana przez ekstrapolacje: %.1f km.'], S.d_limit);
    else
        S.note = ['Wszystkie odleglosci zgodne, zapas nie maleje ' ...
                  'monotonicznie - ekstrapolacja niemozliwa.'];
    end
    return
end

if all(margin <= 0)
    S.note = sprintf( ...
        ['Zaden z rozpatrzonych wariantow nie spelnia kryteriow. ' ...
         'Odleglosc graniczna lezy ponizej %.0f km.'], d(1));
    return
end

% --- Interpolacja miejsca zerowego ---
k = find(margin > 0, 1, 'last');
if k >= numel(d)
    S.note = 'Nie odnaleziono zmiany znaku zapasu.';
    return
end

m_a = margin(k);
m_b = margin(k + 1);
S.d_limit = d(k) + (d(k+1) - d(k)) * m_a / (m_a - m_b);

S.note = sprintf( ...
    'Odleglosc graniczna wyznaczona przez interpolacje: %.1f km.', ...
    S.d_limit);

end
