#!/usr/bin/env python3
"""Checks the documentation: the book in docs/ and the READMEs that point into it.

    python3 tool/check_docs.py

- Every Markdown page under docs/ is in docs/SUMMARY.md, and every entry of
  SUMMARY.md exists, so the site (mdBook) shows all of them.
- A relative link in docs/ stays inside docs/: mdBook cannot publish a link to
  a file outside the book. Link those with a GitHub URL instead.
- Relative links in the READMEs, links to the site
  (https://yang-lile.github.io/flutter_lua_bridge/<page>.html) and links to
  this repository on GitHub (.../blob/main/<path>, .../tree/main/<path>) point
  at files that exist, and at headings that exist.

Links inside code blocks are ignored. Exits with 1 and lists the problems.
"""
import os
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
DOCS = os.path.join(ROOT, 'docs')
SITE = 'https://yang-lile.github.io/flutter_lua_bridge/'
REPO = re.compile(r'https://github\.com/yang-lile/flutter_lua_bridge/(?:blob|tree)/main/([^)#\s]*)(?:#([^)\s]*))?')
LINK = re.compile(r'\]\(([^)\s]+)\)')

problems = []


def text_without_code(path):
    text = open(path, encoding='utf-8').read()
    return re.sub(r'```.*?```', '', text, flags=re.S)


def slug(heading):
    heading = re.sub(r'`([^`]*)`', r'\1', heading.strip()).lower()
    heading = re.sub(r'\[([^\]]*)\]\([^)]*\)', r'\1', heading)
    return re.sub(r'[^\w\- ]', '', heading).replace(' ', '-')


_anchors = {}


def anchors(path):
    if path not in _anchors:
        found = set()
        for line in text_without_code(path).splitlines():
            match = re.match(r'#{1,6}\s+(.*)', line)
            if match:
                found.add(slug(match.group(1)))
        _anchors[path] = found
    return _anchors[path]


def check_target(source, link, path, anchor):
    shown = os.path.relpath(source, ROOT)
    if not os.path.exists(path):
        problems.append(f'{shown}: {link}: no such file')
    elif anchor and path.endswith('.md') and anchor not in anchors(path):
        problems.append(f'{shown}: {link}: no heading #{anchor}')


def check_file(source, in_book):
    base = os.path.dirname(source)
    for link in LINK.findall(text_without_code(source)):
        if link.startswith(SITE):
            page, _, anchor = link[len(SITE):].partition('#')
            page = page or 'introduction.html'
            path = os.path.join(DOCS, re.sub(r'\.html$', '.md', page))
            check_target(source, link, path, anchor)
        elif REPO.match(link):
            path, anchor = REPO.match(link).groups()
            check_target(source, link, os.path.join(ROOT, path), anchor)
        elif re.match(r'[a-z]+:', link):
            continue
        else:
            path, _, anchor = link.partition('#')
            target = os.path.normpath(os.path.join(base, path)) if path else source
            if in_book and not target.startswith(DOCS + os.sep):
                problems.append(
                    f'{os.path.relpath(source, ROOT)}: {link}: leaves docs/; '
                    'use a GitHub URL')
                continue
            check_target(source, link, target, anchor)


def book_pages():
    pages = set()
    for directory, subdirectories, files in os.walk(DOCS):
        subdirectories[:] = [d for d in subdirectories if d != 'book']
        for name in files:
            if name.endswith('.md') and name != 'SUMMARY.md':
                pages.add(os.path.relpath(os.path.join(directory, name), DOCS))
    return pages


def main():
    summary = os.path.join(DOCS, 'SUMMARY.md')
    listed = {link.partition('#')[0] for link in LINK.findall(open(summary).read())}
    for page in sorted(book_pages() - listed):
        problems.append(f'docs/{page}: not in docs/SUMMARY.md')
    for page in sorted(listed - book_pages()):
        problems.append(f'docs/SUMMARY.md: {page}: no such page')

    for page in sorted(book_pages() | {'SUMMARY.md'}):
        check_file(os.path.join(DOCS, page), in_book=True)

    readmes = ['README.md', 'AGENTS.md', 'CHANGELOG.md',
               'examples/flutter_lua_bridge_example/README.md',
               'skills/flutter-lua-bridge/SKILL.md']
    packages = os.path.join(ROOT, 'packages')
    for name in sorted(os.listdir(packages)):
        for file in ('README.md', 'CHANGELOG.md'):
            if os.path.exists(os.path.join(packages, name, file)):
                readmes.append(f'packages/{name}/{file}')
    for readme in readmes:
        check_file(os.path.join(ROOT, readme), in_book=False)

    if problems:
        print('\n'.join(problems))
        print(f'{len(problems)} documentation problem(s).')
        return 1
    print('Documentation links are fine.')
    return 0


if __name__ == '__main__':
    sys.exit(main())
