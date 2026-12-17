# discourse-a11y

A Discourse plugin that repairs common accessibility problems in posts.

Forum posts are written by users, so their markup often fails accessibility checks in ways neither the author nor a moderator notices. This plugin fixes the mechanical cases on the server when a post is cooked. The fixes are stored in the post's cooked HTML, so they appear in every view of the post, including the no-JavaScript view that crawlers and accessibility scanners may see. The post's source is never changed.

## What it fixes

| Problem | Fix | WCAG |
|---|---|---|
| `<iframe>` with no `title` | Adds a title. Snap! project embeds get "*project name* Snap! Project"; other iframes get "Embedded content from *host/path*". An existing title is kept. | 4.1.2 |
| Link-preview favicons and quote avatars with no `alt` | Adds an empty `alt` so screen readers skip them. Content images are never touched. | 1.1.1 |
| Link with no text and no described image: heading anchors, link-preview logos, image link previews, video thumbnails, image-only links | Adds an `aria-label`: the heading text, the video title, the Snap! project name, or "Link to *host/path*". | 2.4.4, 4.1.2 |
| `[details]` with no title, which cooks to an empty `<summary>` | Labels it "Details". | 4.1.2 |
| Table whose top-left header cell is blank | Markdown cannot express row headers. The blank corner becomes a plain `<td>`, column headers get `scope="col"`, and the first cell of each body row becomes `<th scope="row">`. Tables whose headers are all blank are left alone. | 1.3.1 |
| Obsolete `<strike>`, `<big>`, `<center>` | Replaced with `<s>`, `<span style="font-size: larger">`, `<div style="text-align: center">`. | best practice |

## What it does not fix

Anything that needs a human: missing image descriptions, heading order, link text, colour contrast.

## Install

Add the repository to the plugin list in your `app.yml`, then rebuild:

```yaml
hooks:
  after_code:
    - exec:
        cd: $home/plugins
        cmd:
          - git clone https://github.com/snap-cloud/discourse-a11y.git
```

The plugin is on by default. Turn it off with the `discourse a11y enabled` site setting.

## Existing posts

New and edited posts are fixed as they are cooked. Existing posts change only when they are rebaked. Try one post first from the Rails console:

```ruby
Post.find(POST_ID).rebake!
```

Then rebake the posts that need it, for example every post with a Snap! embed:

```sh
rake posts:rebake_match["snap.berkeley.edu/embed"]
```

## Tests

The fixes live in `lib/discourse_a11y/cooked_fixer.rb` and depend only on Nokogiri, so they run without Discourse:

```sh
ruby test/cooked_fixer_test.rb
```

## Status

Early draft. The fixer logic is covered by the standalone tests, but the plugin has not yet been run inside a Discourse instance.

## License

BSD 3-Clause. See [LICENSE](LICENSE).
