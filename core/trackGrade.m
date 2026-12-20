function g = trackGrade(prof, km, dirn)
%TRACKGRADE Pochylenie toru w miejscu pociagu, w kierunku jego jazdy.
%
%   g = TRACKGRADE(prof, km, dirn) zwraca pochylenie w promilach
%   w kilometrze linii km dla pociagu jadacego w kierunku dirn
%   (+1 - rosnacy kilometraz, tor 1; -1 - malejacy, tor 2), wedlug
%   profilu prof z TRACK_PROFILE. Wartosc dodatnia oznacza jazde pod
%   gore. Poza zakresem profilu oraz dla profilu plaskiego g = 0.
%
%   Zobacz tez: TRACK_PROFILE, TRAINDEMAND, RUNVARIANT

g = 0;
if prof.flat
    return
end

k = find(km >= prof.seg(:, 1) & km < prof.seg(:, 2), 1);
if isempty(k) && km == prof.seg(end, 2)
    k = size(prof.seg, 1);
end
if ~isempty(k)
    g = dirn * prof.seg(k, 3);
end

end
