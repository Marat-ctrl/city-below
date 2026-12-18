# Севернее и южнее Bergen St (2/3)

## Какие пути

Исходник: [MTA DOS Track Linear Referencing System, DOS_Track_Network](https://data.ny.gov/d/dyuj-5if7), координаты EPSG:2263. Обрезка шести общедоступных главных путей от подхода к Atlantic Av через район Bergen. В JSON оси переведены в WGS84 `[широта, долгота]`. Ветки депо, служебные ответвления и стрелки не импортированы. `M` означает футы цепной координаты, а не высоту; все `Z` этих шести путей равны нулю.

| Пара | Идентификаторы MTA | Показанные в игре варианты |
|---|---|---|
| IRT, локальная | IRT-E-1, IRT-E-4 | 2 и 3, ночной местный 4 |
| IRT, экспресс | IRT-E-2, IRT-E-3 | Дневной 4, оба дневных/пиковых варианта 5 |
| BMT Brighton | BMT-A-3, BMT-A-4 | B и Q, независимо от IRT |

[MTA, расписание 4](https://www.mta.info/schedules/subway/4-train), [MTA, расписание 5](https://www.mta.info/schedules/subway/5-train) и [MTA, действующая развязка Nostrand Junction](https://future.mta.info/next-twenty-years/bottleneck-report). Роли указаны только на этом отрезке, не на полном маршруте. Ночной 3 и шаттл 5 до Dyre сюда не доезжают. Краткосрочные объезды не учтены.

## Где и на каких уровнях

Через Bergen идут шесть отдельных путей. Они не сходятся в одну колею. [Отчёт Public Service Commission 1916 года](https://archive.org/details/reportofpublicse00newy) описывает совместное шестипутное сооружение под Flatbush Avenue. [Послойная схема Джозефа Бреннана](https://nycsubway.org/wiki/Brooklyn_IRT_Map_-_Dual_Contracts_Construction) собрана из этого отчёта, полевых наблюдений и ERA Bulletin и показывает только приближённые отметки. Схема не включена в игровые ассеты.

| Отметка вдоль IRT | Что известно |
|---|---|
| E173+07–11 (в игре x/z ≈ 3226/2080) | Локальные и экспрессные пути IRT на одном уровне, Brighton ниже. |
| E178+06–12 | Bergen St. На платформы приходят только локальные поезда; внутренние IRT экспрессы отделены стеной. |
| E184+02–10 (x/z ≈ 3389/2376) | К E185 местные пути IRT и Brighton поднимаются относительно экспрессных путей. Для этой точки нет подтверждённой отметки рельса. |
| Grand Army Plaza | Местные пути IRT выше, Brighton между ними и нижними экспрессными. Далее Brighton уходит ниже обоих. |

У MTA-точки Bergen середина локальной пары проходит в 0,31 м, экспрессной в 0,38 м, Brighton в 0,47 м. Это три практически совпадающие **середины разных пар**, а не три одинаковые пары. Ширины между осями у Bergen: 20,845 м (местная), 12,700 м (экспресс), 4,149 м (Brighton). Подгонка общих кривых не заменяет раздельную ширину, положение платформ и уровень пути.

## In-game test scope

The [running track archive](../data/mta_flatbush_running_tracks.json) is derived from the same public MTA FileGDB. The four IRT running tracks extend from the Atlantic Avenue approach through Eastern Parkway–Brooklyn Museum. The two Brighton tracks extend from the Brighton Atlantic Avenue approach toward Prospect Park. The horizontal path is fitted to straight platforms at stops; gradients and structural clearances are modeled, not surveyed.

The Atlantic IRT station has two outer local platforms and an express island joined below. Bergen keeps its two side platforms and solid partitions from the express pair. Grand Army Plaza has its wide upper-level island; Eastern Parkway–Brooklyn Museum has two upper side platforms. The lower express tracks have no platform at either stop. The Brighton services share both tracks through this section; their rail and platform are separate from the IRT. The rail passes beneath the IRT just north of Bergen and again at the Prospect Park turn; between them its level instead follows the documented relative ordering in the diagram.

[MTA scheduled track assignments](https://data.ny.gov/d/g8es-h7gb) on January 7, 2026 show tracks 01/04 for regular 2/3 and night local 4, and 02/03 for the day express 4/5. Both B and Q use A3/A4 at D24–D26. A small subset of 2 trips use 03 at Atlantic and Franklin; the representative route does not model these individual trips or the Nostrand interlocking. No service areas or train movements outside the modeled public routes were added from Track LRS.

`station_source/flatbush_running_tracks.py` regenerates the runtime archive from the public FileGDB and `data/nyc_subway_overview.json`. `tests/city_flatbush_running_tracks.gd` checks mesh cross-sections, separate levels, train alignment and the physical docking geometry.
