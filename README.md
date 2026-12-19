# City Below

**Альфа · Симулятор метро Нью-Йорка на Godot**

Проект [Marat Vakilov](https://github.com/Marat-ctrl).

Спустись с улицы на Times Square, найди нужную платформу по указателям и сядь в поезд через открытые двери. Или возьми управление R62A на линии 1 между South Ferry и Rector Street. City Below про спокойные поездки и устройство метро: как улица, станция и вагон соединяются в один маршрут.

[Скачать для macOS (.zip)](https://github.com/Marat-ctrl/city-below/releases/download/v0.1.0-alpha.1/City-Below-macOS-v0.1.0-alpha.1.zip) · [Что нового](https://github.com/Marat-ctrl/city-below/releases/tag/v0.1.0-alpha.1) · [English](README.en.md) · [Как запустить](#как-запустить) · [Дорожная карта](docs/roadmap.md)

[Станции](#станции-в-игре) · [Рендеры поездов](#семь-моделей-поездов) · [Карта и интерфейс](#карта-и-интерфейс)

![R142 линии 2 с открытой дверью у платформы Times Square](docs/screenshots/new-fleet/r142-line-2-times-square.jpg)

*В игре: R142 линии 2 на Times Square–42 St.*

## С чего начать

| Попробовать | Где |
| --- | --- |
| **Проехать пассажиром** | В городском режиме нажми **F2** и выбери **Times Sq–42 St (1/2/3)**. Дождись остановки состава и войди через открытую дверь. На линии 2 посадка проверена лучше всего. |
| **Пройти пересадку пешком** | В узле Times Square есть несколько уровней и проходимые связи с Port Authority, Bryant Park и 5 Av. На Broadway Plaza есть турникетная группа; на отдельных уровнях работают лифты. |
| **Зайти с улицы** | В 47–50 Sts–Rockefeller Ctr можно пройти от уличных входов через вестибюль на платформы B/D/F/M. |
| **Повести поезд** | Отдельное демо **South Ferry ↔ Rector Street**. За пультом R62A можно разогнаться, затормозить у платформы и сменить кабину на конечной. |

В городском режиме локальные, экспрессные и челночные поезда идут по игровому расписанию. Табло использует тот же график, что и поезда. На карте видны линии, входы и движение составов. По отмеченным доступным входам можно выбрать точку быстрого перемещения; мини-карта поворачивается за камерой.

## Как запустить

**macOS 13 и новее:** скачай [архив сборки](https://github.com/Marat-ctrl/city-below/releases/download/v0.1.0-alpha.1/City-Below-macOS-v0.1.0-alpha.1.zip), распакуй и открой **City Below.app**. Godot устанавливать не нужно. Сборка не нотариализована Apple: если появится предупреждение, см. [инструкции к выпуску](https://github.com/Marat-ctrl/city-below/releases/tag/v0.1.0-alpha.1). Готовых сборок для Windows и Linux пока нет.

**Из исходников:** распакуй проект, открой `project.godot` в **Godot 4.7.2**, дождись импорта и нажми **F5**. На macOS с установленным Godot можно открыть [Играть.command](Играть.command): он запускает тот же город в отдельном окне 1920 × 1080. Для ручной поездки в редакторе открой `scenes/line_1_stations.tscn`, нажми **F6**, затем **T**. Blender для запуска не нужен. В проекте установлен лимит **30 FPS**.

| Клавиши в городе | Действие |
| --- | --- |
| **WASD**, мышь, **Shift**, **Пробел** | Ходьба, обзор, бег и прыжок. Клик по окну захватывает мышь, **Esc** освобождает. |
| **M**, **F2**, **Tab** | Карта, поиск станций, подсказка по управлению. На карте есть громкость и вкладка «Составы». |
| **J** | Перемотка до 30 секунд перед ближайшим поездом, в который можно сесть. |
| **G** | Включить или выключить свободную камеру. |
| **E**, **X** | Действие у перехода или вагона, обзор города. Из вагона можно выйти пешком через открытые двери. |

## Станции в игре

Кадры из Godot. У каждой станции свой свет, отделка и устройство платформ: от белых панелей и красной полосы South Ferry до зелёных стоек и мозаик Rector Street.

### Линия 1 · South Ferry и Rector Street

С этих двух станций началась игра. Между ними можно проехать за пультом R62A в отдельной сцене: вдоль острова South Ferry, через кривую у Battery Park и к боковой платформе Rector Street.

| **South Ferry** · островная платформа | **Rector Street** · плитка и зелёные колонны |
| --- | --- |
| [![South Ferry: светлая островная платформа, лестница и стоящий поезд](docs/images/underground/ferry.jpg)](docs/images/underground/ferry.jpg) | [![Rector Street: боковая платформа, мозаика и стальные стойки](docs/images/underground/rector.jpg)](docs/images/underground/rector.jpg) |
| [![South Ferry: турникеты и проход в вестибюль](docs/images/underground/booth.jpg)](docs/images/underground/booth.jpg) | [![Rector Street: лестница между платформой и выходом](docs/images/underground/steps.jpg)](docs/images/underground/steps.jpg) |

[Планировка двух станций, управление R62A и источники](docs/stations.md).

### Rockefeller Center · над землёй и под ней

Сверху видны силуэты комплекса; фасады упрощены. Внизу можно пройти через вестибюль, спуститься к путям и выйти через игровые уличные входы. Это модель в игре, а не фотографии настоящего комплекса.

[![Rockefeller Center над станцией: здания комплекса с уровня соседних крыш](docs/screenshots/rockefeller/rock240.jpg)](docs/screenshots/rockefeller/rock240.jpg)

| **Вестибюль** · указатели на 49th и 50th Street | **Платформа** · лестница и выход |
| --- | --- |
| [![Вестибюль Rockefeller Center с турникетами](docs/screenshots/rockefeller-station/timesRock-27.jpg)](docs/screenshots/rockefeller-station/timesRock-27.jpg) | [![Платформа Rockefeller Center и лестница наверх](docs/screenshots/rockefeller-station/timesRock7.jpg)](docs/screenshots/rockefeller-station/timesRock7.jpg) |
| [Другой ракурс комплекса](docs/screenshots/rockefeller/rock-490.jpg) | [Вход в подземный переход](docs/screenshots/rockefeller-station/timesRock87.jpg) |

### Times Square · пересадки в нескольких уровнях

От платформ линии 1 можно пройти к Broadway Plaza и дальше по переходам в сторону Port Authority или Bryant Park. На некоторых уровнях работают лифты; полного безбарьерного маршрута пока нет.

| **Восточный переход к Bryant Park** | **Port Authority** · платформа A/C/E |
| --- | --- |
| [![Коридор к Bryant Park](docs/screenshots/times-square/06-east-connector.jpg)](docs/screenshots/times-square/06-east-connector.jpg) | [![Платформа A/C/E на Port Authority](docs/screenshots/times-square/15-port-authority-ace-platform.jpg)](docs/screenshots/times-square/15-port-authority-ace-platform.jpg) |
| [![Турникетная группа Broadway Plaza](docs/screenshots/times-square/timesAccess902.jpg)](docs/screenshots/times-square/timesAccess902.jpg) | [![Лифт у платформы Times Square](docs/screenshots/times-square/timesAccess127.jpg)](docs/screenshots/times-square/timesAccess127.jpg) |

[Все кадры Times Square](docs/screenshots/times-square/) · [Схема переходов и источники](docs/times-square-circulation.md).

## Семь моделей поездов

Ниже рендеры моделей проекта из Blender: для каждого поезда видны кузов и салон. У R211A показан закрытый торец изнутри; у R211T вместо него сквозной переход. Линии в подписях относятся к **игровому** расписанию, а не к текущему парку MTA.

| Модель | Кузов | Салон |
| --- | --- | --- |
| **[R62A](docs/r62a.md)**<br>1 · ручная поездка South Ferry — Rector Street | [![R62A снаружи](docs/images/r62a.png)](docs/images/r62a.png) | [![R62A изнутри](docs/images/r62a-interior.png)](docs/images/r62a-interior.png) |
| **[R142](docs/r142_asset.md)**<br>2, 4 и 5 | [![R142 снаружи](docs/screenshots/new-fleet/r142-exterior.jpg)](docs/screenshots/new-fleet/r142-exterior.jpg) | [![R142 изнутри](docs/screenshots/new-fleet/r142-interior.jpg)](docs/screenshots/new-fleet/r142-interior.jpg) |
| **[R160B Siemens](docs/trains/r160b-siemens.md)**<br>E, F, FX и R | [![R160B Siemens снаружи](docs/screenshots/new-fleet/r160-exterior.jpg)](docs/screenshots/new-fleet/r160-exterior.jpg) | [![R160B Siemens изнутри](docs/screenshots/new-fleet/r160-interior.jpg)](docs/screenshots/new-fleet/r160-interior.jpg) |
| **[R179](docs/trains/r179-bombardier.md)**<br>J и Z · 8 вагонов | [![R179 снаружи](docs/screenshots/r179/r179-exterior.jpg)](docs/screenshots/r179/r179-exterior.jpg) | [![R179 изнутри](docs/screenshots/r179/r179-saloon.jpg)](docs/screenshots/r179/r179-saloon.jpg) |
| **[R188](tools/blender/r188/README.md)**<br>7 и 7X · 11 вагонов | [![R188 снаружи](docs/screenshots/r188/r188-exterior.jpg)](docs/screenshots/r188/r188-exterior.jpg) | [![R188 изнутри](docs/screenshots/r188/r188-interior.jpg)](docs/screenshots/r188/r188-interior.jpg) |
| **[R211A](docs/handoff/2026-12-19-r211a.md)**<br>A, B, C, D и Rockaway Park Shuttle | [![R211A снаружи](docs/screenshots/r211a-closed/exterior.jpg)](docs/screenshots/r211a-closed/exterior.jpg) | [![R211A изнутри](docs/screenshots/r211a-closed/closed-end.jpg)](docs/screenshots/r211a-closed/closed-end.jpg) |
| **[R211T](docs/handoff/2026-12-19-r211t.md)**<br>G · 5 вагонов | [![R211T снаружи](docs/screenshots/r211t-realism/exterior.jpg)](docs/screenshots/r211t-realism/exterior.jpg) | [![R211T изнутри](docs/screenshots/r211t-realism/interior.jpg)](docs/screenshots/r211t-realism/interior.jpg) |

В игре можно открыть **M → «Составы»** и посмотреть, где работают модели. На части маршрутов ещё используются временные составы. У R211T полный проход по салону уже есть на испытательном стенде; между вагонами движущегося поезда в городе ходить пока нельзя.

[Каталог составов и стендов](docs/fleet_catalog.md) · [Проверка посадки и оборотов](docs/trains/live-fleet-integration.md).

## Карта и интерфейс

Карта показывает, где ты стоишь, куда идут маршруты и как движутся поезда. У игрового табло и составов один график: если не хочется ждать на платформе, **J** переносит к ближайшему подходящему прибытию. На отмеченных входах доступно перемещение к улице.

| **Карта метро** · линии и доступные входы | **Каталог** · поезда и игровые маршруты |
| --- | --- |
| [![Карта Мидтауна со списком входов](docs/screenshots/times-square/31-map-exit-fast-travel.jpg)](docs/screenshots/times-square/31-map-exit-fast-travel.jpg) | [![Вкладка составов на большом экране](docs/screenshots/fleet/fleet-1920.jpg)](docs/screenshots/fleet/fleet-1920.jpg) |

[Полная галерея: поездки, платформы, фасады и крупные планы](docs/screenshots/README.md).

## Где заканчивается реконструкция

Карта охватывает пять районов и отдельную Staten Island Railway. Это **не модель всего метро 1:1**: не у каждой метки есть проходимый вход, часть станций и перегонов пока упрощена, а на отдельных маршрутах встречаются проблемы с посадкой, зазорами и разворотом поездов. Высоты и внутренняя планировка часто подобраны для игры. Даже работающие лифты Times Square не составляют полного безбарьерного маршрута. Табло и карта показывают симуляцию, а не живые позиции поездов.

В основе карты [открытые данные MTA](https://www.mta.info/developers/terms-and-conditions), [реестр входов и выходов](https://data.ny.gov/d/i9wp-a4ja), [оси путей](https://data.ny.gov/d/dyuj-5if7) и [городской рельеф](docs/nyc-terrain.md). Проект не связан с MTA. [Атрибуция материалов](station_source/poster_originals/CREDITS.md) · [Известные ошибки](docs/known-issues.md) · [Сообщить об ошибке](https://github.com/Marat-ctrl/city-below/issues)
