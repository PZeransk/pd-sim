# Wyniki kontrolne (niezależne odwzorowanie algorytmu)

Model MATLAB nie mógł zostać uruchomiony w środowisku, w którym go
przebudowano. Algorytm (topologia z sekcjonowaniem i obwodem powrotnym,
wzory (1)–(12), solwer, rejestry, kryteria K1–K5) odwzorowano niezależnie
w języku Python, linia po linii, i wykonano macierz `main` oraz `sizing`
przy ustawieniach domyślnych. Wyniki służą wyłącznie do porównania
z pierwszym uruchomieniem w MATLAB-ie — **nie należy ich cytować w pracy**.
Rozbieżność większa niż kilka woltów albo inna klasyfikacja wariantu
wskazuje na błąd w jednej z implementacji.

## Kontrole

| Kontrola | Wynik |
|---|---|
| *R*_p (2 zespoły): PLA / SZR / OLE / LAC | 0,0627 / 0,0915 / 0,1107 / 0,0628 Ω |
| *U*₀′: PLA / SZR / OLE / LAC | 3475,0 / 3466,1 / 3462,4 / 3475,0 V |
| Liczba węzłów obwodu (Δ*l* = 250 m) | 452 |
| Próba A (odbiornik w węźle) | błąd względny ok. 10⁻⁶ (prąd upływu regularyzacji) |
| Bilans energii, `main` / `sizing` | największy błąd 9·10⁻⁶ / 4·10⁻⁶ |

## Ruch odniesienia (5 min, 200 km/h, 2000 A), zasobnik `ref`

| Przypadek | *U*_min, V | *U*_u,śr poc., V | *U*_u,śr strefy, V | *k* | K1–K5 |
|---|---|---|---|---|---|
| a) normalny | 2706 | 2986 | 2881 | 0,98 | spełnione |
| b) wył. PT Szreniawa | 2437 | 2759 | 2582 | 1,20 | K2, K3, K4 |
| b) wył. KS Mokry Las | 2299 | 2925 | 2750 | 1,09 | K2 |
| b) wył. PT Oleszno | 2335 | 2692 | 2521 | 1,41 | K2, K3, K4 |

Zasobnik `ref` (5,5 MW / 1,8 MWh, sterowanie rezerwowe) wyczerpuje się przy
tym ruchu po ok. 12–13 min; w horyzoncie 1 h wyniki przypadku c równe są
wówczas wynikom przypadku b.

## Największy dopuszczalny prąd pociągu, A (K1–K5)

| Przypadek | 5 min, 160 | 5 min, 200 | 10 min, 160 | 10 min, 200 | 15 min, 160 | 15 min, 200 |
|---|---|---|---|---|---|---|
| a) normalny | 1500 | 2000 | 2000 | 2000 | 2000 | 2000 |
| b) wył. PT Szreniawa | 1000 | 1500 | 2000 | 2000 | 2000 | 2000 |
| b) wył. KS Mokry Las | 1500 | 1500 | 2000 | 2000 | 2000 | 2000 |
| b) wył. PT Oleszno | 1000 | 1000 | 1500 | 2000 | 2000 | 2000 |
| c) PT Szreniawa, zasobnik w PT / w KS | 1000 | 1500 | 2000 | 2000 | 2000 | 2000 |
| c) PT Oleszno, zasobnik w PT / w KS | 1000 | 1500 | 2000 | 2000 | 2000 | 2000 |

## Dobór zasobnika (2000 A, 200 km/h, następstwo 5 min)

Przy następstwie 10 i 15 min przypadek b spełnia kryteria bez zasobnika.

| Wyłączenie, lokalizacja | Sterowanie | *P*_min, MW | *E*_n 15 / 30 / 60 min, kWh | Δ*E* na okres, kWh |
|---|---|---|---|---|
| PT Szreniawa, w PT | rezerwowe | 6 | 2199 / 4398 / 8797 | −513 |
| PT Szreniawa, w PT | wspierające | > 12 | — | — |
| PT Szreniawa, w KS | rezerwowe | 6 | 2268 / 4536 / 9072 | −529 |
| PT Szreniawa, w KS | wspierające | 6 | 1646 / 3291 / 6583 | −384 |
| PT Oleszno, w PT | rezerwowe | 8 | 2993 / 5986 / 11972 | −698 |
| PT Oleszno, w PT | wspierające | 12 | 2458 / 4915 / 9831 | −573 |
| PT Oleszno, w KS | rezerwowe | 6 | 2278 / 4555 / 9111 | −531 |
| PT Oleszno, w KS | wspierające | 8 | 2087 / 4174 / 8347 | −487 |

Bilans okresowy jest ujemny we wszystkich przypadkach: przy następstwie
5 min napięcie w punkcie przyłączenia rzadko przekracza próg ładowania,
więc doładowanie z sieci nie równoważy rozładowania, a wymagana energia
rośnie liniowo z czasem trwania awarii.
