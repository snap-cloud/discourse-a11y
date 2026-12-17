# frozen_string_literal: true

# name: discourse-a11y
# about: Repairs common accessibility problems in posts when they are cooked: untitled iframes, decorative images with no alt, links with no name, unlabeled details, tables with a blank corner cell, and obsolete elements
# version: 0.1.0
# authors: michaelball
# url: https://github.com/snap-cloud/discourse-a11y

enabled_site_setting :discourse_a11y_enabled

after_initialize do
  require_relative "lib/discourse_a11y/cooked_fixer"

  # Runs on the server each time a post is cooked or rebaked, so the fixes are
  # stored in the cooked HTML and appear in every view of the post, including
  # the no-JavaScript one that crawlers and accessibility scanners may see.
  on(:post_process_cooked) do |doc, _post|
    ::DiscourseA11y::CookedFixer.fix!(doc) if SiteSetting.discourse_a11y_enabled
  end
end
