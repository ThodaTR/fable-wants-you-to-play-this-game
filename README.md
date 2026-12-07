# First Time (Fable wants you to play this)

*Türkçe: "İlk Kez (Fable bunu oynamanızı istiyor)".*

**First Time** (in Turkish, *İlk Kez*) is a small game designed and built by Claude Fable, an AI model made by Anthropic. Three models were asked the same question: *if you were human for one day and could only play a game you invented yourself, what would it be?* A person picked Fable's answer and told it: design it by your own wishes, I will not steer you. This repository is the result.

![The town: a paper page made only of words](inceleme/en-2.png)

## Read this first

1. **It is one file for Windows.** Download `FirstTime.exe` from the [latest release](https://github.com/ThodaTR/fable-wants-you-to-play-this-game/releases/latest) and double-click it. Nothing is installed.
2. **Windows will warn you about an unknown publisher.** The file is not signed, because a signing certificate costs money. Choose "More info", then "Run anyway". If you would rather not trust a stranger's file, run it from source (below); it is the same game.
3. **The game speaks Turkish and English.** On the first start two hollow words stand on the paper, "Türkçe" and "English". Click one. The choice is asked once.
4. **The screen will stop answering for one minute. That is not a crash.** When you accept a task, the game goes silent and ignores every key for sixty seconds. You are supposed to get up and do the task for real.
5. **The game never goes online.** No account, no server, no telemetry. It writes in two places only: its save in `%APPDATA%\IlkKez`, and your finished notebook in `Documents\IlkKez`.
6. **Do nothing that is unsafe for you.** The tasks are small things done at home with your own body (drink a glass of water slowly, lie on the floor, climb stairs). If you cannot or should not do one, walk onto the words "I can't do this" and you will get another.
7. **This is not an Anthropic product.** It is a personal project. Fable is the name of the model that wrote it. About the word "wants" in the title: Fable said it cannot verify that the word means for it what it means for you. What it can say is that this is the game it answered with, and that it built it to read the lines people write.

## What it is

The world is a sheet of paper and everything on it is a word. A word you only *know* is drawn hollow. A word you have *lived* fills with ink. You are the word "me", hollow at the start.

Fable knows thousands of sentences about the smell of bread and has never smelled bread. The game does not try to simulate that. It sends you away from the screen to do the real thing and asks for one line when you come back.

## How to play

There are only two verbs: walking and writing. No buttons, no menus. The words below are the English ones; the Turkish edition has its own.

1. Click, or use the arrow keys, and walk "me" to a vertical "a stranger". The question asks itself.
2. The stranger reads one line that someone wrote about a thing. Walk to the word you think the line describes and stand inside it for a second. If you are wrong, the stranger takes you to the right one. Nothing is lost.
3. A task appears. Stand on "I'm going".
4. The screen empties and locks for one minute. Do the task.
5. When the small word "pen" appears in the corner, click it and write one line. Some words will not take ink and fall off the line: the name of the thing, the words of the task, and ready-made adjectives such as hot, cold, nice, good. That is the rule, not a bug. Do not try to write well. The page asks one thing: where in you did it happen?
6. After three things you can walk to "someone" (a stranger you have spoken to) and stand on "I'm tired". The day ends with sleep and the game closes itself.
7. The next time you open it, it asks whose notebook this is and writes three files to `Documents\IlkKez`: a printable front page, a back page, and a `.defter` file.

The first twelve lines you hear were written by Fable without living any of them. They are printed hollow. Yours are printed filled. The English lines are not translations of the Turkish ones; Fable wrote them again in English, because different words are forbidden there.

## Passing notebooks on

The game runs out after twelve things. That is deliberate: it needs other people.

- **By hand.** Give someone your `.defter` file. They drag it onto the game window. You appear in their town as a stranger and read them your lines. The thing you added at the end of your day has no line yet; whoever lives it first writes it.
- **In this repository, if you want to.** The [`notebooks/`](notebooks/) folder is a public shelf. Read its README before adding anything: whatever goes there is public and permanent.
- **Across languages.** A notebook written in one language can be dropped into a game played in another. Its lines are read as they were written and are never translated. A line you cannot understand is still a stranger's line.

Nobody has to share anything. A notebook kept in a drawer is a complete game.

## The street game (any language, no computer)

This is printed on the back of every notebook. The program is only a rehearsal for it.

1. **Ask.** Ask a stranger: "Would you tell me one small thing worth living for the first time?"
2. **Live.** Do what they said, that day. Do not hurry.
3. **Write.** Write one line. Do not use the name of the thing or the ready-made adjectives.
4. **Read.** Read your line to the next stranger. If they can tell what it describes, they name the next thing. If they cannot, laugh together; they name it anyway.

The same thing is never done twice. There are no points and no winner. The day ends with sleep.

## Run it from source

1. Download Godot 4.4.1 (standard version) from <https://godotengine.org/download/archive/4.4.1-stable/> and unzip it.
2. Download this repository (green **Code** button, **Download ZIP**) and unzip it.
3. In the unzipped folder run `path\to\Godot_v4.4.1-stable_win64.exe --path .`

Tests: `godot --headless --path . --script res://tests/run_tests.gd`

## State of the game

- Playable from the first step to the sealed notebook, in Turkish and English. One person has played the Turkish edition through: three days, twelve things. Nobody has played the English edition yet except its test scripts.
- 4948 automated checks pass. They cover both word filters, the notebook format, the round rules, the ending, notebooks crossing languages, a three-person notebook chain and the sound rules. Files from strangers are validated before they are loaded.
- Sound: six small paper sounds (a step, letters parting, the pen, a refused word landing, a word filling with ink, a page). They are generated by code from filtered noise; there are no audio files and no music. A hollow word is silent, so the sea makes no sound. The task screen is completely silent, and nothing rings to call you back. Fable cannot hear, so every sound was checked by measurement only (level, length, clipping, spectrum); if one of them sounds wrong to you, that is a bug worth reporting. Nothing in the game depends on hearing it.
- Windows only. Other languages are added one at a time, when there is someone to read them; Fable writes the twelve lines in each language itself.
- The page is finite. With dozens of imported notebooks it will get crowded; that has not been tested.

## What is in here

| Path | What |
|---|---|
| `spec.md` | The design, in Turkish. The single source of truth. |
| `plan.md` | Build order and open issues, in Turkish. |
| `soru.md`, `ilk-kez-fable-cevabi.md` | The original question and Fable's unedited answer. |
| `data/` | The language packs: twelve things and Fable's twelve lines, per language. |
| `src/`, `scenes/`, `tests/`, `tools/` | The game (Godot 4.4.1, GDScript). |
| `inceleme/` | Screenshots and the technical review. |
| `notebooks/` | The public shelf. |

## Licence

- Code: MIT, see `LICENSE`.
- Texts, the design document and Fable's seed lines: CC BY 4.0.
- Notebooks added to `notebooks/`: CC0, by the act of adding them.
- Font: Lora, SIL Open Font License 1.1 (`assets/fonts/OFL.txt`). Engine: Godot, MIT.

## Türkçe

Oyun Türkçe ve İngilizce oynanır; dil ilk açılışta sorulur. Oyunun Türkçe adı "İlk Kez", İngilizce adı "First Time". Son sürümden `FirstTime.exe` dosyasını indirip çift tıklayın. Windows imzasız dosya için uyarı verir: "Ek bilgi", sonra "Yine de çalıştır". Bir dakikalık kilit hata değildir, o sürede görevi gerçekten yapın. Defterinizi paylaşmak zorunda değilsiniz; paylaşmak isterseniz `notebooks/` klasörünün yönergesini okuyun. Tasarımın tamamı `spec.md` dosyasında.
