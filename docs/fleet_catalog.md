# Составы на карте

В главной сцене нажми M и выбери «Составы». Четыре карточки показывают модели проекта, а не фотографии настоящих поездов. «Карта» возвращает прежний масштаб и выбранную точку. Повторное открытие начинается с карты.

## Где эти модели используются

- **R62A.** Базовый поезд City Below. На других маршрутах игра использует модель в качестве замены, а не как реальное назначение. Реальная линия 1 описана в [отчёте NTSB о подвижном составе NYCT](https://data.ntsb.gov/Docket/Document/docBLOB?FileExtension=pdf&FileName=Manhattan%2C+NY+Factual+Final+revision-Rel.pdf&ID=17753558#page=5); линию 6 подтверждает [снимок MTA](https://www.flickr.com/photos/mtaphotos/54268697505/). Для 3 в карточке не заявлен точный подтип: [губернатор и MTA объединяют R62 и R62A](https://www.governor.ny.gov/news/governor-hochul-announces-mta-seeking-companies-build-2390-subway-cars-largest-subway-car).
- **R211A.** Поезд испытательной сцены, не городского расписания. Подтверждённые примеры реальной эксплуатации: [A](https://www.mta.info/document/163121#page=32), [B](https://www.flickr.com/photos/mtaphotos/albums/72177720327695497/), [D](https://www.flickr.com/photos/mtaphotos/55368738471/) и [шаттл Rockaway Park](https://www.flickr.com/photos/mtaphotos/55341265088/). Это не полный список и не утверждение, что все рейсы этих линий обслуживает R211A.
- **R211T.** Испытательный состав с четырьмя открытыми переходами внутри пятивагонной секции. [NYCT подтверждает R211T на G](https://www.mta.info/document/167241#page=9); [документ декабря 2026 года](https://www.mta.info/document/228881#page=28) указывает пятивагонные составы на G. [Начало эксплуатации на C](https://www.mta.info/document/163121#page=32) относится к февралю 2024 года и не выдаётся за текущее распределение.
- **R142.** Ранний отдельный прототип. [MTA показывает R142 на 5](https://future.mta.info/documents/MTA%202050%20-%20Modernizing%20Signals-Making%20Service%20More%20Reliable.pdf#page=15). Линии 2 и 4 указаны только для [семейства R142/R142A](https://www.governor.ny.gov/news/governor-hochul-announces-mta-seeking-companies-build-2390-subway-cars-largest-subway-car).

Изображения четырёх вагонов и дополнительный кадр перехода R211T находятся в `assets/ui/fleet`. R62A и R142 отрендерены из игровых GLB в Godot; изображения R211A и R211T взяты из Blender-рендеров моделей проекта.

```sh
godot --headless --path . --script res://tests/city_map_fleet_catalog.gd --fixed-fps 60
```
