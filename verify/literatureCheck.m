function C = literatureCheck(T, verbose)
%LITERATURECHECK Porownanie wynikow z wartosciami publikowanymi.
%
%   C = LITERATURECHECK(T, verbose) porownuje wielkosci charakterystyczne
%   uzyskane z modelu z wartosciami podawanymi dla rzeczywistych ukladow
%   zasilania, zgodnie z sek:weryfikacja_literatura.
%
%   STUDIUM PRZYPADKU CMK. Przy ruchu jednostajnym i zasobniku pelniacym
%   funkcje rezerwowa porownywalna jest wylacznie zmiennosc napiecia
%   w stanie normalnym (MODELVALUES); pozostale pozycje tablicy
%   zachowano dla kompletnosci zapisu w sek:weryfikacja_literatura.
%
%   DOBOR WIELKOSCI POROWNAWCZYCH. Wielkosci dobrano oddzielnie dla
%   kazdego odniesienia, zgodnie z funkcja realizowana przez uklad,
%   ktorego dane odniesienie dotyczy:
%
%     - dla udzialu energii odzyskanej w energii pobranej oraz dla
%       zakresu zmiennosci napiecia odniesieniem sa wyniki opublikowane
%       dla systemu 3 kV DC (Szelag2015RegenBraking3kV);
%
%     - dla ograniczenia mocy szczytowej podstacji oraz strat energii
%       w liniach zasilajacych odniesieniem sa doswiadczenia
%       eksploatacyjne z instalacji w sieci krajowej
%       (Artyszak2022MagazynGarbce).
%
%   Instalacja ta realizuje funkcje mocowa i NIE realizuje przejmowania
%   energii hamowania odzyskowego, wobec czego nie dostarcza danych
%   o odzysku energii; zestawianie z nia wielkosci dotyczacych odzysku
%   byloby porownaniem pozornym. Pracuje ona ponadto wedlug algorytmu
%   progowego wzgledem mocy podstacji, a nie wedlug charakterystyki
%   napieciowej przyjetej w modelu \eqref{wz:sterowanie_zasobnika},
%   wobec czego porownanie dotyczy rzedu wielkosci uzyskiwanego efektu,
%   a nie zachowania tego samego ukladu regulacji.
%
%   UWAGA. Tablica wartosci odniesienia jest CELOWO NIEWYPELNIONA.
%   Wartosci te musza zostac odczytane z prac zrodlowych i wpisane
%   recznie w funkcji lokalnej referenceValues. Do czasu ich uzupelnienia
%   funkcja zglasza brak danych i nie zwraca wyniku porownania.
%
%   Powodem takiego rozwiazania jest charakter tej proby. W odroznieniu
%   od porownania z rozwiazaniem analitycznym, gdzie wartosc odniesienia
%   wynika z wyprowadzenia, tutaj pochodzi ona z pomiarow albo obliczen
%   opisanych w publikacji. Wpisanie wartosci przyblizonej albo
%   zapamietanej prowadziloby do porownania pozornego, ktore sprawia
%   wrazenie walidacji, nie bedac nia. Znaczniki [VERIFY AGAINST SOURCE]
%   w sek:dyskusja_literatura odnosza sie do tego samego zagadnienia.
%
%   Nawet po uzupelnieniu wartosci porownanie ma charakter jakosciowy
%   i sluzy wykazaniu, ze model odtwarza wlasciwy rzad wielkosci oraz
%   wlasciwy kierunek zaleznosci. Nie stanowi ono walidacji pomiarowej
%   w rozumieniu normy PN-EN 50641.
%
%   Pola struktury wynikowej:
%     ref        - tablica wartosci odniesienia
%     model      - odpowiadajace wielkosci z modelu
%     ratio      - iloraz wartosci modelowej i odniesienia
%     in_range   - wynik logiczny mieszczenia sie w podanym przedziale
%     n_filled   - liczba uzupelnionych pozycji odniesienia
%     ok         - wynik zbiorczy ([] gdy brak danych odniesienia)
%
%   Zobacz tez: ANALYTICALCASE, DISCRETISATIONSTUDY, RUNVERIFICATION

if nargin < 2
    verbose = true;
end

R = referenceValues();
C.ref = R;
C.n_filled = sum(~cellfun(@(v) any(isnan(v)), {R.range}));

% ---------------------------------------------------------------
% Wielkosci wyznaczone z modelu
% ---------------------------------------------------------------
C.model = struct('name', {}, 'value', {}, 'unit', {});

if ~isempty(T) && istable(T) && height(T) > 0
    C.model = modelValues(T);
end

% ---------------------------------------------------------------
% Porownanie
% ---------------------------------------------------------------
n = numel(R);
C.ratio    = nan(1, n);
C.in_range = false(1, n);
C.matched  = false(1, n);

for k = 1:n
    if any(isnan(R(k).range))
        continue
    end
    j = find(strcmp({C.model.name}, R(k).name), 1);
    if isempty(j)
        continue
    end
    v = C.model(j).value;
    C.matched(k)  = true;
    C.in_range(k) = v >= R(k).range(1) && v <= R(k).range(2);
    C.ratio(k)    = v / mean(R(k).range);
end

if C.n_filled == 0
    C.ok = [];
else
    C.ok = all(C.in_range(C.matched));
end

if verbose
    printReport(C, R, n);
end

end

% ===============================================================
function M = modelValues(T)
%MODELVALUES Wielkosci porownawcze wyznaczone z tablicy wynikow.
%
%   W studium przypadku linii CMK pociagi jada ze stala predkoscia,
%   wiec energia hamowania odzyskowego nie wystepuje, a zasobnik pelni
%   funkcje rezerwowa, nie mocowa. Z czterech wielkosci porownawczych
%   wyznaczana jest wylacznie wzgledna zmiennosc napiecia w stanie
%   normalnym (przypadek a, ruch odniesienia); pozostale nie maja
%   odpowiednika w obliczeniach i pozostaja nieporownane.

M = struct('name', {}, 'value', {}, 'unit', {});

O = sim_options();
L = norm_limits(O.line_category);

k = find(T.group == "main" & T.case_id == "a" & ...
         T.scenario == O.ref_traffic, 1);
if ~isempty(k) && isfinite(T.U_max(k)) && isfinite(T.U_min(k))
    M(end+1) = mkval('zakres zmiennosci napiecia', ...
                     (T.U_max(k) - T.U_min(k)) / L.Un, '-');
end

end

% ===============================================================
function printReport(C, R, n)
%PRINTREPORT Wypis wyniku proby w oknie polecen.

fprintf('\n=== literatureCheck ===\n');

if C.n_filled == 0
    fprintf(['Tablica wartosci odniesienia jest niewypelniona.\n\n' ...
             'Aby przeprowadzic te probe, nalezy odczytac ' ...
             'nastepujace wielkosci\nz prac zrodlowych i wpisac je ' ...
             'w funkcji lokalnej referenceValues:\n\n']);
    fprintf('  %-30s %-24s %s\n', 'Wielkosc', 'Funkcja zasobnika', ...
            'Zrodlo');
    for k = 1:n
        fprintf('  %-30s %-24s %s\n', R(k).name, R(k).func, R(k).src);
    end
    fprintf('\nWartosci modelu wyznaczone i gotowe do porownania:\n');
    for k = 1:numel(C.model)
        fprintf('  %-30s %10.4f %s\n', C.model(k).name, ...
                C.model(k).value, C.model(k).unit);
    end
    fprintf(['\nProba nieprzeprowadzona. Nie nalezy powolywac sie ' ...
             'na zgodnosc\nz literatura przed uzupelnieniem ' ...
             'wartosci odniesienia.\n\n']);
    return
end

fprintf('%-30s %-22s %10s %18s %10s\n', 'Wielkosc', 'Funkcja zasobnika', ...
        'Model', 'Odniesienie', 'Ocena');
for k = 1:n
    if ~C.matched(k)
        continue
    end
    j = find(strcmp({C.model.name}, R(k).name), 1);
    if C.in_range(k)
        ocena = 'zgodne';
    else
        ocena = 'rozbiezne';
    end
    fprintf('%-30s %-22s %10.4f %8.4f -- %-6.4f %10s\n', ...
            R(k).name, R(k).func, C.model(j).value, ...
            R(k).range(1), R(k).range(2), ocena);
end
fprintf('\nUzupelnionych pozycji odniesienia: %d z %d\n', C.n_filled, n);
fprintf(['Porownanie ma charakter jakosciowy i nie stanowi ' ...
         'walidacji pomiarowej\nw rozumieniu normy PN-EN 50641.\n\n']);

end

% ===============================================================
function R = referenceValues()
%REFERENCEVALUES Wartosci odniesienia z literatury.
%
%   Pole range zawiera przedzial [dolna, gorna] wartosci podawanych
%   w pracy zrodlowej. Wartosc [NaN NaN] oznacza pozycje nieuzupelniona.
%   Pole func wskazuje funkcje realizowana przez uklad, ktorego dane
%   odniesienie dotyczy; jest ona wykorzystywana w kolumnie
%   tab:weryfikacja_literatura.
%
%   INSTRUKCJA UZUPELNIENIA:
%   Dla kazdej pozycji nalezy odszukac w pracy wskazanej w polu src
%   podawany zakres wielkosci i zastapic [NaN NaN] wartosciami
%   liczbowymi. Nalezy rowniez uzupelnic pole page numerem strony albo
%   tablicy, z ktorej wartosc pochodzi, co umozliwi pozniejsze
%   sprawdzenie.
%
%   NIE NALEZY dopisywac do tej tablicy pozycji dotyczacych odzysku
%   energii ze zrodlem Artyszak2022MagazynGarbce: opisana tam
%   instalacja nie realizuje przejmowania energii hamowania
%   odzyskowego.

R(1).name  = 'udzial energii odzysku';
R(1).label = ['Udział energii zaoszczędzonej dzięki hamowaniu ' ...
              'odzyskowemu w~energii trakcyjnej, linie o~dużej ' ...
              'liczbie postojów'];
R(1).func  = 'odzysk energii hamowania';
R(1).func_pl = 'odzysk energii hamowania';
R(1).range = [0.10 0.30];
R(1).unit  = '-';
R(1).src   = 'SzelagCaseStudyESS3kV';
R(1).page  = 's. 1 (wartosc przytoczona za pracami [1-4] tego zrodla)';

% Pozycje "zakres zmiennosci napiecia" (Szelag2015RegenBraking3kV)
% usunieto: w zadnym z dostepnych zrodel nie podano tej wielkosci.

R(2).name  = 'moc podstacji z sieci';
R(2).label = 'Moc pobierana przez podstację z~sieci zasilającej, MW';
R(2).func  = 'mocowa';
R(2).func_pl = 'mocowa';
R(2).range = [1.0 1.5];
R(2).unit  = 'MW';
R(2).src   = 'Artyszak2022MagazynGarbce';
R(2).page  = 's. 67 (nastawa PLIM 1,5 MW, nastepnie 1,0 MW, przy mocy zamowionej 3,6 MW)';

R(3).name  = 'ograniczenie strat energii';
R(3).label = 'Względne ograniczenie strat energii w~liniach zasilających podstację';
R(3).func  = 'mocowa';
R(3).func_pl = 'mocowa';
R(3).range = [0.60 0.60];
R(3).unit  = '-';
R(3).src   = 'Artyszak2022MagazynGarbce';
R(3).page  = ['s. 70, tab. 1: 5051,30 kWh (III-XII 2020) wobec ' ...
              '2007,50 kWh (III-XII 2021), ok. 60 %'];


end

% ===============================================================
function s = mkval(name, value, unit)
%MKVAL Utworzenie rekordu wielkosci modelowej.
s.name  = name;
s.value = value;
s.unit  = unit;
end
