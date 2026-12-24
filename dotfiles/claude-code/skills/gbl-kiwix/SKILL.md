---
name: gbl-kiwix
description: Look up facts offline in local Kiwix archives of Wikipedia (English, Simple English, Portuguese, Japanese, Chinese, Korean, Russian, German, French, Spanish, Italian, Dutch), Wiktionary (English, Portuguese), Wikiquote (English, Portuguese), All The Tropes (fan-written trope wiki), Before I Play (community tips for someone about to play a video game for the first time) and Gaming Stack Exchange (community questions and answers about video games). Use when you need a reliable source for a fact and have no internet access, or when asked to check something on the offline Wikipedia or Kiwix.
---

# gbl-kiwix

The Kiwix archives in `D:/Kiwix` are offline copies of Wikipedia and other sites. `kiwix.py`, in this skill folder, searches one archive and prints the best match as markdown, then a list of other matches.

## Run

```
uv run <skill folder>/kiwix.py "<query>" [--archive <archive>]
```

Without `--archive`, it searches English Wikipedia. Pass `--archive` for the other archives, named by the file name without the date and `.zim`:

- `wikipedia_en_all_nopic`: English Wikipedia, the default.
- `wikipedia_en-simple_all_nopic`: Simple English Wikipedia, shorter articles.
- `wikipedia_pt_all_nopic`: Portuguese Wikipedia.
- `wikipedia_ja_all_nopic`: Japanese Wikipedia.
- `wikipedia_zh_all_nopic`: Chinese Wikipedia.
- `wikipedia_ko_all_nopic`: Korean Wikipedia.
- `wikipedia_ru_all_nopic`: Russian Wikipedia.
- `wikipedia_de_all_nopic`: German Wikipedia.
- `wikipedia_fr_all_nopic`: French Wikipedia.
- `wikipedia_es_all_nopic`: Spanish Wikipedia.
- `wikipedia_it_all_nopic`: Italian Wikipedia.
- `wikipedia_nl_all_nopic`: Dutch Wikipedia.
- `wiktionary_en_all_nopic`: English Wiktionary.
- `wiktionary_pt_all_nopic`: Portuguese Wiktionary.
- `wikiquote_en_all_nopic`: English Wikiquote, notable quotes.
- `wikiquote_pt_all_nopic`: Portuguese Wikiquote, notable quotes.
- `allthetropes_en_all_maxi`: All The Tropes, tropes in fiction.
- `beforeiplay_en_all_full`: Before I Play, tips for someone about to play a video game for the first time.
- `gaming.stackexchange.com_en_all`: Gaming Stack Exchange, questions and answers about video games.

An unknown archive name prints the list of available archives.

## Query

- An exact article title wins: `"Treaty of Tordesillas"` prints that article. Case does not matter.
- Otherwise the query runs as a full-text search on keywords. Pass keywords, not a question: `"brasilia capital relocation"`, not `"why did brazil move its capital to brasilia"`.
- Search in the language of the archive: `tordesilhas` in Portuguese Wikipedia.

## Output

The best match comes first, as markdown, after a `Source:` line with the archive file and article title. The `Other matches:` list at the end holds the titles of the other matches. When the best match is the wrong article, run the script again with the title of the right one from that list.

Cite the article title and archive when you use a fact from it. The archives are snapshots, so the date in the archive file name is the date of the information.
