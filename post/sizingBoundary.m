function B = sizingBoundary(T, durs)
%SIZINGBOUNDARY Dobor mocy i energii zasobnika pelniacego funkcje rezerwowa.
%
%   B = SIZINGBOUNDARY(T) wyznacza, na podstawie wynikow grupy 'sizing',
%   najmniejsza moc zasobnika przywracajaca zgodnosc z kryteriami
%   K1-K5 w stanie awaryjnym oraz energie wymagana dla zadanych czasow
%   trwania awarii.
%
%   B = SIZINGBOUNDARY(T, durs) - czasy trwania awarii, min (domyslnie
%   odczytywane z nazw kolumn E_req_<T>min tabeli T).
%
%   PROCEDURA. Warianty grupy 'sizing' obliczane sa przy pojemnosci
%   praktycznie nieograniczonej (STORAGE_PARAMS 'sizing'), wobec czego
%   o spelnieniu kryteriow napieciowych i obciazeniowych decyduje
%   wylacznie moc zasobnika. Dla kazdej kombinacji (stan awaryjny,
%   lokalizacja zasobnika, sposob sterowania, nastepstwo pociagow):
%     1. P_min - najmniejsza moc z siatki, przy ktorej kryteria K1-K5 sa
%        spelnione; sprawdzana jest monotonicznosc (wszystkie moce
%        wieksze rowniez spelniaja kryteria),
%     2. E_req(T_f) - energia ogniw wymagana przy P_min dla czasu
%        trwania awarii T_f (RUNVARIANT), oraz pojemnosc znamionowa
%        E_n = E_req / (soc_max - soc_min),
%     0. czy zasobnik jest w ogole wymagany - jezeli ten sam przypadek
%        ruchu w przypadku b (bez zasobnika, grupa 'main') spelnia
%        kryteria K1-K5, pole required = false, a P_min i energia nie sa
%        raportowane jako wynik doboru,
%     3. bilans okresowy - zmiana energii ogniw w jednym okresie ruchu;
%        wartosc ujemna oznacza, ze doladowanie z sieci nie rownowazy
%        rozladowania, a wymagana energia rosnie liniowo z czasem
%        trwania awarii.
%
%   Kryterium doboru ma charakter techniczny; nie uwzglednia kosztow.
%
%   Pola elementu wyniku:
%     state, config, control, headway_min, P_grid (MW), pass, U_use_train,
%     U_min, k_sub_max, P_min (MW), monotone, durs (min),
%     E_req_kWh, E_n_req_kWh, dE_period_kWh, P_net_mean (MW), required,
%     note
%
%   Zobacz tez: RUNVARIANT, VARIANT_MATRIX, MAKEFIGURES

B = struct('state', {}, 'config', {}, 'control', {}, 'headway_min', {}, ...
           'P_grid', {}, ...
           'pass', {}, 'U_use_train', {}, 'U_min', {}, 'k_sub_max', {}, ...
           'P_min', {}, 'monotone', {}, 'durs', {}, 'E_req_kWh', {}, ...
           'E_n_req_kWh', {}, 'dE_period_kWh', {}, 'P_net_mean', {}, ...
           'required', {}, 'note', {});

if isempty(T) || ~any(T.group == "sizing")
    return
end

if nargin < 2 || isempty(durs)
    vn = T.Properties.VariableNames;
    durs = [];
    for k = 1:numel(vn)
        tok = regexp(vn{k}, '^E_req_(\d+)min$', 'tokens', 'once');
        if ~isempty(tok)
            durs(end+1) = str2double(tok{1}); %#ok<AGROW>
        end
    end
end

sub = T(T.group == "sizing", :);
sub.pass_v = sub.K1 & sub.K2 & sub.K3 & sub.K4 & sub.K5;

keys = unique(sub(:, {'state', 'config', 'control', 'headway_min'}), 'rows');

for k = 1:height(keys)
    sel = sub.state == keys.state(k) & sub.config == keys.config(k) & ...
          sub.control == keys.control(k) & ...
          sub.headway_min == keys.headway_min(k);
    s = sortrows(sub(sel, :), 'P_st_rated');

    b.state       = char(keys.state(k));
    b.config      = char(keys.config(k));
    b.control     = char(keys.control(k));
    b.headway_min = keys.headway_min(k);
    b.P_grid      = s.P_st_rated(:)';
    b.pass        = s.pass_v(:)';
    b.U_use_train = s.U_use_train(:)';
    b.U_min       = s.U_min(:)';
    b.k_sub_max   = s.k_sub_max(:)';
    b.durs        = durs(:)';

    % Czy przypadek b przy tym samym ruchu spelnia kryteria bez zasobnika
    b.required = true;
    selb = T.group == "main" & T.case_id == "b" & T.state == keys.state(k) & ...
           T.config == "A" & T.headway_min == keys.headway_min(k) & ...
           T.v_kmh == s.v_kmh(1) & T.I_train == s.I_train(1);
    if any(selb)
        kb = find(selb, 1);
        b.required = ~(T.K1(kb) && T.K2(kb) && T.K3(kb) && T.K4(kb) && T.K5(kb));
    end

    kp = find(b.pass, 1);
    if isempty(kp)
        b.P_min     = NaN;
        b.monotone  = true;
        b.E_req_kWh = nan(1, numel(durs));
        b.E_n_req_kWh = nan(1, numel(durs));
        b.dE_period_kWh = NaN;
        b.P_net_mean = NaN;
        b.note = sprintf(['Zaden zasobnik o mocy do %.1f MW nie przywraca ' ...
                          'zgodnosci; rozszerz siatke mocy.'], max(b.P_grid));
    else
        b.P_min    = b.P_grid(kp);
        b.monotone = all(b.pass(kp:end));
        b.E_req_kWh   = zeros(1, numel(durs));
        b.E_n_req_kWh = zeros(1, numel(durs));
        for q = 1:numel(durs)
            b.E_req_kWh(q)   = s.(sprintf('E_req_%dmin', durs(q)))(kp);
            b.E_n_req_kWh(q) = s.(sprintf('E_n_req_%dmin', durs(q)))(kp);
        end
        b.dE_period_kWh = s.dE_period_kWh(kp);
        b.P_net_mean    = s.P_net_mean(kp);
        if ~b.required
            b.note = ['Przypadek b przy tym ruchu spelnia kryteria bez ' ...
                      'zasobnika; zasobnik niewymagany.'];
        elseif b.monotone
            b.note = '';
        else
            b.note = ['Zgodnosc nie jest monotoniczna wzgledem mocy; ' ...
                      'sprawdz nastawy sterowania.'];
        end
    end

    B(end+1) = orderfields(b, fieldnames(B)); %#ok<AGROW>
end

end
