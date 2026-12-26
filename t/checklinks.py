# -*- coding: UTF-8 -*-
"""Check our own links in the built pages.

This is t/checklinks.t written independently in Python.  It reads the
configuration from the files in MY/ directly (-Db@ and -Owww@), and the
list of pages with siteconf(1), so run it from the build directory, like
the other tests.
"""
import base64
import hashlib
import re
import subprocess
import sys
import unittest
from html.parser import HTMLParser
from pathlib import Path
from urllib.parse import quote, unquote, urljoin, urlsplit

from tap.runner import TAPTestRunner


def load(name):
    # siteconf writes these in the locale encoding with one line feed
    text = Path('MY', name).read_text(encoding='locale')
    return text.removesuffix('\n')


def needed():
    """read_manifest(undef, 'MY/MANIFEST')->needed, by siteconf(1)."""
    # (Globbing would find stale pages of older builds too.)
    out = subprocess.run(['siteconf', '-B', '/dev/null',
                          '-lF', 'MY/MANIFEST', '-t:NEED', '-0'],
                         stdout=subprocess.PIPE, check=True).stdout
    return [name.decode('UTF-8') for name in out.split(b'\0') if name]


PUBLIC = Path(load('var/b'))
SITE = load('opt/www/site_url')
BASE = load('opt/www/base_url')
PAGES = [name for name in needed() if name.endswith('.html')]

# Same condition as rewrite() in render
REWRITES = re.match(r'https?://', SITE, re.I) is not None

# Which attribute has the link
LINK = {
    **dict.fromkeys(['a', 'area', 'link'], 'href'),
    **dict.fromkeys(['audio', 'embed', 'iframe', 'img', 'script',
                     'source', 'track', 'video'], 'src'),
    'object': 'data',
}


class LinkParser(HTMLParser):
    """Collect (line, href, is_canonical) of every link."""

    def __init__(self):
        super().__init__()
        self.links = []

    def handle_starttag(self, tag, attrs):
        # The first one wins if an attribute is repeated
        attrs = dict(reversed(attrs))
        name = LINK.get(tag)
        if name in attrs:
            rel = (attrs.get('rel') or '').lower().split()
            self.links.append((self.getpos()[0], attrs[name] or '',
                               tag == 'link' and 'canonical' in rel))


def links_of(page):
    parser = LinkParser()
    parser.feed((PUBLIC / page).read_text(encoding='UTF-8'))
    parser.close()
    return parser.links


def split_link(href):
    path, _, query = href.partition('#')[0].partition('?')
    return path, query


def has_scheme(path):
    return re.match(r'[A-Za-z][A-Za-z0-9+.-]*:', path) is not None


def resolve(path, page):
    """The path that a link leads to, from the root of the origin."""
    return urlsplit(urljoin('http://localhost' + BASE + quote(page),
                            path)).path


def version(file):
    """The ?v= of a file; see version() in render."""
    digest = hashlib.sha1(file.read_bytes()).digest()
    return base64.urlsafe_b64encode(digest).decode('ascii').rstrip('=')


def irregular(path, page=None):
    """What is irregular about a path, which is relative to page
    if given, or else below base_url."""
    if path == '' or (page is not None and path == '.'):
        return
    segments = path.split('/')
    if page is not None:
        ups = 0
        while segments and segments[0] == '..':
            del segments[0]
            ups += 1
        if ups > (BASE + page).count('/') - 1:
            yield '".." from the root directory'
        if not segments:
            return
        # ./a:b is not redundant: a:b would have a scheme
        if (not ups and len(segments) > 1
                and segments[0] == '.' and ':' in segments[1]):
            del segments[0]
    # One trailing slash is fine after a name
    if (len(segments) > 1 and segments[-1] == ''
            and segments[-2] not in ('', '.', '..')):
        segments.pop()
    for segment, what in ('', 'slash'), ('.', '"."'), ('..', '".."'):
        if segment in segments:
            yield 'redundant ' + what


def examine_link(href, canonical, page):
    """Return a list of problems."""
    path, query = split_link(href)
    if canonical and not path.startswith(SITE + BASE):
        return ['canonical link not under ' + SITE + BASE]

    # Is it ours?
    if has_scheme(path):
        if not path.startswith(SITE + BASE):
            return []
        path = path.removeprefix(SITE)
        problems = list(irregular(path.removeprefix(BASE)))
    elif path.startswith('//'):
        # The next segment is a host name to browsers!
        return ['redundant slash (or missing scheme)']
    elif path.startswith('/'):
        if not path.startswith(BASE):
            return []
        problems = list(irregular(path.removeprefix(BASE)))
    else:
        problems = list(irregular(path, page))
    if problems:
        return problems

    is_self = path == ''
    path = resolve(path, page)
    if not path.startswith(BASE):
        return []
    path = path.removeprefix(BASE)

    # Static or not is up to ?v= alone
    v = [value for key, _, value in
         (part.partition('=') for part in query.split('&')) if key == 'v']
    if len(v) > 1:
        return ['more than one ?v=']
    if is_self and not v:
        return []

    is_dir = path == '' or path.endswith('/')
    try:
        if '%2F' in path.upper():
            raise ValueError
        name = unquote(path, errors='strict')
    except ValueError:
        return ['not a file name: ' + path]
    file = PUBLIC / name

    if v:
        if is_dir:
            return ['directory with a ?v=']
        if not file.is_file():
            return ['no such file']
        want = version(file)
        return [] if v[0] == want else ['stale ?v= (should be %s)' % want]

    if not REWRITES:
        if is_dir:
            return ['directory, but no web server to find its index']
        return [] if file.is_file() else ['no such file']

    if is_dir:
        if (file / 'index.html').is_file():
            return []
        return ['no index.html there']
    if path.lower().endswith('.html'):
        return ['.html not stripped']
    if path.split('/')[-1] == 'index':
        return ['"index" not stripped']
    if file.with_name(file.name + '.html').is_file():
        return []
    if file.is_file():
        return ['missing ?v= (it is a file)']
    if (file / 'index.html').is_file():
        return ['missing trailing slash']
    return ['no such page']


class Reporter(unittest.TestCase):
    def report(self, problems):
        # prove(1) only shows what is on stderr
        for problem in problems:
            print('#     ' + problem, file=sys.stderr)
        if problems:
            self.fail('%d bad link(s)' % len(problems))


class CheckLinks(Reporter):
    def test_have_pages(self):
        """there are pages"""
        self.assertTrue(PAGES)


def add_test(page):
    def test(self):
        self.report(['%s line %d: "%s": %s' % (page, line, href, problem)
                     for line, href, canonical in links_of(page)
                     for problem in examine_link(href, canonical, page)])
    test.__doc__ = 'links in ' + page
    setattr(CheckLinks, 'test_page_' + page, test)


for _page in PAGES:
    add_test(_page)


# Site policy: we are monolithic, so a link without a site_url stays
# within base_url.  If that is no longer true, delete this class.
class Monolithic(Reporter):
    def test_monolithic(self):
        self.report(['%s line %d: "%s"' % (page, line, href)
                     for page in PAGES
                     for line, href, _ in links_of(page)
                     for path in [split_link(href)[0]]
                     if not has_scheme(path) and not path.startswith('//')
                     and not resolve(path, page).startswith(BASE)])
    test_monolithic.__doc__ = 'no links outside ' + BASE


if __name__ == '__main__':
    suite = unittest.defaultTestLoader.loadTestsFromModule(
        sys.modules['__main__'])
    runner = TAPTestRunner()
    runner.set_stream(True)
    result = runner.run(suite)
    raise SystemExit(not result.wasSuccessful())
