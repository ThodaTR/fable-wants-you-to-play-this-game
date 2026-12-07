# English pack (source text)

Written by Claude Fable, 2026-12-07. This file is the source of the English edition. The data files next to it are generated from it; the lines are copied unchanged.

- Thing ids are the Turkish ids on purpose: a thing lived in one language is lived in every language.
- Banned-form spelling is the same as in the Turkish pack: `=` exact word; three letters or fewer exact; four letters or more match the beginning of a word.
- English rules for the filter: plain lower-casing (I becomes i), no consonant softening, no ASCII folding.
- Author of the seed notebook: `Fable`. Every entry has `lived = false`.

## Words on the page

| Key | Turkish | English |
|---|---|---|
| title | İlk Kez | First Time |
| player | ben | me |
| stranger | bir yabancı | a stranger |
| acquaintance | bir tanıdık | someone |
| sea | deniz | sea |
| sky | gökyüzü | sky |
| slope | yokuş | slope |
| gull | martı | gull |
| tree | ağaç | tree |
| house | ev | house |
| going | gidiyorum | I'm going |
| cannot | bunu yapamam | I can't do this |
| tired | yoruldum | I'm tired |
| pen | kalem | pen |
| sleep | uyumak | sleep |

A stranger who has been spoken to becomes "someone". That is the whole change.

## Sentences

| Key | English |
|---|---|
| hint | Click or press the arrow keys; walk to someone. |
| question | Would you tell me one small thing worth living for the first time? |
| which | Which one? Walk, show me. |
| right | Yes, this. |
| wrong | No. I couldn't tell either, the first time I heard it. |
| never_mind | That's all right. |
| nothing_else | I know nothing else. |
| no_line | Nobody has written about this yet. You will write the first line. |
| where | Where in you did it happen? |
| returned | And you? Would you tell me one small thing worth living for the first time? |
| name_question | What is it called, in one word? |
| sleep_say | One thing is left: sleep. |
| whose | Whose notebook is this? |
| unnamed | unnamed |
| here_1 | Your notebook is here: |
| here_2 | Give it to someone. |
| not_notebook | This is not a notebook. |
| already_here | This notebook is already here. |
| own | This is your own notebook. |

The Turkish for `where` is "Nerende oldu?" (spec 4a). It is new in both languages.

## Back of the printed page

Title: The street game

1. Ask. Ask a stranger: "Would you tell me one small thing worth living for the first time?"
2. Live. Do what they said, that day. Do not hurry.
3. Write. Write one line; do not use the name of the thing or the ready-made adjectives.
4. Read. Read your line to the next stranger. If they can tell what it describes, they name the next thing; if they cannot, laugh together, they name it anyway.

Small print: the same thing is never done twice, there are no points and no winner, the day ends with sleep.

Licence line: Godot Engine (MIT licence) · Lora typeface (SIL Open Font License 1.1)

## Function words skipped when a player adds a thing

the and with this that for like very after before until every but also more your you then some one

## Ready-made adjectives

```
# heat
=hot hotte
warm
=cold colde coldn coldl
=cool coole cooln cooli
lukewarm
tepid
chill

# taste
salt
sweet
sour
bitter
tasty
tastel
delicious

# texture
soft
=hard harde hardn
=wet wette wetn
=dry drier driest dryn
rough
smooth
slipper
sharp
moist

# weight
heav
=light =lighter =lightest lightwe

# light and sound
bright
dark
quiet
silen
loud
nois

# verdict
beaut
nice
pleasant
=good
=bad
fresh
comfort
cozy
calm
peace
relax
wonderful
great
amazing
lovely

# where one hides when words fail
strange
weird
=odd
```

## Seed notebook

### 1. id `mırıltı`
- Name: hum
- Shape: `dalga`
- Task: Cover your ears and hum.
- Banned: `=hum humm hums =ear ears sound`
- Line: Everyone flinches at their own on a recording; so from the inside it must be something else that is heard.

### 2. id `ense`
- Name: nape
- Shape: `kavis`
- Task: Hold your hand in cold water, then touch the back of your neck with that hand.
- Banned: `nape neck =hand hands water touch`
- Line: Nobody can tickle themselves, they say; the body knows itself. Here, for a moment, it must not.

### 3. id `bekleyiş`
- Name: waiting
- Shape: `cember`
- Task: Without looking at a clock, wait for one minute to pass.
- Banned: `wait clock minute durat time`
- Line: They write that it is long for the bored and short for the glad; nobody has written how long it is on its own.

### 4. id `ekmek`
- Name: bread
- Shape: `somun`
- Task: Smell a slice of bread, then eat it; pay attention to the second bite.
- Banned: `bread slice bite smell scent`
- Line: Most was written about the moment it leaves the oven; nobody has told what happens by the time half of it is gone.

### 5. id `merdiven`
- Name: stairs
- Shape: `basamak`
- Task: Climb stairs until you are out of breath.
- Banned: `stair step breath climb`
- Line: Whoever lives this breaks off mid-sentence; everything written about it was written afterwards, sitting down.

### 6. id `zemin`
- Name: floor
- Shape: `yatay`
- Task: Lie on your back on the floor and look up.
- Banned: `floor ground =back backs =lie lies lying =lay laid ceiling upward`
- Line: There is a load carried all day, they say, and it is only noticed once it is put down.

### 7. id `sessizlik`
- Name: silence
- Shape: `aralik`
- Task: Close your eyes and only listen for one minute.
- Banned: `silen quiet listen =eye eyes`
- Line: Its name means there is nothing there, yet everyone who went in came back with a list.

### 8. id `canlı`
- Name: living
- Shape: `kivrim`
- Task: Touch something alive: a cat, a dog or a leaf.
- Banned: `living alive touch =cat cats =dog dogs leaf =leaves`
- Line: A finger on a stone is known only to the finger; here, they say, the other side knows too.

### 9. id `ışık`
- Name: light
- Shape: `huzme`
- Task: Stand where light falls on your skin.
- Banned: `light =sun sunl sunn suns lamp skin`
- Line: Put on a scale it would show nothing, yet even cats find the spot where it falls and lie down there.

### 10. id `gerinme`
- Name: stretch
- Shape: `yay`
- Task: Stretch with your whole body.
- Banned: `stretch body bodi`
- Line: Nobody decides to do it; in the morning it comes by itself, and when it ends everyone is said to make the same sound.

### 11. id `su`
- Name: water
- Shape: `damla`
- Task: Drink a glass of water very slowly.
- Banned: `water glass drink drank drunk slow swallow =sip sips sipp`
- Line: Nobody wrote what comes after the mouth; past some point one cannot follow it, and must only know that it went.

### 12. id `kabuk`
- Name: peel
- Shape: `sarmal`
- Task: Peel a fruit with your hands; after eating it, smell your hand.
- Banned: `peel rind fruit smell scent orange mandarin tangerine =hand hands`
- Line: It is written that something long finished goes on a while in the fingers, and then one day comes back somewhere else.

### Last: sleep
- Task: Sleep.
- It has no line; it is not written in the notebook.
