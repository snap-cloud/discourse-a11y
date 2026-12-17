# frozen_string_literal: true

require "uri"

module DiscourseA11y
  # Repairs common accessibility problems in a post's cooked HTML.
  #
  # Works on a Nokogiri document and uses plain Ruby only, so it can be run
  # and tested without booting Discourse (see test/cooked_fixer_test.rb).
  module CookedFixer
    SNAP_EMBED_HOSTS = %w[snap.berkeley.edu www.snap.berkeley.edu].freeze
    DEFAULT_SUMMARY = "Details"

    # Images Discourse itself adds next to text that already names them: the
    # site favicon in a link preview and the avatar in a quote header.
    DECORATIVE_IMAGES = "img.site-icon, img.avatar"

    # Obsolete presentational elements and the element + inline style that
    # renders the same way.
    OBSOLETE_ELEMENTS = {
      "strike" => ["s", nil],
      "big" => ["span", "font-size: larger"],
      "center" => ["div", "text-align: center"],
    }.freeze

    def self.fix!(doc)
      title_iframes(doc)
      hide_decorative_images(doc)
      label_empty_summaries(doc)
      mark_row_headers(doc)
      replace_obsolete_elements(doc)
      doc
    end

    # WCAG 4.1.2: every iframe needs an accessible name.
    def self.title_iframes(doc)
      doc
        .css("iframe")
        .each do |iframe|
          next unless iframe["title"].to_s.strip.empty?
          iframe["title"] = iframe_title(iframe["src"])
        end
    end

    # WCAG 1.1.1: an image with no alt attribute is announced by its file name.
    # Decorative images get an empty alt so screen readers skip them. Images
    # that already have an alt attribute, and all other images, are untouched.
    def self.hide_decorative_images(doc)
      doc.css(DECORATIVE_IMAGES).each { |img| img["alt"] = "" if img["alt"].nil? }
    end

    # "My Project Snap! Project" for Snap! embeds (the wording the Snap! site's
    # embed dialog generates), otherwise a title naming the URL.
    def self.iframe_title(src)
      src = src.to_s.strip
      return "Embedded content" if src.empty?

      uri = URI.parse(src)
      return src if uri.host.to_s.empty?

      if SNAP_EMBED_HOSTS.include?(uri.host.downcase)
        params = URI.decode_www_form(uri.query.to_s).to_h
        project = (params["projectname"] || params["project"]).to_s.strip
        return "#{project} Snap! Project" unless project.empty?
      end

      "Embedded content from #{uri.host}#{uri.path}"
    rescue URI::InvalidURIError, ArgumentError
      src
    end

    # WCAG 4.1.2: `[details]` with no title cooks to an empty <summary>, which
    # leaves the disclosure control without a name.
    def self.label_empty_summaries(doc)
      doc
        .css("details > summary")
        .each do |summary|
          next unless blank_node?(summary)
          summary.content = DEFAULT_SUMMARY
        end
    end

    # WCAG 1.3.1: Markdown tables cannot express row headers. Every first-row
    # cell becomes a <th> and the first column is plain <td>. When an author
    # leaves the top-left cell blank, the first column holds the row labels,
    # so make the corner a plain cell and mark the labels as row headers.
    def self.mark_row_headers(doc)
      doc
        .css("table")
        .each do |table|
          header_row = table.at_css("thead tr")
          next if header_row.nil?

          header_cells = header_row.element_children.to_a
          corner = header_cells.first
          next if corner.nil? || corner.name != "th" || !blank_node?(corner)

          # A table whose headers are all blank is a headerless grid, not a
          # table with row labels; leave it alone.
          others = header_cells.drop(1)
          next if others.all? { |cell| blank_node?(cell) }

          corner.name = "td"
          others.each { |cell| cell["scope"] ||= "col" if cell.name == "th" }

          table
            .css("tbody tr")
            .each do |row|
              label = row.element_children.first
              next if label.nil? || label.name != "td" || blank_node?(label)
              label.name = "th"
              label["scope"] = "row"
            end
        end
    end

    # Swap obsolete presentational elements for current ones that look the same.
    def self.replace_obsolete_elements(doc)
      OBSOLETE_ELEMENTS.each do |old_name, (new_name, style)|
        doc
          .css(old_name)
          .each do |node|
            node.name = new_name
            next if style.nil?
            existing = node["style"].to_s.strip
            node["style"] = existing.empty? ? style : "#{existing.chomp(";")}; #{style}"
          end
      end
    end

    # True when a node has no text and no images.
    def self.blank_node?(node)
      node.text.strip.empty? && node.css("img, svg").empty?
    end
  end
end
