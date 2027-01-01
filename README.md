# Ringmourn

**The World That Dies Twice.** A third-person fantasy RPG in Godot 4.8, inspired by the classic MMORPGs: a camera behind the hero, target combat and a world with a story to uncover. It is a **playable prototype for one player**. Online play is planned and not open yet.

[Página de apresentação em português](index.html) · [Em português, em resumo](#em-português)

![The five classes in front of the broken ring: Warrior, Mage, Paladin, Archer and Necromancer](media/classes.jpg)

| | |
|---|---|
| ![Nove Lares, the village of nine homes](media/village.jpg) | ![The ring in the clearing](media/ring.jpg) |
| ![The Old Watch, a broken tower](media/old_watch.jpg) | ![The Warrior fights a Rootbound on a road of the Vale](media/fight.jpg) |
| ![A Mourner attacks by the tombs under the watchtower](media/dungeon.jpg) | ![Making a new hero](media/new_hero.jpg) |

## The world

Aethra looks whole, but it has cracks. Broken stone rings keep echoes of something that happened before, and the people of the Vale have learned to live around what is missing: a village called Nine Homes has eight houses, and nobody can say why.

Each region gives away one part of the truth, each boss stands for something that happened to the world, and what you decide along the way leads to one of three endings.

## What is in it today

- **The Vale**, an open region with no loading screens, in autumn light: a village, farms along the roads, a river, woods, hills and three houses you can walk into.
- **12 quests**, with choices the world remembers.
- **14 kinds of enemies**, two of them bosses, and a dungeon under an old watchtower. Packs walk rounds while nobody is near.
- **Five classes**, man and woman, each with its own clothes, weapons, skills and gestures: Warrior, Paladin, Mage, Archer and Necromancer. The Warrior is the one tried the most; the balance of the others is still being tuned.
- **92 items** to find or buy, in four rarities, and four armour sets for the Warrior.
- **A menu with an opening**, a stage for the heroes, and music, which is a placeholder for now.
- Shops, potions, a map that fills in as you walk, a companion fox and saved campaigns.
- **Levels and talents**: experience, five attributes, critical blows and three talent branches for each class.

| | |
|---|---|
| ![The Paladin raises her shield against a Mourner](media/mourner.jpg) | ![The Mage freezes a Gnawer](media/fight_mage.jpg) |
| ![The Archer shoots at a Hedge Boar](media/fight_archer.jpg) | ![The Necromancer with her scythe, against a Rootbound](media/fight_necromancer.jpg) |
| ![The menu, with the broken ring behind the hero](media/menu.jpg) | ![The talents of the Warrior in the character screen](media/talents.jpg) |

The work now is on the Vale, the first part of the game. **After it: the Forest of Nymor**, a wood that copied itself. A first sample can be played, with a stag that always comes in threes and a bear that wears the forest.

| | |
|---|---|
| ![Three stags, only one of them real](media/nymor.jpg) | ![The Bark Bear stands up before it strikes](media/bark_bear.jpg) |

**Not there yet:** a legendary armour of its own for each class, the final music, the other seven regions, and online play.

![The four armour sets of the Warrior: common, rare, epic and legendary](media/armours.jpg)

## How it is made

I direct this project and AI builds it with me. I decide where the game goes, set the rules for its art and story, play it, and approve or reject what comes out. Claude, by Anthropic, writes the code, the tests and the Blender scripts.

| | |
|---|---|
| Engine | Godot 4.8, typed GDScript, Jolt physics |
| Models and textures | Blender 5.3, driven by Python scripts |
| Bodies, clothes under the armour and animations | [Quaternius](https://quaternius.com) packs (CC0), reworked |
| Sound effects and placeholder music | ElevenLabs |
| Tests | gdUnit4: 735 automated tests and 25 automatic playthroughs |
| AI | Claude and Claude Code, by Anthropic |

## What you can read here

This repository is a window, not the whole game. The files in [`code/`](code/) are copies of real parts, and they do not run by themselves.

| Where | What it does |
|---|---|
| [`combat/`](code/combat/) | the rules of a blow, and the clock every action follows |
| [`enemies/`](code/enemies/) | how a monster thinks, whom it is angry with, its rounds, and a wolf whose shadow bites late |
| [`characters/movement_rules.gd`](code/characters/movement_rules.gd) | movement, the same code on the host and on the client that predicts it |
| [`world/`](code/world/) | the camera, the hills, the packs, what stops people, and a steady frame rate |
| [`narrative/`](code/narrative/) | quests, the checks on the story, and group decisions with a vote |
| [`shaders/`](code/shaders/) | ground, leaves, river, fire, danger marks and shafts of light |
| [`tests/`](code/tests/) | unit tests, the probe for solid things and the network test |
| [`tools/bring_to_shape.py`](code/tools/bring_to_shape.py) | a Blender script that gives every armour set the approved bodies |

The full source, the models, the sounds and the story stay in a private repository.

## Em português

RPG de fantasia em terceira pessoa, feito em Godot 4.8 e inspirado nos MMORPG clássicos. É um protótipo jogável a solo: uma região inteira, 12 missões, uma masmorra, dois bosses e cinco classes, em homem e mulher. Este repositório é uma montra com imagens e partes do código; o jogo completo está num repositório privado. A [página de apresentação](index.html) conta o resto.

## Credits

Created and directed by Marcelo Costa. Code, words and tools made with Claude, by Anthropic. Sound effects and placeholder music by ElevenLabs. Base characters, clothes and animations by Quaternius (CC0). Made with [Godot Engine](https://godotengine.org) (MIT).

## Rights

© 2026 Marcelo Costa. All rights reserved. You may read this code and link to it. Please ask before you copy, change or publish any of it, or of the pictures. See [LICENSE](LICENSE).
