# Публичные входы в районе Нижнего Манхэттена и Hudson Yards

[Архив входов MTA](https://data.ny.gov/Transportation/MTA-Subway-Entrances-and-Exits-2024/i9wp-a4ja) определяет координаты и тип входа. Модели фасадов созданы для игры по следующим источникам; фотографии и материалы из других симуляторов не включены.

| Станция | Что видно в игре | Основание |
|---|---|---|
| WTC Cortlandt (1) | Две открытые лестницы на Cortlandt Way со стеклянными ограждениями и красным номером маршрута. Проход остаётся на западной стороне путей и выходит на платформу к South Ferry. Четыре внутренние точки Oculus не рисуются снаружи как входы. | [Публичная карта комплекса](https://www.explorewtc.com/content/dam/wtc/site-resources/documents/campus-updates/WorldTradeCenter_Campus_Map.pdf), [фото и описание пассажирских подходов ERA, страницы 7 и 9](https://erausa.org/pdf/bulletin/2010s/2018/2018-10-bulletin.pdf#page=10). |
| Chambers St (1/2/3) | Две лестницы на восточной стороне по точкам MTA: зелёные решётки и стойки, табличка с маршрутами, каменный цоколь. | [Карта границ станции NYC Planning, страница 5](https://www.nyc.gov/assets/planning/download/pdf/plans-studies/zoning-for-accessibility/applicability_maps/mn01.pdf#page=5), [фото юго-восточного входа Tdorante10](https://commons.wikimedia.org/wiki/File:Chambers_St_W_Bway_td_(2019-08-23)_02_-_IRT.jpg). |
| Bowling Green (4/5) | У двух опубликованных порогов павильона в Battery Park видны жёлтый кирпич, светлый камень, тёмный цоколь и медная крыша. Фасады приближённые; внутреннее пространство не обмерялось. | [Описание Battery Park Control House, NYC Landmarks Preservation Commission](https://s-media.nyc.gov/agencies/lpc/lp/0829.pdf#page=1). |
| 34 St–Hudson Yards (7) | Прозрачные дуговые навесы над двумя входами с лестницей/эскалатором. Габариты подогнаны к игровой лестнице. | [Dattner Architects](https://www.dattner.com/projects/view/hudson-yards-station/), [инженерная команда sbp](https://www.sbp.de/en/project/hudson-park-subway-canopies/). |

Для восьми точек в таблице проверены исходный идентификатор, привязка к координатам MTA и непрерывность маршрута в сцене. Для обеих лестниц WTC дополнительно проверён проход игровым персонажем с улицы до платформы и обратно, без телепорта. Тесты: `tests/city_public_frontages.gd` и `tests/city_cortlandt_street_walk.gd`.

Не проверены по обмерам внутренние длины и углы коридоров, повороты дверей, [лифт WTC на Greenwich/Vesey](https://new.mta.info/sites/default/files/2019-01/Accessibility_Guide_8.pdf#page=12) и западные входы Chambers. На них реалистичность не заявляется. Оригинальные модели South Ferry и Rector St остаются без изменений.
