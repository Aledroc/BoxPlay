# Black Lotus — сверка продолжения разработки, 26 декабря

Сравнение исходников на `3bf09e99` (последняя подтверждённая моя публикация до паузы) и `fc26a0f4` (main при возобновлении): 17 новых коммитов, прежние изменения не потеряны. Сверка по Git и исходникам; Godot не запускался по запросу владельца. Визуальный просмотр отдельных SVG не заменяет проверку анимаций/игры.

| Блок | Что появилось | Решение |
|---|---|---|
| «Голубая устрица» | Шатёр и читаемая вывеска, HiDPI интерьер, сервис, десять реакций, четыре режима и привязанная к ригу кинематография (`831a6f1`, `6878781`, `65faf44`, `333f6f4`) | Сохранить новые анимации, как подтвердил владелец, но доработать правила и композицию по [дизайну бара](LOBBY_LAST_PIER_DESIGN.md). Не считать реализацию автоматически полностью принятой. |
| Дельта-9 | Исходники `delta9_rules.gd`, `oyster_session.gd`, `delta9_table.gd`, `delta9_stage.gd`. Использован наш атлас 54 лиц + рубашка | В исходниках не было вызова «УНО!»; отклонённый/устаревший запрос мог оставить `locked=true`. Добавлены серверные объявление/штраф, понятные кнопки, безопасный ответ на отклонённый ход и защита от устаревшего снимка после анимации. Кэшированы неизменяемые регионы карточного атласа. Тестовые сценарии добавлены, выполнение в Godot пока не проводилось. |
| Остальной бар | Собственные диалоги, временные эффекты, игра на ритм, сцены и наблюдение | Сверить общий формат 21:9, реальное расположение рук/мебели, минимальный HUD, камера из-за спины локального игрока, карточный стол и читаемость карты, тайминг и выходы. Сохранять хорошие анимации, изменять только не соответствующие замыслу части. Голоса после окончательного канона, без хранения секретов в репозитории. |
| Генерация | Пространственный индекс исключений, кэш покрытия крон, масштабы объектов/хижин, Y-sort (`0c9faee`–`c0a4fa29`), новый порядок биомов `fc26a0f4` | Сохранить полезные оптимизации. Новый доминирующий биом 70% отличается от старого требования 40% джунглей; не откатывать без выяснения последнего решения владельца. Проверять отдельно. |
| Рельеф/джип | Независимая подвеска, сглаженная подача грунта и переключение курсоров `4781d50` | Не дублировать старый приватный рельеф. Визуальный контроль пользовательской сборки отдельно. |
| Звук и ветер | `296010a` заменил записи и добавил ветер; позднее обновлено окружение | Исходники сохранены. Физическую громкость и соответствие стилю без запуска не утверждаем. |
| Горение | В main уже имеется внешний большой блок `58c977e` | Владельцем продиктовано пока не делать горение; не менять этот блок без новой просьбы. |

Следующий приоритет: мини-игры по одному блоку. Сначала карточные правила и интерфейс, затем постановка армрестлинга и остальных сцен; после каждого блока — отдельный обычный push. Новый EXE/Release только по свежему явному запросу.


### Bar mini-games: next correction — foam duel
- Maintain the existing cinematic stage, bartender, mug movement, foam, sound and actor-reach code.
- Four inputs: Space plus three distinct random ordinary letter keys, revealed one by one every ten seconds.
- A newly revealed input has ten seconds to be held; releasing any already accepted input eliminates the player immediately. Earlier input must stay held. No mouse toggle or persistent click bypass.
- Authority evaluates the masks and deadlines, eliminated participants remain viewers. Existing 45-second match cap and result presentation retained.
- Source-only validation; Godot/runtime and live four-peer validation were not performed.


### Armwrestling: camera and seat alignment
- Near local player's back is shown in native octant 7, rival's front in octant 3; both chairs use the exact same facing as their occupant.
- The seat positions, active elbows, and moving grip share one isometric diagonal. Preserve original sleeve/hand fitting, strain, head rotation and sound; move both arms with that same coordinate system.
- The private camera pushes in from the establishing shot. The near actor is deliberately in the foreground; cards/other table games retain original camera and seat layout.
- Both solo and network authority use a ten-second minimum before an end stop may be reached. Spectator controls remain read-only.
- No changes to the accepted bar assets or project version. Source-only correction, in-game appearance and host/client runtime still need a later playtest.


### Bar session lifecycle
- The real visible hub now separates an incoming invitation from a confirmed waiting state. Waiting uses the authority's remaining time, hides Accept, and Cancel sends the existing leave operation.
- Cancelling as the inviter releases the shared table for everyone; an accepted guest may leave without ending the invitation for the others.
- The visible hub shows its own spectate button beside the table status, only while the host permits watching and the local player is within reach. E remains supported. All spectator requests are still host checked.
- The winner label tolerates a departed actor. Original scene animations and game logic remain intact; no RPC signatures changed.
- Source-only validation, no live ENet run.


### Shared music library — Blue Oyster and M151
- Native jukebox prop, dedicated Radio tab, choose record, next and stop. Host authorizes commands only from players inside the bar. Shared track filename + playback time; music is locally loaded, never transferred through LAN.
- Inside the tent, full-band music; outdoors near its entrance, low-pass filtering and distance falloff to silence. Vehicle driver J toggles radio, N advances (K already serves player 2); passengers hear it and nearby pedestrians hear a reduced, filtered sound.
- Public redistributable tracks in assets/sounds/radio_music/ are imported by Godot and included in all-resources exports automatically. Identical player-owned copies can instead be installed in Documents/Black Lotus/Music, never committed to public GitHub. Supported formats OGG, MP3 and WAV.
- Shared jeep snapshots carry selected file ID and clock. Network protocol 57. Incompatible older builds cannot join. Music setting applies independently of SFX.
- Source-only validation; Godot playback and live multiplayer not yet run.


### Transport control profile
- J = radio toggle, N = next record, H = headlights. All three are remappable in shared lobby/operation settings. K remains player 2's brush action.
- Prior saved or legacy aliases keep priority over a newly introduced default; a conflicting transport key initially remains unassigned instead of overwriting personal controls.
- HUD displays the actual configured radio keys; reset restores transport defaults. Updated shared controls fixture to 25 editable rows; runtime validation remains pending.


### NPC chapters and personal tavern profile
- Previously the win counter existed but was never called, and the entire oyster_bar dictionary was omitted from profile save/load. Confirmed local evacuation now advances the counter exactly once under existing host and client completion guards, not on preview summaries or defeat.
- Persist wins, individual read chapters, shared three-mug cap and visual effect in the same Documents profile; older saves receive safe defaults. A chapter cannot be marked read before it is unlocked. Successful extraction resets the mug allowance and old effect.
- Repeated NPC talk offers a random drink; explicitly opening the drinks menu still allows selection. Cup count and effect are committed together, with no fourth drink or duplicate visual claim.
- Source-only validation; Godot profile and live LAN tests still require a later run.


### Common toast for seated operatives
- Drinks tab offers a group order to 1–4 seated players. Existing reliable invitation/ready flow is reused; no guest drinks without accepting, and a player at the personal three-mug cap cannot accept.
- One host-selected random brew for the company. Existing close-up bartender and native mug/rig artwork reused; the host clock fills cups sequentially, then all accepted guests raise and drink together, with existing visual reactions and no new artificial music.
- Only a host-confirmed end triggers a single local atomic brew grant per session epoch. No private save values or media transmitted. Leaving before the grant cancels the group without spending cups; after the grant ordinary profile storage persists the effect.
- Existing cards, foam and armwrestling rules unchanged. Protocol 58 for group toast messages. Source-only timing, authority and animation checks; Godot and four-peer runtime verification pending.


### Owner-authorized music import
- Owner confirmed that all eight provided recordings have redistribution permission, personally checked with their lawyer on 2026-12-26. Record the owner's confirmation in the radio library SOURCES.md rather than inventing a license or claiming an independent review.
- Convert only the exact owner-supplied M4A bytes already present in the authorized project to Ogg Vorbis, preserving duration and validating a complete decode. Eight OGGs match the previously supplied local pack names. M4A originals remain untouched but are excluded from both Godot export presets.
- Both players scan the shared catalog; no audio data sent over the network. The next Godot export will bundle the OGG resources. No release EXE or live playback test in this block.

### Post-release bar feedback (owner, 22:29–22:35 local)
- Remove permanent oversized left menu; only show mini-game entries when the local operative sits. Use contextual seat, bartender, jukebox, exit and spectator actions; no menu while walking away from interactions.
- Replace generic bar dialogue portraits with actual player and bartender skin artwork. Preserve existing animated pouring.
- Redraw jukebox with native angular wood/metal facets and place by a reachable floor cell, not behind the counter. E opens jukebox interaction.
- Improve armwrestling close-up character detail and layering while preserving grip animation. Delta-9 draw action must be near stock, style all buttons and improve environment.
- Foam duel revised: exactly three letters/digits (A–Z, 0–9) per sip, new combination every sip, four sips per mug and five-second final hold; no Win/system/modifier keys. Camera sway and blur increase per entire mug, not each sip. Preserve bar style.
- Audio overhaul requested: open-licensed weapon game effects first, then all categories and local/network playback quality; do not replace confirmed good effects blindly.

- Пенная дуэль: хост генерирует ровно три уникальные физические клавиши из A–Z / 0–9 на каждый глоток; никаких системных клавиш/пробела. Четыре глотка по три секунды, последний дополнительно +5 секунд; ошибки фиксируются в ходе кружки, выбывание только после финального срока. Версии ввода защищают от задержавшихся сетевых действий. После полной кружки постепенно усиливаются качание изображения и размытие, не после отдельных глотков.
- Дельта-9: кнопка добора непосредственно под колодой, корректные игровые стили всех состояний кнопок, табличка игрока вне зоны добора, оригинальная мебель и декор шатра в мини-играх. Правила колоды и утверждённые изображения карт не меняются.
- Звук: три разные лицензированные CC0 игровые записи для пистолетных эффектов, включая основной игровой ID m1911. Источники и обработка зафиксированы в assets/sounds/edited/SOURCE_EDITS.json. Это первый звуковой блок, а не утверждение, что весь звук игры уже обновлён.
- Продолжение звука: 12 игровых эффектов для винтовок, дробовиков и автоматических категорий, включая базовые события. Пять отдельных CC0 источников; длительность хвоста, относительная громкость и художественное тембровое различие обработаны для игровых событий. Реальные технические характеристики оружия не менялись.
- Армрестлинг: вместо растяжения спрайтов рук по произвольным координатам вычисляются естественные длины двух сочленений, сгиб ближе к столу, наклон торса при закреплённой посадке, положение кистей и эффект напряжения по реальной руке. 36 поз для восьми скинов: расхождение кистей 1,84 игровых единицы (заданный интервал хвата), растяжения нет. Это геометрическая проверка, качество крупного плана на экране ещё нужно оценить.

- Звук «Голубой устрицы»: заменены синтезированные шумы мини-игр на 11 отдельных открытых Foley-эффектов (карта/сдача, стук дерева, скрип, звон стекла, налив жидкости, глоток, реакция смехом). Первичные звуки Kenney CC0 и отдельные CC0 записи Freesound, полученные из публичных архивов; ссылки и SHA в SOURCE_EDITS. Воспроизведение через общую громкость и отключение SFX, чередование дублей без повтора, отдельный глоток в момент движения кружки и однократное наливание.
- Звук снаряжения: 11 новых коротких игровых Foley-сигналов (начало/окончание перезарядки каждой категории, общий запасной вариант и щелчок пустого). Звуки ткани, кожи и металла из Kenney CC0; разные миксы и исходники зафиксированы, точки событий/сетевой протокол не менялись.
- Звук оставшихся игровых предметов/спецэффектов: 17 отдельных событий бросков, установки, игровых спецвыстрелов и взрывов из CC0 Kenney/Ogrebane. Все 24 каталожных игровых события теперь используют обновлённые художественные аудиомиксы. Изменены только звуковые ресурсы, не игровая механика.
- Диалоги бара: отдельный дизайн docs/BLUE_OYSTER_DIALOGUE_DESIGN.md, 4 связанные личные истории по 6 глав, обновление только после успешной операции с персональной эвакуацией, разные говорящие, эмоции, кинематографическая подача и явное предложение случайного напитка после прочтения.
- Реплики всех мини-игр: 14 масок + бармен, 90 авторских строк по характеру и событию, парный обмен в начале, реплики на значимых событиях (каждый четвёртый карточный ход, кружка, напряжение армрестлинга, победа), неблокирующие крупные печатающиеся субтитры и эмоции. Сюжетные секреты не передаются случайным игрокам.
- Физические собеседники: три новые нативные модульные персональные вариации (Рябь, Картотека, Шов), отдельный стул архивистки, в контекстном меню и [E] открывается разговор с ближайшим NPC; у музыкального автомата дополнительно доступна реплика Ряби. Крупный план использует того же NPC, что и в помещении, вместо общего портрета. 4 сетевых стула не заняты NPC.
- При расстановке NPC повторно проверены все места прибытия и путь к 4 стульям, автомат перенесён ближе к стене, E сохраняет приоритет ближайшего стула. Если собеседник находится рядом с точкой другого взаимодействия, в компактной панели остаётся отдельная кнопка разговора. Полный одиночный тест лобби и мини-игр — 56/56, без ошибок; 4-peer не заявляется.
- Исправление стойки «Голубой устрицы»: второй табурет перекрывался передней панелью из-за сортировки всей длинной стойки по её среднему Y. Якорь порядка отрисовки перенесён на левый передний край; все четыре табурета теперь выше стойки по слою, а бармен остаётся позади. Положение рисунка, коллизии и посадочные точки не изменены.
