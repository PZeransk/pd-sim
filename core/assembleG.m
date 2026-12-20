function G0 = assembleG(net, O)
%ASSEMBLEG Budowa stalej czesci macierzy konduktancji wezlowych.
%
%   G0 = ASSEMBLEG(net, O) zwraca rzadka macierz konduktancji wezlowych
%   obwodu opisanego struktura net, obejmujaca wylacznie galezie
%   pasywne: siec jezdna, szyny, zasilacze obiektow oraz uziemienie
%   odniesienia szyn. Konduktancje wewnetrzne podstacji, zalezne od
%   stanu przewodzenia zespolow prostownikowych, dodawane sa w funkcji
%   FACTORTOPOLOGY.
%
%   Uziemienie odniesienia (net.ground_node, konduktancja O.G_ground)
%   jest jedynym polaczeniem obwodu z wezlem odniesienia o znaczeniu
%   fizycznym. Poniewaz wystepuje w jednym punkcie, nie plynie przez nie
%   prad; ustala ono jedynie poziom odniesienia potencjalow. Napiecie
%   na pantografie, na szynach zbiorczych i na zaciskach zasobnika
%   wyznaczane jest jako roznica potencjalow wezla sieci i wezla szyn.
%
%   Do przekatnej dodawana jest konduktancja upliwu O.G_leak o
%   charakterze wylacznie numerycznym (regularyzacja wezlow
%   odizolowanych, np. szyn zbiorczych obiektu z otwartymi zasilaczami).
%
%   Zobacz tez: BUILDTOPOLOGY, FACTORTOPOLOGY

n  = net.n_nodes;
bi = net.branch(:, 1);
bj = net.branch(:, 2);
bg = net.branch(:, 3);

I = [bi;  bj;  bi;  bj];
J = [bi;  bj;  bj;  bi];
S = [bg;  bg; -bg; -bg];

G0 = sparse(I, J, S, n, n);
G0 = G0 + speye(n) * O.G_leak;

if isfield(net, 'ground_node') && ~isempty(net.ground_node)
    g = net.ground_node;
    G0(g, g) = G0(g, g) + O.G_ground;
end

end
