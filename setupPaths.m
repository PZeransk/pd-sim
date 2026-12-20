function root = setupPaths()
%SETUPPATHS Dodanie katalogow projektu do sciezki wyszukiwania MATLAB.
%
%   root = SETUPPATHS() dodaje katalogi cfg, core, post oraz verify do
%   sciezki i zwraca katalog glowny projektu.
%
%   Funkcje wywolywana jest automatycznie przez MAIN, wobec czego
%   samodzielne jej uruchamianie jest potrzebne wylacznie przy
%   korzystaniu z poszczegolnych funkcji poza sterownikiem.
%
%   Katalogi dodawane sa bez zapisu sciezki, aby nie modyfikowac
%   ustawien srodowiska poza biezaca sesja.
%
%   Zobacz tez: MAIN

root = fileparts(mfilename('fullpath'));

subdirs = {'cfg', 'core', 'post', 'verify'};

for k = 1:numel(subdirs)
    d = fullfile(root, subdirs{k});
    if ~exist(d, 'dir')
        error('setupPaths:missingDir', ...
              'Brak katalogu %s. Sprawdz kompletnosc plikow projektu.', d);
    end
    addpath(d);
end

out_dir = fullfile(root, 'out');
if ~exist(out_dir, 'dir')
    mkdir(out_dir);
end

end
