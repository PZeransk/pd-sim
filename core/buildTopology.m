function net = buildTopology(V, N, C, O)
%BUILDTOPOLOGY Budowa topologii obwodu dla zadanego wariantu.
%
%   net = BUILDTOPOLOGY(V, N, C, O) tworzy opis grafu obwodu zasilania
%   dla wariantu V przy danych ukladu N (NET_PARAMS), typie sieci
%   trakcyjnej C (CATENARY_TYPES) i opcjach O (SIM_OPTIONS).
%
%   ODWZOROWANIE UKLADU
%
%   1. Siec jezdna kazdego toru jest SEKCJONOWANA przy kazdym obiekcie
%      (podstacji i kabinie). W polozeniu obiektu wewnetrznego wystepuja
%      dwa wezly sieci jezdnej danego toru: lewy (koniec sekcji od
%      strony malejacego kilometrazu) i prawy (poczatek sekcji
%      nastepnej), nie polaczone ze soba bezposrednio. Sekcje lacza sie
%      wylacznie przez zasilacze i szyny zbiorcze obiektu (brief,
%      rys. 1). Skutek wylaczenia kabiny sekcyjnej zalezy od opcji
%      O.ks_outage_mode: 'bypass' (domyslnie) - kazdy tor pozostaje
%      ciagly i zasilany dwustronnie, traci sie wylacznie polaczenie
%      poprzeczne torow (uwagi promotora, 12.2026); 'full' - zasilacze
%      kabiny otwarte, sekcje po obu stronach zasilane jednostronnie.
%
%   2. Obwod powrotny modelowany jest jawnie jako lancuch wezlow szyn
%      o rezystancji jednostkowej N.R_rail (oba tory lacznie). Podstacja,
%      pojazd i zasobnik przylaczone sa pomiedzy wezel sieci jezdnej
%      albo szyn zbiorczych a wezel szyn w tym samym polozeniu. Szyny
%      uziemione sa w jednym punkcie (wezel odniesienia), wobec czego
%      przez uziemienie nie plynie prad, a upliwnosc szyn jest pominieta.
%
%   3. Siatka wezlow jest nierownomierna: kazde przeslo miedzy obiektami
%      dzielone jest na rowne odcinki o dlugosci nie wiekszej od dl, aby
%      kazdy obiekt lezal dokladnie w wezle.
%
%   Numeracja wezlow:
%     1 .. n_x               - siec jezdna toru 1
%     n_x+1 .. 2*n_x         - siec jezdna toru 2
%     2*n_x+1 .. 2*n_x+n_r   - szyny
%     dalej                  - szyny zbiorcze obiektow (kolejnosc N.obj)
%
%   Stany pracy (V.state):
%     N        - stan normalny
%     F-<obj>  - wylaczenie obiektu <obj> (PT albo KS)
%     U-<obj>  - wylaczenie jednego zespolu prostownikowego w PT <obj>
%
%   Zobacz tez: ASSEMBLEG, FACTORTOPOLOGY, NODESPLIT, SUBSTATION_RP

dl = O.dl;
if isfield(V, 'dl') && ~isempty(V.dl)
    dl = V.dl;
end

obj   = N.obj;
n_obj = numel(obj);
xo    = [obj.x];

% ---------------------------------------------------------------
% Siatka wezlow wzdluz odcinka
% ---------------------------------------------------------------
xs = [];            % polozenia wezlow sieci jezdnej jednego toru
rmap = [];          % indeks wezla szyn dla kazdego wezla sieci jezdnej
xr = [];            % polozenia wezlow szyn
obj_nodes = cell(1, n_obj);   % wezly sieci jezdnej w polozeniu obiektu

for i = 1:n_obj - 1
    a = xo(i);
    b = xo(i + 1);
    n_seg = max(1, ceil((b - a) / dl - 1e-9));
    seg = linspace(a, b, n_seg + 1);
    seg(end) = b;

    if i == 1
        xr = seg(:);
        rmap = (1:numel(seg))';
        xs = seg(:);
        obj_nodes{1} = 1;
    else
        % Wezel poczatkowy przesla jest prawym wezlem obiektu i, odrebnym
        % od wezla lewego (konca przesla poprzedniego); oba odpowiadaja
        % temu samemu wezlowi szyn.
        r_obj = numel(xr);
        xr   = [xr; seg(2:end)'];                         %#ok<AGROW>
        rmap = [rmap; r_obj; r_obj + (1:n_seg)'];         %#ok<AGROW>
        obj_nodes{i} = [obj_nodes{i}, numel(xs) + 1];
        xs   = [xs; seg(:)];                              %#ok<AGROW>
    end
    obj_nodes{i + 1} = numel(xs);     % wezel lewy obiektu i+1
end

n_x = numel(xs);
n_r = numel(xr);

net.n_x     = n_x;
net.n_r     = n_r;
net.x       = xs;
net.x_rail  = xr;
net.railmap = rmap;
net.L_total = N.L_total;
net.dl      = max(diff(xs));
net.km0     = N.km0;

net.idx.track1 = (1:n_x)';
net.idx.track2 = n_x + (1:n_x)';
net.idx.rail   = 2*n_x + (1:n_r)';
net.idx.bus    = 2*n_x + n_r + (1:n_obj)';
net.n_nodes    = 2*n_x + n_r + n_obj;

% Wezly, ktorych potencjal jest napieciem sieci (do kontroli zakresu
% w solwerze); wezly szyn maja potencjal bliski zeru.
net.is_rail = false(net.n_nodes, 1);
net.is_rail(net.idx.rail) = true;

net.R_cat_km  = C.R_km;
net.R_rail_km = N.R_rail;
net.I_rated_catenary = C.I_rated;

% ---------------------------------------------------------------
% Interpretacja stanu pracy
% ---------------------------------------------------------------
fault_obj = '';
unit_obj  = '';
st = upper(V.state);
if strcmp(st, 'N')
    % stan normalny
elseif strncmp(st, 'F-', 2)
    fault_obj = st(3:end);
elseif strncmp(st, 'U-', 2)
    unit_obj = st(3:end);
else
    error('buildTopology:unknownState', 'Nieznany stan pracy: %s.', V.state);
end

names = {obj.name};
if ~isempty(fault_obj) && ~any(strcmp(names, fault_obj))
    error('buildTopology:unknownObject', 'Nieznany obiekt: %s.', fault_obj);
end
if ~isempty(unit_obj) && ~any(strcmp({N.pt.name}, unit_obj))
    error('buildTopology:unknownObject', 'Nieznana podstacja: %s.', unit_obj);
end

feeders_closed = true(1, n_obj);
bypass         = false(1, n_obj);
for j = 1:n_obj
    if ~strcmp(obj(j).name, fault_obj)
        continue
    end
    if strcmp(obj(j).kind, 'PT')
        feeders_closed(j) = ~strcmpi(O.pt_outage_mode, 'full');
    else
        switch lower(O.ks_outage_mode)
            case 'full'
                feeders_closed(j) = false;
            case 'bypass'
                feeders_closed(j) = false;
                bypass(j) = true;
            otherwise
                error('buildTopology:ksMode', ...
                      'Nieznany tryb wylaczenia kabiny: %s.', O.ks_outage_mode);
        end
    end
end

% ---------------------------------------------------------------
% Galezie
% ---------------------------------------------------------------
nb_max = 3 * n_x + 8 * n_obj + 10;
bi = zeros(nb_max, 1);
bj = zeros(nb_max, 1);
bg = zeros(nb_max, 1);
nb = 0;

% --- Siec jezdna (pierwsze wiersze listy galezi) ---
cat_track = [];
cat_xmid  = [];
for t = 1:2
    if t == 1
        nodes = net.idx.track1;
    else
        nodes = net.idx.track2;
    end
    for k = 1:n_x - 1
        len = xs(k + 1) - xs(k);
        if len <= 0
            continue    % przerwa sekcyjna w polozeniu obiektu
        end
        nb = nb + 1;
        bi(nb) = nodes(k);
        bj(nb) = nodes(k + 1);
        bg(nb) = 1 / (C.R_km * len / 1000);
        cat_track(end+1, 1) = t;                    %#ok<AGROW>
        cat_xmid(end+1, 1)  = (xs(k) + xs(k+1))/2;  %#ok<AGROW>
    end
end
net.n_cat_branch = nb;
net.cat_track = cat_track;
net.cat_xmid  = cat_xmid;

% --- Szyny ---
for k = 1:n_r - 1
    len = xr(k + 1) - xr(k);
    nb = nb + 1;
    bi(nb) = net.idx.rail(k);
    bj(nb) = net.idx.rail(k + 1);
    bg(nb) = 1 / (N.R_rail * len / 1000);
end

% --- Zasilacze obiektow i obejscia ---
for j = 1:n_obj
    if strcmp(obj(j).kind, 'PT')
        g = 1 / N.R_pt_link;
    else
        g = 1 / N.R_ks_link;
    end
    kn = obj_nodes{j};
    if feeders_closed(j)
        for t = 1:2
            base = (t - 1) * n_x;
            for q = 1:numel(kn)
                nb = nb + 1;
                bi(nb) = net.idx.bus(j);
                bj(nb) = base + kn(q);
                bg(nb) = g;
            end
        end
    elseif bypass(j) && numel(kn) == 2
        % Ciaglosc wzdluzna kazdego toru bez polaczenia poprzecznego
        for t = 1:2
            base = (t - 1) * n_x;
            nb = nb + 1;
            bi(nb) = base + kn(1);
            bj(nb) = base + kn(2);
            bg(nb) = g / 2;
        end
    end
end

net.branch = [bi(1:nb), bj(1:nb), bg(1:nb)];

% --- Uziemienie odniesienia szyn ---
net.ground_node = net.idx.rail(1);

% ---------------------------------------------------------------
% Zrodla: podstacje trakcyjne
% ---------------------------------------------------------------
n_pt = numel(N.pt);
net.sub = struct('name', {}, 'label', {}, 'node', {}, 'rail', {}, ...
                 'x', {}, 'U0', {}, 'Rz', {}, 'n_units', {}, ...
                 'I_rated', {}, 'P_rated', {}, 'present', {}, ...
                 'overload', {}, 'cls', {}, 'type', {}, 'SzwKSE', {}, ...
                 'Rp_info', {});

for k = 1:n_pt
    P = N.pt(k);
    j = find(strcmp(names, P.name), 1);
    nu = P.n_units;
    if strcmp(P.name, unit_obj)
        nu = max(1, nu - 1);
    end
    r = substation_Rp(P, nu, O.net);

    net.sub(k).name    = P.name;
    net.sub(k).label   = P.label;
    net.sub(k).node    = net.idx.bus(j);
    net.sub(k).rail    = net.idx.rail(rmap(obj_nodes{j}(1)));
    net.sub(k).x       = P.x;
    net.sub(k).U0      = r.U0p;
    net.sub(k).Rz      = r.Rp;
    net.sub(k).n_units = nu;
    net.sub(k).I_rated = r.I_rated;
    net.sub(k).P_rated = r.P_rated;
    net.sub(k).present = ~strcmp(P.name, fault_obj);
    net.sub(k).overload = overload_classes(r.cls);
    net.sub(k).cls     = r.cls;
    net.sub(k).type    = P.type;
    net.sub(k).SzwKSE  = P.SzwKSE;
    net.sub(k).Rp_info = r;
end

% ---------------------------------------------------------------
% Wezel przylaczenia zasobnika
% ---------------------------------------------------------------
net.storage_node = [];
net.storage_rail = [];
switch upper(V.config)
    case 'A'
        net.storage_loc = 'brak';

    case 'B'
        j = find(strcmp(names, O.ks_host), 1);
        if isempty(j) || ~strcmp(obj(j).kind, 'KS')
            error('buildTopology:ksHost', 'Nieprawidlowa kabina: %s.', O.ks_host);
        end
        if feeders_closed(j)
            net.storage_node = net.idx.bus(j);
            net.storage_rail = net.idx.rail(rmap(obj_nodes{j}(1)));
            net.storage_loc  = obj(j).name;
        else
            net.storage_loc  = [obj(j).name ' (odlaczony)'];
        end

    case 'C'
        j = find(strcmp(names, fault_obj), 1);
        if isempty(j) || ~strcmp(obj(j).kind, 'PT')
            error('buildTopology:configC', ...
                  ['Konfiguracja C wymaga stanu wylaczenia podstacji ' ...
                   '(F-<PT>); stan biezacy: %s.'], V.state);
        end
        if feeders_closed(j)
            net.storage_node = net.idx.bus(j);
            net.storage_rail = net.idx.rail(rmap(obj_nodes{j}(1)));
            net.storage_loc  = obj(j).name;
        else
            net.storage_loc  = [obj(j).name ' (odlaczony)'];
        end

    otherwise
        error('buildTopology:unknownConfig', ...
              'Nieznana konfiguracja zasobnika: %s.', V.config);
end

% ---------------------------------------------------------------
% Dane pomocnicze
% ---------------------------------------------------------------
net.state     = V.state;
net.config    = V.config;
net.fault     = fault_obj;
net.obj       = obj;
net.obj_nodes = obj_nodes;
net.feeders_closed = feeders_closed;
net.x_obj     = xo;
net.x_pt      = [N.pt.x];
net.x_ks      = [N.ks.x];
net.zones     = N.zones;
net.zone_names = N.zone_names;

% Polozenie krytyczne do ustawienia przesuniecia fazowego ruchu:
% obiekt wylaczony albo srodek najdluzszego przesla miedzy podstacjami.
if ~isempty(fault_obj)
    net.x_crit = xo(strcmp(names, fault_obj));
else
    xp = net.x_pt;
    [~, k] = max(diff(xp));
    net.x_crit = (xp(k) + xp(k + 1)) / 2;
end

end
