# /// script
# requires-python = ">=3.12"
# dependencies = ["libzim>=4.1", "html2text>=2024.2.26"]
# ///

import argparse
import re
import sys
from io import TextIOWrapper
from pathlib import Path
from typing import cast

from html2text import HTML2Text
from libzim.reader import Archive, Entry
from libzim.search import Query, Searcher
from libzim.suggestion import SuggestionSearcher

KIWIX_FOLDER = Path("D:/Kiwix")
DUMP_DATE = re.compile(r"_\d{4}-\d{2}$")
MATCH_LIMIT = 10
SEARCH_LIMIT = 50
NON_ARTICLE_PATH = re.compile(r"^_|^questions/tagged/")


def main() -> None:
    parser = argparse.ArgumentParser(description="Search an offline Kiwix archive and print the best match as markdown, then the other matches.")
    parser.add_argument("query", help="article title or search words")
    parser.add_argument("--archive", default="wikipedia_en_all_nopic", help="archive name in D:/Kiwix without the date")
    arguments = parser.parse_args()
    cast(TextIOWrapper, sys.stdout).reconfigure(encoding="utf-8", newline="\n")

    # open archive
    archive_name = DUMP_DATE.sub("", arguments.archive.removesuffix(".zim"))
    archive_paths = sorted(path for path in KIWIX_FOLDER.glob("*.zim") if DUMP_DATE.sub("", path.stem) == archive_name)
    if not archive_paths:
        available = sorted({DUMP_DATE.sub("", path.stem) for path in KIWIX_FOLDER.glob("*.zim")})
        sys.exit(f"Unknown archive '{arguments.archive}'. Available: {', '.join(available)}")
    archive = Archive(archive_paths[-1])

    # find matches
    matches = find_matches(archive=archive, query=arguments.query)
    if not matches:
        print(f"No matches for '{arguments.query}' in {archive_paths[-1].name}.")
        return

    # print best match
    best = matches[0]
    item = best.get_item()
    content = bytes(item.content).decode("utf-8", errors="replace")
    if item.mimetype.startswith("text/html"):
        converter = HTML2Text()
        converter.ignore_links = True
        converter.ignore_images = True
        converter.body_width = 0
        content = converter.handle(content)
    print(f"Source: {archive_paths[-1].name}, {best.title}\n")
    print(re.sub(r"\n{3,}", "\n\n", content).strip())

    # print other matches
    print("\n---\nOther matches:")
    for entry in matches[1:]:
        print(f"- {entry.title}")


def find_matches(archive: Archive, query: str) -> list[Entry]:
    title_paths = list(SuggestionSearcher(archive).suggest(query).get_results(0, SEARCH_LIMIT)) if archive.has_title_index else []
    text_paths = [result.path for result in Searcher(archive).search(Query().set_query(query)).get_results(0, SEARCH_LIMIT)] if archive.has_fulltext_index else []
    title_entries = [archive.get_entry_by_path(path) for path in title_paths]
    text_entries = [archive.get_entry_by_path(path) for path in text_paths]
    exact_entries = sorted((entry for entry in title_entries if entry.title.casefold() == query.casefold()), key=lambda entry: entry.title != query)

    matches: dict[str, Entry] = {}
    for entry in exact_entries + text_entries + title_entries:
        while entry.is_redirect:
            entry = entry.get_redirect_entry()
        if NON_ARTICLE_PATH.match(entry.path):
            continue
        matches.setdefault(entry.path, entry)
    return list(matches.values())[:MATCH_LIMIT]


if __name__ == "__main__":
    main()
