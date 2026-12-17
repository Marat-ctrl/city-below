# Маршрут, фотографии и ограничения

## Карта и данные

- [MTA: полная официальная карта метро](https://www.mta.info/document/4186).
- [MTA: расписание линии 1](https://www.mta.info/schedules/subway/1-train). В таблице только контрольные остановки, не полный список.
- [MTA Developer Resources](https://www.mta.info/developers), [статический GTFS Subway](https://rrgtfsfeeds.s3.amazonaws.com/gtfs_subway.zip).
- [NYS Open Data: MTA Subway Stations](https://data.ny.gov/Transportation/MTA-Subway-Stations/39hk-dx4f) и [входы/выходы](https://data.ny.gov/Transportation/MTA-Subway-Entrances-and-Exits-2024/i9wp-a4ja). Координаты остановок и входов не взаимозаменяемы.
- Выборка: 16.12.2026, маршрут 1, полный рейс South Ferry → Van Cortlandt Park–242 St, shape_id 1..N03R, 38 остановок и 266 точек контура. Схема включает географический контур обслуживания, не топографическую съёмку рельсов. Первый перегон на схеме ~0,66 км по ломаной; не использовать как точный проектный километраж.

## South Ferry (современная конечная линии 1)

- [Платформа новой конечной, NYCT South Ferry Platform](https://commons.wikimedia.org/wiki/File:NYCT_South_Ferry_Platform.jpg): свет, геометрия платформы, потолок.
- [Категория платформы South Ferry](https://commons.wikimedia.org/wiki/Category:South_Ferry_(IRT_Broadway_%E2%80%93_Seventh_Avenue_Line)): дополнительно смотреть кадры 2017 года и позже. Историческая петля — другая станционная конфигурация.
- [Вход Peter Minuit Plaza, 2017](https://commons.wikimedia.org/wiki/File:South_Ferry_Peter_Minuit_Plaza_entrance_2017_vc.jpg): ориентир на потом, не требование к первому демо.

## Rector St (IRT, линия 1)

- [Галерея именно станции IRT](https://commons.wikimedia.org/wiki/Category:Rector_Street_(IRT_Broadway_%E2%80%93_Seventh_Avenue_Line)): плитка, таблички, колонны и лестницы. Не использовать одноимённую Rector St линий Broadway.
- [Поезд у платформы Rector, 2018](https://commons.wikimedia.org/wiki/File:Rector_St_IRT_td_(2018-04-03)_01.jpg): въезд/выезд, пропорции состава и вид платформы. Кадр снят с платформы **на юг** и не подтверждает точное устройство платформы на север.
- [Вход с улицы, 2025](https://commons.wikimedia.org/wiki/File:Rector_Street_Station_entrance_(IRT_Broadway-Seventh_Avenue).jpg): городской контекст.
- [WTC Cortlandt, платформа на север](https://commons.wikimedia.org/wiki/File:WTC-Cortlandt_St_IRT_station_-_uptown_platform.jpg): следующая фаза, не в первой поездке.

## Поезд

- [R62A: галерея кузова и деталей](https://commons.wikimedia.org/wiki/Category:R62A_(New_York_City_Subway_car)).
- [Интерьер R62A на линии 1](https://commons.wikimedia.org/wiki/File:R62A_1_Train_Interior.jpg). Для точного моделирования кабины ещё нужны фото панели и подтверждение конкретной модификации.

**Права:** в репозитории ссылки, не копии. Для использования любого изображения, звука, текстуры или логотипа в игре проверить условия конкретного файла и правообладателя.

## Фотографии для моделей

За основу взяты платформы линии **1** после открытия восстановленной South Ferry в июне 2017 года. Для конструктивных деталей использованы также более ранние кадры. [Размеры и принятые допущения](stations.md) приведены отдельно.

| South Ferry | Что сверять |
| --- | --- |
| [Вид вдоль платформы](https://commons.wikimedia.org/wiki/File:NYCT_South_Ferry_Platform.jpg) | Розовый камень, предупреждающая полоса, сход на лестницу, путь на бетонном основании |
| [Тупик, 2017](https://commons.wikimedia.org/wiki/File:South_Ferry_end_2017_vc.jpg) | Изгиб, жёлтый упор, два красных огня, ограждения |
| [Лестница, 2017](https://commons.wikimedia.org/wiki/File:South_Ferry_staircase_2017_vc.jpg) | Стойки ограждения, поручни, окантовки ступеней |
| [Стена, октябрь 2021](https://commons.wikimedia.org/wiki/File:South_Ferry_Station_October_2021_001.jpg) | Глянцевые панели, тёмные швы и диагональный узор |
| [Май 2025, путь](https://commons.wikimedia.org/wiki/File:South_Ferry_Station_May_2025_001.jpg) и [упор](https://commons.wikimedia.org/wiki/File:South_Ferry_Station_May_2025.jpg) | Повтор названий, положение орнамента и конец пути |

| Rector St, IRT | Что сверять |
| --- | --- |
| [Пути и стойки](https://commons.wikimedia.org/wiki/File:Rector_Street_(30652703645).jpg) | Конструкция между путями, верхняя обвязка, таблички |
| [Мозаичное название](https://commons.wikimedia.org/wiki/File:Rector_St_IRT_td_(2018-04-03)_04.jpg) и [фриз с R](https://commons.wikimedia.org/wiki/File:Rector_St_IRT_td_(2018-04-03)_05.jpg) | Гарнитура, рисунок плитки, цвета и размер рамки |
| [Вид с платформы Downtown](https://commons.wikimedia.org/wiki/File:Rector_Street_IRT_7th_Avenue_SB.jpg) | Деревянные скамьи, урны и выход к Edgar St и Morris St |
| [Отделка и связь](https://commons.wikimedia.org/wiki/File:Rector_Street_Station_-_50475646778.jpg) | Светильники, рамки, переговорная стойка и покрытие пола |
| [План и фото с северного конца Uptown](https://www.mta.info/document/73241#page=73) | Различия сторон, служебные двери и проход шириной 38 дюймов. Использованы станции MR 329 и MR 330 из первого раздела отчёта |

[Описание IRT West Side Line на nycsubway.org](https://www.nycsubway.org/wiki/IRT_West_Side_Line) помогает сопоставить отделку, размещение служебных зон, скамеек и лестниц с фотографиями. Для проверки сторон также использованы [описание выходов Rector St](https://en.wikipedia.org/wiki/Rector_Street_station_%28IRT_Broadway%E2%80%93Seventh_Avenue_Line%29#Exits) и [открытые координаты входов MTA](https://data.ny.gov/Transportation/MTA-Subway-Entrances-and-Exits-2024/i9wp-a4ja).
