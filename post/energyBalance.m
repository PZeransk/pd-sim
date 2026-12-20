function bal = energyBalance(R, tol, verbose)
%ENERGYBALANCE Sprawdzenie bilansu energii dla zbioru wynikow.
%
%   bal = ENERGYBALANCE(R, tol, verbose) sprawdza spelnienie bilansu
%   energii dla kazdego wariantu w tablicy wynikow R i zwraca
%   zestawienie zbiorcze.
%
%   Sprawdzany jest bilans obwodu zasilania
%   \eqref{wz:bilans_energii_obwod}:
%
%     E_p + E_z,r + E_o = E_t + E_str + E_z,l
%
%   gdzie E_o jest energia zwrocona do sieci przez pojazdy hamujace.
%   Postac ta rozni sie od zapisu \eqref{wz:bilans_energii} w dwoch
%   punktach. Po pierwsze, energia zwrocona przez pojazdy wystepuje po
%   stronie doprowadzenia, poniewaz jest ona doprowadzana do sieci
%   trakcyjnej na rowni z energia podstacji. Po drugie, energia
%   rozproszona w rezystorach hamowania pojazdow NIE wchodzi do tego
%   bilansu, poniewaz nie przeplywa przez siec trakcyjna: jest ona
%   rozpraszana w obwodzie pojazdu i spelnia odrebna zaleznosc
%   dotyczaca bilansu hamowania \eqref{wz:bilans_hamowania}.
%
%   Jest to jedyna postac, ktora domyka sie numerycznie, wobec czego
%   przyjeto ja jako podstawe kontroli. W studium przypadku pociagi jada
%   ze stala predkoscia, wiec E_o = 0 i energia rezystorow hamowania nie
%   wystepuje; bilans sprowadza sie do E_p + E_z,r = E_t + E_str + E_z,l. RUNVARIANT zwraca dodatkowo
%   pola balance_chap_lhs, balance_chap_rhs oraz balance_chap_err,
%   odpowiadajace zapisowi \eqref{wz:bilans_energii} uzupelnionemu
%   o energie hamowania po stronie doprowadzenia; sluza one do
%   sprawdzenia zgodnosci po ewentualnej korekcie zapisu w tekscie.
%
%   Niezbilansowanie odniesione do energii doprowadzonej stanowi miare
%   bledu numerycznego. Kontrola ta realizuje probe sprawdzajaca opisana
%   w sek:weryfikacja_bilansu i wykonywana jest dla kazdego wariantu, nie
%   zas wybiorczo, poniewaz jej koszt obliczeniowy jest pomijalny,
%   a wykrywa ona bledy, ktore w wynikach napieciowych moglyby pozostac
%   niezauwazone.
%
%   Pola struktury wynikowej:
%     err        - wektor bledow wzglednych dla poszczegolnych wariantow
%     err_max    - najwiekszy blad wzgledny
%     id_worst   - numer wariantu o najwiekszym bledzie
%     n_fail     - liczba wariantow przekraczajacych tolerancje
%     id_fail    - numery tych wariantow
%     ok         - wynik logiczny calosci kontroli
%
%   Zobacz tez: NORMCHECK, RUNVARIANT

if nargin < 2 || isempty(tol)
    tol = 1e-3;
end
if nargin < 3
    verbose = true;
end

n = numel(R);
err = nan(n, 1);
ids = nan(n, 1);

for k = 1:n
    r = R(k);
    ids(k) = r.id;

    lhs = r.E_sub_tot + r.E_st_dis + r.E_regen;
    rhs = r.E_traction + r.E_loss + r.E_st_chg;

    if lhs > 0
        err(k) = abs(lhs - rhs) / lhs;
    end
end

bal.err = err;
bal.ids = ids;

[bal.err_max, kw] = max(err);
if isempty(kw) || isnan(bal.err_max)
    bal.err_max  = NaN;
    bal.id_worst = NaN;
else
    bal.id_worst = ids(kw);
end

fail = err > tol;
bal.n_fail  = sum(fail);
bal.id_fail = ids(fail);
bal.tol     = tol;
bal.ok      = bal.n_fail == 0;

if verbose
    fprintf('\n=== energyBalance ===\n');
    fprintf('Wariantow sprawdzonych:      %d\n', n);
    fprintf('Tolerancja:                  %.1e\n', tol);
    fprintf('Najwiekszy blad wzgledny:    %.2e (wariant %d)\n', ...
            bal.err_max, bal.id_worst);
    fprintf('Wariantow przekraczajacych:  %d\n', bal.n_fail);

    if ~bal.ok
        fprintf('Numery wariantow: %s\n', mat2str(bal.id_fail(:)'));
        fprintf(['Niezbilansowanie powyzej tolerancji swiadczy o braku ' ...
                 'zbieznosci\nsolwera albo o bledzie modelu. Wynikow ' ...
                 'takich wariantow nie nalezy\nwykorzystywac.\n']);
    end

    fprintf('\n');
end

end
