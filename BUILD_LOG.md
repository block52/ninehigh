# Weekly build log

Every Monday morning (Brisbane), a Claude scheduled task writes a build-log
article covering the previous Monday-to-Sunday week across the three Block 52
repos, and commits it straight to `main`. This file is the brief that task
follows. Edit it to change how the articles are written.

## 1. Collect

```
scripts/collect-week.sh                  # previous complete week
scripts/collect-week.sh --week 2026-11-02  # back-fill any week
```

This writes `week-data.json` (git-ignored): per-repo merged PRs with line counts,
PR bodies and generated-file line counts, commit messages, and releases, plus
`totals` and `should_write`.

- **Quiet week:** if `should_write` is false (fewer than 5 merged PRs), write
  nothing.
- **Already written:** if an `articles/*.md` already names this week's range,
  write nothing.

## 2. Research

Every number you print must come from `week-data.json`. Never estimate, and
never round up to something you did not count. The PR bodies are where the
story lives. Read them, and fetch a full PR body (`gh api repos/<repo>/pulls/<n>`)
when the 4,000-character excerpt isn't enough. Don't claim something shipped or
is fixed unless a merged PR shows it. Keep "reproduced on devnet" separate from
"confirmed on mainnet" whenever the PR draws that line.

## 3. Write four changes

Match the most recent article in `articles/` for tone and structure:
first-person plural, concrete, engineering-led, no hype.

1. **`articles/<slug>.md`**: the markdown source.
   - YAML frontmatter: `title`, `author: Nine High Studios`,
     `date: <article_date>`, and `tags`, starting with `Build Log` plus two to
     four that fit the week's real work.
   - Body, in order: an H1, an italic one-line standfirst, then a lead
     paragraph naming the range (`window.label`) with the headline numbers
     (PRs, lines added and removed, releases per repo).
   - Then a `## The scoreboard` table: Repository / Merged PRs / Lines added /
     Lines removed / Total changed, with a bold Total row.
   - If generated files (golden corpora, lockfiles) account for a big share of
     the lines, add an honest footnote giving the totals without them.
   - Then sections on the substantive work, 700 to 1,200 words in all. Lead
     with whatever was genuinely the biggest thing that week rather than going
     repo by repo. If the week was mostly small fixes, say so plainly and keep
     the article short.
2. **`article-<slug>.html`**: copy the most recent `article-*.html` build log.
   Replace only the content:
   - the `<title>`, meta description, og:title and og:description
   - the canonical href, plus the JSON-LD headline, description, URL and dates
   - the `<h1>` and `.article-meta-info` ("By Nine High Studios &middot;
     <Month Year> &middot; <N> min read", at about 220 words per minute)
   - the `.article-tags` spans
   - everything inside `.article-body` before `.article-cta`

   Leave the `<style>` block, `<nav>`, CTA and footer byte for byte unchanged.
   Reuse `.stat-grid`/`.stat-card` for the headline numbers and `.repo-pill`
   for UI / PVM / Chain. Escape entities the way the existing articles do
   (`&mdash;`, `&middot;`, `&amp;`).
3. **`blog.html`**: add a new `<a href="article-<slug>.html"
   class="article-card">` block as the FIRST card, matching the existing card
   structure exactly.
4. **`sitemap.xml`**: add a `<url>` entry for the new page above the previous
   article's, with `<lastmod>` set to the article date,
   `<changefreq>monthly</changefreq>` and `<priority>0.7</priority>`.

Slug: short, descriptive, kebab-case, matching the existing file names.

## 4. Check, then publish

- Check that the page's style, nav and footer still match the previous
  article, that `sitemap.xml` parses, and that the article's figures match
  `week-data.json`.
- Delete `week-data.json`, then commit to `main` with the message
  `blog: add "<Title>" build log (<range>)`, and push. GitHub Pages deploys
  the commit.
- Live URL: `https://ninehighstudios.com/article-<slug>.html`

## 5. Social copy (not posted automatically)

Draft these for Lucas to paste:

- **X post:** at most 270 characters including the URL. End with the URL on
  its own line. At most one hashtag.
- **Facebook post:** 2 to 4 sentences, ending with the URL.
- **Substack:** a cross-post note with the title, standfirst and URL.

Voice: 9 High Studios, first-person plural, concrete, no hype, at most one
emoji. Lead with the single most interesting thing that shipped, or a headline
number. Use no dashes as punctuation.
