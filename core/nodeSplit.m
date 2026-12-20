function [k_lo, k_hi, w_lo, w_hi, r_lo, r_hi] = nodeSplit(net, x, track)
%NODESPLIT Rozdzial polozenia ciaglego pomiedzy dwa sasiednie wezly.
%
%   [k_lo, k_hi, w_lo, w_hi, r_lo, r_hi] = NODESPLIT(net, x, track)
%   wyznacza pare wezlow sieci jezdnej toru track otaczajacych polozenie
%   x, wagi rozdzialu oraz odpowiadajace im wezly szyn.
%
%   Prad pojazdu rozdzielany jest proporcjonalnie do jego polozenia
%   wzgledem wezlow (sek:dobor_krokow). Wagi spelniaja warunek
%   w_lo + w_hi = 1. Ten sam rozdzial stosowany jest do wezlow szyn, do
%   ktorych prad pojazdu powraca.
%
%   Siatka jest nierownomierna i zawiera pary wezlow o jednakowym
%   polozeniu w miejscach przerw sekcyjnych (BUILDTOPOLOGY). Wybierany
%   jest ostatni wezel o polozeniu nie wiekszym od x, wobec czego para
%   (k_lo, k_hi) zawsze wyznacza odcinek o niezerowej dlugosci: pojazd
%   znajdujacy sie dokladnie w polozeniu obiektu przypisywany jest do
%   sekcji lezacej za obiektem.
%
%   Zobacz tez: BUILDTOPOLOGY, SOLVETIMESTEP

xs = net.x;
x  = min(max(x, xs(1)), xs(end));

i0 = find(xs <= x, 1, 'last');
if isempty(i0)
    i0 = 1;
end
if i0 >= net.n_x
    i0 = net.n_x - 1;
end
len = xs(i0 + 1) - xs(i0);
if len <= 0
    % Zabezpieczenie: nie powinno wystapic przy siatce z BUILDTOPOLOGY
    i0  = i0 + 1;
    len = xs(i0 + 1) - xs(i0);
end
w = (x - xs(i0)) / len;
w = min(max(w, 0), 1);

if track == 1
    base = net.idx.track1;
else
    base = net.idx.track2;
end

k_lo = base(i0);
k_hi = base(i0 + 1);
w_lo = 1 - w;
w_hi = w;

r_lo = net.idx.rail(net.railmap(i0));
r_hi = net.idx.rail(net.railmap(i0 + 1));

end
