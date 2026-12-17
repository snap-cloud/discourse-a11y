# frozen_string_literal: true

# Standalone tests: `ruby test/cooked_fixer_test.rb` (needs only nokogiri).

require "minitest/autorun"
require "nokogiri"
require_relative "../lib/discourse_a11y/cooked_fixer"

class CookedFixerTest < Minitest::Test
  def fix(html)
    doc = Nokogiri::HTML5.fragment(html)
    DiscourseA11y::CookedFixer.fix!(doc)
    doc
  end

  def test_snap_embed_gets_project_title
    doc = fix('<iframe src="https://snap.berkeley.edu/embed?project=PYOP%3A%20Kirbys%20Facial%20Hair&amp;user=theeric132"></iframe>')
    assert_equal "PYOP: Kirbys Facial Hair Snap! Project", doc.at_css("iframe")["title"]
  end

  def test_snap_embed_with_projectname_param
    doc = fix('<iframe src="https://snap.berkeley.edu/embed?projectname=My+Game&amp;username=x"></iframe>')
    assert_equal "My Game Snap! Project", doc.at_css("iframe")["title"]
  end

  def test_other_iframe_gets_url_title
    doc = fix('<iframe src="https://www.youtube.com/embed/abc?x=1"></iframe>')
    assert_equal "Embedded content from www.youtube.com/embed/abc", doc.at_css("iframe")["title"]
  end

  def test_existing_iframe_title_is_kept
    doc = fix('<iframe title="Mine" src="https://snap.berkeley.edu/embed?project=a"></iframe>')
    assert_equal "Mine", doc.at_css("iframe")["title"]
  end

  def test_unparseable_and_missing_src
    assert_equal "not a url %%", DiscourseA11y::CookedFixer.iframe_title("not a url %%")
    assert_equal "Embedded content", DiscourseA11y::CookedFixer.iframe_title(nil)
  end

  def test_decorative_images_get_empty_alt
    doc = fix('<img class="site-icon" src="f.ico"><img class="avatar" src="a.png"><img class="site-icon" alt="Snap!" src="f.ico"><img src="shot.png">')
    imgs = doc.css("img")
    assert_equal "", imgs[0]["alt"]
    assert_equal "", imgs[1]["alt"]
    assert_equal "Snap!", imgs[2]["alt"], "an existing alt is kept"
    assert_nil imgs[3]["alt"], "content images are left for a human"
  end

  def test_heading_anchor_is_named_after_its_heading
    doc = fix('<h2><a name="p-1-setup-1" class="anchor" href="#p-1-setup-1"></a>Setup</h2>')
    assert_equal "Link to section: Setup", doc.at_css("a")["aria-label"]
  end

  def test_logo_and_image_preview_links_are_named_from_the_url
    doc = fix('<a href="https://example.org/files/paper.pdf"><span class="pdf-onebox-logo"></span></a>' \
              '<a class="onebox" href="https://cdn.example.org/a/b.png"><img src="https://cdn.example.org/a/b.png"></a>')
    assert_equal "Link to example.org/files/paper.pdf", doc.css("a")[0]["aria-label"]
    assert_equal "Link to cdn.example.org/a/b.png", doc.css("a")[1]["aria-label"]
  end

  def test_video_thumbnail_link_uses_the_video_title
    doc = fix('<div class="lazy-video-container" data-video-title="Snap! demo"><a class="video-thumbnail" href="https://www.youtube.com/watch?v=x"><img class="youtube-thumbnail" src="t.jpg"></a></div>')
    assert_equal "Video: Snap! demo", doc.at_css("a")["aria-label"]
  end

  def test_snap_project_thumbnail_link_is_named_after_the_project
    doc = fix('<a href="https://snap.berkeley.edu/project?username=jo&amp;projectname=Maze%20Game"><img src="t.png" alt="" role="presentation"></a>')
    assert_equal "Maze Game Snap! Project", doc.at_css("a")["aria-label"]
  end

  def test_links_that_already_have_a_name_are_untouched
    doc = fix('<a href="/a">text</a><a href="/b"><img src="x.png" alt="Diagram"></a><a href="/c" title="T"></a><a href="/d" aria-label="L"></a>')
    assert_equal [nil, nil, nil, "L"], doc.css("a").map { |a| a["aria-label"] }
  end

  def test_empty_summary_is_labeled
    doc = fix("<details><summary>\n</summary><p>hi</p></details>")
    assert_equal "Details", doc.at_css("summary").text
  end

  def test_summary_with_text_or_image_is_kept
    doc = fix('<details><summary>Pin</summary></details><details><summary><img src="a.png" alt="x"></summary></details>')
    assert_equal "Pin", doc.css("summary")[0].text
    refute_nil doc.css("summary")[1].at_css("img")
  end

  CORNER_TABLE = <<~HTML
    <table>
      <thead><tr><th></th><th>list tail</th><th>ring scope</th></tr></thead>
      <tbody>
        <tr><td><strong>empty</strong></td><td>a</td><td>b</td></tr>
        <tr><td></td><td>c</td><td>d</td></tr>
      </tbody>
    </table>
  HTML

  def test_blank_corner_becomes_td_and_labels_become_row_headers
    doc = fix(CORNER_TABLE)
    header = doc.at_css("thead tr").element_children
    assert_equal %w[td th th], header.map(&:name)
    assert_equal [nil, "col", "col"], header.map { |c| c["scope"] }

    rows = doc.css("tbody tr")
    assert_equal "th", rows[0].element_children.first.name
    assert_equal "row", rows[0].element_children.first["scope"]
    assert_equal "td", rows[1].element_children.first.name, "blank label cells stay plain"
  end

  def test_grid_with_all_blank_headers_is_untouched
    html = "<table><thead><tr><th></th><th></th></tr></thead><tbody><tr><td>a</td><td>b</td></tr></tbody></table>"
    doc = fix(html)
    assert_equal %w[th th], doc.at_css("thead tr").element_children.map(&:name)
    assert_equal "td", doc.at_css("tbody tr").element_children.first.name
  end

  def test_ordinary_table_is_untouched
    html = "<table><thead><tr><th>Name</th><th>Value</th></tr></thead><tbody><tr><td>a</td><td>b</td></tr></tbody></table>"
    doc = fix(html)
    assert_equal "td", doc.at_css("tbody tr").element_children.first.name
    assert_nil doc.at_css("th")["scope"]
  end

  def test_obsolete_elements_are_replaced
    doc = fix('<p><strike>old</strike> <big>loud</big></p><center style="color: red">mid</center>')
    assert_empty doc.css("strike, big, center")
    assert_equal "old", doc.at_css("s").text
    assert_equal "font-size: larger", doc.at_css("span")["style"]
    assert_equal "color: red; text-align: center", doc.at_css("div")["style"]
  end
end
