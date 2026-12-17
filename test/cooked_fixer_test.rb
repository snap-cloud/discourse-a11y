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
