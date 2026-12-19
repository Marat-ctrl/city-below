# Составы на карте

В главной сцене нажми M и выбери «Составы». Карточки показывают модели проекта, а не фотографии настоящих поездов. «Карта» возвращает прежний масштаб и выбранную точку. Повторное открытие начинается с карты.

## Где эти модели используются

- **R62A.** Базовый поезд City Below. На других маршрутах игра использует модель в качестве замены, а не как реальное назначение. Реальная линия 1 описана в [отчёте NTSB о подвижном составе NYCT](https://data.ntsb.gov/Docket/Document/docBLOB?FileExtension=pdf&FileName=Manhattan%2C+NY+Factual+Final+revision-Rel.pdf&ID=17753558#page=5); линию 6 подтверждает [снимок MTA](https://www.flickr.com/photos/mtaphotos/54268697505/). На 42 St Shuttle R62A документирован в [учебной инструкции NYCT](https://data.ntsb.gov/Docket/Document/docBLOB?FileExtension=pdf&FileName=R-62A+FAMILIARIZATION+Conductor+induction+hand+out-Rel.pdf&ID=17890526#page=4) и [съёмке апреля 2026 года](https://www.youtube.com/watch?v=Qgg8Cq5yuys). Для 3 в карточке не заявлен точный подтип: [губернатор и MTA объединяют R62 и R62A](https://www.governor.ny.gov/news/governor-hochul-announces-mta-seeking-companies-build-2390-subway-cars-largest-subway-car).
- **R211A.** Есть в обычной игре и на испытательном стенде. Подтверждённые примеры реальной эксплуатации: [A](https://www.mta.info/document/163121#page=32), [B](https://www.flickr.com/photos/mtaphotos/albums/72177720327695497/), [D](https://www.flickr.com/photos/mtaphotos/55368738471/) и [шаттл Rockaway Park](https://www.flickr.com/photos/mtaphotos/55341265088/). Это не полный список и не утверждение, что все рейсы этих линий обслуживает R211A.
- **R211T.** Поезд линии G в игре. Ходьба по четырём сквозным переходам доступна на отдельном стенде. [NYCT подтверждает R211T на G](https://www.mta.info/document/167241#page=9); [документ декабря 2026 года](https://www.mta.info/document/228881#page=28) указывает пятивагонные составы на G. [Начало эксплуатации на C](https://www.mta.info/document/163121#page=32) относится к февралю 2024 года и не выдаётся за текущее распределение.
- **R142.** [Ходит на игровых линиях 2, 4 и 5](trains/live-fleet-integration.md), отдельный стенд также сохранён. Старый одновагонный прототип остаётся в `scenes/r142_preview.tscn`. [MTA показывает R142 на 5](https://future.mta.info/documents/MTA%202050%20-%20Modernizing%20Signals-Making%20Service%20More%20Reliable.pdf#page=15). Линии [2](https://commons.wikimedia.org/wiki/File:R142_Flatbush_2_at_Pelham.jpg) и [4](https://commons.wikimedia.org/wiki/File:R142_4_Train_002.jpg) подтверждают датированные снимки R142. Это примеры, а не актуальная ведомость всех рейсов.

- **R160B Siemens.** Есть на E, F, F express и R в игре, а также на отдельном стенде. [Снимок MTA от июля 2026 года](https://www.flickr.com/photos/mtaphotos/55368738471/) показывает семейство R160 на F, а [полная поездка F от 20 февраля 2026 года](https://www.youtube.com/watch?v=OPrXB1s6uZI) фиксирует там конкретно Siemens. [Реестр MTA](https://data.ny.gov/Transportation/MTA-Subway-Rolling-Stock/kir5-i9xt) подтверждает номера и типы вагонов двух секций, а не назначения на маршруты.

У части ранних назначений ещё не исправлены посадка и оборот. [Статус городского расписания и проверки](trains/live-fleet-integration.md).

Кадры в `assets/ui/fleet` сняты с моделей проекта. R62A и врезки салонов R142 и R160B отрендерены в Godot. Экстерьеры R142, R160B, R211A и R211T сняты в Blender.

[Каких типов вагонов ещё нет и где ходят имеющиеся модели](trains/fleet-coverage.md).

## Стенды R142 и R160B

Открой `scenes/r142_inspection.tscn` или `scenes/r160_inspection.tscn` и запусти сцену клавишей F6. `Tab` переводит на перрон, `E` открывает и закрывает двери, `Esc` возвращает внешний вид. `1–5` выбирают вагон, `Home` показывает весь состав, `T` сцепляет две пятивагонные секции. На стенде две платформы, поэтому раздвигаются обе стороны. Между вагонами прохода нет; состав не ездит по городской сети.

Стенды используют свои ширину кузова, высоту пола и расположение проёмов. Красный индикатор горит, пока двери открыты или не дошли до конца закрытия ([правила NYCT, § 2.42](https://www.twulocal100.org/sites/twulocal100.org/files/nyct_rules__regulations_2016_optimized.pdf#page=69)). Издали видна облегчённая модель; вблизи показывается геометрия с салоном и движущимися створками. Секции пронумерованы по [реестру MTA](https://data.ny.gov/Transportation/MTA-Subway-Rolling-Stock/kir5-i9xt): 6301–6305 и 6306–6310 для R142, 8843–8847 и 8848–8852 для R160B Siemens. Это составы стенда, а не утверждение об их совместной работе на одном рейсе.

```sh
godot --headless --path . --script res://tests/train_inspection_variants.gd --fixed-fps 60 -- --mesh
```

Проверка карты:

```sh
godot --headless --path . --script res://tests/city_map_fleet_catalog.gd --fixed-fps 60
```
