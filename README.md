# City Below

**Альфа · Симулятор метро Нью-Йорка на Godot**

Проект [Marat Vakilov](https://github.com/Marat-ctrl).

Спустись с улицы на Times Square, найди нужную платформу по указателям и сядь в поезд через открытые двери. Или возьми управление R62A на линии 1 между South Ferry и Rector Street. City Below про спокойные поездки и устройство метро: как улица, станция и вагон соединяются в один маршрут. Если хочется просто кататься, выбирай платформу и садись пассажиром. Если хочется понять, как устроена станция, оставайся под землёй и пройди её пешком.

[Скачать для macOS (.zip)](https://github.com/Marat-ctrl/city-below/releases/download/v0.1.0-alpha.1/City-Below-macOS-v0.1.0-alpha.1.zip) · [Что нового](https://github.com/Marat-ctrl/city-below/releases/tag/v0.1.0-alpha.1) · [English](README.en.md) · [Как запустить](#как-запустить) · [Дорожная карта](docs/roadmap.md)

**104 кадров на одной странице.** [Первые станции](#линия-1--south-ferry-и-rector-street) · [Rockefeller Center](#rockefeller-center--над-землёй-и-под-ней) · [Times Square](#times-square--пять-групп-платформ-в-одном-узле) · [Поезда](#семь-моделей-поездов) · [Карта](#карта-и-интерфейс)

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

Ниже кадры из Godot и отдельные рендеры вагонов из Blender. Нажми на любой кадр, чтобы открыть оригинал. На снимках из разных этапов разработки интерфейс может отличаться.

### Линия 1 · South Ferry и Rector Street

Из двух первых станций вырос весь проект. South Ferry узнаётся по светлой островной платформе и красной полосе, Rector Street по зелёным стойкам, керамической плитке и боковым платформам. За пультом R62A можно пройти кривую у Battery Park, остановиться у платформы, открыть двери и на конечной сменить кабину.


#### South Ferry: от вестибюля до тупика

За пассажирской платформой видны упоры. Перекрёстный съезд связывает два пути; он показан отдельно, без привязки к точным исполнительным отметкам.

| Кадр | Кадр | Кадр |
| :---: | :---: | :---: |
| [![Островная платформа South Ferry](docs/screenshots/home/images--underground--ferry.jpg)](docs/images/underground/ferry.jpg)<br>**Островная платформа South Ferry** | [![Турникеты в вестибюле](docs/screenshots/home/images--underground--booth.jpg)](docs/images/underground/booth.jpg)<br>**Турникеты в вестибюле** | [![Подъём с подземного уровня](docs/screenshots/home/images--underground--up.jpg)](docs/images/underground/up.jpg)<br>**Подъём с подземного уровня** |
| [![Южный упор за платформой](docs/screenshots/home/images--south-ferry-end.jpg)](docs/images/south-ferry-end.jpg)<br>**Южный упор за платформой** | [![Десять вагонов в South Ferry](docs/screenshots/home/images--r62a--ten-cars.jpg)](docs/images/r62a/ten-cars.jpg)<br>**Десять вагонов в South Ferry** | [![Перекрёстный съезд](docs/screenshots/home/images--line-1-scissors.jpg)](docs/images/line-1-scissors.jpg)<br>**Перекрёстный съезд** |

#### Rector Street: платформа, лестница и выход

У платформ разные стороны посадки. Остановись у мозаичной таблички и посмотри на конструкцию пролёта между путями.

| Кадр | Кадр | Кадр |
| :---: | :---: | :---: |
| [![Платформа Rector Street](docs/screenshots/home/images--underground--rector.jpg)](docs/images/underground/rector.jpg)<br>**Платформа Rector Street** | [![Лестница и плитка Rector Street](docs/screenshots/home/images--underground--steps.jpg)](docs/images/underground/steps.jpg)<br>**Лестница и плитка Rector Street** | [![Прибытие состава](docs/screenshots/home/images--rector-arrival.jpg)](docs/images/rector-arrival.jpg)<br>**Прибытие состава** |
| [![Выход на улицу](docs/screenshots/home/images--continuous--rector-street.jpg)](docs/images/continuous/rector-street.jpg)<br>**Выход на улицу** | [![Платформа в городском режиме](docs/screenshots/home/images--restored-line-1--rector-st.jpg)](docs/images/restored-line-1/rector-st.png)<br>**Платформа в городском режиме** | [![Кривая между станциями](docs/screenshots/home/images--line-1-bend.jpg)](docs/images/line-1-bend.jpg)<br>**Кривая между станциями** |

[Планировка, источники и управление поездом](docs/stations.md).


### Rockefeller Center · над землёй и под ней

Сверху это квартал с башнями и проходами, снизу длинный вестибюль и платформы B/D/F/M. В тесте станции проверены 15 игровых связей с улицей и два платформенных лифта. Силуэты зданий взяты за основу; фасады и часть интерьера упрощены.

| Кадр | Кадр | Кадр |
| :---: | :---: | :---: |
| [![Комплекс с воздуха](docs/screenshots/home/screenshots--rockefeller--rock-490.jpg)](docs/screenshots/rockefeller/rock-490.jpg)<br>**Комплекс с воздуха** | [![Башни и фасады](docs/screenshots/home/screenshots--rockefeller--rock240.jpg)](docs/screenshots/rockefeller/rock240.jpg)<br>**Башни и фасады** | [![Квартал с другого ракурса](docs/screenshots/home/screenshots--rockefeller--rock375.jpg)](docs/screenshots/rockefeller/rock375.jpg)<br>**Квартал с другого ракурса** |
| [![Вестибюль станции](docs/screenshots/home/screenshots--rockefeller-station--timesRock-27.jpg)](docs/screenshots/rockefeller-station/timesRock-27.jpg)<br>**Вестибюль станции** | [![Платформа с лестницей](docs/screenshots/home/screenshots--rockefeller-station--timesRock7.jpg)](docs/screenshots/rockefeller-station/timesRock7.jpg)<br>**Платформа с лестницей** | [![Вход в переход](docs/screenshots/home/screenshots--rockefeller-station--timesRock87.jpg)](docs/screenshots/rockefeller-station/timesRock87.jpg)<br>**Вход в переход** |


### Times Square · пять групп платформ в одном узле

Seventh Avenue, Broadway, Flushing, шаттл 42 St и Port Authority отличаются платформами, шириной тоннелей и направлением лестниц. В игре пять групп действующих путей; Bryant Park и 5 Av показаны как связанные станции. В переходах полезно смотреть на указатели и проверять, с какой стороны ты выйдешь на улицу.

#### Платформы и отделка

На одном кадре широкий остров шаттла, на другом стальные колонны Broadway или керамика Flushing. Это виды из разных частей одного комплекса и связанных с ним станций.

| Кадр | Кадр | Кадр |
| :---: | :---: | :---: |
| [![Seventh Avenue · 1/2/3](docs/screenshots/home/screenshots--times-square--01-irt-baseline.jpg)](docs/screenshots/times-square/01-irt-baseline.jpg)<br>**Seventh Avenue · 1/2/3** | [![Broadway · N/Q/R/W](docs/screenshots/home/screenshots--times-square--03-broadway.jpg)](docs/screenshots/times-square/03-broadway.jpg)<br>**Broadway · N/Q/R/W** | [![Flushing · 7](docs/screenshots/home/screenshots--times-square--27-flushing-platform-floor.jpg)](docs/screenshots/times-square/27-flushing-platform-floor.jpg)<br>**Flushing · 7** |
| [![Шаттл 42 St](docs/screenshots/home/screenshots--times-square--05-shuttle.jpg)](docs/screenshots/times-square/05-shuttle.jpg)<br>**Шаттл 42 St** | [![Port Authority · A/C/E](docs/screenshots/home/screenshots--times-square--15-port-authority-ace-platform.jpg)](docs/screenshots/times-square/15-port-authority-ace-platform.jpg)<br>**Port Authority · A/C/E** | [![Bryant Park · IND](docs/screenshots/home/screenshots--times-square--08-bryant-park-ind.jpg)](docs/screenshots/times-square/08-bryant-park-ind.jpg)<br>**Bryant Park · IND** |
| [![5 Av · линия 7](docs/screenshots/home/screenshots--times-square--09-fifth-avenue.jpg)](docs/screenshots/times-square/09-fifth-avenue.jpg)<br>**5 Av · линия 7** | [![Потолок платформы шаттла](docs/screenshots/home/screenshots--times-square--10-shuttle-ceiling.jpg)](docs/screenshots/times-square/10-shuttle-ceiling.jpg)<br>**Потолок платформы шаттла** | [![Плитка и сталь на Broadway](docs/screenshots/home/screenshots--times-square--25-broadway-cream-blue-platform-steel.jpg)](docs/screenshots/times-square/25-broadway-cream-blue-platform-steel.jpg)<br>**Плитка и сталь на Broadway** |

#### Лифты, переходы и улица

В Broadway Plaza есть отдельная турникетная группа. Лифты работают на выбранных уровнях, но не заменяют все лестницы и не образуют полного безбарьерного маршрута.

| Кадр | Кадр | Кадр |
| :---: | :---: | :---: |
| [![Коридор к Bryant Park](docs/screenshots/home/screenshots--times-square--06-east-connector.jpg)](docs/screenshots/times-square/06-east-connector.jpg)<br>**Коридор к Bryant Park** | [![Турникеты Broadway Plaza](docs/screenshots/home/screenshots--times-square--timesAccess902.jpg)](docs/screenshots/times-square/timesAccess902.jpg)<br>**Турникеты Broadway Plaza** | [![Лифт на Seventh Avenue](docs/screenshots/home/screenshots--times-square--timesAccess127.jpg)](docs/screenshots/times-square/timesAccess127.jpg)<br>**Лифт на Seventh Avenue** |
| [![Лифт у Flushing](docs/screenshots/home/screenshots--times-square--timesAccess725.jpg)](docs/screenshots/times-square/timesAccess725.jpg)<br>**Лифт у Flushing** | [![Спуск со стороны Bryant Park](docs/screenshots/home/screenshots--times-square--22-bryant-stair-to-times-square.jpg)](docs/screenshots/times-square/22-bryant-stair-to-times-square.jpg)<br>**Спуск со стороны Bryant Park** | [![Лестничный пролёт Port Authority](docs/screenshots/home/screenshots--times-square--30-port-authority-stair-enclosure.jpg)](docs/screenshots/times-square/30-port-authority-stair-enclosure.jpg)<br>**Лестничный пролёт Port Authority** |
| [![One Times Square и 7 Times Square](docs/screenshots/home/screenshots--times-square--18-one-times-square-and-7-times-square.jpg)](docs/screenshots/times-square/18-one-times-square-and-7-times-square.jpg)<br>**One Times Square и 7 Times Square** | [![Выход у McGraw-Hill Building](docs/screenshots/home/screenshots--times-square--17-port-authority-mcgraw-hill.jpg)](docs/screenshots/times-square/17-port-authority-mcgraw-hill.jpg)<br>**Выход у McGraw-Hill Building** | [![5 Av и Публичная библиотека](docs/screenshots/home/screenshots--times-square--20-fifth-avenue-library.jpg)](docs/screenshots/times-square/20-fifth-avenue-library.jpg)<br>**5 Av и Публичная библиотека** |

[Схема пересадок и источники](docs/times-square-circulation.md) · [все кадры узла](docs/screenshots/times-square/).


### Остальной Нью-Йорк · от Lenox до Stillwell

За пределами стартового участка в игре соседствуют исторические платформы Манхэттена, открытые выемки Бруклина, эстакады и пересадочные уровни Квинса. Это не одинаково подробные станции: часть показана полноценным проходом, часть служит рабочим наброском.

#### Манхэттен: плитка, лестницы и турникеты

Посмотри, как меняется отделка на линии 1 между небольшими станциями, а затем сравни её с широкой платформой West 4 St и подземным переходом Lexington.

| Кадр | Кадр | Кадр |
| :---: | :---: | :---: |
| [![14 St · Seventh Avenue](docs/screenshots/home/images--2026-12-18--14-st-seventh-avenue-platform.jpg)](docs/images/2026-12-18/14-st-seventh-avenue-platform.png)<br>**14 St · Seventh Avenue** | [![18 St](docs/screenshots/home/images--2026-12-18--18-st-platform.jpg)](docs/images/2026-12-18/18-st-platform.png)<br>**18 St** | [![23 St](docs/screenshots/home/images--2026-12-18--23-st-platform.jpg)](docs/images/2026-12-18/23-st-platform.png)<br>**23 St** |
| [![28 St · историческая отделка](docs/screenshots/home/images--2026-12-18--28-st-heritage.jpg)](docs/images/2026-12-18/28-st-heritage.png)<br>**28 St · историческая отделка** | [![50 St · отделка платформы](docs/screenshots/home/images--2026-12-18--50-st-heritage.jpg)](docs/images/2026-12-18/50-st-heritage.png)<br>**50 St · отделка платформы** | [![59 St · Columbus Circle](docs/screenshots/home/images--2026-12-18--59-st-columbus-circle-heritage.jpg)](docs/images/2026-12-18/59-st-columbus-circle-heritage.png)<br>**59 St · Columbus Circle** |
| [![West 4 St · верхняя платформа](docs/screenshots/home/images--2026-12-18--west-fourth-upper-platform.jpg)](docs/images/2026-12-18/west-fourth-upper-platform.png)<br>**West 4 St · верхняя платформа** | [![Lexington–51 St · лестница](docs/screenshots/home/images--2026-12-18--lexington-51-underpass-stairs.jpg)](docs/images/2026-12-18/lexington-51-underpass-stairs.png)<br>**Lexington–51 St · лестница** | [![Lenox–145 St · зона турникетов](docs/screenshots/home/images--2026-12-18--lenox-145-west-fare-control.jpg)](docs/images/2026-12-18/lenox-145-west-fare-control.png)<br>**Lenox–145 St · зона турникетов** |

#### Бруклин, Квинс, Бронкс и Статен-Айленд

Jamaica Center сделан в двух ярусах, Coney Island показан фрагментом терминала, а St George относится к отдельной Staten Island Railway. Паром не соединён с Манхэттеном тоннелем.

| Кадр | Кадр | Кадр |
| :---: | :---: | :---: |
| [![Beverley Road · уличный вход](docs/screenshots/home/images--2026-12-18--beverley-road-street-entrance.jpg)](docs/images/2026-12-18/beverley-road-street-entrance.png)<br>**Beverley Road · уличный вход** | [![Cortelyou Road · ступени платформы](docs/screenshots/home/images--2026-12-18--cortelyou-road-platform-stairs.jpg)](docs/images/2026-12-18/cortelyou-road-platform-stairs.png)<br>**Cortelyou Road · ступени платформы** | [![Newkirk Plaza · общий вестибюль](docs/screenshots/home/images--2026-12-18--newkirk-shared-concourse.jpg)](docs/images/2026-12-18/newkirk-shared-concourse.png)<br>**Newkirk Plaza · общий вестибюль** |
| [![Myrtle–Wyckoff · лестница пересадки](docs/screenshots/home/images--2026-12-18--myrtle-wyckoff-transfer-flight.jpg)](docs/images/2026-12-18/myrtle-wyckoff-transfer-flight.png)<br>**Myrtle–Wyckoff · лестница пересадки** | [![Jamaica Center · западный вестибюль](docs/screenshots/home/images--2026-12-18--jamaica-west-mezzanine.jpg)](docs/images/2026-12-18/jamaica-west-mezzanine.png)<br>**Jamaica Center · западный вестибюль** | [![Jamaica Center · нижний уровень](docs/screenshots/home/images--2026-12-18--jamaica-lower-platform.jpg)](docs/images/2026-12-18/jamaica-lower-platform.png)<br>**Jamaica Center · нижний уровень** |
| [![Jackson Heights · островная платформа](docs/screenshots/home/images--2026-12-18--jackson-heights-express-island.jpg)](docs/images/2026-12-18/jackson-heights-express-island.png)<br>**Jackson Heights · островная платформа** | [![Junction Boulevard · центральный экспресс-путь](docs/screenshots/home/images--2026-12-18--junction-boulevard-center-express.jpg)](docs/images/2026-12-18/junction-boulevard-center-express.png)<br>**Junction Boulevard · центральный экспресс-путь** | [![Parkchester · центральный путь](docs/screenshots/home/images--2026-12-18--parkchester-center-express.jpg)](docs/images/2026-12-18/parkchester-center-express.png)<br>**Parkchester · центральный путь** |
| [![Бронкс · уличный уровень](docs/screenshots/home/images--nyc--bronx-street.jpg)](docs/images/nyc/bronx-street.jpg)<br>**Бронкс · уличный уровень** | [![Coney Island–Stillwell Av · фрагмент терминала](docs/screenshots/home/images--stillwell--terminal.jpg)](docs/images/stillwell/terminal.png)<br>**Coney Island–Stillwell Av · фрагмент терминала** | [![St George · станция Staten Island Railway](docs/screenshots/home/images--ride--st-george.jpg)](docs/images/ride/st-george.jpg)<br>**St George · станция Staten Island Railway** |

#### Как выглядят пути в разрезе

Эти технические кадры показывают расположение островов, экспресс-путей и перекрёстных съездов. Горизонтальные оси сверяются с открытыми данными; точные отметки путей и перронов известны не везде.

| Кадр | Кадр | Кадр |
| :---: | :---: | :---: |
| [![Jackson Heights · четырёхпутный разрез](docs/screenshots/home/images--2026-12-18--jackson-heights-four-track-cutaway.jpg)](docs/images/2026-12-18/jackson-heights-four-track-cutaway.png)<br>**Jackson Heights · четырёхпутный разрез** | [![Atlantic Av · разрез путей](docs/screenshots/home/images--2026-12-18--fourth-avenue-atlantic-cutaway.jpg)](docs/images/2026-12-18/fourth-avenue-atlantic-cutaway.png)<br>**Atlantic Av · разрез путей** | [![Grand Army Plaza · разрез](docs/screenshots/home/images--2026-12-18--grand-army-plaza-cutaway.jpg)](docs/images/2026-12-18/grand-army-plaza-cutaway.png)<br>**Grand Army Plaza · разрез** |
| [![Smith–9 Sts · участок Culver](docs/screenshots/home/images--2026-12-18--culver-smith-9-cutaway.jpg)](docs/images/2026-12-18/culver-smith-9-cutaway.png)<br>**Smith–9 Sts · участок Culver** | [![Hudson Yards · съезд](docs/screenshots/home/images--2026-12-18--hudson-yards-crossover.jpg)](docs/images/2026-12-18/hudson-yards-crossover.png)<br>**Hudson Yards · съезд** | [![Parkchester · три ходовых пути](docs/screenshots/home/images--2026-12-18--parkchester-three-running-tracks.jpg)](docs/images/2026-12-18/parkchester-three-running-tracks.png)<br>**Parkchester · три ходовых пути** |

[Станции и пересадки по районам](docs/nyc-passenger-references.md) · [Рельеф и улицы](docs/nyc-terrain.md).


## Семь моделей поездов

У каждой модели ниже своя галерея. Студийные виды показывают кузов, свет и салон, а кадры из Godot показывают, как вагон выглядит у платформы или на стенде. Номера маршрутов в подписях относятся к **игре**, а не к текущему парку MTA.

### R62A · линия 1, ручное демо

Оранжевые сиденья, стальная гарнитура и отдельный пульт. Ручная поездка между South Ferry и Rector Street запускается из редактора. [О модели](docs/r62a.md).

| Кадр | Кадр | Кадр |
| :---: | :---: | :---: |
| [![Кузов · Blender](docs/screenshots/home/images--r62a.jpg)](docs/images/r62a.png)<br>**Кузов · Blender** | [![Салон · Blender](docs/screenshots/home/images--r62a-interior.jpg)](docs/images/r62a-interior.png)<br>**Салон · Blender** | [![Пульт · Godot](docs/screenshots/home/images--r62a--cab.jpg)](docs/images/r62a/cab.jpg)<br>**Пульт · Godot** |

### R142 · 2, 4 и 5

У 2 лучше всего проверена посадка. Открытые створки не гарантируют проходимость на всех платформах 4 и 5. [О модели](docs/r142_asset.md).

| Кадр | Кадр | Кадр |
| :---: | :---: | :---: |
| [![Кузов · Blender](docs/screenshots/home/screenshots--new-fleet--r142-exterior.jpg)](docs/screenshots/new-fleet/r142-exterior.jpg)<br>**Кузов · Blender** | [![Салон · Blender](docs/screenshots/home/screenshots--new-fleet--r142-interior.jpg)](docs/screenshots/new-fleet/r142-interior.jpg)<br>**Салон · Blender** | [![Маска и оконные рамки · Blender](docs/screenshots/home/screenshots--new-fleet--r142-cab.jpg)](docs/screenshots/new-fleet/r142-cab.jpg)<br>**Маска и оконные рамки · Blender** |
| [![Поручни и освещение · Blender](docs/screenshots/home/screenshots--new-fleet--r142-saloon_detail.jpg)](docs/screenshots/new-fleet/r142-saloon_detail.jpg)<br>**Поручни и освещение · Blender** | [![Двери · Godot](docs/screenshots/home/screenshots--new-fleet--r142-godot-doors.jpg)](docs/screenshots/new-fleet/r142-godot-doors.jpg)<br>**Двери · Godot** | [![Салон · Godot](docs/screenshots/home/screenshots--new-fleet--r142-godot-saloon.jpg)](docs/screenshots/new-fleet/r142-godot-saloon.jpg)<br>**Салон · Godot** |

### R160B Siemens · E, F, FX и R

Пятивагонные секции с головными и промежуточными вагонами. В салоне читаются схема FIND и указатели дверей. [О модели](docs/trains/r160b-siemens.md).

| Кадр | Кадр | Кадр |
| :---: | :---: | :---: |
| [![Кузов · Blender](docs/screenshots/home/screenshots--new-fleet--r160-exterior.jpg)](docs/screenshots/new-fleet/r160-exterior.jpg)<br>**Кузов · Blender** | [![Салон · Blender](docs/screenshots/home/screenshots--new-fleet--r160-interior.jpg)](docs/screenshots/new-fleet/r160-interior.jpg)<br>**Салон · Blender** | [![Дворник и фары · Blender](docs/screenshots/home/screenshots--new-fleet--r160-cab.jpg)](docs/screenshots/new-fleet/r160-cab.jpg)<br>**Дворник и фары · Blender** |
| [![Вентиляция и указатель · Blender](docs/screenshots/home/screenshots--new-fleet--r160-saloon_detail.jpg)](docs/screenshots/new-fleet/r160-saloon_detail.jpg)<br>**Вентиляция и указатель · Blender** | [![Створки у платформы · Godot](docs/screenshots/home/screenshots--new-fleet--r160b-godot-doors.jpg)](docs/screenshots/new-fleet/r160b-godot-doors.jpg)<br>**Створки у платформы · Godot** | [![Салон · Godot](docs/screenshots/home/screenshots--new-fleet--r160b-godot-saloon.jpg)](docs/screenshots/new-fleet/r160b-godot-saloon.jpg)<br>**Салон · Godot** |

### R179 · J и Z · 8 вагонов

Два четырёхвагонных блока. Промежуточный вагон не имеет кабины; номера и маршрутные указатели отображаются текстурами. [О модели](docs/trains/r179-bombardier.md).

| Кадр | Кадр | Кадр |
| :---: | :---: | :---: |
| [![Головной вагон · Blender](docs/screenshots/home/screenshots--r179--r179-exterior.jpg)](docs/screenshots/r179/r179-exterior.jpg)<br>**Головной вагон · Blender** | [![Салон головного · Blender](docs/screenshots/home/screenshots--r179--r179-saloon.jpg)](docs/screenshots/r179/r179-saloon.jpg)<br>**Салон головного · Blender** | [![Промежуточный вагон · Blender](docs/screenshots/home/screenshots--r179--r179-intermediate.jpg)](docs/screenshots/r179/r179-intermediate.jpg)<br>**Промежуточный вагон · Blender** |
| [![Салон промежуточного · Blender](docs/screenshots/home/screenshots--r179--r179-intermediate-saloon.jpg)](docs/screenshots/r179/r179-intermediate-saloon.jpg)<br>**Салон промежуточного · Blender** |  |  |

### R188 · 7 и 7X · 11 вагонов

В составе два блока разной длины и три варианта вагона: с кабиной, обычный промежуточный и C с отдельной конфигурацией оборудования. [О модели](tools/blender/r188/README.md).

| Кадр | Кадр | Кадр |
| :---: | :---: | :---: |
| [![Кузов · Blender](docs/screenshots/home/screenshots--r188--r188-exterior.jpg)](docs/screenshots/r188/r188-exterior.jpg)<br>**Кузов · Blender** | [![Салон · Blender](docs/screenshots/home/screenshots--r188--r188-interior.jpg)](docs/screenshots/r188/r188-interior.jpg)<br>**Салон · Blender** | [![Лобовой индикатор · Blender](docs/screenshots/home/screenshots--r188--r188-cab.jpg)](docs/screenshots/r188/r188-cab.jpg)<br>**Лобовой индикатор · Blender** |

### R211A · A, B, C, D и Rockaway Park Shuttle

Закрытые торцы с дверями между вагонами вместо широкого сквозного прохода R211T. [О модели](docs/handoff/2026-12-19-r211a.md).

| Кадр | Кадр | Кадр |
| :---: | :---: | :---: |
| [![Кузов · Blender](docs/screenshots/home/screenshots--r211a-closed--exterior.jpg)](docs/screenshots/r211a-closed/exterior.jpg)<br>**Кузов · Blender** | [![Торцевая дверь · Blender](docs/screenshots/home/screenshots--r211a-closed--closed-end.jpg)](docs/screenshots/r211a-closed/closed-end.jpg)<br>**Торцевая дверь · Blender** | [![Закрытый торец · Godot](docs/screenshots/home/screenshots--r211a-closed--godot-closed-end.jpg)](docs/screenshots/r211a-closed/godot-closed-end.jpg)<br>**Закрытый торец · Godot** |

### R211T · G · 5 вагонов

Сквозной салон можно пройти на стенде. Переход между вагонами движущегося состава в городе пока не подключён. [О модели](docs/handoff/2026-12-19-r211t.md).

| Кадр | Кадр | Кадр |
| :---: | :---: | :---: |
| [![Кузов · Blender](docs/screenshots/home/screenshots--r211t-realism--exterior.jpg)](docs/screenshots/r211t-realism/exterior.jpg)<br>**Кузов · Blender** | [![Салон · Blender](docs/screenshots/home/screenshots--r211t-realism--interior.jpg)](docs/screenshots/r211t-realism/interior.jpg)<br>**Салон · Blender** | [![Стык секций · Blender](docs/screenshots/home/screenshots--r211t-realism--joint.jpg)](docs/screenshots/r211t-realism/joint.jpg)<br>**Стык секций · Blender** |
| [![Головная кабина · Blender](docs/screenshots/home/screenshots--r211t--blender-cab.jpg)](docs/screenshots/r211t/blender-cab.jpg)<br>**Головная кабина · Blender** | [![Сквозной переход · Blender](docs/screenshots/home/screenshots--r211t--blender-gangway.jpg)](docs/screenshots/r211t/blender-gangway.jpg)<br>**Сквозной переход · Blender** | [![Вход в следующий вагон · стенд Godot](docs/screenshots/home/screenshots--r211t--godot-next-car.jpg)](docs/screenshots/r211t/godot-next-car.jpg)<br>**Вход в следующий вагон · стенд Godot** |


[Каталог составов и стендов](docs/fleet_catalog.md) · [Проверка посадки и оборотов](docs/trains/live-fleet-integration.md).

## Карта и интерфейс

Карта показывает маршруты, движение поездов, доступные входы и положение игрока. Мини-карта вращается вместе с камерой. **F2** открывает поиск станций, **M** открывает карту и каталог, **Tab** подсказывает управление. Там, где проверена посадка, **J** перематывает ожидание к ближайшему подходящему прибытию. Это игровое расписание, не прямой эфир MTA.

| Кадр | Кадр | Кадр |
| :---: | :---: | :---: |
| [![Обзор сети Нью-Йорка](docs/screenshots/home/images--nyc--network.jpg)](docs/images/nyc/network.jpg)<br>**Обзор сети Нью-Йорка** | [![Маршруты Манхэттена](docs/screenshots/home/images--flight-update--map-manhattan.jpg)](docs/images/flight-update/map-manhattan.png)<br>**Маршруты Манхэттена** | [![Выбор входа на карте](docs/screenshots/home/screenshots--times-square--31-map-exit-fast-travel.jpg)](docs/screenshots/times-square/31-map-exit-fast-travel.jpg)<br>**Выбор входа на карте** |
| [![Прибытие у 5 Av](docs/screenshots/home/screenshots--times-square--32-map-arrival-fifth-avenue.jpg)](docs/screenshots/times-square/32-map-arrival-fifth-avenue.jpg)<br>**Прибытие у 5 Av** | [![Табло у платформы и мини-карта](docs/screenshots/home/images--2026-12-18--liquid-glass-platform-fullhd.jpg)](docs/images/2026-12-18/liquid-glass-platform-fullhd.png)<br>**Табло у платформы и мини-карта** | [![Карта на Full HD](docs/screenshots/home/images--2026-12-18--liquid-glass-map-fullhd.jpg)](docs/images/2026-12-18/liquid-glass-map-fullhd.png)<br>**Карта на Full HD** |
| [![Вкладка «Составы»](docs/screenshots/home/screenshots--fleet--fleet-1920.jpg)](docs/screenshots/fleet/fleet-1920.jpg)<br>**Вкладка «Составы»** | [![Громкость в режиме карты](docs/screenshots/home/images--platform-fixes--map-volume.jpg)](docs/images/platform-fixes/map-volume.jpg)<br>**Громкость в режиме карты** | [![Свободная камера над тоннелем](docs/screenshots/home/images--flight-update--tunnel-north.jpg)](docs/images/flight-update/tunnel-north.png)<br>**Свободная камера над тоннелем** |

[Все оригиналы кадров и архивы](docs/screenshots/README.md).

## Где заканчивается реконструкция

Карта охватывает пять районов и отдельную Staten Island Railway. Это **не модель всего метро 1:1**: не у каждой метки есть проходимый вход, часть станций и перегонов пока упрощена, а на отдельных маршрутах встречаются проблемы с посадкой, зазорами и разворотом поездов. Высоты и внутренняя планировка часто подобраны для игры. Даже работающие лифты Times Square не составляют полного безбарьерного маршрута. Табло и карта показывают симуляцию, а не живые позиции поездов.

В основе карты [открытые данные MTA](https://www.mta.info/developers/terms-and-conditions), [реестр входов и выходов](https://data.ny.gov/d/i9wp-a4ja), [оси путей](https://data.ny.gov/d/dyuj-5if7) и [городской рельеф](docs/nyc-terrain.md). Проект не связан с MTA. [Атрибуция материалов](station_source/poster_originals/CREDITS.md) · [Известные ошибки](docs/known-issues.md) · [Сообщить об ошибке](https://github.com/Marat-ctrl/city-below/issues)
