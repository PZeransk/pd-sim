function [lbl, short] = variantLabel(case_id, state, config)
%VARIANTLABEL Opis slowny kombinacji stanu pracy i konfiguracji zasobnika.
%
%   [lbl, short] = VARIANTLABEL(case_id, state, config) zwraca opis do
%   tabel (lbl, z polskimi znakami i znakami ~, do LaTeX) oraz opis
%   skrocony (short, z polskimi znakami, do legend rysunkow MATLAB).
%   Opisy nie zawieraja oznaczenia przypadku (a, b, c) z materialu
%   zalozeniowego; przypadki rozroznia nazwa stanu i konfiguracji,
%   zgodnie z tekstem pracy. Opis do tabel rozpoczyna sie wielka
%   litera. Argument case_id pozostawiono dla zgodnosci wywolan.
%
%   Zobacz tez: EXPORTTABLES, MAKEFIGURES

case_id = char(case_id);
state   = char(state);
config  = char(config);

N = net_params();
names  = {N.obj.name};
labels = {N.obj.label};

if strcmp(state, 'N')
    s_pl = 'stan normalny';
    s_sh = 'stan normalny';
else
    j = find(strcmp(names, state(3:end)), 1);
    obj = state(3:end);
    if ~isempty(j)
        obj = labels{j};
    end
    if strncmp(state, 'U-', 2)
        s_pl = ['wyłączenie zespołu w~' plChars(obj)];
        s_sh = ['zespół ' plChars(obj)];
    else
        s_pl = ['wyłączenie ' plChars(obj)];
        s_sh = ['wył. ' plChars(obj)];
    end
end

switch upper(config)
    case 'A'
        c_pl = 'bez zasobnika';
        c_sh = 'bez zasobnika';
    case 'B'
        c_pl = 'zasobnik w~KS Mokry Las';
        c_sh = 'zasobnik w KS';
    case 'C'
        c_pl = 'zasobnik w~miejscu podstacji';
        c_sh = 'zasobnik w PT';
    otherwise
        c_pl = config;
        c_sh = config;
end

lbl   = sprintf('%s, %s', s_pl, c_pl);
lbl   = [upper(lbl(1)) lbl(2:end)];
short = sprintf('%s, %s', s_sh, c_sh);

end

% ===============================================================
function s = plChars(s)
%PLCHARS Przywrocenie polskich znakow w nazwach obiektow.
s = strrep(s, 'Plaskowice', 'Pląskowice');
s = strrep(s, 'Lachow', 'Łachów');
end
